// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let regexMaxMatches = 1000

public enum RegexMode: String, CaseIterable, Sendable {
    case match = "MATCH"
    case replace = "REPLACE"
    case split = "SPLIT"
}

public struct RegexFlagOption: Hashable, Sendable {
    public let id: String
    public let label: String
}

public let regexFlagOptions: [RegexFlagOption] = [
    RegexFlagOption(id: "i", label: "Ignore case"),
    RegexFlagOption(id: "m", label: "Multiline"),
    RegexFlagOption(id: "s", label: "Dot all"),
    RegexFlagOption(id: "x", label: "Comments"),
    RegexFlagOption(id: "L", label: "Literal"),
    RegexFlagOption(id: "u", label: "Unix lines")
]

public struct GroupHit: Equatable, Sendable {
    public let label: String
    public let start: Int
    public let end: Int
    public let value: String?
}

public struct MatchHit: Equatable, Sendable {
    public let start: Int
    public let end: Int
    public let value: String
    public let groups: [GroupHit]
}

public struct RegexRun: Equatable, Sendable {
    public let text: String
    public let hits: [MatchHit]
    public let isError: Bool
    public let input: String

    public init(text: String, hits: [MatchHit] = [], isError: Bool = false, input: String = "") {
        self.text = text
        self.hits = hits
        self.isError = isError
        self.input = input
    }
}

public struct RegexFlags: OptionSet, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let ignoreCase = RegexFlags(rawValue: 1 << 0)
    public static let multiline = RegexFlags(rawValue: 1 << 1)
    public static let dotAll = RegexFlags(rawValue: 1 << 2)
    public static let comments = RegexFlags(rawValue: 1 << 3)
    public static let literal = RegexFlags(rawValue: 1 << 4)
    public static let unixLines = RegexFlags(rawValue: 1 << 5)
}

public func compileRegex(_ pattern: String, flags: RegexFlags) throws -> NSRegularExpression {
    var p = pattern
    if flags.contains(.literal) {
        p = NSRegularExpression.escapedPattern(for: pattern)
    } else if flags.contains(.comments) {
        // Strip unescaped # comments to end of line and whitespace outside char classes
        p = stripCommentsAndWs(p)
    }
    var opts: NSRegularExpression.Options = []
    if flags.contains(.ignoreCase) { opts.insert(.caseInsensitive) }
    if flags.contains(.multiline) { opts.insert(.anchorsMatchLines) }
    if flags.contains(.dotAll) { opts.insert(.dotMatchesLineSeparators) }
    if flags.contains(.unixLines) { opts.insert(.useUnixLineSeparators) }
    do {
        return try NSRegularExpression(pattern: p, options: opts)
    } catch {
        throw ToolError(error.localizedDescription)
    }
}

private func stripCommentsAndWs(_ pattern: String) -> String {
    var out = ""
    var inClass = false
    var i = 0
    let chars = Array(pattern)
    while i < chars.count {
        let c = chars[i]
        if c == "\\" && i + 1 < chars.count {
            out.append(c); out.append(chars[i + 1]); i += 2; continue
        }
        if c == "[" { inClass = true }
        else if c == "]" { inClass = false }
        if !inClass && c == "#" {
            while i < chars.count && chars[i] != "\n" { i += 1 }
            continue
        }
        if !inClass && c.isWhitespace {
            i += 1
            continue
        }
        out.append(c)
        i += 1
    }
    return out
}

