// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum EscapeFormat: String, CaseIterable, Sendable {
    case json = "JSON"
    case java = "JAVA"
    case kotlin = "KOTLIN"
    case javascript = "JAVASCRIPT"
    case csharp = "CSHARP"
    case python = "PYTHON"
    case sql = "SQL"
    case shell = "SHELL"
    case csv = "CSV"
    case regex = "REGEX"
    case unicode = "UNICODE"
    case unicodeBraces = "UNICODE_BRACES"

    public var label: String {
        switch self {
        case .json: return "JSON"
        case .java: return "Java"
        case .kotlin: return "Kotlin"
        case .javascript: return "JavaScript"
        case .csharp: return "C#"
        case .python: return "Python"
        case .sql: return "SQL string"
        case .shell: return "Shell (POSIX)"
        case .csv: return "CSV field"
        case .regex: return "Regex literal"
        case .unicode: return "Unicode \\uXXXX"
        case .unicodeBraces: return "Unicode \\u{X}"
        }
    }
}

public enum StringEscapeError: Error, LocalizedError, Equatable {
    case invalid(String)

    public var errorDescription: String? {
        switch self {
        case .invalid(let msg): return msg
        }
    }
}

private func hex4(_ code: UInt32) -> String {
    let s = String(code, radix: 16, uppercase: true)
    return String(repeating: "0", count: max(0, 4 - s.count)) + s
}

public func escapeString(_ s: String, format: EscapeFormat) -> String {
    switch format {
    case .sql:
        return s.replacingOccurrences(of: "'", with: "''")
    case .shell:
        return "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    case .csv:
        return "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    case .regex:
        let specials: Set<Character> = ["\\", "^", "$", ".", "|", "?", "*", "+", "(", ")", "[", "]", "{", "}"]
        var out = ""
        for ch in s {
            if specials.contains(ch) { out.append("\\") }
            out.append(ch)
        }
        return out
    case .unicode:
        var out = ""
        for scalar in s.unicodeScalars {
            if scalar.value >= 0x20 && scalar.value <= 0x7E {
                out.unicodeScalars.append(scalar)
            } else {
                let v = scalar.value
                if v <= 0xFFFF {
                    out += "\\u" + hex4(v)
                } else {
                    // UTF-16 surrogate pair
                    let adj = v - 0x10000
                    let high = 0xD800 + (adj >> 10)
                    let low = 0xDC00 + (adj & 0x3FF)
                    out += "\\u" + hex4(high) + "\\u" + hex4(low)
                }
            }
        }
        return out
    case .unicodeBraces:
        var out = ""
        for scalar in s.unicodeScalars {
            if scalar.value >= 0x20 && scalar.value <= 0x7E {
                out.unicodeScalars.append(scalar)
            } else {
                out += "\\u{" + String(scalar.value, radix: 16, uppercase: true) + "}"
            }
        }
        return out
    default:
        var out = ""
        for scalar in s.unicodeScalars {
            let v = scalar.value
            switch scalar {
            case "\\": out += "\\\\"
            case "\"": out += "\\\""
            case "\n": out += "\\n"
            case "\r": out += "\\r"
            case "\t": out += "\\t"
            case "\u{0008}": out += "\\b"
            case "\u{000C}":
                out += format == .kotlin ? "\u{000C}" : "\\f"
            case "$" where format == .kotlin:
                out += "\\$"
            default:
                if v < 0x20 || v == 0x7F || v == 0x2028 || v == 0x2029 {
                    out += "\\u" + hex4(v)
                } else {
                    out.unicodeScalars.append(scalar)
                }
            }
        }
        return out
    }
}

private func codePointString(_ cp: UInt32, index: Int) throws -> String {
    guard cp <= 0x10FFFF, !(cp >= 0xD800 && cp <= 0xDFFF), let scalar = UnicodeScalar(cp) else {
        throw StringEscapeError.invalid("Code point at position \(index + 1) is above U+10FFFF. Use at most 6 hex digits up to 10FFFF.")
    }
    return String(scalar)
}

