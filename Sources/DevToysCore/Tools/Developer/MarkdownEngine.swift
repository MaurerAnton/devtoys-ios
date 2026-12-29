// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

// Markdown formatting helpers and HTML renderer with GFM tables, strikethrough, task lists, footnotes, and bare URL autolinking.

public struct TextEdit: Equatable, Sendable {
    public let text: String
    public let start: Int
    public let end: Int

    public init(text: String, start: Int, end: Int) {
        self.text = text
        self.start = start
        self.end = end
    }
}

private let headingPrefixRegex = try! NSRegularExpression(pattern: #"^#{1,6} "#)

private func matchHeadingPrefix(_ s: String) -> Bool {
    let ns = s as NSString
    return headingPrefixRegex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) != nil
}

public func wrapSelection(_ e: TextEdit, before: String, after: String, placeholder: String) -> TextEdit {
    let chars = Array(e.text)
    let s = max(0, min(chars.count, min(e.start, e.end)))
    let en = max(0, min(chars.count, max(e.start, e.end)))
    // Count trailing '*' before s and leading '*' after en
    var preStars = 0
    var k = s - 1
    while k >= 0 && chars[k] == "*" { preStars += 1; k -= 1 }
    var postStars = 0
    k = en
    while k < chars.count && chars[k] == "*" { postStars += 1; k += 1 }
    let stars = min(preStars, postStars)
    let beforeChars = Array(before)
    let afterChars = Array(after)
    let wrapped = s >= beforeChars.count &&
        Array(chars[(s - beforeChars.count)..<s]) == beforeChars &&
        en + afterChars.count <= chars.count &&
        Array(chars[en..<(en + afterChars.count)]) == afterChars
    if wrapped && (before != "*" || stars == 1 || stars == 3) {
        let unwrapped = String(chars[0..<(s - beforeChars.count)]) + String(chars[s..<en]) + String(chars[(en + afterChars.count)...])
        return TextEdit(text: unwrapped, start: s - beforeChars.count, end: en - beforeChars.count)
    }
    let inner = s == en ? placeholder : String(chars[s..<en])
    let result = String(chars[0..<s]) + before + inner + after + String(chars[en...])
    return TextEdit(text: result, start: s + before.count, end: s + before.count + inner.count)
}

public func wrapCodeBlock(_ e: TextEdit) -> TextEdit {
    let s = min(e.start, e.end)
    let chars = Array(e.text)
    let lead = (s == 0 || chars[s - 1] == "\n") ? "" : "\n"
    return wrapSelection(e, before: "\(lead)```\n", after: "\n```\n", placeholder: "code")
}

public func toggleLinePrefix(_ e: TextEdit, prefix: String) -> TextEdit {
    let t = e.text
    let chars = Array(t)
    let s = max(0, min(chars.count, min(e.start, e.end)))
    let en = max(0, min(chars.count, max(e.start, e.end)))
    var blockStart = 0
    if s > 0 {
        var idx = s - 1
        while idx >= 0 && chars[idx] != "\n" { idx -= 1 }
        blockStart = idx + 1
    }
    var blockEnd = chars.count
    if en < chars.count, let nl = chars[en...].firstIndex(of: "\n") {
        blockEnd = nl
    }
    let block = String(chars[blockStart..<blockEnd])
    let lines = block.components(separatedBy: "\n")
    let heading = matchHeadingPrefix(prefix)
    let allHave = lines.allSatisfy { $0.hasPrefix(prefix) }
    let changedLines = lines.map { line -> String in
        if allHave {
            return line.hasPrefix(prefix) ? String(line.dropFirst(prefix.count)) : line
        }
        if heading {
            let ns = line as NSString
            let stripped = headingPrefixRegex.stringByReplacingMatches(in: line, range: NSRange(location: 0, length: ns.length), withTemplate: "")
            return prefix + stripped
        }
        return prefix + line
    }
    let changed = changedLines.joined(separator: "\n")
    let text = String(chars[0..<blockStart]) + changed + String(chars[blockEnd...])
    if s == en {
        let cursor = max(blockStart, s + changed.count - (blockEnd - blockStart))
        return TextEdit(text: text, start: cursor, end: cursor)
    }
    return TextEdit(text: text, start: blockStart, end: blockStart + changed.count)
}