public func regexGroupNames(_ pattern: String, flags: RegexFlags = []) -> [Int: String] {
    var names: [Int: String] = [:]
    var group = 0
    var i = 0
    var inClass = false
    let chars = Array(pattern)
    while i < chars.count {
        if chars[i] == "\\" {
            if i + 1 < chars.count && chars[i + 1] == "Q" {
                var j = i + 2
                while j + 1 < chars.count && !(chars[j] == "\\" && chars[j + 1] == "E") { j += 1 }
                i = j + 2
                continue
            }
            i += 2
            continue
        }
        let c = chars[i]
        if inClass {
            if c == "]" { inClass = false }
        } else if c == "#" && flags.contains(.comments) {
            while i < chars.count && chars[i] != "\n" { i += 1 }
            continue
        } else if c == "[" {
            inClass = true
        } else if c == "(" && i + 2 < chars.count && chars[i + 1] == "?" {
            if chars[i + 2] == "<" && i + 3 < chars.count && chars[i + 3] != "=" && chars[i + 3] != "!" {
                group += 1
                var j = i + 3
                var name = ""
                while j < chars.count && chars[j] != ">" { name.append(chars[j]); j += 1 }
                names[group] = name
            } else if chars[i + 2] == "P" && i + 3 < chars.count && chars[i + 3] == "<" {
                group += 1
                var j = i + 4
                var name = ""
                while j < chars.count && chars[j] != ">" { name.append(chars[j]); j += 1 }
                names[group] = name
            }
        } else if c == "(" && !(i + 1 < chars.count && chars[i + 1] == "?") {
            group += 1
        }
        i += 1
    }
    return names
}

public func findMatches(_ pattern: String, input: String, flags: RegexFlags) throws -> (hits: [MatchHit], truncated: Bool) {
    let regex = try compileRegex(pattern, flags: flags)
    let ns = input as NSString
    let names = flags.contains(.literal) ? [:] : regexGroupNames(pattern, flags: flags)
    var hits: [MatchHit] = []
    let matches = regex.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length))
    for m in matches {
        if hits.count == regexMaxMatches { return (hits, true) }
        var groups: [GroupHit] = []
        if m.numberOfRanges > 1 {
            for g in 1..<m.numberOfRanges {
                let r = m.range(at: g)
                let val: String? = r.location == NSNotFound ? nil : ns.substring(with: r)
                let sStart = r.location == NSNotFound ? -1 : r.location
                let sEnd = r.location == NSNotFound ? -1 : r.location + r.length
                groups.append(GroupHit(label: names[g] ?? "\(g)", start: sStart, end: sEnd, value: val))
            }
        }
        hits.append(MatchHit(start: m.range.location, end: m.range.location + m.range.length, value: ns.substring(with: m.range), groups: groups))
    }
    return (hits, false)
}

public func runRegex(mode: RegexMode, pattern: String, input: String, flags: RegexFlags, replacement: String = "") -> RegexRun {
    do {
        switch mode {
        case .match:
            let (hits, truncated) = try findMatches(pattern, input: input, flags: flags)
            var lines: [String] = []
            for (i, h) in hits.enumerated() {
                lines.append("Match \(i + 1) (\(h.start)-\(h.end)): \(h.value)")
                for g in h.groups {
                    if let v = g.value {
                        lines.append("  Group \(g.label) (\(g.start)-\(g.end)): \(v)")
                    } else {
                        lines.append("  Group \(g.label): null")
                    }
                }
            }
            if truncated { lines.append("... (truncated after \(regexMaxMatches) matches)") }
            return RegexRun(text: hits.isEmpty ? "No matches" : lines.joined(separator: "\n"), hits: hits, input: input)
        case .replace:
            let regex = try compileRegex(pattern, flags: flags)
            let ns = input as NSString
            let nsReplacement = convertJavaReplacement(replacement)
            let result = regex.stringByReplacingMatches(in: input, options: [], range: NSRange(location: 0, length: ns.length), withTemplate: nsReplacement)
            return RegexRun(text: result)
        case .split:
            let regex = try compileRegex(pattern, flags: flags)
            let ns = input as NSString
            var parts: [String] = []
            var lastEnd = 0
            for m in regex.matches(in: input, options: [], range: NSRange(location: 0, length: ns.length)) {
                parts.append(ns.substring(with: NSRange(location: lastEnd, length: m.range.location - lastEnd)))
                lastEnd = m.range.location + m.range.length
            }
            parts.append(ns.substring(from: lastEnd))
            let shown = parts.prefix(regexMaxMatches).enumerated().map { "\($0.offset + 1): \($0.element)" }
            var lines = shown
            if parts.count > regexMaxMatches {
                lines.append("... (truncated after \(regexMaxMatches) parts)")
            }
            return RegexRun(text: lines.joined(separator: "\n"))
        }
    } catch let e as ToolError {
        return RegexRun(text: "Error: \(e.message)", isError: true)
    } catch {
        return RegexRun(text: "Error: \(error.localizedDescription)", isError: true)
    }
}

