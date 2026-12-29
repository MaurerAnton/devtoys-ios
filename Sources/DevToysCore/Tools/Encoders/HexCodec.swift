// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum HexFormat: String, CaseIterable, Sendable {
    case plain = "PLAIN"
    case spaced = "SPACED"
    case colons = "COLONS"
    case escaped = "ESCAPED"
    case list = "LIST"
    case cArray = "C_ARRAY"
    case kotlin = "KOTLIN"
    case python = "PYTHON"
    case dump = "DUMP"

    public var label: String {
        switch self {
        case .plain: return "Plain"
        case .spaced: return "Spaced"
        case .colons: return "Colons"
        case .escaped: return "\\x escapes"
        case .list: return "0x list"
        case .cArray: return "C array"
        case .kotlin: return "Kotlin bytes"
        case .python: return "Python bytes"
        case .dump: return "Hex dump"
        }
    }
}

public func hexEncode(_ input: String, format: HexFormat = .plain, upper: Bool = false) -> String {
    let bytes = Array(input.utf8)
    if bytes.isEmpty { return "" }
    func lines(_ row: ([UInt8]) -> String) -> String {
        var parts: [String] = []
        var idx = 0
        while idx < bytes.count {
            let end = min(idx + 16, bytes.count)
            parts.append(row(Array(bytes[idx..<end])))
            idx = end
        }
        return parts.joined(separator: ",\n    ")
    }
    switch format {
    case .plain: return hexString(bytes, upper: upper)
    case .spaced: return hexString(bytes, upper: upper, separator: " ")
    case .colons: return hexString(bytes, upper: upper, separator: ":")
    case .escaped: return hexString(bytes, upper: upper, prefix: "\\x")
    case .list: return hexString(bytes, upper: upper, separator: ", ", prefix: "0x")
    case .cArray: return "{\n    " + lines { hexString($0, upper: upper, separator: ", ", prefix: "0x") } + "\n}"
    case .kotlin: return "byteArrayOf(\n    " + lines { $0.map { String(Int8(bitPattern: $0)) }.joined(separator: ", ") } + "\n)"
    case .python: return "b'" + hexString(bytes, upper: upper, prefix: "\\x") + "'"
    case .dump: return hexDump(bytes, upper: upper)
    }
}