private func unescapeCStyle(_ s: String, octal: Bool) throws -> String {
    let chars = Array(s)
    let n = chars.count
    var out = ""
    var i = 0

    func hexValue(_ ch: Character) -> UInt32? {
        guard let ascii = ch.asciiValue else { return nil }
        if ascii >= 48 && ascii <= 57 { return UInt32(ascii - 48) }
        if ascii >= 65 && ascii <= 70 { return UInt32(ascii - 55) }
        if ascii >= 97 && ascii <= 102 { return UInt32(ascii - 87) }
        return nil
    }

    func parseHex(at start: Int, len: Int) throws -> UInt32 {
        guard start + len <= n else {
            throw StringEscapeError.invalid("Invalid escape at position \(start): expected \(len) hex digits. Write a literal backslash as \\\\.")
        }
        var value: UInt32 = 0
        for k in 0..<len {
            guard let d = hexValue(chars[start + k]) else {
                throw StringEscapeError.invalid("Invalid escape at position \(start): expected \(len) hex digits. Write a literal backslash as \\\\.")
            }
            value = (value << 4) | d
        }
        return value
    }

    while i < n {
        let c = chars[i]
        if c != "\\" {
            out.append(c)
            i += 1
            continue
        }
        guard i + 1 < n else {
            throw StringEscapeError.invalid("Lone backslash at position \(i + 1). Write a literal backslash as \\\\.")
        }
        let e = chars[i + 1]
        let escStart = i + 1 // 1-based position of next char = i + 1 (0-based i -> 1-based i+1)
        i += 2
        if octal, let firstDigit = e.asciiValue, firstDigit >= 48 && firstDigit <= 55 {
            let maxDigits = firstDigit <= 51 ? 3 : 2
            var digits = String(e)
            var count = 1
            while count < maxDigits && i < n, let av = chars[i].asciiValue, av >= 48 && av <= 55 {
                digits.append(chars[i])
                i += 1
                count += 1
            }
            if let val = UInt32(digits, radix: 8), let sc = UnicodeScalar(val) {
                out.unicodeScalars.append(sc)
            }
            continue
        }
        switch e {
        case "n": out.append("\n")
        case "r": out.append("\r")
        case "t": out.append("\t")
        case "b": out.append("\u{0008}")
        case "f": out.append("\u{000C}")
        case "v": out.append("\u{000B}")
        case "0": out.append("\u{0000}")
        case "a": out.append("\u{0007}")
        case "\\", "\"", "'", "/", "$", "`", "?": out.append(e)
        case "\n": break
        case "x":
            let val = try parseHex(at: i, len: 2)
            if let sc = UnicodeScalar(val) { out.unicodeScalars.append(sc) }
            i += 2
        case "U":
            let val = try parseHex(at: i, len: 8)
            out += try codePointString(val, index: escStart - 1)
            i += 8
        case "u":
            if i < n && chars[i] == "{" {
                guard let close = chars[(i + 1)...].firstIndex(of: "}"), close > i + 1, close - i <= 7 else {
                    throw StringEscapeError.invalid("Invalid \\u{...} escape at position \(escStart + 1). Use 1 to 6 hex digits between the braces.")
                }
                let len = close - i - 1
                let val = try parseHex(at: i + 1, len: len)
                out += try codePointString(val, index: escStart - 1)
                i = close + 1
            } else {
                let val = try parseHex(at: i, len: 4)
                if let sc = UnicodeScalar(val) { out.unicodeScalars.append(sc) }
                i += 4
            }
        default:
            throw StringEscapeError.invalid("Unknown escape \\\(e) at position \(escStart). Write a literal backslash as \\\\.")
        }
    }
    return out
}

