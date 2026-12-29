// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit

private let otpBase32Alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
public let otpAlgorithms: [String] = ["SHA1", "SHA256", "SHA512"]

public func otpBase32Decode(_ input: String) throws -> [UInt8] {
    var filtered = ""
    for c in input where !c.isWhitespace && c != "-" {
        filtered.append(c)
    }
    while filtered.hasSuffix("=") { filtered.removeLast() }
    filtered = filtered.uppercased()
    var out: [UInt8] = []
    var buffer = 0
    var bits = 0
    for c in filtered {
        guard let v = otpBase32Alphabet.firstIndex(of: c) else {
            throw ToolError("'\(c)' is not a Base32 character. Use only the letters A-Z and the digits 2-7.")
        }
        buffer = (buffer << 5) | v
        bits += 5
        if bits >= 8 {
            bits -= 8
            out.append(UInt8((buffer >> bits) & 0xFF))
        }
    }
    return out
}

public func otpBase32Encode(_ data: [UInt8]) -> String {
    var out = ""
    var buffer = 0
    var bits = 0
    for b in data {
        buffer = (buffer << 8) | Int(b)
        bits += 8
        while bits >= 5 {
            bits -= 5
            out.append(otpBase32Alphabet[(buffer >> bits) & 31])
        }
    }
    if bits > 0 {
        out.append(otpBase32Alphabet[(buffer << (5 - bits)) & 31])
    }
    return out
}

public func hotp(key: [UInt8], counter: Int64, algorithm: String = "SHA1", digits: Int = 6) -> String {
    var msgBytes: [UInt8] = []
    var c = UInt64(bitPattern: counter)
    for shift in stride(from: 56, through: 0, by: -8) {
        msgBytes.append(UInt8((c >> UInt64(shift)) & 0xFF))
    }
    let sym = SymmetricKey(data: Data(key))
    let msg = Data(msgBytes)
    let h: [UInt8]
    switch algorithm {
    case "SHA256": h = Array(HMAC<SHA256>.authenticationCode(for: msg, using: sym))
    case "SHA512": h = Array(HMAC<SHA512>.authenticationCode(for: msg, using: sym))
    default: h = Array(HMAC<Insecure.SHA1>.authenticationCode(for: msg, using: sym))
    }
    let offset = Int(h.last! & 0x0F)
    let bin = (UInt32(h[offset] & 0x7F) << 24) |
              (UInt32(h[offset + 1]) << 16) |
              (UInt32(h[offset + 2]) << 8) |
              UInt32(h[offset + 3])
    var mod: UInt64 = 1
    for _ in 0..<digits { mod *= 10 }
    let code = UInt64(bin) % mod
    return String(code).leftPadded(to: digits, with: "0")
}

public func totpCounter(epochSeconds: Int64, period: Int) -> Int64 {
    let p = Int64(period)
    let q = epochSeconds / p
    return (epochSeconds % p != 0 && epochSeconds < 0) ? q - 1 : q
}

public func otpMatchOffset(code: String, key: [UInt8], counter: Int64, algorithm: String, digits: Int) -> Int? {
    let cleaned = code.filter { !$0.isWhitespace }
    for offset in [0, -1, 1] {
        let c = counter + Int64(offset)
        if c >= 0 && hotp(key: key, counter: c, algorithm: algorithm, digits: digits) == cleaned {
            return offset
        }
    }
    return nil
}

public func randomBase32Secret(bytes: Int = 20) -> String {
    var rng = SystemRandomNumberGenerator()
    var buf = [UInt8](repeating: 0, count: bytes)
    for i in 0..<bytes { buf[i] = UInt8.random(in: 0...255, using: &rng) }
    return otpBase32Encode(buf)
}

public struct OtpParams: Equatable, Sendable {
    public let type: String
    public let secret: String
    public let issuer: String
    public let account: String
    public let algorithm: String
    public let digits: Int
    public let period: Int
    public let counter: Int64

    public init(
        type: String = "totp",
        secret: String = "",
        issuer: String = "",
        account: String = "",
        algorithm: String = "SHA1",
        digits: Int = 6,
        period: Int = 30,
        counter: Int64 = 0
    ) {
        self.type = type
        self.secret = secret
        self.issuer = issuer
        self.account = account
        self.algorithm = algorithm
        self.digits = digits
        self.period = period
        self.counter = counter
    }
}

