// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct ReplaceOptions: Equatable, Sendable {
    public var regex: Bool
    public var ignoreCase: Bool
    public var wholeWord: Bool
    public var multiline: Bool
    public var dotAll: Bool

    public init(
        regex: Bool = false,
        ignoreCase: Bool = false,
        wholeWord: Bool = false,
        multiline: Bool = false,
        dotAll: Bool = false
    ) {
        self.regex = regex
        self.ignoreCase = ignoreCase
        self.wholeWord = wholeWord
        self.multiline = multiline
        self.dotAll = dotAll
    }
}

public struct ReplaceResult: Equatable, Sendable {
    public let text: String
    public let count: Int
    public let highlights: [Range<Int>]
    public let error: String?

    public init(text: String, count: Int, highlights: [Range<Int>], error: String? = nil) {
        self.text = text
        self.count = count
        self.highlights = highlights
        self.error = error
    }
}

private let maxHighlights = 2000

private func expandRegexReplacement(_ template: String) -> String {
    // Convert $1, ${name}, $&, $$ and \n, \r, \t to ICU template syntax for NSRegularExpression
    let chars = Array(template)
    var out = ""
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if c == "\\" && i + 1 < chars.count {
            let next = chars[i + 1]
            if next == "n" { out += "\n"; i += 2; continue }
            if next == "r" { out += "\r"; i += 2; continue }
            if next == "t" { out += "\t"; i += 2; continue }
            out.append(c)
            out.append(next)
            i += 2
            continue
        }
        if c == "$" && i + 1 < chars.count {
            let next = chars[i + 1]
            if next == "$" {
                out += "\\$"
                i += 2
                continue
            }
            if next == "&" {
                out += "$0"
                i += 2
                continue
            }
            if next == "{" {
                if let close = chars[i + 2...].firstIndex(of: "}") {
                    let name = String(chars[(i + 2)..<close])
                    if name.allSatisfy({ $0.isNumber }) {
                        out += "$\(name)"
                    } else {
                        out += "${\(name)}"
                    }
                    i = close + 1
                    continue
                }
            }
            if next.isNumber {
                var j = i + 1
                while j < chars.count && chars[j].isNumber { j += 1 }
                let num = String(chars[(i + 1)..<j])
                out += "$\(num)"
                i = j
                continue
            }
        }
        out.append(c)
        i += 1
    }
    return out
}

public func findAndReplace(
    _ input: String,
    find: String,
    replace: String,
    options: ReplaceOptions = ReplaceOptions()
) -> ReplaceResult {
    if find.isEmpty {
        return ReplaceResult(text: input, count: 0, highlights: [])
    }
    let body = options.regex ? find : NSRegularExpression.escapedPattern(for: find)
    let source = options.wholeWord
        ? "(?<![\\p{L}\\p{N}_])(?:\(body))(?![\\p{L}\\p{N}_])"
        : body

    var flags: NSRegularExpression.Options = []
    if options.ignoreCase { flags.insert(.caseInsensitive) }
    if options.multiline { flags.insert(.anchorsMatchLines) }
    if options.dotAll { flags.insert(.dotMatchesLineSeparators) }

    // Validate user's own pattern first
    do {
        _ = try NSRegularExpression(pattern: body, options: flags)
    } catch {
        let desc = regexErrorDescription(pattern: body, error: error)
        return ReplaceResult(
            text: input,
            count: 0,
            highlights: [],
            error: "Invalid pattern: \(desc). Escape special characters with \\ or turn off Regex."
        )
    }

    let regex: NSRegularExpression
    do {
        regex = try NSRegularExpression(pattern: source, options: flags)
    } catch {
        return ReplaceResult(
            text: input,
            count: 0,
            highlights: [],
            error: "Invalid pattern: \(regexErrorDescription(pattern: source, error: error)). Escape special characters with \\ or turn off Regex."
        )
    }

    let nsInput = input as NSString
    let fullRange = NSRange(location: 0, length: nsInput.length)
    let matches = regex.matches(in: input, range: fullRange)

    if !options.regex {
        if matches.isEmpty {
            return ReplaceResult(text: input, count: 0, highlights: [])
        }
        let literalTemplate = NSRegularExpression.escapedTemplate(for: replace)
        return applyMatches(input: input, nsInput: nsInput, regex: regex, matches: matches, template: literalTemplate)
    }

    let icuTemplate = expandRegexReplacement(replace)
    // Validate template even if no matches occur
    if matches.isEmpty {
        if let probe = try? NSRegularExpression(pattern: "(?:\(source))|", options: flags) {
            let m = probe.firstMatch(in: "", range: NSRange(location: 0, length: 0))
            if let m = m, probe.replacementString(for: m, in: "", offset: 0, template: icuTemplate) == nil {
                return ReplaceResult(
                    text: input,
                    count: 0,
                    highlights: [],
                    error: "Invalid replacement template."
                )
            }
        }
        return ReplaceResult(text: input, count: 0, highlights: [])
    }

    if matches.contains(where: { regex.replacementString(for: $0, in: input, offset: 0, template: icuTemplate) == nil }) {
        return ReplaceResult(
            text: input,
            count: 0,
            highlights: [],
            error: "Invalid replacement: template references an unknown group or malformed escape."
        )
    }

    return applyMatches(input: input, nsInput: nsInput, regex: regex, matches: matches, template: icuTemplate)
}

private func applyMatches(
    input: String,
    nsInput: NSString,
    regex: NSRegularExpression,
    matches: [NSTextCheckingResult],
    template: String
) -> ReplaceResult {
    var out = ""
    var lastEnd = 0
    var highlights: [Range<Int>] = []
    var count = 0

    for m in matches {
        guard m.range.location >= lastEnd else { continue }
        let plainRange = NSRange(location: lastEnd, length: m.range.location - lastEnd)
        out += nsInput.substring(with: plainRange)
        let replStartUTF16 = nsInput.substring(to: m.range.location).utf16.count
        _ = replStartUTF16
        let outStart = out.count
        if let replaced = regex.replacementString(for: m, in: input, offset: lastEnd, template: template) {
            out += replaced
        }
        let outEnd = out.count
        if outEnd > outStart && highlights.count < maxHighlights {
            highlights.append(outStart..<outEnd)
        }
        lastEnd = m.range.location + m.range.length
        count += 1
    }
    if lastEnd < nsInput.length {
        out += nsInput.substring(from: lastEnd)
    }
    return ReplaceResult(text: out, count: count, highlights: highlights)
}

public final class FindReplaceTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "find-replace",
        title: "Find & Replace",
        description: "Replace text or regex matches",
        sfSymbol: "magnifyingglass.circle",
        category: .text,
        keywords: ["find", "replace", "search", "regex", "substitute", "sed"],
        accepts: [.text]
    )
    public init() {}
}
