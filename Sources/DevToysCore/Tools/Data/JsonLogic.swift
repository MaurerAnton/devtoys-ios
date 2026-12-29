// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum JsonIndent: String, CaseIterable, Sendable {
    case two = "TWO"
    case four = "FOUR"
    case tab = "TAB"
    case minify = "MINIFY"

    public var label: String {
        switch self {
        case .two: return "2"
        case .four: return "4"
        case .tab: return "Tab"
        case .minify: return "Minify"
        }
    }
}

public indirect enum JsonValue: Equatable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(String) // keeps original lexeme / exact precision
    case string(String)
    case array([JsonValue])
    case object([(String, JsonValue)])

    public static func == (lhs: JsonValue, rhs: JsonValue) -> Bool {
        switch (lhs, rhs) {
        case (.null, .null): return true
        case let (.bool(a), .bool(b)): return a == b
        case let (.number(a), .number(b)): return a == b
        case let (.string(a), .string(b)): return a == b
        case let (.array(a), .array(b)): return a == b
        case let (.object(a), .object(b)):
            guard a.count == b.count else { return false }
            return zip(a, b).allSatisfy { $0.0 == $1.0 && $0.1 == $1.1 }
        default: return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .null: hasher.combine(0)
        case .bool(let b): hasher.combine(1); hasher.combine(b)
        case .number(let n): hasher.combine(2); hasher.combine(n)
        case .string(let s): hasher.combine(3); hasher.combine(s)
        case .array(let a): hasher.combine(4); hasher.combine(a)
        case .object(let o):
            hasher.combine(5)
            hasher.combine(o.count)
        }
    }

    public var isObject: Bool { if case .object = self { return true }; return false }
    public var isArray: Bool { if case .array = self { return true }; return false }
    public var isPrimitive: Bool {
        switch self {
        case .object, .array: return false
        default: return true
        }
    }
    public var boolValue: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var numberLexeme: String? { if case .number(let n) = self { return n }; return nil }
    public var stringValue: String? { if case .string(let s) = self { return s }; return nil }
    public var objectEntries: [(String, JsonValue)]? {
        if case .object(let o) = self { return o }
        return nil
    }
    public var arrayItems: [JsonValue]? {
        if case .array(let a) = self { return a }
        return nil
    }

    public func scalarText() -> String {
        switch self {
        case .null: return "null"
        case .bool(let b): return b ? "true" : "false"
        case .number(let n): return n
        case .string(let s): return s
        case .array, .object: return formatJson(self, indent: .minify)
        }
    }
}

public struct LenientScan: Equatable, Sendable {
    public let text: String
    public let hasForeignNumber: Bool
}