public func parseOtpAuthUri(_ text: String) throws -> OtpParams {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.contains(" ") {
        throw ToolError("The otpauth URI is malformed. Write spaces in the label as %20.")
    }
    guard let comps = URLComponents(string: trimmed) else {
        throw ToolError("The otpauth URI is malformed. Write spaces in the label as %20.")
    }
    guard comps.scheme?.lowercased() == "otpauth" else {
        throw ToolError("The URI must start with otpauth://.")
    }
    let type = comps.host?.lowercased() ?? ""
    guard type == "totp" || type == "hotp" else {
        throw ToolError("The URI type must be totp or hotp, as in otpauth://totp/...")
    }
    // Parse raw query manually to match URLDecoder behavior
    var query: [String: String] = [:]
    if let rawQ = comps.percentEncodedQuery {
        for part in rawQ.split(separator: "&") {
            if let eq = part.firstIndex(of: "=") {
                let k = String(part[..<eq]).lowercased()
                let v = String(part[part.index(after: eq)...]).replacingOccurrences(of: "+", with: " ")
                query[k] = v.removingPercentEncoding ?? v
            }
        }
    }
    let label = (comps.path.hasPrefix("/") ? String(comps.path.dropFirst()) : comps.path)
    let labelIssuer: String
    let account: String
    if let colon = label.firstIndex(of: ":") {
        labelIssuer = String(label[..<colon]).trimmingCharacters(in: .whitespaces)
        account = String(label[label.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
    } else {
        labelIssuer = ""
        account = label.trimmingCharacters(in: .whitespaces)
    }
    guard let rawSecret = query["secret"] else {
        throw ToolError("The URI has no secret parameter.")
    }
    var secret = rawSecret.filter { !$0.isWhitespace }.uppercased()
    while secret.hasSuffix("=") { secret.removeLast() }
    if secret.isEmpty {
        throw ToolError("The URI has no secret parameter.")
    }
    _ = try otpBase32Decode(secret)
    let algorithm = (query["algorithm"]?.uppercased() ?? "SHA1").replacingOccurrences(of: "-", with: "")
    guard otpAlgorithms.contains(algorithm) else {
        throw ToolError("Unsupported algorithm \(algorithm). Use SHA1, SHA256 or SHA512.")
    }
    let digits = Int(query["digits"] ?? "6") ?? 6
    guard (6...8).contains(digits) else {
        throw ToolError("Digits must be 6, 7 or 8.")
    }
    let period = Int(query["period"] ?? "30") ?? 30
    guard period > 0 else {
        throw ToolError("The period must be a positive number of seconds.")
    }
    let counter = Int64(query["counter"] ?? "0") ?? 0
    return OtpParams(
        type: type,
        secret: secret,
        issuer: query["issuer"] ?? labelIssuer,
        account: account,
        algorithm: algorithm,
        digits: digits,
        period: period,
        counter: counter
    )
}

public func isOtpAuthUri(_ text: String) -> Bool {
    text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().hasPrefix("otpauth://")
}

public func otpSecretOf(_ field: String) -> String {
    if isOtpAuthUri(field) {
        return (try? parseOtpAuthUri(field).secret) ?? ""
    }
    return field
}

public func buildOtpAuthUri(_ p: OtpParams) -> String {
    func enc(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-_.~")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
            .addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }
    let label = p.issuer.trimmingCharacters(in: .whitespaces).isEmpty ? enc(p.account) : "\(enc(p.issuer)):\(enc(p.account))"
    var secret = p.secret.filter { !$0.isWhitespace && $0 != "-" }.uppercased()
    while secret.hasSuffix("=") { secret.removeLast() }
    var params = ["secret=\(secret)"]
    if !p.issuer.trimmingCharacters(in: .whitespaces).isEmpty {
        params.append("issuer=\(enc(p.issuer))")
    }
    params.append("algorithm=\(p.algorithm)")
    params.append("digits=\(p.digits)")
    params.append(p.type == "hotp" ? "counter=\(p.counter)" : "period=\(p.period)")
    return "otpauth://\(p.type)/\(label)?\(params.joined(separator: "&"))"
}

public func maskOtpSecret(_ uri: String) -> String {
    uri.replacingOccurrences(of: #"([?&]secret=)[^&]*"#, with: "$1••••••••", options: .regularExpression)
}

public struct OtpTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "otp",
        title: "OTP Generator",
        description: "Generate and check TOTP and HOTP codes",
        sfSymbol: "key.horizontal",
        category: .cryptography,
        keywords: ["otp", "totp", "hotp", "2fa", "mfa", "otpauth", "authenticator"]
    )
    public init() {}
}

private extension String {
    func leftPadded(to width: Int, with ch: Character) -> String {
        count >= width ? self : String(repeating: ch, count: width - count) + self
    }
}