private func unescapeShell(_ s: String) throws -> String {
    let start = s.drop(while: { $0 == " " || $0 == "\t" || $0 == "\n" || $0 == "\r" })
    var chars = Array(start)
    while let last = chars.last, last == " " || last == "\t" || last == "\n" || last == "\r" {
        chars.removeLast()
    }
    // Preserve escaped trailing whitespace from original start
    if chars.count < start.count {
        var trailingBackslashes = 0
        for ch in chars.reversed() {
            if ch == "\\" { trailingBackslashes += 1 } else { break }
        }
        if trailingBackslashes % 2 == 1, chars.count + 1 <= start.count {
            chars.append(start[start.index(start.startIndex, offsetBy: chars.count)])
        }
    }

    let n = chars.count
    var out = ""
    var i = 0
    while i < n {
        let c = chars[i]
        if c == "'" {
            guard let end = chars[(i + 1)...].firstIndex(of: "'") else {
                throw StringEscapeError.invalid("Unclosed single quote at position \(i + 1). Add the closing '.")
            }
            if end > i + 1 {
                out += String(chars[(i + 1)..<end])
            }
            i = end + 1
        } else if c == "\"" {
            i += 1
            while true {
                guard i < n else {
                    throw StringEscapeError.invalid("Unclosed double quote. Add the closing \".")
                }
                let d = chars[i]
                if d == "\"" {
                    i += 1
                    break
                }
                if d == "\\" && i + 1 < n {
                    let next = chars[i + 1]
                    if next == "$" || next == "`" || next == "\"" || next == "\\" || next == "\n" {
                        if next != "\n" { out.append(next) }
                        i += 2
                        continue
                    }
                }
                out.append(d)
                i += 1
            }
        } else if c == "\\" {
            guard i + 1 < n else {
                throw StringEscapeError.invalid("Lone backslash at position \(i + 1). Write a literal backslash as \\\\.")
            }
            if chars[i + 1] != "\n" {
                out.append(chars[i + 1])
            }
            i += 2
        } else {
            out.append(c)
            i += 1
        }
    }
    return out
}

private func unescapeCsv(_ s: String) throws -> String {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if !t.hasPrefix("\"") { return s }
    guard t.count >= 2 && t.hasSuffix("\"") else {
        throw StringEscapeError.invalid("The field starts with a quote but does not end with one. Add the closing \".")
    }
    let inner = String(t.dropFirst().dropLast())
    let collapsed = inner.replacingOccurrences(of: "\"\"", with: "")
    if collapsed.contains("\"") {
        throw StringEscapeError.invalid("Unpaired quote inside the field. Double every quote inside a quoted field (\"\").")
    }
    return inner.replacingOccurrences(of: "\"\"", with: "\"")
}

public func unescapeString(_ s: String, format: EscapeFormat) throws -> String {
    switch format {
    case .sql:
        return s.replacingOccurrences(of: "''", with: "'")
    case .shell:
        return try unescapeShell(s)
    case .csv:
        return try unescapeCsv(s)
    case .regex:
        let rx = try NSRegularExpression(pattern: "\\\\([\\\\^$.|?*+()\\[\\]{}])")
        let ns = s as NSString
        let matches = rx.matches(in: s, range: NSRange(location: 0, length: ns.length))
        var out = ""
        var last = 0
        for m in matches {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            out += ns.substring(with: m.range(at: 1))
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    case .unicode, .unicodeBraces:
        let rx = try NSRegularExpression(pattern: "\\\\u\\{([0-9A-Fa-f]{1,6})\\}|\\\\u([0-9A-Fa-f]{4})|\\\\U([0-9A-Fa-f]{8})")
        let ns = s as NSString
        let matches = rx.matches(in: s, range: NSRange(location: 0, length: ns.length))
        var out = ""
        var last = 0
        for m in matches {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            var hex = ""
            for g in 1...3 {
                let r = m.range(at: g)
                if r.location != NSNotFound && r.length > 0 {
                    hex = ns.substring(with: r)
                    break
                }
            }
            let cp = UInt32(hex, radix: 16) ?? 0x110000
            out += try codePointString(cp, index: m.range.location)
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    default:
        let allowOctal = format == .java || format == .python || format == .javascript
        return try unescapeCStyle(s, octal: allowOctal)
    }
}

public final class StringEscapeTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "string-escape",
        title: "String Escape",
        description: "Escape strings for code, SQL, shell or CSV",
        sfSymbol: "quote.bubble",
        category: .text,
        keywords: ["escape", "unescape", "string", "json", "java", "kotlin", "sql", "shell", "csv", "regex", "unicode", "quote"],
        accepts: [.text]
    )
    public init() {}
}