public func insertMarkdownBlock(_ e: TextEdit, snippet: String) -> TextEdit {
    let chars = Array(e.text)
    let s = max(0, min(chars.count, min(e.start, e.end)))
    let en = max(0, min(chars.count, max(e.start, e.end)))
    let lead = (s == 0 || chars[s - 1] == "\n") ? "" : "\n"
    let inserted = "\(lead)\(snippet)\n"
    let result = String(chars[0..<s]) + inserted + String(chars[en...])
    let pos = s + inserted.count
    return TextEdit(text: result, start: pos, end: pos)
}

public let markdownTableSnippet = "\n| Header 1 | Header 2 |\n|----------|----------|\n| Cell 1 | Cell 2 |\n"

private func escapeHtml(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}

private let bareUrlRegex = try! NSRegularExpression(pattern: #"https?://[^\s<>"]+"#)

private func trimBareUrl(_ url: String) -> String {
    var s = url
    let punct = "?!.,:;*_~'"
    while !s.isEmpty {
        let last = s.last!
        if punct.contains(last) {
            s.removeLast()
        } else if last == ")" {
            let opens = s.filter { $0 == "(" }.count
            let closes = s.filter { $0 == ")" }.count
            if closes > opens { s.removeLast() } else { break }
        } else {
            break
        }
    }
    return s
}

private func applyInlineMarkdown(_ text: String, inHtmlLink: Bool = false) -> String {
    var out = ""
    let chars = Array(text)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        // Escape if not already HTML tag
        if c == "<" {
            // Check for inline HTML tag like <a ...> or </a> or <input ...>
            if i + 1 < chars.count && (chars[i + 1].isLetter || chars[i + 1] == "/") {
                var j = i + 1
                while j < chars.count && chars[j] != ">" { j += 1 }
                if j < chars.count {
                    out += String(chars[i...j])
                    i = j + 1
                    continue
                }
            }
            out += "&lt;"
            i += 1
            continue
        }
        // Inline code `...`
        if c == "`" {
            var j = i + 1
            while j < chars.count && chars[j] != "`" { j += 1 }
            if j < chars.count && j > i + 1 {
                out += "<code>" + escapeHtml(String(chars[(i + 1)..<j])) + "</code>"
                i = j + 1
                continue
            }
        }
        // Image ![alt](url)
        if c == "!" && i + 1 < chars.count && chars[i + 1] == "[" {
            if let closeBracket = chars[i...].firstIndex(of: "]"),
               closeBracket + 1 < chars.count && chars[closeBracket + 1] == "(",
               let closeParen = chars[closeBracket...].firstIndex(of: ")") {
                let alt = String(chars[(i + 2)..<closeBracket])
                let src = String(chars[(closeBracket + 2)..<closeParen])
                out += "<img src=\"\(escapeHtml(src))\" alt=\"\(escapeHtml(alt))\" />"
                i = closeParen + 1
                continue
            }
        }
        // Link [text](url)
        if c == "[" && !inHtmlLink {
            if let closeBracket = chars[i...].firstIndex(of: "]"),
               closeBracket + 1 < chars.count && chars[closeBracket + 1] == "(",
               let closeParen = chars[closeBracket...].firstIndex(of: ")") {
                let label = String(chars[(i + 1)..<closeBracket])
                let href = String(chars[(closeBracket + 2)..<closeParen])
                out += "<a href=\"\(escapeHtml(href))\">\(applyInlineMarkdown(label, inHtmlLink: true))</a>"
                i = closeParen + 1
                continue
            }
        }
        // Strikethrough ~~...~~
        if c == "~" && i + 1 < chars.count && chars[i + 1] == "~" {
            if let end = findDoubleChar(chars, from: i + 2, ch: "~") {
                let inner = String(chars[(i + 2)..<end])
                out += "<del>\(applyInlineMarkdown(inner, inHtmlLink: inHtmlLink))</del>"
                i = end + 2
                continue
            }
        }
        // Bold + Italic ***...***
        if c == "*" && i + 2 < chars.count && chars[i + 1] == "*" && chars[i + 2] == "*" {
            if let end = findTripleChar(chars, from: i + 3, ch: "*") {
                let inner = String(chars[(i + 3)..<end])
                out += "<em><strong>\(applyInlineMarkdown(inner, inHtmlLink: inHtmlLink))</strong></em>"
                i = end + 3
                continue
            }
        }
        // Bold **...**
        if c == "*" && i + 1 < chars.count && chars[i + 1] == "*" {
            if let end = findDoubleChar(chars, from: i + 2, ch: "*") {
                let inner = String(chars[(i + 2)..<end])
                out += "<strong>\(applyInlineMarkdown(inner, inHtmlLink: inHtmlLink))</strong>"
                i = end + 2
                continue
            }
        }
        // Italic *...*
        if c == "*" && i + 1 < chars.count && chars[i + 1] != " " {
            if let end = findSingleChar(chars, from: i + 1, ch: "*") {
                let inner = String(chars[(i + 1)..<end])
                out += "<em>\(applyInlineMarkdown(inner, inHtmlLink: inHtmlLink))</em>"
                i = end + 1
                continue
            }
        }
        // Bare URL autolink
        if !inHtmlLink && (c == "h") && i + 7 < chars.count && (String(chars[i..<(i + 7)]) == "http://" || String(chars[i..<(i + 8)]) == "https://") {
            let remaining = String(chars[i...])
            let ns = remaining as NSString
            if let m = bareUrlRegex.firstMatch(in: remaining, range: NSRange(location: 0, length: ns.length)) {
                let rawUrl = ns.substring(with: m.range)
                let url = trimBareUrl(rawUrl)
                if !url.isEmpty {
                    let trimmedEsc = escapeHtml(url)
                    out += "<a href=\"\(trimmedEsc)\">\(trimmedEsc)</a>"
                    i += url.count
                    continue
                }
            }
        }
        out.append(c)
        i += 1
    }
    return out
}

