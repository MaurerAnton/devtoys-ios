// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit
import CommonCrypto

public let hmacAlgorithms: [String] = ["HmacMD5", "HmacSHA1", "HmacSHA224", "HmacSHA256", "HmacSHA384", "HmacSHA512"]

public func computeHmac(algo: String, key: [UInt8], data: [UInt8]) throws -> [UInt8] {
    guard !key.isEmpty else {
        throw ToolError("Key is empty after decoding. Enter at least one byte.")
    }
    let symKey = SymmetricKey(data: Data(key))
    let msg = Data(data)
    switch algo {
    case "HmacMD5":
        return Array(HMAC<Insecure.MD5>.authenticationCode(for: msg, using: symKey))
    case "HmacSHA1":
        return Array(HMAC<Insecure.SHA1>.authenticationCode(for: msg, using: symKey))
    case "HmacSHA224":
        return Array(HMAC<SHA224>.authenticationCode(for: msg, using: symKey))
    case "HmacSHA256":
        return Array(HMAC<SHA256>.authenticationCode(for: msg, using: symKey))
    case "HmacSHA384":
        return Array(HMAC<SHA384>.authenticationCode(for: msg, using: symKey))
    case "HmacSHA512":
        return Array(HMAC<SHA512>.authenticationCode(for: msg, using: symKey))
    default:
        throw ToolError("Could not compute \(algo). Pick another algorithm.")
    }
}

public func hmacRows(_ mac: [UInt8]) -> [(String, String)] {
    [
        ("Hex", hexString(mac, upper: false)),
        ("Base64", base64EncodeBytes(mac, urlSafe: false, padding: true)),
        ("Base64url", base64EncodeBytes(mac, urlSafe: true, padding: false))
    ]
}

public func base64EncodeBytes(_ bytes: [UInt8], urlSafe: Bool = false, padding: Bool = true) -> String {
    let alphabet = urlSafe ? base64UrlAlphabet : base64Alphabet
    var out = ""
    var i = 0
    while i < bytes.count {
        let b0 = Int(bytes[i])
        let has1 = i + 1 < bytes.count
        let has2 = i + 2 < bytes.count
        let b1 = has1 ? Int(bytes[i + 1]) : 0
        let b2 = has2 ? Int(bytes[i + 2]) : 0
        out.append(alphabet[(b0 >> 2) & 0x3F])
        out.append(alphabet[((b0 & 0x03) << 4) | ((b1 >> 4) & 0x0F)])
        if has1 {
            out.append(alphabet[((b1 & 0x0F) << 2) | ((b2 >> 6) & 0x03)])
        } else if padding {
            out.append("=")
        }
        if has2 {
            out.append(alphabet[b2 & 0x3F])
        } else if padding {
            out.append("=")
        }
        i += 3
    }
    return out
}

private let signaturePrefixRegex = try! NSRegularExpression(pattern: #"^(sha(1|224|256|384|512)|md5|v0|v1)="#, options: .caseInsensitive)

private func constantTimeEqual(_ a: [UInt8], _ b: [UInt8]) -> Bool {
    guard a.count == b.count else { return false }
    var diff: UInt8 = 0
    for i in 0..<a.count {
        diff |= a[i] ^ b[i]
    }
    return diff == 0
}

public func signatureMatches(expected: String, mac: [UInt8]) -> Bool {
    let trimmed = expected.trimmingCharacters(in: .whitespacesAndNewlines)
    let ns = trimmed as NSString
    let s = signaturePrefixRegex.stringByReplacingMatches(
        in: trimmed,
        range: NSRange(location: 0, length: ns.length),
        withTemplate: ""
    )
    if s.isEmpty { return false }
    if let hexBytes = try? hexDecodeBytes(s), constantTimeEqual(hexBytes, mac) {
        return true
    }
    if let b64Bytes = try? base64DecodeBytes(s), constantTimeEqual(b64Bytes, mac) {
        return true
    }
    return false
}

public struct HmacCalculatorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "hmac",
        title: "HMAC Calculator",
        description: "Sign or verify text with an HMAC key",
        sfSymbol: "seal",
        category: .cryptography,
        keywords: ["hmac", "hash", "signature", "webhook", "verify"]
    )
    public init() {}
}
