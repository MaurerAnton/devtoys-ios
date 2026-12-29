// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let base64Alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/")
public let base64UrlAlphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")

public func base64Encode(_ input: String, urlSafe: Bool = false, padding: Bool = true, wrap: Bool = false) -> String {
    if input.isEmpty { return "" }
    let bytes = Array(input.utf8)
    let alphabet = urlSafe ? base64UrlAlphabet : base64Alphabet
    var out = ""
    out.reserveCapacity((bytes.count + 2) / 3 * 4)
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
    if wrap {
        var lines: [String] = []
        var idx = out.startIndex
        while idx < out.endIndex {
            let next = out.index(idx, offsetBy: 76, limitedBy: out.endIndex) ?? out.endIndex
            lines.append(String(out[idx..<next]))
            idx = next
        }
        return lines.joined(separator: "\n")
    }
    return out
}

public func base64DecodeBytes(_ input: String) -> [UInt8] {
    var cleaned = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if cleaned.hasPrefix("data:"), let comma = cleaned.firstIndex(of: ",") {
        cleaned = String(cleaned[cleaned.index(after: comma)...])
    }
    cleaned = cleaned.filter { !$0.isWhitespace }
        .replacingOccurrences(of: "-", with: "+")
        .replacingOccurrences(of: "_", with: "/")
    while cleaned.hasSuffix("=") { cleaned.removeLast() }
    if cleaned.isEmpty { return [] }

    var bytes: [UInt8] = []
    var buffer = 0
    var bits = 0
    for ch in cleaned {
        guard let idx = base64Alphabet.firstIndex(of: ch) else {
            throw ToolError("This is not valid Base64. Use only A-Z, a-z, 0-9, + / (or - _) and = padding.")
        }
        buffer = (buffer << 6) | idx
        bits += 6
        if bits >= 8 {
            bits -= 8
            bytes.append(UInt8((buffer >> bits) & 0xFF))
        }
    }
    if bits >= 6 || (bits > 0 && (buffer & ((1 << bits) - 1)) != 0) {
        throw ToolError("This Base64 is one character too long or too short. Check that it was copied completely.")
    }
    if cleaned.count % 4 == 1 {
        throw ToolError("This Base64 is one character too long or too short. Check that it was copied completely.")
    }
    return bytes
}

public func base64Decode(_ input: String) -> String {
    let bytes = base64DecodeBytes(input)
    return String(bytes: bytes, encoding: .utf8) ?? String(decoding: bytes, as: UTF8.self)
}

public struct Base64Tool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "base64",
        title: "Base64 Encoder / Decoder",
        description: "Encode and decode Base64 text",
        sfSymbol: "textformat.abc",
        category: .encodersDecoders,
        keywords: ["base64", "encode", "decode", "url-safe", "mime"],
        accepts: [.text]
    )
    public init() {}
}

public struct ToolError: Error, LocalizedError, Equatable {
    public let message: String
    public init(_ message: String) { self.message = message }
    public var errorDescription: String? { message }
}
