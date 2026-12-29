// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct TextStats: Equatable, Sendable {
    public let chars: Int
    public let codePoints: Int
    public let graphemes: Int
    public let words: Int
    public let sentences: Int
    public let lines: Int
    public let nonBlankLines: Int
    public let longestLine: Int
    public let utf8Bytes: Int
    public let latin1Bytes: Int?
    public let lineEndings: String
    public let topWords: [WordCount]

    public init(
        chars: Int,
        codePoints: Int,
        graphemes: Int,
        words: Int,
        sentences: Int,
        lines: Int,
        nonBlankLines: Int,
        longestLine: Int,
        utf8Bytes: Int,
        latin1Bytes: Int?,
        lineEndings: String,
        topWords: [WordCount]
    ) {
        self.chars = chars
        self.codePoints = codePoints
        self.graphemes = graphemes
        self.words = words
        self.sentences = sentences
        self.lines = lines
        self.nonBlankLines = nonBlankLines
        self.longestLine = longestLine
        self.utf8Bytes = utf8Bytes
        self.latin1Bytes = latin1Bytes
        self.lineEndings = lineEndings
        self.topWords = topWords
    }
}

public struct WordCount: Equatable, Sendable {
    public let word: String
    public let count: Int

    public init(word: String, count: Int) {
        self.word = word
        self.count = count
    }
}

public let emptyTextStats = computeTextStats("")

public func topWordsText(_ words: [WordCount]) -> String {
    let width = words.map { $0.word.unicodeScalars.count }.max() ?? 0
    return words.map { item in
        let pad = String(repeating: " ", count: max(0, width - item.word.unicodeScalars.count + 2))
        return "\(item.word)\(pad)\(item.count)"
    }.joined(separator: "\n")
}

public func statRows(_ s: TextStats) -> [(String, String)] {
    let minutes = Double(s.words) / 230.0
    let readingTime: String
    if s.words == 0 {
        readingTime = "0 min"
    } else if minutes < 1 {
        readingTime = "under 1 min"
    } else {
        readingTime = "\(Int(minutes.rounded())) min"
    }
    let latin1 = s.latin1Bytes.map { "\($0)" } ?? "not encodable"
    return [
        ("Characters (UTF-16 units)", "\(s.chars)"),
        ("Code points", "\(s.codePoints)"),
        ("Graphemes (visible characters)", "\(s.graphemes)"),
        ("Words", "\(s.words)"),
        ("Sentences", "\(s.sentences)"),
        ("Lines", "\(s.lines) (\(s.nonBlankLines) not blank)"),
        ("Longest line", "\(s.longestLine) characters"),
        ("Line endings", s.lineEndings),
        ("Bytes", "UTF-8 \(s.utf8Bytes) \u{00B7} UTF-16 \(s.chars * 2) \u{00B7} Latin-1 \(latin1)"),
        ("Reading time", readingTime)
    ]
}

private func enumerateWords(_ text: String) -> [String] {
    guard !text.isEmpty else { return [] }
    var words: [String] = []
    var current = ""
    var hasAlnum = false
    for scalar in text.unicodeScalars {
        let cat = scalar.properties.generalCategory
        let isAlnum = cat.rawValue.first == "L" || cat.rawValue.first == "N" || cat == .nonspacingMark
        if isAlnum {
            current.unicodeScalars.append(scalar)
            hasAlnum = true
        } else {
            if hasAlnum {
                words.append(current)
                current = ""
                hasAlnum = false
            }
        }
    }
    if hasAlnum { words.append(current) }
    return words
}

private func countSentences(_ text: String) -> Int {
    guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return 0 }
    // Unwrap lines where next line starts with lowercase (wrapped prose)
    let regex = try! NSRegularExpression(pattern: "\\r?\\n(?=[ \\t]*\\p{Ll})")
    let ns = text as NSString
    let unwrapped = regex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: " ")
    let chars = Array(unwrapped)
    var count = 0
    var hasContent = false
    var i = 0
    while i < chars.count {
        let ch = chars[i]
        if !ch.isWhitespace { hasContent = true }
        if ch == "." || ch == "!" || ch == "?" {
            // Consume consecutive terminators
            var j = i + 1
            while j < chars.count && (chars[j] == "." || chars[j] == "!" || chars[j] == "?") { j += 1 }
            // Skip closing quotes/brackets
            while j < chars.count && "\"')]}\u{201D}\u{2019}".contains(chars[j]) { j += 1 }
            let atEndOrSpace = j == chars.count || chars[j].isWhitespace
            if atEndOrSpace && hasContent {
                count += 1
                hasContent = false
                i = j
                continue
            }
        } else if ch == "\n" && hasContent {
            // Hard paragraph break ends sentence if no terminator
            count += 1
            hasContent = false
        }
        i += 1
    }
    if hasContent { count += 1 }
    return count
}

public func computeTextStats(_ text: String, topWordLimit: Int = 10) -> TextStats {
    let words = enumerateWords(text)
    let trimmed = text.hasSuffix("\n") ? String(text.dropLast()) : text
    let trimmed2 = trimmed.hasSuffix("\r") ? String(trimmed.dropLast()) : trimmed
    let lines: [String] = text.isEmpty ? [] : trimmed2.components(separatedBy: "\n")
    let endings = lineBreaks(text)
    let lineEndingDesc: String
    if endings.isEmpty {
        lineEndingDesc = "None"
    } else if endings.count == 1 {
        lineEndingDesc = endings[0].0
    } else {
        lineEndingDesc = "Mixed (" + endings.map { "\($0.1) \($0.0)" }.joined(separator: ", ") + ")"
    }

    let utf8 = text.utf8.count
    let utf16Count = text.utf16.count
    let allLatin1 = text.unicodeScalars.allSatisfy { $0.value <= 0xFF }

    var freq: [String: Int] = [:]
    for w in words {
        freq[w.lowercased(), default: 0] += 1
    }
    let top: [WordCount] = freq.map { WordCount(word: $0.key, count: $0.value) }
        .sorted { lhs, rhs in
            if lhs.count != rhs.count { return lhs.count > rhs.count }
            return lhs.word < rhs.word
        }
        .prefix(topWordLimit)
        .map { $0 }

    let codepoints = text.unicodeScalars.count
    let graphemes = text.count

    return TextStats(
        chars: utf16Count,
        codePoints: codepoints,
        graphemes: graphemes,
        words: words.count,
        sentences: countSentences(text),
        lines: lines.count,
        nonBlankLines: lines.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.count,
        longestLine: lines.map { $0.unicodeScalars.count }.max() ?? 0,
        utf8Bytes: utf8,
        latin1Bytes: allLatin1 ? utf16Count : nil,
        lineEndings: lineEndingDesc,
        topWords: top
    )
}

public final class TextStatsTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "text-stats",
        title: "Text Statistics",
        description: "Count characters, words, lines and bytes",
        sfSymbol: "chart.bar.doc.horizontal",
        category: .text,
        keywords: ["count", "statistics", "analyzer", "length", "words", "characters", "bytes", "graphemes", "lines"],
        accepts: [.text],
        fileTypes: ["txt", "log", "text"]
    )
    public init() {}
}
