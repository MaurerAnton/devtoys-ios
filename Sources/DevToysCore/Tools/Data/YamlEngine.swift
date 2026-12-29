// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

// YAML 1.2 Core Schema parser & dumper with multi-document support, merge keys (<<), anchors/aliases, and custom local tags.

public struct YamlError: Error, LocalizedError, Equatable {
    public let line: Int
    public let column: Int
    public let problem: String
    public var message: String {
        if line > 0 { return "Line \(line), column \(column): \(problem)." }
        return problem
    }
    public var errorDescription: String? { message }
    public init(line: Int = 1, column: Int = 1, problem: String) {
        self.line = line
        self.column = column
        self.problem = problem
    }
}

private let coreBoolRegex = try! NSRegularExpression(pattern: #"^(true|True|TRUE|false|False|FALSE)$"#)
private let coreIntRegex = try! NSRegularExpression(pattern: #"^([-+]?[0-9]+|0o[0-7]+|0x[0-9a-fA-F]+)$"#)
private let coreFloatRegex = try! NSRegularExpression(pattern: #"^([-+]?(?:\.[0-9]+|[0-9]+(?:\.[0-9]*)?)(?:[eE][-+]?[0-9]+)?|[-+]?\.(?:inf|Inf|INF)|\.(?:nan|NaN|NAN))$"#)
private let coreNullRegex = try! NSRegularExpression(pattern: #"^(~|null|Null|NULL|)$"#)

private func matchesRegex(_ re: NSRegularExpression, _ s: String) -> Bool {
    let ns = s as NSString
    return re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) != nil
}

private func resolveCoreScalar(_ text: String, quoted: Bool) -> JsonValue {
    if quoted { return .string(text) }
    if matchesRegex(coreBoolRegex, text) {
        return .bool(text.lowercased() == "true")
    }
    if matchesRegex(coreIntRegex, text) {
        if text.hasPrefix("0o") {
            if let v = BigInt(String(text.dropFirst(2)), radix: 8) { return .number(v.description) }
        } else if text.hasPrefix("0x") {
            if let v = BigInt(String(text.dropFirst(2)), radix: 16) { return .number(v.description) }
        } else if let v = BigInt(text, radix: 10) {
            return .number(v.description)
        }
    }
    if matchesRegex(coreFloatRegex, text) {
        let lower = text.lowercased().replacingOccurrences(of: "+", with: "")
        switch lower {
        case ".inf":
            return .string(".inf")
        case "-.inf":
            return .string("-.inf")
        case ".nan":
            return .string(".nan")
        default:
            if let d = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")) {
                let str = NSDecimalNumber(decimal: d).stringValue
                return .number(str)
            }
        }
    }
    if matchesRegex(coreNullRegex, text) || text == "~" {
        return .null
    }
    return .string(text)
}

private func stripYamlComment(_ line: String) -> String {
    var inSingle = false
    var inDouble = false
    var escaped = false
    let chars = Array(line)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if inDouble {
            if escaped { escaped = false }
            else if c == "\\" { escaped = true }
            else if c == "\"" { inDouble = false }
        } else if inSingle {
            if c == "'" {
                if i + 1 < chars.count && chars[i + 1] == "'" { i += 1 }
                else { inSingle = false }
            }
        } else {
            if c == "\"" { inDouble = true }
            else if c == "'" { inSingle = true }
            else if c == "#" && (i == 0 || chars[i - 1].isWhitespace) {
                return String(chars[0..<i]).trimmingCharacters(in: .whitespaces)
            }
        }
        i += 1
    }
    return line.trimmingCharacters(in: .whitespaces)
}

private func unquoteYamlString(_ s: String) -> (value: String, quoted: Bool) {
    let t = s.trimmingCharacters(in: .whitespaces)
    guard t.count >= 2 else { return (t, false) }
    let first = t.first!
    let last = t.last!
    if first == "'" && last == "'" {
        let inner = String(t.dropFirst().dropLast()).replacingOccurrences(of: "''", with: "'")
        return (inner, true)
    }
    if first == "\"" && last == "\"" {
        let inner = String(t.dropFirst().dropLast())
        var out = ""
        var i = inner.unicodeScalars.makeIterator()
        while let sc = i.next() {
            if sc == "\\" {
                if let nxt = i.next() {
                    switch nxt {
                    case "n": out.append("\n")
                    case "r": out.append("\r")
                    case "t": out.append("\t")
                    case "\\": out.append("\\")
                    case "\"": out.append("\"")
                    case "/": out.append("/")
                    case "0": out.append("\0")
                    case "u":
                        var hex = ""
                        for _ in 0..<4 { if let h = i.next() { hex.unicodeScalars.append(h) } }
                        if let cp = UInt32(hex, radix: 16), let u = UnicodeScalar(cp) { out.unicodeScalars.append(u) }
                    default: out.unicodeScalars.append(nxt)
                    }
                }
            } else {
                out.unicodeScalars.append(sc)
            }
        }
        return (out, true)
    }
    return (t, false)
}

private final class YamlParser {
    struct Line {
        let number: Int
        let indent: Int
        let text: String
    }

    var lines: [Line] = []
    var idx = 0
    var anchors: [String: JsonValue] = [:]
    var firstLocalTag: String? = nil
    var budget = 0

    init(_ input: String) {
        let rawLines = input.components(separatedBy: .newlines)
        for (i, raw) in rawLines.enumerated() {
            if raw.contains("\t") {
                // Allow tabs in content, only strip leading spaces
            }
            let stripped = raw.drop(while: { $0 == " " })
            let indent = raw.count - stripped.count
            let text = stripYamlComment(String(stripped))
            lines.append(Line(number: i + 1, indent: indent, text: text))
        }
    }

    func skipBlankAndDocMarkers() {
        while idx < lines.count {
            let t = lines[idx].text
            if t.isEmpty || t.hasPrefix("%YAML") || t.hasPrefix("%TAG") {
                idx += 1
            } else {
                break
            }
        }
    }

    func parseDocuments() throws -> [JsonValue] {
        var docs: [JsonValue] = []
        while idx < lines.count {
            skipBlankAndDocMarkers()
            if idx >= lines.count { break }
            if lines[idx].text == "---" || lines[idx].text.hasPrefix("--- ") {
                let rest = String(lines[idx].text.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                idx += 1
                if rest.isEmpty {
                    if idx < lines.count && lines[idx].text != "..." && !lines[idx].text.hasPrefix("---") {
                        docs.append(try parseNode(minIndent: 0))
                    } else {
                        docs.append(.null)
                    }
                } else {
                    docs.append(try parseInlineValue(rest))
                }
                continue
            }
            if lines[idx].text == "..." {
                idx += 1
                continue
            }
            docs.append(try parseNode(minIndent: 0))
            skipBlankAndDocMarkers()
            if idx < lines.count && lines[idx].text == "..." { idx += 1 }
        }
        return docs
    }

    func parseNode(minIndent: Int) throws -> JsonValue {
        skipBlankAndDocMarkers()
        if idx >= lines.count || lines[idx].text == "---" || lines[idx].text == "..." {
            return .null
        }
        let line = lines[idx]
        if line.indent < minIndent && minIndent > 0 {
            return .null
        }
        let text = line.text
        // Local tag like !Ref value
        if text.hasPrefix("!") && !text.hasPrefix("!!") && text.count > 1 {
            let parts = text.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            let tag = String(parts[0])
            if firstLocalTag == nil { firstLocalTag = tag }
            idx += 1
            if parts.count > 1 {
                let innerText = String(parts[1]).trimmingCharacters(in: .whitespaces)
                let val = try parseInlineValue(innerText, childIndent: line.indent + 2)
                return .object([(tag, val)])
            } else {
                let val = try parseNode(minIndent: line.indent + 1)
                return .object([(tag, val)])
            }
        }
        if text == "-" || text.hasPrefix("- ") {
            return try parseSequence(indent: line.indent)
        }
        if text == "{" || text == "[" {
            return try parseFlow(indent: line.indent)
        }
        if findMappingColon(in: text) != nil {
            return try parseMapping(indent: line.indent)
        }
        idx += 1
        return try parseInlineValue(text, childIndent: line.indent)
    }

    func findMappingColon(in text: String) -> Int? {
        let chars = Array(text)
        var inSingle = false, inDouble = false, escaped = false
        var depthBrace = 0, depthBracket = 0
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if inDouble {
                if escaped { escaped = false } else if c == "\\" { escaped = true } else if c == "\"" { inDouble = false }
            } else if inSingle {
                if c == "'" { inSingle = false }
            } else {
                switch c {
                case "\"": inDouble = true
                case "'": inSingle = true
                case "{": depthBrace += 1
                case "}": depthBrace -= 1
                case "[": depthBracket += 1
                case "]": depthBracket -= 1
                case ":":
                    if depthBrace == 0 && depthBracket == 0 {
                        if i + 1 == chars.count || chars[i + 1].isWhitespace {
                            return i
                        }
                    }
                default: break
                }
            }
            i += 1
        }
        return nil
    }

    func parseSequence(indent: Int) throws -> JsonValue {
        var items: [JsonValue] = []
        while idx < lines.count {
            let line = lines[idx]
            if line.indent != indent || !(line.text == "-" || line.text.hasPrefix("- ")) {
                break
            }
            let afterDash = line.text.count > 2 ? String(line.text.dropFirst(2)).trimmingCharacters(in: .whitespaces) : ""
            idx += 1
            if afterDash.isEmpty {
                items.append(try parseNode(minIndent: indent + 1))
            } else if afterDash == "-" || afterDash.hasPrefix("- ") {
                // Nested sequence on same line (compact)
                let nestedIndent = indent + (line.text.count - afterDash.count)
                lines.insert(Line(number: line.number, indent: nestedIndent, text: afterDash), at: idx)
                items.append(try parseSequence(indent: nestedIndent))
            } else if findMappingColon(in: afterDash) != nil {
                // Inline mapping start like "- key: val"
                let keyIndent = indent + 2
                // Rewind to prepend synthetic line and parse mapping
                lines.insert(Line(number: line.number, indent: keyIndent, text: afterDash), at: idx)
                items.append(try parseMapping(indent: keyIndent))
            } else {
                items.append(try parseInlineValue(afterDash, childIndent: indent + 2))
            }
        }
        return .array(items)
    }

    func parseMapping(indent: Int) throws -> JsonValue {
        var entries: [(String, JsonValue)] = []
        var mergeSources: [JsonValue] = []
        while idx < lines.count {
            let line = lines[idx]
            if line.indent != indent { break }
            guard let colonIdx = findMappingColon(in: line.text) else { break }
            let rawKey = String(line.text[..<line.text.index(line.text.startIndex, offsetBy: colonIdx)]).trimmingCharacters(in: .whitespaces)
            let rawVal = String(line.text.dropFirst(colonIdx + 1)).trimmingCharacters(in: .whitespaces)
            let (keyStr, _) = unquoteYamlString(rawKey)
            idx += 1
            let value: JsonValue
            if rawVal.isEmpty {
                // Check next line indentation
                if idx < lines.count {
                    let next = lines[idx]
                    if next.text == "-" || next.text.hasPrefix("- ") {
                        if next.indent >= indent {
                            value = try parseSequence(indent: next.indent)
                        } else {
                            value = .null
                        }
                    } else if next.indent > indent && !next.text.hasPrefix("---") && next.text != "..." {
                        value = try parseNode(minIndent: next.indent)
                    } else {
                        value = .null
                    }
                } else {
                    value = .null
                }
            } else {
                value = try parseInlineValue(rawVal, childIndent: indent + 1)
            }
            if keyStr == "<<" {
                mergeSources.append(value)
            } else if let existingIdx = entries.firstIndex(where: { $0.0 == keyStr }) {
                entries[existingIdx] = (keyStr, value)
            } else {
                entries.append((keyStr, value))
            }
        }
        // Apply merge keys (earlier keys win over merged defaults)
        for src in mergeSources {
            func applyMerge(_ v: JsonValue) {
                switch v {
                case .object(let srcEntries):
                    for (k, val) in srcEntries where !entries.contains(where: { $0.0 == k }) {
                        entries.append((k, val))
                    }
                case .array(let arr):
                    for item in arr { applyMerge(item) }
                default:
                    break
                }
            }
            applyMerge(src)
        }
        return .object(entries)
    }

    func parseInlineValue(_ text: String, childIndent: Int = 0) throws -> JsonValue {
        var s = text.trimmingCharacters(in: .whitespaces)
        var anchorName: String? = nil
        if s.hasPrefix("&") {
            let parts = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            anchorName = String(parts[0].dropFirst())
            s = parts.count > 1 ? String(parts[1]) : ""
        }
        var aliasName: String? = nil
        if s.hasPrefix("*") && !s.contains(" ") {
            aliasName = String(s.dropFirst())
        }
        let result: JsonValue
        if let al = aliasName {
            guard let target = anchors[al] else {
                throw YamlError(line: lines[max(0, idx - 1)].number, column: 1, problem: "Found undefined alias \(al)")
            }
            result = target
        } else if s.isEmpty {
            if idx < lines.count && lines[idx].indent > childIndent - 1 {
                result = try parseNode(minIndent: childIndent)
            } else {
                result = .null
            }
        } else if s.hasPrefix("&") || s.hasPrefix("!") {
            result = try parseInlineValue(s, childIndent: childIndent)
        } else if s.hasPrefix("{") || s.hasPrefix("[") {
            result = try parseFlowString(s)
        } else if s == "|" || s == "|-" || s == "|+" || s == ">" || s == ">-" || s == ">+" {
            let folded = s.hasPrefix(">")
            let chomp = s.hasSuffix("-") ? -1 : (s.hasSuffix("+") ? 1 : 0)
            var blockLines: [String] = []
            var blockIndent: Int? = nil
            while idx < lines.count {
                let l = lines[idx]
                if l.text == "---" || l.text == "..." { break }
                if l.text.isEmpty {
                    blockLines.append("")
                    idx += 1
                    continue
                }
                if blockIndent == nil {
                    if l.indent <= childIndent - 1 && l.indent <= 0 { break }
                    blockIndent = l.indent
                }
                if l.indent < blockIndent! { break }
                blockLines.append(l.text)
                idx += 1
            }
            while blockLines.last == "" && chomp != 1 { blockLines.removeLast() }
            let joined = folded ? blockLines.joined(separator: " ") : blockLines.joined(separator: "\n")
            result = .string(joined + (chomp == 1 ? "\n" : ""))
        } else {
            let (unq, quoted) = unquoteYamlString(s)
            result = resolveCoreScalar(unq, quoted: quoted)
        }
        if let an = anchorName {
            anchors[an] = result
        }
        return result
    }

    func parseFlow(indent: Int) throws -> JsonValue {
        // Gather flow lines until balanced braces/brackets
        var combined = ""
        while idx < lines.count {
            combined += (combined.isEmpty ? "" : " ") + lines[idx].text
            idx += 1
            if isFlowBalanced(combined) { break }
        }
        return try parseFlowString(combined)
    }

    func isFlowBalanced(_ s: String) -> Bool {
        var b = 0, k = 0
        var inS = false, inD = false
        for c in s {
            if inD { if c == "\"" { inD = false } }
            else if inS { if c == "'" { inS = false } }
            else {
                if c == "\"" { inD = true }
                else if c == "'" { inS = true }
                else if c == "{" { b += 1 }
                else if c == "}" { b -= 1 }
                else if c == "[" { k += 1 }
                else if c == "]" { k -= 1 }
            }
        }
        return b <= 0 && k <= 0
    }

    func parseFlowString(_ s: String) throws -> JsonValue {
        let chars = Array(s)
        var pos = 0
        func skipWs() { while pos < chars.count && chars[pos].isWhitespace { pos += 1 } }
        func parseVal() throws -> JsonValue {
            skipWs()
            guard pos < chars.count else { return .null }
            let c = chars[pos]
            if c == "[" {
                pos += 1
                var items: [JsonValue] = []
                skipWs()
                if pos < chars.count && chars[pos] == "]" { pos += 1; return .array(items) }
                while pos < chars.count {
                    items.append(try parseVal())
                    skipWs()
                    if pos < chars.count && chars[pos] == "," { pos += 1; continue }
                    if pos < chars.count && chars[pos] == "]" { pos += 1; break }
                    break
                }
                return .array(items)
            }
            if c == "{" {
                pos += 1
                var entries: [(String, JsonValue)] = []
                skipWs()
                if pos < chars.count && chars[pos] == "}" { pos += 1; return .object(entries) }
                while pos < chars.count {
                    skipWs()
                    let key = try parseScalarToken(stopAtColon: true)
                    skipWs()
                    if pos < chars.count && chars[pos] == ":" {
                        pos += 1
                        let v = try parseVal()
                        entries.append((key.0, v))
                    }
                    skipWs()
                    if pos < chars.count && chars[pos] == "," { pos += 1; continue }
                    if pos < chars.count && chars[pos] == "}" { pos += 1; break }
                    break
                }
                return .object(entries)
            }
            let tok = try parseScalarToken(stopAtColon: false)
            return resolveCoreScalar(tok.0, quoted: tok.1)
        }
        func parseScalarToken(stopAtColon: Bool) throws -> (String, Bool) {
            skipWs()
            guard pos < chars.count else { return ("", false) }
            if chars[pos] == "\"" || chars[pos] == "'" {
                let q = chars[pos]
                let start = pos
                pos += 1
                while pos < chars.count {
                    if q == "\"" && chars[pos] == "\\" { pos += 2; continue }
                    if chars[pos] == q {
                        if q == "'" && pos + 1 < chars.count && chars[pos + 1] == "'" { pos += 2; continue }
                        pos += 1
                        break
                    }
                    pos += 1
                }
                let raw = String(chars[start..<min(pos, chars.count)])
                return unquoteYamlString(raw)
            }
            let start = pos
            while pos < chars.count {
                let ch = chars[pos]
                if ch == "," || ch == "]" || ch == "}" || (stopAtColon && ch == ":") { break }
                pos += 1
            }
            return (String(chars[start..<pos]).trimmingCharacters(in: .whitespaces), false)
        }
        return try parseVal()
    }
}

private func yamlJsonWithBudget(_ v: JsonValue) throws -> JsonValue {
    // Check size limits
    var count = 0
    func walk(_ x: JsonValue) throws -> JsonValue {
        count += 1
        if count > 1_000_000 { throw YamlError(problem: "The document is too large once its anchors are expanded") }
        return x
    }
    return try walk(v)
}

public func yamlToJson(_ input: String, indent: JsonIndent, sort: Bool, onLocalTag: (String) -> Void = { _ in }) throws -> String {
    let text = input.hasPrefix("\u{FEFF}") ? String(input.dropFirst()) : input
    if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "" }
    let parser = YamlParser(text)
    let docs = try parser.parseDocuments()
    if let tag = parser.firstLocalTag { onLocalTag(tag) }
    if docs.isEmpty {
        throw YamlError(problem: "The YAML has no content, only comments or directives")
    }
    let tree: JsonValue = docs.count == 1 ? try yamlJsonWithBudget(docs[0]) : try yamlJsonWithBudget(.array(docs))
    return formatJson(tree, indent: indent, sort: sort)
}