private func convertJavaReplacement(_ repl: String) -> String {
    // Convert Java $1 / ${name} to NSRegularExpression $1
    var out = ""
    var i = 0
    let chars = Array(repl)
    while i < chars.count {
        if chars[i] == "\\" && i + 1 < chars.count {
            let nxt = chars[i + 1]
            if nxt == "n" { out += "\n" }
            else if nxt == "r" { out += "\r" }
            else if nxt == "t" { out += "\t" }
            else if nxt == "$" { out += "\\$" }
            else if nxt == "\\" { out += "\\\\" }
            else { out.append(nxt) }
            i += 2
        } else {
            out.append(chars[i])
            i += 1
        }
    }
    return out
}

public func regexMatchText(_ regex: String, _ input: String, flags: RegexFlags = [.multiline]) -> String {
    runRegex(mode: .match, pattern: regex, input: input, flags: flags).text
}

public let regexCodeLanguages = ["Kotlin", "Java", "JavaScript", "Python", "Go", "grep"]

private func javaStyleString(_ s: String) -> String {
    var out = "\""
    for c in s {
        if c == "\\" { out += "\\\\" }
        else if c == "\"" { out += "\\\"" }
        else if c == "\n" { out += "\\n" }
        else if c == "\t" { out += "\\t" }
        else { out.append(c) }
    }
    return out + "\""
}

