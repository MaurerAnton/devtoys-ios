// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let alphaBase32 = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
private let alphaBase32Hex = Array("0123456789ABCDEFGHIJKLMNOPQRSTUV")
private let alphaBase58 = Array("123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz")
private let alphaBase36 = Array("0123456789abcdefghijklmnopqrstuvwxyz")
private let alphaZ85 = Array("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ.-:+=^!/*?&<>()[]{}@%$#")

public enum BaseN: String, CaseIterable, Sendable {
    case base32 = "BASE32"
    case base32Hex = "BASE32_HEX"
    case base58 = "BASE58"
    case ascii85 = "ASCII85"
    case z85 = "Z85"
    case base36 = "BASE36"

    public var label: String {
        switch self {
        case .base32: return "Base32"
        case .base32Hex: return "Base32hex"
        case .base58: return "Base58 (Bitcoin)"
        case .ascii85: return "Ascii85"
        case .z85: return "Z85"
        case .base36: return "Base36"
        }
    }

    public func encode(_ bytes: [UInt8]) throws -> String {
        switch self {
        case .base32: return try base32Encode(bytes, alphabet: alphaBase32)
        case .base32Hex: return try base32Encode(bytes, alphabet: alphaBase32Hex)
        case .base58: return try bigBaseEncode(bytes, alphabet: alphaBase58)
        case .ascii85: return try base85Encode(bytes, alphabet: nil)
        case .z85: return try base85Encode(bytes, alphabet: alphaZ85)
        case .base36: return try bigBaseEncode(bytes, alphabet: alphaBase36)
        }
    }

    public func decode(_ text: String) throws -> [UInt8] {
        switch self {
        case .base32: return try base32Decode(text, alphabet: alphaBase32)
        case .base32Hex: return try base32Decode(text, alphabet: alphaBase32Hex)
        case .base58: return try bigBaseDecode(text.filter { !$0.isWhitespace }, alphabet: alphaBase58)
        case .ascii85: return try base85Decode(text, alphabet: nil)
        case .z85: return try base85Decode(text, alphabet: alphaZ85)
        case .base36: return try bigBaseDecode(text.filter { !$0.isWhitespace }.lowercased(), alphabet: alphaBase36)
        }
    }
}

public func base32Encode(_ bytes: [UInt8], alphabet: [Character]) throws -> String {
    var out = ""
    var buffer: UInt32 = 0
    var bits = 0
    for b in bytes {
        buffer = (buffer << 8) | UInt32(b)
        bits += 8
        while bits >= 5 {
            bits -= 5
            out.append(alphabet[Int((buffer >> bits) & 31)])
        }
    }
    if bits > 0 {
        out.append(alphabet[Int((buffer << (5 - bits)) & 31)])
    }
    while out.count % 8 != 0 { out.append("=") }
    return out
}

public func base32Decode(_ text: String, alphabet: [Character]) throws -> [UInt8] {
    var clean = text.filter { !$0.isWhitespace }.uppercased()
    while clean.hasSuffix("=") { clean.removeLast() }
    var out: [UInt8] = []
    var buffer: UInt32 = 0
    var bits = 0
    for c in clean {
        guard let v = alphabet.firstIndex(of: c) else {
            let hint = alphabet.count == 32 && alphabet[0] == "A" ? "A-Z and 2-7" : "0-9 and A-V"
            throw ToolError("'\(c)' is not a Base32 character. Use \(hint).")
        }
        buffer = (buffer << 5) | UInt32(v)
        bits += 5
        if bits >= 8 {
            bits -= 8
            out.append(UInt8((buffer >> bits) & 0xFF))
        }
    }
    let mod = clean.count % 8
    if mod == 1 || mod == 3 || mod == 6 {
        throw ToolError("This Base32 has the wrong length. Check that it was copied completely.")
    }
    return out
}

private let maxBigBaseBytes = 16 * 1024
private let maxBigBaseChars = 26 * 1024

private func tooLong(_ alphabet: [Character]) -> ToolError {
    ToolError("Base\(alphabet.count) is meant for short data such as keys and hashes. Use up to 16 KB.")
}

public func bigBaseEncode(_ bytes: [UInt8], alphabet: [Character]) throws -> String {
    if bytes.count > maxBigBaseBytes { throw tooLong(alphabet) }
    var zeros = 0
    for b in bytes {
        if b == 0 { zeros += 1 } else { break }
    }
    var n = BigInt.fromBytes(bytes)
    let base = BigInt(alphabet.count)
    var chars: [Character] = []
    while n > .zero {
        let (q, r) = n.quotientAndRemainder(dividingBy: base)
        chars.append(alphabet[Int(r.limbs[0])])
        n = q
    }
    for _ in 0..<zeros { chars.append(alphabet[0]) }
    return String(chars.reversed())
}

