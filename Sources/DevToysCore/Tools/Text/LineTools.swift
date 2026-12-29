// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let lineOperations: [(String, String)] = [
    ("Sort", "Sort A\u{2013}Z"),
    ("Sort Desc", "Sort Z\u{2013}A"),
    ("Natural", "Natural sort"),
    ("Sort Ci", "Sort, ignoring case"),
    ("Sort Length", "Sort by length"),
    ("Reverse", "Reverse"),
    ("Shuffle", "Shuffle"),
    ("Dedupe", "Remove duplicates"),
    ("Dedupe Ci", "Remove duplicates, ignoring case"),
    ("Duplicates", "Keep only duplicates"),
    ("Count Each", "Count occurrences"),
    ("Filter", "Filter lines (grep)"),
    ("Join", "Join lines into a list"),
    ("Split", "Split into lines"),
    ("Remove Blank", "Remove blank lines"),
    ("Trim", "Trim lines"),
    ("Trim End", "Strip trailing whitespace"),
    ("Number", "Number lines"),
    ("Unnumber", "Remove line numbers"),
    ("Tabs To Spaces", "Tabs to spaces"),
    ("Spaces To Tabs", "Leading spaces to tabs"),
    ("To LF", "Line endings to LF"),
    ("To CRLF", "Line endings to CRLF"),
    ("Remove BOM", "Remove BOM")
]

public let lineQuotes: [(String, String)] = [
    ("", "None"),
    ("'", "'a' (doubles ' inside)"),
    ("\"", "\"a\" (\\\" inside)")
]

public let lineWraps: [(String, String)] = [
    ("", "None"),
    ("()", "( )"),
    ("[]", "[ ]"),
    ("{}", "{ }")
]

public struct LineOptions: Equatable, Sendable {
    public var pattern: String
    public var regex: Bool
    public var ignoreCase: Bool
    public var invert: Bool
    public var separator: String
    public var quote: String
    public var wrap: String
    public var delimiter: String
    public var tabWidth: Int
    public var seed: UInt64

    public init(
        pattern: String = "",
        regex: Bool = false,
        ignoreCase: Bool = false,
        invert: Bool = false,
        separator: String = ", ",
        quote: String = "",
        wrap: String = "",
        delimiter: String = ",",
        tabWidth: Int = 4,
        seed: UInt64 = 0
    ) {
        self.pattern = pattern
        self.regex = regex
        self.ignoreCase = ignoreCase
        self.invert = invert
        self.separator = separator
        self.quote = quote
        self.wrap = wrap
        self.delimiter = delimiter
        self.tabWidth = tabWidth
        self.seed = seed
    }
}

public struct LineResult: Equatable, Sendable {
    public let output: String
    public let inputLines: Int
    public let outputLines: Int
    public let filtered: Bool
    public let error: String?

    public init(output: String, inputLines: Int, outputLines: Int, filtered: Bool, error: String? = nil) {
        self.output = output
        self.inputLines = inputLines
        self.outputLines = outputLines
        self.filtered = filtered
        self.error = error
    }
}

public let resultTooLargeMessage = "The result is too large for the memory of this device."
public let deepRegexMessage = "Pattern is too complex to evaluate safely."
public let slowRegexMessage = "Pattern took too long to evaluate."

public func outputTitle(_ r: LineResult?) -> String {
    guard let r = r, r.error == nil else { return "Output" }
    let count: String
    if r.filtered {
        count = "\(r.outputLines) of \(r.inputLines) lines"
    } else if r.outputLines == 1 {
        count = "1 line"
    } else {
        count = "\(r.outputLines) lines"
    }
    let ending = describeLineEnding(r.output)
    return ending.isEmpty ? "Output, \(count)" : "Output, \(count), \(ending)"
}

public func computeLines(input: String, operation: String, options: LineOptions = LineOptions()) -> LineResult {
    do {
        let out = try applyLineOperation(input: input, operation: operation, options: options)
        return LineResult(output: out, inputLines: countLines(input), outputLines: countLines(out), filtered: operation == "Filter")
    } catch {
        let msg: String
        if let le = error as? LineToolsError {
            msg = le.message
        } else {
            msg = error.localizedDescription
        }
        return LineResult(output: "", inputLines: countLines(input), outputLines: 0, filtered: false, error: msg)
    }
}

public enum LineToolsError: Error, Equatable {
    case invalidRegex(String)

    public var message: String {
        switch self {
        case .invalidRegex(let desc):
            return "Invalid regex: \(desc). Escape special characters such as ( [ . * with \\."
        }
    }
}

public func regexErrorDescription(pattern: String, error: Error) -> String {
    if hasUnclosedClass(pattern) {
        return "Missing ] to close the character class"
    }
    return error.localizedDescription
}