public func regexAsCode(_ pattern: String, flags: RegexFlags, language: String) -> String {
    let literal = flags.contains(.literal)
    let p: String
    if literal && language != "Kotlin" && language != "Java" {
        p = pattern.replacingOccurrences(of: #"[\\.\[\]{}()*+?^$|/]"#, with: "\\\\$0", options: .regularExpression)
    } else {
        p = pattern
    }
    var missing: [String] = []
    func note(_ comment: String, _ code: String) -> String {
        missing.isEmpty ? code : "\(comment) no equivalent for: \(missing.joined(separator: ", "))\n\(code)"
    }
    switch language {
    case "Kotlin":
        var opts: [String] = []
        if flags.contains(.ignoreCase) { opts.append("RegexOption.IGNORE_CASE") }
        if flags.contains(.multiline) { opts.append("RegexOption.MULTILINE") }
        if flags.contains(.dotAll) { opts.append("RegexOption.DOT_MATCHES_ALL") }
        if flags.contains(.comments) { opts.append("RegexOption.COMMENTS") }
        if flags.contains(.literal) { opts.append("RegexOption.LITERAL") }
        if flags.contains(.unixLines) { opts.append("RegexOption.UNIX_LINES") }
        let str: String
        if p.contains("\"\"\"") {
            str = javaStyleString(p).replacingOccurrences(of: "$", with: "\\$")
        } else {
            let escapedDollar = p.replacingOccurrences(of: #"\$(?=[A-Za-z_{])"#, with: "${'$'}", options: .regularExpression)
            str = "\"\"\"\(escapedDollar)\"\"\""
        }
        if opts.isEmpty { return "Regex(\(str))" }
        if opts.count == 1 { return "Regex(\(str), \(opts[0]))" }
        return "Regex(\(str), setOf(\(opts.joined(separator: ", "))))"
    case "Java":
        var opts: [String] = []
        if flags.contains(.ignoreCase) { opts.append("Pattern.CASE_INSENSITIVE") }
        if flags.contains(.multiline) { opts.append("Pattern.MULTILINE") }
        if flags.contains(.dotAll) { opts.append("Pattern.DOTALL") }
        if flags.contains(.comments) { opts.append("Pattern.COMMENTS") }
        if flags.contains(.literal) { opts.append("Pattern.LITERAL") }
        if flags.contains(.unixLines) { opts.append("Pattern.UNIX_LINES") }
        let optStr = opts.joined(separator: " | ")
        return "Pattern.compile(\(javaStyleString(p))" + (opts.isEmpty ? ")" : ", \(optStr))")
    case "JavaScript":
        if flags.contains(.comments) { missing.append("comments") }
        if flags.contains(.unixLines) { missing.append("unix lines") }
        let f = "g" + (flags.contains(.ignoreCase) ? "i" : "") + (flags.contains(.multiline) ? "m" : "") + (flags.contains(.dotAll) ? "s" : "")
        let body = literal ? p : p.replacingOccurrences(of: #"(?<!\\)((?:\\\\)*)/"#, with: "$1\\/", options: .regularExpression)
        return note("//", "/\(body.replacingOccurrences(of: "\n", with: "\\n"))/\(f)")
    case "Python":
        if flags.contains(.unixLines) { missing.append("unix lines") }
        var fOpts: [String] = []
        if flags.contains(.ignoreCase) { fOpts.append("re.I") }
        if flags.contains(.multiline) { fOpts.append("re.M") }
        if flags.contains(.dotAll) { fOpts.append("re.S") }
        if flags.contains(.comments) { fOpts.append("re.X") }
        let renamed = literal ? p : p.replacingOccurrences(of: "(?<", with: "(?P<").replacingOccurrences(of: "(?P<=", with: "(?<=").replacingOccurrences(of: "(?P<!", with: "(?<!")
        let body = renamed.replacingOccurrences(of: #"(?<!\\)((?:\\\\)*)'"#, with: "$1\\\\'", options: .regularExpression)
        let str: String
        if flags.contains(.comments) && body.contains("\n") {
            str = "r'''\(body)'''"
        } else {
            str = "r'\(body.replacingOccurrences(of: "\n", with: "\\n"))'"
        }
        return note("#", "re.compile(\(str)" + (fOpts.isEmpty ? ")" : ", \(fOpts.joined(separator: " | "))" + ")"))
    case "Go":
        if flags.contains(.comments) { missing.append("comments") }
        if flags.contains(.unixLines) { missing.append("unix lines") }
        if !literal && p.range(of: #"(?<!\\)((?:\\\\)*)\(\?<?[=!]"#, options: .regularExpression) != nil { missing.append("lookaround") }
        if !literal && p.range(of: #"(?<!\\)((?:\\\\)*)\\[1-9]|k<"#, options: .regularExpression) != nil { missing.append("backreferences") }
        let f = (flags.contains(.ignoreCase) ? "i" : "") + (flags.contains(.multiline) ? "m" : "") + (flags.contains(.dotAll) ? "s" : "")
        let body = (f.isEmpty ? "" : "(?\(f))") + p
        return note("//", "regexp.MustCompile(" + (body.contains("`") ? javaStyleString(body) : "`\(body)`") + ")")
    default:
        if flags.contains(.dotAll) { missing.append("dot all") }
        if flags.contains(.unixLines) { missing.append("unix lines") }
        let body = (flags.contains(.comments) ? "(?x)" : "") + p
        let eFlag = body.hasPrefix("-") ? " -e" : ""
        let iFlag = flags.contains(.ignoreCase) ? "i" : ""
        return note("#", "grep -oP\(iFlag)\(eFlag) '\(body.replacingOccurrences(of: "'", with: "'\\''"))'")
    }
}

public struct RegexTesterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "regex",
        title: "Regex Tester",
        description: "Test, replace and split text with a regex",
        sfSymbol: "text.magnifyingglass",
        category: .text,
        keywords: ["regex", "regexp", "pattern", "match", "replace", "split", "test"]
    )
    public init() {}
}