public func bigBaseDecode(_ text: String, alphabet: [Character]) throws -> [UInt8] {
    if text.count > maxBigBaseChars { throw tooLong(alphabet) }
    let base = BigInt(alphabet.count)
    var n = BigInt.zero
    for c in text {
        guard let v = alphabet.firstIndex(of: c) else {
            throw ToolError("'\(c)' is not in the Base\(alphabet.count) alphabet.")
        }
        n = n * base + BigInt(v)
    }
    var zeros = 0
    for c in text {
        if c == alphabet[0] { zeros += 1 } else { break }
    }
    let body = n.isZero ? [] : n.magnitudeBytes()
    return [UInt8](repeating: 0, count: zeros) + body
}

public func base85Encode(_ bytes: [UInt8], alphabet: [Character]?) throws -> String {
    if let alpha = alphabet, bytes.count % 4 != 0 {
        throw ToolError("Z85 needs a multiple of 4 bytes. This input has \(bytes.count); use Ascii85 for any length.")
    }
    var out: [Character] = []
    var i = 0
    while i < bytes.count {
        let n = min(4, bytes.count - i)
        var word: UInt64 = 0
        for j in 0..<4 {
            let b: UInt64 = j < n ? UInt64(bytes[i + j]) : 0
            word = (word << 8) | b
        }
        if alphabet == nil && n == 4 && word == 0 {
            out.append("z")
            i += 4
            continue
        }
        var group = [Character](repeating: "!", count: 5)
        var w = word
        for j in stride(from: 4, through: 0, by: -1) {
            let d = Int(w % 85)
            group[j] = alphabet?[d] ?? Character(UnicodeScalar(UInt8(33 + d)))
            w /= 85
        }
        for j in 0..<(n + 1) { out.append(group[j]) }
        i += 4
    }
    return String(out)
}

public func base85Decode(_ text: String, alphabet: [Character]?) throws -> [UInt8] {
    var clean = text.filter { !$0.isWhitespace }
    if alphabet == nil {
        if clean.hasPrefix("<~") { clean.removeFirst(2) }
        if clean.hasSuffix("~>") { clean.removeLast(2) }
        clean = clean.replacingOccurrences(of: "z", with: "!!!!!")
    }
    if alphabet != nil && clean.count % 5 != 0 {
        throw ToolError("Z85 text must be a multiple of 5 characters. Check that it was copied completely.")
    }
    if clean.count % 5 == 1 {
        throw ToolError("This Ascii85 has one character too many or too few. Check that it was copied completely.")
    }
    let chars = Array(clean)
    var out: [UInt8] = []
    var i = 0
    while i < chars.count {
        let n = min(5, chars.count - i)
        var word: UInt64 = 0
        for j in 0..<5 {
            let d: Int
            if j < n {
                let c = chars[i + j]
                if let alpha = alphabet {
                    guard let idx = alpha.firstIndex(of: c) else {
                        throw ToolError("'\(c)' is not a valid Z85 character.")
                    }
                    d = idx
                } else {
                    guard let scalar = c.unicodeScalars.first, c.unicodeScalars.count == 1,
                          scalar.value >= 33 && scalar.value <= 117 else {
                        throw ToolError("'\(c)' is not a valid Ascii85 character.")
                    }
                    d = Int(scalar.value - 33)
                }
            } else {
                d = 84
            }
            word = word * 85 + UInt64(d)
        }
        if word > 0xFFFFFFFF {
            throw ToolError("This \(alphabet == nil ? "Ascii85" : "Z85") group is out of range. Check the input.")
        }
        for j in 0..<(n - 1) {
            out.append(UInt8((word >> (24 - 8 * j)) & 0xFF))
        }
        i += 5
    }
    return out
}

public struct BaseNTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "base-n",
        title: "Base32 / Base58 / Base85",
        description: "Encode text as Base32, Base58, Base85 or Base36",
        sfSymbol: "character.textbox",
        category: .encodersDecoders,
        keywords: ["base32", "base58", "base85", "ascii85", "z85", "base36", "totp", "bitcoin", "encode", "decode"]
    )
    public init() {}
}