public func hexDecodeBytes(_ input: String) throws -> [UInt8] {
    let text = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if text.hasPrefix("byteArrayOf(") && text.hasSuffix(")") {
        return try kotlinBytes(String(text.dropFirst(12).dropLast(1)))
    }
    let body = pythonEscapes(text) ?? (try dumpDigits(text)) ?? text
    let hasMarkers = body.range(of: #"0[xX]|\\x|[,:\-]"#, options: .regularExpression) != nil
    let digits: String
    if hasMarkers {
        let chunks = splitHexTokens(body)
        digits = chunks.map { ($0.count == 1 ? "0" : "") + $0 }.joined()
    } else {
        let regex = try NSRegularExpression(pattern: #"[\s:,{}\-]+"#)
        let nsBody = body as NSString
        digits = regex.stringByReplacingMatches(in: body, range: NSRange(location: 0, length: nsBody.length), withTemplate: "")
    }
    if digits.contains(where: { !isHexDigit($0) }) {
        throw ToolError("The input contains characters that are not hex digits (0-9, a-f).")
    }
    if digits.count % 2 != 0 {
        throw ToolError("Hex needs an even number of digits. Add a leading 0 or remove a digit.")
    }
    let chars = Array(digits)
    var out: [UInt8] = []
    out.reserveCapacity(chars.count / 2)
    for i in stride(from: 0, to: chars.count, by: 2) {
        let hi = hexDigitValue(chars[i]) ?? 0
        let lo = hexDigitValue(chars[i + 1]) ?? 0
        out.append((hi << 4) | lo)
    }
    return out
}

private func splitHexTokens(_ body: String) -> [String] {
    var tokens: [String] = []
    var current = ""
    let chars = Array(body)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if c == "0" && i + 1 < chars.count && (chars[i + 1] == "x" || chars[i + 1] == "X") {
            if !current.isEmpty { tokens.append(current); current = "" }
            i += 2
            continue
        }
        if c == "\\" && i + 1 < chars.count && chars[i + 1] == "x" {
            if !current.isEmpty { tokens.append(current); current = "" }
            i += 2
            continue
        }
        if c.isWhitespace || c == ":" || c == "," || c == "{" || c == "}" || c == "-" {
            if !current.isEmpty { tokens.append(current); current = "" }
            i += 1
            continue
        }
        current.append(c)
        i += 1
    }
    if !current.isEmpty { tokens.append(current) }
    return tokens
}

private func kotlinBytes(_ list: String) throws -> [UInt8] {
    var out: [UInt8] = []
    for part in list.split(separator: ",") {
        var item = part.trimmingCharacters(in: .whitespacesAndNewlines)
        if item.hasSuffix(".toByte()") {
            item = String(item.dropLast(9))
        }
        if item.isEmpty { continue }
        let value: Int?
        if item.hasPrefix("0x") || item.hasPrefix("0X") {
            value = Int(item.dropFirst(2), radix: 16)
        } else {
            value = Int(item)
        }
        guard let v = value, v >= -128 && v <= 255 else {
            throw ToolError("'\(String(item.prefix(20)))' is not a byte value.")
        }
        out.append(UInt8(bitPattern: Int8(truncatingIfNeeded: v)))
    }
    return out
}

private func pythonEscapes(_ text: String) -> String? {
    let chars = Array(text)
    guard chars.count >= 3, chars[0] == "b", (chars[1] == "'" || chars[1] == "\""), chars.last == chars[1] else {
        return nil
    }
    let inner = Array(chars[2..<(chars.count - 1)])
    guard inner.count % 4 == 0 else { return nil }
    for i in stride(from: 0, to: inner.count, by: 4) {
        if inner[i] != "\\" || inner[i + 1] != "x" { return nil }
    }
    return String(inner)
}

private func dumpDigits(_ text: String) throws -> String? {
    let lines = text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    guard let first = lines.first, extractDumpRow(first) != nil else { return nil }
    var parts: [String] = []
    for line in lines {
        if line == "*" {
            throw ToolError("This dump leaves out repeated lines (*). Make it again with hexdump -Cv.")
        }
        if let row = extractDumpRow(line) {
            parts.append(row)
        } else if line.range(of: #"^[0-9a-fA-F]{6,}$"#, options: .regularExpression) != nil {
            continue
        } else {
            throw ToolError("This line is not part of a hex dump: \(String(line.prefix(40)))")
        }
    }
    return parts.joined(separator: " ")
}

private func extractDumpRow(_ line: String) -> String? {
    if line.count > 300 { return nil }
    let p1 = #"^[0-9a-fA-F]{6,} +((?:[0-9a-fA-F]{2} +)+)\|.*"#
    if let regex = try? NSRegularExpression(pattern: p1),
       let m = regex.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)),
       m.numberOfRanges > 1 {
        return (line as NSString).substring(with: m.range(at: 1))
    }
    let p2 = #"^[0-9a-fA-F]{6,}: +([0-9a-fA-F]+(?: [0-9a-fA-F]+)*)(?:  .*)?"#
    if let regex = try? NSRegularExpression(pattern: p2),
       let m = regex.firstMatch(in: line, range: NSRange(location: 0, length: (line as NSString).length)),
       m.numberOfRanges > 1 {
        return (line as NSString).substring(with: m.range(at: 1))
    }
    return nil
}

public struct HexEncoderTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "hex",
        title: "Hex Encoder / Decoder",
        description: "Convert text to hex bytes and back",
        sfSymbol: "number",
        category: .encodersDecoders,
        keywords: ["hex", "encode", "hexdump", "bytes", "c array"],
        accepts: [.text]
    )
    public init() {}
}