private func hasUnclosedClass(_ pattern: String) -> Bool {
    let chars = Array(pattern)
    var depth = 0
    var i = 0
    while i < chars.count {
        if chars[i] == "\\" {
            if i + 1 < chars.count && chars[i + 1] == "Q" {
                if let idx = findSubsequence("\\E", in: chars, from: i + 2) {
                    i = idx + 1
                } else {
                    return depth > 0
                }
            } else {
                i += 1
            }
        } else if chars[i] == "[" {
            depth += 1
            if i + 1 < chars.count && chars[i + 1] == "^" { i += 1 }
            if i + 1 < chars.count && chars[i + 1] == "]" { i += 1 }
        } else if chars[i] == "]" {
            if depth > 0 { depth -= 1 }
        }
        i += 1
    }
    return depth > 0
}

private func findSubsequence(_ needle: String, in haystack: [Character], from start: Int) -> Int? {
    let n = Array(needle)
    guard !n.isEmpty, start + n.count <= haystack.count else { return nil }
    var i = start
    while i + n.count <= haystack.count {
        var matched = true
        for k in 0..<n.count where haystack[i + k] != n[k] {
            matched = false
            break
        }
        if matched { return i }
        i += 1
    }
    return nil
}

public func lineBreaks(_ s: String) -> [(String, Int)] {
    var crlf = 0
    var lf = 0
    var cr = 0
    let chars = Array(s)
    var i = 0
    while i < chars.count {
        if chars[i] == "\r" {
            if i + 1 < chars.count && chars[i + 1] == "\n" {
                crlf += 1
                i += 2
                continue
            } else {
                cr += 1
            }
        } else if chars[i] == "\n" {
            lf += 1
        }
        i += 1
    }
    var res: [(String, Int)] = []
    if lf > 0 { res.append(("LF", lf)) }
    if crlf > 0 { res.append(("CRLF", crlf)) }
    if cr > 0 { res.append(("CR", cr)) }
    return res
}

public func countLines(_ s: String) -> Int {
    if s.isEmpty { return 0 }
    let breaks = lineBreaks(s).reduce(0) { $0 + $1.1 }
    let endsWithBreak = s.hasSuffix("\n") || s.hasSuffix("\r")
    return breaks + (endsWithBreak ? 0 : 1)
}

public func describeLineEnding(_ s: String) -> String {
    let kinds = lineBreaks(s).map { $0.0 }
    var parts: [String] = []
    if kinds.count > 1 {
        parts.append("Mixed line endings")
    } else if let first = kinds.first(where: { $0 != "LF" }) {
        parts.append(first)
    }
    if s.hasPrefix("\u{FEFF}") {
        parts.append("BOM")
    }
    return parts.joined(separator: ", ")
}

public func naturalCompare(_ a: String, _ b: String) -> ComparisonResult {
    let chunksA = splitNaturalChunks(a)
    let chunksB = splitNaturalChunks(b)
    let n = min(chunksA.count, chunksB.count)
    for i in 0..<n {
        let p = chunksA[i]
        let q = chunksB[i]
        if let pf = p.first, let qf = q.first, pf.isASCII && qf.isASCII, pf.isNumber && qf.isNumber {
            let pt = p.drop(while: { $0 == "0" })
            let qt = q.drop(while: { $0 == "0" })
            if pt.count != qt.count {
                return pt.count < qt.count ? .orderedAscending : .orderedDescending
            }
            if pt != qt {
                return pt < qt ? .orderedAscending : .orderedDescending
            }
        } else if p != q {
            return p < q ? .orderedAscending : .orderedDescending
        }
    }
    if chunksA.count != chunksB.count {
        return chunksA.count < chunksB.count ? .orderedAscending : .orderedDescending
    }
    if a == b { return .orderedSame }
    return a < b ? .orderedAscending : .orderedDescending
}

public func naturalOrder(_ a: String, _ b: String) -> Bool {
    naturalCompare(a, b) == .orderedAscending
}

private func splitNaturalChunks(_ s: String) -> [String] {
    var chunks: [String] = []
    var current = ""
    var currentIsDigit: Bool? = nil
    for ch in s {
        let isD = ch.isNumber && ch.isASCII
        if let prev = currentIsDigit, prev != isD {
            chunks.append(current)
            current = String(ch)
        } else {
            current.append(ch)
        }
        currentIsDigit = isD
    }
    if !current.isEmpty { chunks.append(current) }
    return chunks
}

private func unescapeLineSeparator(_ s: String) -> String {
    var out = ""
    let chars = Array(s)
    var i = 0
    while i < chars.count {
        if chars[i] == "\\" && i + 1 < chars.count {
            switch chars[i + 1] {
            case "n": out.append("\n"); i += 2; continue
            case "t": out.append("\t"); i += 2; continue
            case "\\": out.append("\\"); i += 2; continue
            default: break
            }
        }
        out.append(chars[i])
        i += 1
    }
    return out
}