private let jsonNumberRegex = try! NSRegularExpression(pattern: #"^-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?$"#)

private func isForeignNumber(_ token: String) -> Bool {
    guard let first = token.first else { return false }
    let startsLike = first.isNumber || first == "+" || first == "-" || first == "." || token == "NaN" || token == "Infinity"
    if !startsLike { return false }
    let ns = token as NSString
    return jsonNumberRegex.firstMatch(in: token, range: NSRange(location: 0, length: ns.length)) == nil
}

private func isJsonLiteralChar(_ c: Character) -> Bool {
    !"/\\;#={}[], \t\u{000C}\r\n".contains(c)
}

public func scanLenientJson(_ input: String) -> LenientScan {
    let chars = Array(input)
    var out: [Character]? = nil
    var foreign = false
    var number = false
    var last: Character = "["
    var comma = -1
    var i = 0
    while i < chars.count {
        let c = chars[i]
        let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
        if c == "#" || (c == "/" && next == "/") {
            if let nl = (i..<chars.count).first(where: { chars[$0] == "\n" }) {
                i = nl
            } else {
                i = chars.count
            }
        } else if c == "/" && next == "*" {
            var found = chars.count
            var j = i + 2
            while j + 1 < chars.count {
                if chars[j] == "*" && chars[j + 1] == "/" {
                    found = j + 2
                    break
                }
                j += 1
            }
            i = found
        } else if c == "\"" || c == "'" {
            i += 1
            while i < chars.count && chars[i] != c {
                i += chars[i] == "\\" ? 2 : 1
            }
            i += 1
            last = "v"
            number = false
        } else if isJsonLiteralChar(c) {
            let start = i
            while i < chars.count && isJsonLiteralChar(chars[i]) { i += 1 }
            number = isForeignNumber(String(chars[start..<i]))
            last = "v"
        } else {
            if !c.isWhitespace {
                if number && c != ":" && c != "=" { foreign = true }
                number = false
                let closes = c == "]" || c == "}"
                if closes && last == "," && comma >= 0 {
                    if out == nil { out = chars }
                    out![comma] = " "
                }
                let separates = c == "," || c == ";"
                comma = (separates && last == "v") ? i : -1
                if closes {
                    last = "v"
                } else if separates {
                    last = ","
                } else {
                    last = c
                }
            }
            i += 1
        }
    }
    return LenientScan(text: out.map(String.init) ?? input, hasForeignNumber: foreign || number)
}

public struct JsonParseError: Error, LocalizedError, Equatable {
    public let line: Int
    public let column: Int
    public let reason: String
    public var message: String { "Line \(line), column \(column): \(reason)." }
    public var errorDescription: String? { message }
    public init(line: Int, column: Int, reason: String) {
        self.line = line
        self.column = column
        self.reason = reason
    }
}

private struct JsonScanner {
    let chars: [Character]
    var pos = 0
    var line = 1
    var col = 1

    init(_ text: String) {
        self.chars = Array(text)
    }

    mutating func skipWhitespace() {
        while pos < chars.count {
            let c = chars[pos]
            if c == "\n" {
                pos += 1; line += 1; col = 1
            } else if c == " " || c == "\t" || c == "\r" {
                pos += 1; col += 1
            } else {
                break
            }
        }
    }

    func error(_ reason: String, line: Int? = nil, col: Int? = nil) -> JsonParseError {
        JsonParseError(line: line ?? self.line, column: (col ?? self.col) + 1, reason: reason)
    }

    mutating func parseValue() throws -> JsonValue {
        skipWhitespace()
        guard pos < chars.count else {
            throw error("The JSON document is empty")
        }
        let c = chars[pos]
        switch c {
        case "{": return try parseObject()
        case "[": return try parseArray()
        case "\"": return .string(try parseString())
        case "t":
            return try parseLiteral("true", value: .bool(true))
        case "f":
            return try parseLiteral("false", value: .bool(false))
        case "n":
            return try parseLiteral("null", value: .null)
        default:
            if c == "-" || c.isNumber {
                return try parseNumber()
            }
            throw error("Unexpected character '\(c)'")
        }
    }

    mutating func parseLiteral(_ lit: String, value: JsonValue) throws -> JsonValue {
        let l = Array(lit)
        guard pos + l.count <= chars.count else {
            throw error("Unterminated literal")
        }
        for i in 0..<l.count {
            guard chars[pos + i] == l[i] else {
                throw error("Unexpected token '\(String(chars[pos..<min(chars.count, pos + l.count)]))'")
            }
        }
        pos += l.count
        col += l.count
        return value
    }

    mutating func parseObject() throws -> JsonValue {
        pos += 1; col += 1
        skipWhitespace()
        var entries: [(String, JsonValue)] = []
        if pos < chars.count && chars[pos] == "}" {
            pos += 1; col += 1
            return .object(entries)
        }
        while true {
            skipWhitespace()
            guard pos < chars.count else {
                throw error("Unterminated object")
            }
            guard chars[pos] == "\"" else {
                throw error("Expected name")
            }
            let key = try parseString()
            skipWhitespace()
            guard pos < chars.count && chars[pos] == ":" else {
                throw error("Expected ':'")
            }
            pos += 1; col += 1
            let val = try parseValue()
            // Replace duplicate key keeping order of last occurrence
            if let existing = entries.firstIndex(where: { $0.0 == key }) {
                entries[existing] = (key, val)
            } else {
                entries.append((key, val))
            }
            skipWhitespace()
            guard pos < chars.count else {
                throw error("Unterminated object")
            }
            if chars[pos] == "," {
                pos += 1; col += 1
                continue
            } else if chars[pos] == "}" {
                pos += 1; col += 1
                return .object(entries)
            } else {
                throw error("Expected ',' or '}'")
            }
        }
    }

    mutating func parseArray() throws -> JsonValue {
        pos += 1; col += 1
        skipWhitespace()
        var items: [JsonValue] = []
        if pos < chars.count && chars[pos] == "]" {
            pos += 1; col += 1
            return .array(items)
        }
        while true {
            let v = try parseValue()
            items.append(v)
            skipWhitespace()
            guard pos < chars.count else {
                throw error("Unterminated array")
            }
            if chars[pos] == "," {
                pos += 1; col += 1
                continue
            } else if chars[pos] == "]" {
                pos += 1; col += 1
                return .array(items)
            } else {
                throw error("Expected ',' or ']'")
            }
        }
    }

    mutating func parseString() throws -> String {
        pos += 1; col += 1
        var out = ""
        while pos < chars.count {
            let c = chars[pos]
            if c == "\"" {
                pos += 1; col += 1
                return out
            }
            if c == "\n" {
                throw error("Unterminated string")
            }
            if c == "\\" {
                pos += 1; col += 1
                guard pos < chars.count else {
                    throw error("Unterminated escape")
                }
                let e = chars[pos]
                pos += 1; col += 1
                switch e {
                case "\"": out.append("\"")
                case "\\": out.append("\\")
                case "/": out.append("/")
                case "b": out.append("\u{0008}")
                case "f": out.append("\u{000C}")
                case "n": out.append("\n")
                case "r": out.append("\r")
                case "t": out.append("\t")
                case "u":
                    guard pos + 4 <= chars.count else { throw error("Invalid escape") }
                    let hex = String(chars[pos..<(pos + 4)])
                    guard let code = UInt32(hex, radix: 16) else { throw error("Invalid escape") }
                    pos += 4; col += 4
                    // Handle UTF-16 surrogate pair
                    if code >= 0xD800 && code <= 0xDBFF && pos + 6 <= chars.count &&
                        chars[pos] == "\\" && chars[pos + 1] == "u" {
                        let lowHex = String(chars[(pos + 2)..<(pos + 6)])
                        if let low = UInt32(lowHex, radix: 16), low >= 0xDC00 && low <= 0xDFFF {
                            let scalarVal = 0x10000 + ((code - 0xD800) << 10) + (low - 0xDC00)
                            if let scalar = UnicodeScalar(scalarVal) {
                                out.unicodeScalars.append(scalar)
                                pos += 6; col += 6
                                continue
                            }
                        }
                    }
                    if let scalar = UnicodeScalar(code) {
                        out.unicodeScalars.append(scalar)
                    } else {
                        out += "\u{FFFD}"
                    }
                default:
                    throw error("Invalid escape")
                }
            } else {
                out.append(c)
                pos += 1; col += 1
            }
        }
        throw error("Unterminated string")
    }

    mutating func parseNumber() throws -> JsonValue {
        let start = pos
        if pos < chars.count && chars[pos] == "-" { pos += 1; col += 1 }
        guard pos < chars.count && chars[pos].isNumber else {
            throw error("Invalid number")
        }
        if chars[pos] == "0" {
            pos += 1; col += 1
        } else {
            while pos < chars.count && chars[pos].isNumber { pos += 1; col += 1 }
        }
        if pos < chars.count && chars[pos] == "." {
            pos += 1; col += 1
            guard pos < chars.count && chars[pos].isNumber else { throw error("Invalid number") }
            while pos < chars.count && chars[pos].isNumber { pos += 1; col += 1 }
        }
        if pos < chars.count && (chars[pos] == "e" || chars[pos] == "E") {
            pos += 1; col += 1
            if pos < chars.count && (chars[pos] == "+" || chars[pos] == "-") { pos += 1; col += 1 }
            guard pos < chars.count && chars[pos].isNumber else { throw error("Invalid number") }
            while pos < chars.count && chars[pos].isNumber { pos += 1; col += 1 }
        }
        return .number(String(chars[start..<pos]))
    }
}

private func parseLenientStrict(_ input: String) throws -> JsonValue {
    // Convert lenient syntax: comments, single quotes, unquoted keys, trailing commas
    let chars = Array(input)
    var out = ""
    var i = 0
    while i < chars.count {
        let c = chars[i]
        let next: Character? = i + 1 < chars.count ? chars[i + 1] : nil
        if c == "#" || (c == "/" && next == "/") {
            while i < chars.count && chars[i] != "\n" { i += 1 }
            continue
        }
        if c == "/" && next == "*" {
            i += 2
            while i + 1 < chars.count && !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
            i += 2
            continue
        }
        if c == "'" {
            out.append("\"")
            i += 1
            while i < chars.count && chars[i] != "'" {
                if chars[i] == "\"" { out += "\\\"" }
                else if chars[i] == "\\" && i + 1 < chars.count {
                    if chars[i + 1] == "'" {
                        out.append("'")
                        i += 2
                        continue
                    }
                    out.append("\\")
                    i += 1
                    continue
                } else {
                    out.append(chars[i])
                }
                i += 1
            }
            out.append("\"")
            i += 1
            continue
        }
        // Unquoted key before ':'
        if c.isLetter || c == "_" || c == "$" {
            let start = i
            while i < chars.count && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "$" || chars[i] == "-") {
                i += 1
            }
            let token = String(chars[start..<i])
            var j = i
            while j < chars.count && chars[j].isWhitespace { j += 1 }
            if j < chars.count && chars[j] == ":" && token != "true" && token != "false" && token != "null" {
                out += "\"\(token)\""
            } else {
                out += token
            }
            continue
        }
        out.append(c)
        i += 1
    }
    // Remove trailing commas before ] or }
    out = out.replacingOccurrences(of: #",(\s*[\]}])"#, with: "$1", options: .regularExpression)
    var sc = JsonScanner(out)
    let val = try sc.parseValue()
    sc.skipWhitespace()
    if sc.pos < sc.chars.count {
        throw sc.error("Unexpected content after the JSON value")
    }
    return val
}

public func parseJson(_ input: String, lenient: Bool = false) throws -> JsonValue {
    if lenient {
        let scan = scanLenientJson(input)
        return try parseLenientStrict(scan.text)
    }
    var scanner = JsonScanner(input)
    let value = try scanner.parseValue()
    scanner.skipWhitespace()
    if scanner.pos < scanner.chars.count {
        throw scanner.error("Unexpected content after the JSON value")
    }
    return value
}

public func duplicateKeyNotice(_ input: String, lenient: Bool = false) -> String? {
    let text = lenient ? scanLenientJson(input).text : input
    let chars = Array(text)
    var i = 0
    var line = 1
    var stack: [Set<String>] = []
    var lastString: String? = nil
    var lastStringWasKey = false
    while i < chars.count {
        let c = chars[i]
        if c == "\"" {
            // scan string
            var out = ""
            i += 1
            while i < chars.count && chars[i] != "\"" {
                if chars[i] == "\n" { line += 1 }
                if chars[i] == "\\" && i + 1 < chars.count {
                    out.append(chars[i + 1])
                    i += 2
                } else {
                    out.append(chars[i])
                    i += 1
                }
            }
            i += 1
            var j = i
            while j < chars.count && chars[j].isWhitespace { j += 1 }
            if j < chars.count && chars[j] == ":" && !stack.isEmpty {
                if !stack[stack.count - 1].insert(out).inserted {
                    let truncated = String(out.prefix(60))
                    return "Duplicate key \"\(truncated)\" on line \(line). Only the last value is kept."
                }
                lastStringWasKey = true
                continue
            }
            lastString = out
            lastStringWasKey = false
            continue
        }
        if c == "{" { stack.append([]) }
        else if c == "}" { if !stack.isEmpty { stack.removeLast() } }
        else if c == "\n" { line += 1 }
        i += 1
    }
    _ = lastString
    _ = lastStringWasKey
    return nil
}

public func jsonNotice(_ input: String, lenient: Bool = false) -> String? {
    let scan = lenient ? scanLenientJson(input) : LenientScan(text: input, hasForeignNumber: false)
    var parts: [String] = []
    if let dup = duplicateKeyNotice(scan.text, lenient: lenient) {
        parts.append(dup)
    }
    if scan.hasForeignNumber {
        parts.append("Unquoted values that are not JSON numbers, such as 0xFF, .5 or NaN, became strings.")
    }
    return parts.isEmpty ? nil : parts.joined(separator: "\n")
}

private func escapeJsonStringContent(_ s: String, dollar: Bool = false) -> String {
    var out = ""
    for scalar in s.unicodeScalars {
        let cp = scalar.value
        switch cp {
        case 0x5C: out += "\\\\"
        case 0x22: out += "\\\""
        case 0x24: out += dollar ? "\\$" : "$"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        case 0x08: out += "\\b"
        case 0x0C: out += "\\f"
        default:
            if cp < 0x20 {
                out += String(format: "\\u%04x", cp)
            } else if scalar == "\u{2028}" || scalar == "\u{2029}" {
                out += String(format: "\\u%04x", cp)
            } else {
                out.unicodeScalars.append(scalar)
            }
        }
    }
    return out
}

public func quoteJsonString(_ s: String) -> String {
    "\"\(escapeJsonStringContent(s))\""
}

public func sortKeys(_ v: JsonValue) -> JsonValue {
    switch v {
    case .object(let entries):
        return .object(entries.sorted { $0.0 < $1.0 }.map { ($0.0, sortKeys($0.1)) })
    case .array(let items):
        return .array(items.map(sortKeys))
    default:
        return v
    }
}

public func formatJson(_ value: JsonValue, indent: JsonIndent = .two, sort: Bool = false) -> String {
    let root = sort ? sortKeys(value) : value
    let unit: String
    switch indent {
    case .two: unit = "  "
    case .four: unit = "    "
    case .tab: unit = "\t"
    case .minify: unit = ""
    }
    func render(_ v: JsonValue, level: Int) -> String {
        switch v {
        case .null: return "null"
        case .bool(let b): return b ? "true" : "false"
        case .number(let n): return n
        case .string(let s): return quoteJsonString(s)
        case .array(let items):
            if items.isEmpty { return "[]" }
            if indent == .minify {
                return "[" + items.map { render($0, level: level + 1) }.joined(separator: ",") + "]"
            }
            let pad = String(repeating: unit, count: level + 1)
            let closePad = String(repeating: unit, count: level)
            let body = items.map { pad + render($0, level: level + 1) }.joined(separator: ",\n")
            return "[\n\(body)\n\(closePad)]"
        case .object(let entries):
            if entries.isEmpty { return "{}" }
            if indent == .minify {
                return "{" + entries.map { "\(quoteJsonString($0.0)):\(render($0.1, level: level + 1))" }.joined(separator: ",") + "}"
            }
            let pad = String(repeating: unit, count: level + 1)
            let closePad = String(repeating: unit, count: level)
            let body = entries.map { "\(pad)\(quoteJsonString($0.0)): \(render($0.1, level: level + 1))" }.joined(separator: ",\n")
            return "{\n\(body)\n\(closePad)}"
        }
    }
    return render(root, level: 0)
}

public func escapeJsonString(_ text: String) -> String {
    quoteJsonString(text)
}

public func unescapeJsonString(_ input: String) throws -> String {
    let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed.hasPrefix("\"") {
        let val = try parseJson(trimmed)
        if case .string(let s) = val { return s }
        return val.scalarText()
    }
    let quoted = "\"" + trimmed + "\""
    do {
        let val = try parseJson(quoted)
        if case .string(let s) = val { return s }
        return val.scalarText()
    } catch let e as JsonParseError {
        let rawCol = e.column
        let adjusted = max(1, rawCol - 1)
        let lead = input.prefix { $0.isWhitespace }
        let leadBreaks = lead.filter { $0 == "\n" }.count
        throw ToolError("Line \(e.line + leadBreaks), column \(adjusted): \(e.reason).")
    }
}

private let jsIdentifierRegex = try! NSRegularExpression(pattern: #"^[A-Za-z_$][A-Za-z0-9_$]*$"#)

public func jsonChildPath(_ parent: String, key: String) -> String {
    let ns = key as NSString
    if jsIdentifierRegex.firstMatch(in: key, range: NSRange(location: 0, length: ns.length)) != nil {
        return "\(parent).\(key)"
    }
    let escaped = key.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "'", with: "\\'")
    return "\(parent)['\(escaped)']"
}

public func jsonChildPath(_ parent: String, index: Int) -> String {
    "\(parent)[\(index)]"
}

public struct JsonRow: Equatable, Sendable {
    public let path: String
    public let depth: Int
    public let label: String
    public let value: JsonValue
    public let expanded: Bool
    public let isContainer: Bool

    public init(path: String, depth: Int, label: String, value: JsonValue, expanded: Bool) {
        self.path = path
        self.depth = depth
        self.label = label
        self.value = value
        self.expanded = expanded
        switch value {
        case .object, .array: self.isContainer = true
        default: self.isContainer = false
        }
    }
}

public func jsonRows(root: JsonValue, isExpanded: (String, Int) -> Bool, limit: Int) -> [JsonRow] {
    var rows: [JsonRow] = []
    func walk(_ value: JsonValue, path: String, depth: Int, label: String) {
        if rows.count >= limit { return }
        let container = value.isObject || value.isArray
        let open = container && isExpanded(path, depth)
        rows.append(JsonRow(path: path, depth: depth, label: label, value: value, expanded: open))
        if !open { return }
        if let entries = value.objectEntries {
            for (k, v) in entries {
                walk(v, path: jsonChildPath(path, key: k), depth: depth + 1, label: k)
            }
        } else if let items = value.arrayItems {
            for (i, v) in items.enumerated() {
                walk(v, path: jsonChildPath(path, index: i), depth: depth + 1, label: "[\(i)]")
            }
        }
    }
    walk(root, "$", 0, "$")
    return rows
}

public func summarizeJson(_ value: JsonValue, max: Int = 200) -> String {
    switch value {
    case .object(let entries): return "{\(entries.count)}"
    case .array(let items): return "[\(items.count)]"
    default:
        let minified = formatJson(value, indent: .minify)
        if minified.count > max {
            return String(minified.prefix(max)) + "…"
        }
        return minified
    }
}