private let yamlIntRegex = try! NSRegularExpression(pattern: #"^[-+]?[0-9]+$"#)
private let yamlFloatRegex = try! NSRegularExpression(pattern: #"^[-+]?([0-9]+\.[0-9]*|\.[0-9]+)([eE][-+]?[0-9]+)?$"#)
private let yamlCoreBoolWords: Set<String> = ["true", "True", "TRUE", "false", "False", "FALSE"]
private let yamlCoreNullWords: Set<String> = ["", "~", "null", "Null", "NULL"]

private func yamlNeedsQuoting(_ s: String) -> Bool {
    if s.isEmpty { return true }
    if yamlCoreNullWords.contains(s) || yamlCoreBoolWords.contains(s) { return true }
    if s.lowercased() == "true" || s.lowercased() == "false" { return true }
    if matchesRegex(yamlIntRegex, s) || matchesRegex(yamlFloatRegex, s) { return true }
    if s.hasPrefix(" ") || s.hasSuffix(" ") { return true }
    let specialStarts: Set<Character> = ["-", "?", ":", ",", "[", "]", "{", "}", "#", "&", "*", "!", "|", ">", "'", "\"", "%", "@", "`"]
    if let first = s.first, specialStarts.contains(first) { return true }
    if s.contains(": ") || s.contains(" #") || s.contains("\n") || s.contains("\r") || s.contains("\t") { return true }
    return false
}

private func yamlQuoteString(_ s: String) -> String {
    if !yamlNeedsQuoting(s) { return s }
    var out = "\""
    for scalar in s.unicodeScalars {
        switch scalar.value {
        case 0x5C: out += "\\\\"
        case 0x22: out += "\\\""
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        default: out.unicodeScalars.append(scalar)
        }
    }
    out += "\""
    return out
}

private func dumpYamlValue(_ v: JsonValue, indent: Int, level: Int, inlineFirst: Bool = false) -> String {
    let pad = String(repeating: " ", count: indent * level)
    switch v {
    case .null: return "null"
    case .bool(let b): return b ? "true" : "false"
    case .number(let n): return n
    case .string(let s): return yamlQuoteString(s)
    case .array(let items):
        if items.isEmpty { return "[]" }
        var lines: [String] = []
        for item in items {
            let prefix = inlineFirst && lines.isEmpty ? "" : pad
            if case .object(let entries) = item, !entries.isEmpty {
                let dumped = dumpObjectEntries(entries, indent: indent, level: level + 1)
                let objLines = dumped.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
                if let first = objLines.first {
                    lines.append(prefix + "- " + first)
                    for rest in objLines.dropFirst() { lines.append(rest) }
                }
            } else if case .array(let sub) = item, !sub.isEmpty {
                let dumped = dumpYamlValue(item, indent: indent, level: level + 1)
                lines.append(prefix + "-")
                lines.append(dumped)
            } else {
                lines.append(prefix + "- " + dumpYamlValue(item, indent: indent, level: level + 1))
            }
        }
        return lines.joined(separator: "\n")
    case .object(let entries):
        if entries.isEmpty { return "{}" }
        return dumpObjectEntries(entries, indent: indent, level: level)
    }
}

private func dumpObjectEntries(_ entries: [(String, JsonValue)], indent: Int, level: Int) -> String {
    let pad = String(repeating: " ", count: indent * level)
    var lines: [String] = []
    for (k, v) in entries {
        let key = yamlQuoteString(k)
        switch v {
        case .null, .bool, .number, .string:
            lines.append("\(pad)\(key): \(dumpYamlValue(v, indent: indent, level: level + 1))")
        case .array(let items):
            if items.isEmpty {
                lines.append("\(pad)\(key): []")
            } else {
                lines.append("\(pad)\(key):")
                lines.append(dumpYamlValue(v, indent: indent, level: level + 1))
            }
        case .object(let sub):
            if sub.isEmpty {
                lines.append("\(pad)\(key): {}")
            } else {
                lines.append("\(pad)\(key):")
                lines.append(dumpYamlValue(v, indent: indent, level: level + 1))
            }
        }
    }
    return lines.joined(separator: "\n")
}

public func jsonToYaml(_ input: String, indent: Int, sort: Bool, split: Bool) throws -> String {
    let parsed = try parseJson(input)
    let tree = sort ? sortKeys(parsed) : parsed
    if split, case .array(let items) = tree, !items.isEmpty {
        return items.map { dumpYamlValue($0, indent: indent, level: 0) }.joined(separator: "\n---\n") + "\n"
    }
    return dumpYamlValue(tree, indent: indent, level: 0) + "\n"
}

public func convertYamlToJson(_ input: String, indent: JsonIndent, sort: Bool) -> Converted {
    var tag: String? = nil
    do {
        let json = try yamlToJson(input, indent: indent, sort: sort) { t in if tag == nil { tag = t } }
        return Converted(text: json, notice: tag.map { "Custom tags are kept as keys: \($0) x becomes {\"\($0)\": \"x\"}." })
    } catch let e as YamlError {
        return Converted(text: "", error: "Couldn't parse the input. \(e.message)")
    } catch {
        return Converted(text: "", error: "Couldn't parse the input. \(error.localizedDescription)")
    }
}

public func convertJsonToYaml(_ input: String, indent: Int, sort: Bool, split: Bool) -> Converted {
    if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return Converted(text: "") }
    do {
        let yaml = try jsonToYaml(input, indent: indent, sort: sort, split: split)
        return Converted(text: yaml, notice: jsonNotice(input))
    } catch let e as JsonParseError {
        return Converted(text: "", error: "Couldn't parse the input. \(e.message)")
    } catch {
        return Converted(text: "", error: "Couldn't parse the input. \(error.localizedDescription)")
    }
}

public struct YamlJsonTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "yaml-json",
        title: "YAML ↔ JSON",
        description: "Convert between YAML and JSON",
        sfSymbol: "arrow.left.arrow.right.circle",
        category: .converters,
        keywords: ["yaml", "json", "converter"],
        accepts: [.text],
        fileTypes: ["yaml", "yml"]
    )
    public init() {}
}