private func findDoubleChar(_ chars: [Character], from: Int, ch: Character) -> Int? {
    var j = from
    while j + 1 < chars.count {
        if chars[j] == ch && chars[j + 1] == ch { return j }
        j += 1
    }
    return nil
}

private func findTripleChar(_ chars: [Character], from: Int, ch: Character) -> Int? {
    var j = from
    while j + 2 < chars.count {
        if chars[j] == ch && chars[j + 1] == ch && chars[j + 2] == ch { return j }
        j += 1
    }
    return nil
}

private func findSingleChar(_ chars: [Character], from: Int, ch: Character) -> Int? {
    var j = from
    while j < chars.count {
        if chars[j] == "\\" && j + 1 < chars.count { j += 2; continue }
        if chars[j] == ch && j > from && chars[j - 1] != " " { return j }
        j += 1
    }
    return nil
}

private let taskRegex = try! NSRegularExpression(pattern: #"^\[([ xX])\] "#)

public func markdownToHtml(_ markdown: String, standalone: Bool) -> String {
    let lines = markdown.components(separatedBy: "\n")
    let body = renderBlocks(lines)
    if !standalone { return body }
    return """
    <!doctype html>
    <html>
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Document</title>
    <style>
    body { font-family: system-ui, sans-serif; line-height: 1.6; max-width: 46em; margin: 2em auto; padding: 0 1em; color: #1f2328; }
    pre, code { font-family: ui-monospace, monospace; background: #f3f4f6; border-radius: 4px; }
    code { padding: 0.1em 0.3em; } pre { padding: 1em; overflow-x: auto; } pre code { padding: 0; }
    blockquote { margin: 0; padding-left: 1em; border-left: 4px solid #d0d7de; color: #59636e; }
    table { border-collapse: collapse; } th, td { border: 1px solid #d0d7de; padding: 0.4em 0.8em; }
    img { max-width: 100%; }
    </style>
    </head>
    <body>
    """ + body + "</body>\n</html>\n"
}

private func renderBlocks(_ lines: [String]) -> String {
    var out = ""
    var i = 0
    var footnotes: [(String, String)] = []
    while i < lines.count {
        let line = lines[i]
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            i += 1
            continue
        }
        // Footnote definition [^id]: text
        if trimmed.hasPrefix("[^"), let close = trimmed.firstIndex(of: "]"), trimmed.index(after: close) < trimmed.endIndex, trimmed[trimmed.index(after: close)] == ":" {
            let id = String(trimmed[trimmed.index(trimmed.startIndex, offsetBy: 2)..<close])
            let content = String(trimmed[trimmed.index(close, offsetBy: 2)...]).trimmingCharacters(in: .whitespaces)
            footnotes.append((id, content))
            i += 1
            continue
        }
        // Fenced code block ```
        if trimmed.hasPrefix("```") {
            let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
            i += 1
            var codeLines: [String] = []
            while i < lines.count && !lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                codeLines.append(lines[i])
                i += 1
            }
            if i < lines.count { i += 1 }
            let cls = lang.isEmpty ? "" : " class=\"language-\(escapeHtml(lang))\""
            out += "<pre><code\(cls)>\(escapeHtml(codeLines.joined(separator: "\n")))\n</code></pre>\n"
            continue
        }
        // ATX Heading
        if trimmed.hasPrefix("#") {
            let hashes = trimmed.prefix { $0 == "#" }.count
            if hashes >= 1 && hashes <= 6 && trimmed.count > hashes && trimmed[trimmed.index(trimmed.startIndex, offsetBy: hashes)] == " " {
                let content = String(trimmed.dropFirst(hashes + 1))
                out += "<h\(hashes)>\(applyInlineMarkdown(content))</h\(hashes)>\n"
                i += 1
                continue
            }
        }
        // Horizontal rule
        if trimmed == "---" || trimmed == "***" || trimmed == "___" {
            out += "<hr />\n"
            i += 1
            continue
        }
        // Blockquote
        if trimmed.hasPrefix(">") {
            var quoteLines: [String] = []
            while i < lines.count && lines[i].trimmingCharacters(in: .whitespaces).hasPrefix(">") {
                let ql = lines[i].trimmingCharacters(in: .whitespaces)
                quoteLines.append(String(ql.dropFirst()).trimmingCharacters(in: .whitespaces))
                i += 1
            }
            out += "<blockquote>\n" + renderBlocks(quoteLines) + "</blockquote>\n"
            continue
        }
        // GFM Table: header row containing | and separator row next
        if line.contains("|") && i + 1 < lines.count && isTableSeparator(lines[i + 1]) {
            let headers = splitTableRow(line)
            i += 2
            var bodyRows: [[String]] = []
            while i < lines.count && lines[i].contains("|") && !lines[i].trimmingCharacters(in: .whitespaces).isEmpty {
                bodyRows.append(splitTableRow(lines[i]))
                i += 1
            }
            out += "<table>\n<thead>\n<tr>\n"
            for h in headers {
                out += "<th>\(applyInlineMarkdown(h))</th>\n"
            }
            out += "</tr>\n</thead>\n"
            if !bodyRows.isEmpty {
                out += "<tbody>\n"
                for row in bodyRows {
                    out += "<tr>\n"
                    for cell in row {
                        out += "<td>\(applyInlineMarkdown(cell))</td>\n"
                    }
                    out += "</tr>\n"
                }
                out += "</tbody>\n"
            }
            out += "</table>\n"
            continue
        }
        // Unordered / task list
        if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
            out += renderList(lines, start: &i, ordered: false)
            continue
        }
        // Ordered list
        if let dot = trimmed.firstIndex(of: "."), trimmed[..<dot].allSatisfy({ $0.isNumber }), trimmed[trimmed.index(after: dot)...].hasPrefix(" ") {
            out += renderList(lines, start: &i, ordered: true)
            continue
        }
        // Paragraph
        var paraLines: [String] = [trimmed]
        i += 1
        while i < lines.count {
            let next = lines[i].trimmingCharacters(in: .whitespaces)
            if next.isEmpty || next.hasPrefix("#") || next.hasPrefix("```") || next.hasPrefix(">") || next.hasPrefix("- ") || next.hasPrefix("* ") {
                break
            }
            paraLines.append(next)
            i += 1
        }
        out += "<p>\(applyInlineMarkdown(paraLines.joined(separator: "\n")))</p>\n"
    }
    if !footnotes.isEmpty {
        out += "<section class=\"footnotes\">\n<ol>\n"
        for (id, text) in footnotes {
            out += "<li id=\"fn-\(escapeHtml(id))\">\(applyInlineMarkdown(text))</li>\n"
        }
        out += "</ol>\n</section>\n"
    }
    return out
}