private func quotedLine(_ s: String, quote: String) -> String {
    if quote == "'" {
        return "'" + s.replacingOccurrences(of: "'", with: "''") + "'"
    } else if quote == "\"" {
        return "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
    return s
}

private func expandTabs(_ line: String, width: Int) -> String {
    guard width > 0 else { return line }
    var out = ""
    var col = 0
    for ch in line {
        if ch == "\t" {
            let spaces = width - (col % width)
            out.append(String(repeating: " ", count: spaces))
            col += spaces
        } else {
            out.append(ch)
            col += 1
        }
    }
    return out
}

private func leadingSpacesToTabs(_ line: String, width: Int) -> String {
    guard width > 0 else { return line }
    let chars = Array(line)
    var spaces = 0
    while spaces < chars.count && chars[spaces] == " " { spaces += 1 }
    let tabs = spaces / width
    let remSpaces = spaces % width
    let restStart = spaces - remSpaces
    return String(repeating: "\t", count: tabs) + String(chars[restStart...])
}

private func splitPreservingEmpty(_ s: String) -> [String] {
    if s.isEmpty { return [""] }
    var result: [String] = []
    var current = ""
    for ch in s {
        if ch == "\n" {
            result.append(current)
            current = ""
        } else {
            current.append(ch)
        }
    }
    result.append(current)
    return result
}

private struct SeededRNG {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

public func applyLineOperation(input: String, operation: String, options: LineOptions = LineOptions()) throws -> String {
    if input.isEmpty { return "" }
    switch operation {
    case "To LF":
        return input.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    case "To CRLF":
        return input.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n").replacingOccurrences(of: "\n", with: "\r\n")
    case "Remove BOM":
        return input.hasPrefix("\u{FEFF}") ? String(input.dropFirst()) : input
    default:
        break
    }

    let bom = input.hasPrefix("\u{FEFF}") ? "\u{FEFF}" : ""
    let body = bom.isEmpty ? input : String(input.dropFirst())
    let trailing: String
    if body.hasSuffix("\r\n") {
        trailing = "\r\n"
    } else if body.hasSuffix("\n") {
        trailing = "\n"
    } else if body.hasSuffix("\r") {
        trailing = "\r"
    } else {
        trailing = ""
    }
    let sep = body.contains("\r\n") ? "\r\n" : (body.contains("\r") && !body.contains("\n") ? "\r" : "\n")
    let trimmedBody = trailing.isEmpty ? body : String(body.dropLast(trailing.count))
    let lines = splitPreservingEmpty(trimmedBody)

    func join(_ l: [String]) -> String {
        if l.isEmpty { return "" }
        return bom + l.joined(separator: sep) + trailing
    }

    switch operation {
    case "Sort":
        return join(lines.sorted())
    case "Sort Desc":
        return join(lines.sorted(by: >))
    case "Natural":
        return join(lines.sorted(by: naturalOrder))
    case "Sort Ci":
        return join(lines.sorted { $0.caseInsensitiveCompare($1) == .orderedAscending })
    case "Sort Length":
        return join(lines.sorted { $0.count < $1.count })
    case "Reverse":
        return join(lines.reversed())
    case "Shuffle":
        var rng = SeededRNG(state: options.seed)
        var arr = lines
        if arr.count > 1 {
            for i in stride(from: arr.count - 1, through: 1, by: -1) {
                let j = Int(rng.next() % UInt64(i + 1))
                arr.swapAt(i, j)
            }
        }
        return join(arr)
    case "Dedupe":
        var seen = Set<String>()
        return join(lines.filter { seen.insert($0).inserted })
    case "Dedupe Ci":
        var seen = Set<String>()
        return join(lines.filter { seen.insert($0.lowercased()).inserted })
    case "Duplicates":
        var counts: [String: Int] = [:]
        var seen = Set<String>()
        for l in lines { counts[l, default: 0] += 1 }
        return join(lines.filter { (counts[$0] ?? 0) > 1 && seen.insert($0).inserted })
    case "Count Each":
        var counts: [String: Int] = [:]
        var order: [String] = []
        for l in lines {
            if counts[l] == nil { order.append(l) }
            counts[l, default: 0] += 1
        }
        let sorted = order.enumerated().sorted { lhs, rhs in
            let lv = counts[lhs.element] ?? 0
            let rv = counts[rhs.element] ?? 0
            if lv != rv { return lv > rv }
            return lhs.offset < rhs.offset
        }.map { $0.element }
        let maxVal = counts.values.max() ?? 0
        let width = String(maxVal).count
        return join(sorted.map { key in
            let val = String(counts[key] ?? 0)
            let pad = String(repeating: " ", count: max(0, width - val.count))
            return "\(pad)\(val) \(key)"
        })
    case "Filter":
        if options.regex {
            var rxOpts: NSRegularExpression.Options = []
            if options.ignoreCase { rxOpts.insert(.caseInsensitive) }
            let regex: NSRegularExpression
            do {
                regex = try NSRegularExpression(pattern: options.pattern, options: rxOpts)
            } catch {
                throw LineToolsError.invalidRegex(regexErrorDescription(pattern: options.pattern, error: error))
            }
            let filtered = lines.filter { line in
                let ns = line as NSString
                let matched = regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) != nil
                return matched != options.invert
            }
            return join(filtered)
        } else {
            let needle = options.ignoreCase ? options.pattern.lowercased() : options.pattern
            let filtered = lines.filter { line in
                let hay = options.ignoreCase ? line.lowercased() : line
                let matched = hay.contains(needle)
                return matched != options.invert
            }
            return join(filtered)
        }
    case "Join":
        let open = options.wrap.count >= 1 ? String(options.wrap.prefix(1)) : ""
        let close = options.wrap.count > 1 ? String(options.wrap.dropFirst()) : ""
        let sepUnescaped = unescapeLineSeparator(options.separator)
        let cleaned = lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        return open + cleaned.map { quotedLine($0, quote: options.quote) }.joined(separator: sepUnescaped) + close
    case "Split":
        let regex: NSRegularExpression
        do {
            if options.delimiter.isEmpty {
                regex = try NSRegularExpression(pattern: "\\s+")
            } else if options.regex {
                regex = try NSRegularExpression(pattern: options.delimiter)
            } else {
                let escaped = NSRegularExpression.escapedPattern(for: unescapeLineSeparator(options.delimiter))
                regex = try NSRegularExpression(pattern: escaped)
            }
        } catch {
            throw LineToolsError.invalidRegex(regexErrorDescription(pattern: options.delimiter, error: error))
        }
        var splitLines: [String] = []
        for line in lines {
            let ns = line as NSString
            let matches = regex.matches(in: line, range: NSRange(location: 0, length: ns.length))
            var lastEnd = 0
            for m in matches {
                if m.range.location >= lastEnd {
                    let piece = ns.substring(with: NSRange(location: lastEnd, length: m.range.location - lastEnd))
                    let trimmed = piece.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { splitLines.append(trimmed) }
                    lastEnd = m.range.location + m.range.length
                }
            }
            let tail = ns.substring(from: min(lastEnd, ns.length)).trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { splitLines.append(tail) }
        }
        return join(splitLines)
    case "Remove Blank":
        return join(lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    case "Trim":
        return join(lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) })
    case "Trim End":
        return join(lines.map { line in
            var chars = Array(line)
            while let last = chars.last, last == " " || last == "\t" {
                chars.removeLast()
            }
            return String(chars)
        })
    case "Number":
        let width = String(lines.count).count
        return join(lines.enumerated().map { idx, l in
            let num = String(idx + 1)
            let pad = String(repeating: " ", count: max(0, width - num.count))
            return "\(pad)\(num). \(l)"
        })
    case "Unnumber":
        return join(lines.map { line in
            let scalars = Array(line)
            var i = 0
            while i < scalars.count && (scalars[i] == " " || scalars[i] == "\t") { i += 1 }
            let numStart = i
            while i < scalars.count && scalars[i].isNumber && scalars[i].isASCII { i += 1 }
            if i > numStart && i < scalars.count && (scalars[i] == "." || scalars[i] == ":" || scalars[i] == ")" || scalars[i] == "|") {
                i += 1
            }
            guard i > numStart && i < scalars.count && (scalars[i] == " " || scalars[i] == "\t") else {
                return line
            }
            while i < scalars.count && (scalars[i] == " " || scalars[i] == "\t") { i += 1 }
            return String(scalars[i...])
        })
    case "Tabs To Spaces":
        return join(lines.map { expandTabs($0, width: options.tabWidth) })
    case "Spaces To Tabs":
        return join(lines.map { leadingSpacesToTabs($0, width: options.tabWidth) })
    default:
        return input
    }
}

public final class LineToolsTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "line-tools",
        title: "Line Tools",
        description: "Sort, filter, dedupe, join or fix lines",
        sfSymbol: "arrow.up.arrow.down",
        category: .text,
        keywords: ["line", "sort", "dedupe", "count", "grep", "filter", "join", "split", "crlf", "uniq", "shuffle"],
        accepts: [.text],
        fileTypes: ["txt", "log", "text"]
    )
    public init() {}
}