private func isTableSeparator(_ line: String) -> Bool {
    let t = line.trimmingCharacters(in: .whitespaces)
    let stripped = t.replacingOccurrences(of: "|", with: "").replacingOccurrences(of: ":", with: "").replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "")
    return stripped.isEmpty && t.contains("-")
}

private func splitTableRow(_ line: String) -> [String] {
    var t = line.trimmingCharacters(in: .whitespaces)
    if t.hasPrefix("|") { t.removeFirst() }
    if t.hasSuffix("|") { t.removeLast() }
    return t.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
}

private func renderList(_ lines: [String], start: inout Int, ordered: Bool) -> String {
    let tag = ordered ? "ol" : "ul"
    var out = "<\(tag)>\n"
    while start < lines.count {
        let trimmed = lines[start].trimmingCharacters(in: .whitespaces)
        if ordered {
            guard let dot = trimmed.firstIndex(of: "."), trimmed[..<dot].allSatisfy({ $0.isNumber }), trimmed[trimmed.index(after: dot)...].hasPrefix(" ") else { break }
            let item = String(trimmed[trimmed.index(dot, offsetBy: 2)...])
            out += "<li>\(applyInlineMarkdown(item))</li>\n"
            start += 1
        } else {
            guard trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") else { break }
            let item = String(trimmed.dropFirst(2))
            let ns = item as NSString
            if let m = taskRegex.firstMatch(in: item, range: NSRange(location: 0, length: ns.length)) {
                let mark = ns.substring(with: m.range(at: 1))
                let checked = mark == " " ? "" : " checked"
                let rest = ns.substring(from: m.range.length)
                out += "<li><input type=\"checkbox\" disabled\(checked)> \(applyInlineMarkdown(rest))</li>\n"
            } else {
                out += "<li>\(applyInlineMarkdown(item))</li>\n"
            }
            start += 1
        }
    }
    out += "</\(tag)>\n"
    return out
}

public struct MarkdownTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "markdown",
        title: "Markdown Editor",
        description: "Write Markdown and preview it as you type",
        sfSymbol: "doc.richtext",
        category: .text,
        keywords: ["markdown", "md", "editor", "preview", "html", "pdf", "cheatsheet"],
        accepts: [.text],
        fileTypes: ["md", "markdown", "mdown", "mkd", "mkdn"]
    )
    public init() {}
}
