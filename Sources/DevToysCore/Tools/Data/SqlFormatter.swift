// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum SqlKeywordCase: String, CaseIterable, Sendable {
    case upper = "UPPER"
    case lower = "LOWER"
    case keep = "KEEP"

    public var label: String {
        switch self {
        case .upper: return "Uppercase"
        case .lower: return "Lowercase"
        case .keep: return "Keep case"
        }
    }
}

private enum SqlKind {
    case word, name, literal, lineComment, blockComment, other
}

private struct SqlToken {
    let text: String
    let kind: SqlKind
    let spaceBefore: Bool
}

private let sqlKeywords: Set<String> = [
    "SELECT", "DISTINCT", "FROM", "WHERE", "AND", "OR", "NOT", "IN", "IS", "NULL", "LIKE", "ILIKE", "BETWEEN", "AS", "ON",
    "USING", "JOIN", "LEFT", "RIGHT", "INNER", "OUTER", "FULL", "CROSS", "NATURAL", "GROUP", "ORDER", "BY", "HAVING",
    "LIMIT", "OFFSET", "FETCH", "NEXT", "ROWS", "ROW", "ONLY", "TOP", "UNION", "ALL", "EXCEPT", "INTERSECT", "INSERT",
    "INTO", "VALUES", "UPDATE", "SET", "DELETE", "WITH", "RECURSIVE", "CASE", "WHEN", "THEN", "ELSE", "END", "RETURNING",
    "ASC", "DESC", "EXISTS", "ANY", "SOME", "CREATE", "TABLE", "DROP", "ALTER", "ADD", "COLUMN", "PRIMARY", "KEY",
    "FOREIGN", "REFERENCES", "DEFAULT", "INDEX", "VIEW", "UNIQUE", "CHECK", "CONSTRAINT", "IF", "TRUE", "FALSE",
    "COUNT", "SUM", "AVG", "MIN", "MAX", "CAST", "COALESCE", "OVER", "PARTITION", "WINDOW", "CONFLICT", "DO", "NOTHING",
    "INTERVAL", "LATERAL", "FOR", "BEGIN", "COMMIT", "ROLLBACK", "TRUNCATE", "REPLACE", "NULLS", "FIRST", "LAST"
]

private enum PhraseKind {
    case clause, setOperator, join
}

private let sqlPhrases: [([String], PhraseKind)] = {
    var list: [([String], PhraseKind)] = [
        "SELECT DISTINCT", "SELECT", "FROM", "WHERE", "GROUP BY", "HAVING", "ORDER BY", "LIMIT", "OFFSET", "INSERT INTO",
        "VALUES", "UPDATE", "SET", "DELETE FROM", "WITH RECURSIVE", "WITH", "RETURNING"
    ].map { ($0.split(separator: " ").map(String.init), .clause) }
    list += ["UNION ALL", "UNION", "EXCEPT", "INTERSECT"].map { ($0.split(separator: " ").map(String.init), .setOperator) }
    list += [
        "LEFT OUTER JOIN", "RIGHT OUTER JOIN", "FULL OUTER JOIN", "LEFT JOIN", "RIGHT JOIN", "FULL JOIN",
        "INNER JOIN", "CROSS JOIN", "NATURAL JOIN", "JOIN"
    ].map { ($0.split(separator: " ").map(String.init), .join) }
    return list.sorted { $0.0.count > $1.0.count }
}()

private let sqlInlinePhrases: [[String]] = [
    "FOR UPDATE", "FOR NO KEY UPDATE", "DO UPDATE SET", "DO UPDATE", "ON UPDATE", "ON UPDATE SET", "ON DELETE SET",
    "ON DUPLICATE KEY UPDATE", "IS DISTINCT FROM", "IS NOT DISTINCT FROM", "WITH TIME ZONE", "WITH LOCAL TIME ZONE", "WITHOUT TIME ZONE"
].map { $0.split(separator: " ").map(String.init) }.sorted { $0.count > $1.count }

private let sqlParameterMarks: Set<String> = [":", "@", "$", "#", "{"]

private func isSqlLetter(_ c: Character) -> Bool {
    c.isLetter || c == "_"
}

private func tokenizeSql(_ input: String) -> [SqlToken] {
    let chars = Array(input)
    var tokens: [SqlToken] = []
    var i = 0
    var end = 0
    let n = chars.count

    while i < n {
        var spaceBefore = i > end
        let c = chars[i]
        // Whitespace
        if c.isWhitespace {
            i += 1
            continue
        }
        // Line comment -- or #
        if c == "-" && i + 1 < n && chars[i + 1] == "-" {
            let start = i
            while i < n && chars[i] != "\n" { i += 1 }
            let text = String(chars[start..<i])
            tokens.append(SqlToken(text: text, kind: .lineComment, spaceBefore: start > end))
            end = i
            continue
        }
        if c == "#" {
            // Check if preceded by whitespace or start/punctuation (not PG operator #>, #- or SQL Server table #name / #{param})
            let prev = i > 0 ? chars[i - 1] : " "
            let isBoundary = prev.isWhitespace || prev == "," || prev == ";" || prev == "("
            if isBoundary {
                let start = i
                while i < n && chars[i] != "\n" { i += 1 }
                let text = String(chars[start..<i])
                tokens.append(SqlToken(text: text, kind: .lineComment, spaceBefore: start > end))
                end = i
                continue
            }
        }
        // Block comment /* ... */
        if c == "/" && i + 1 < n && chars[i + 1] == "*" {
            let start = i
            i += 2
            while i + 1 < n && !(chars[i] == "*" && chars[i + 1] == "/") { i += 1 }
            i = (i + 1 < n) ? (i + 2) : n
            let text = String(chars[start..<i])
            tokens.append(SqlToken(text: text, kind: .blockComment, spaceBefore: start > end))
            end = i
            continue
        }
        // Single-quoted string or double-quoted identifier
        if c == "'" || c == "\"" {
            let quote = c
            let start = i
            i += 1
            while i < n {
                if chars[i] == quote {
                    if i + 1 < n && chars[i + 1] == quote {
                        i += 2
                    } else {
                        i += 1
                        break
                    }
                } else {
                    i += 1
                }
            }
            let text = String(chars[start..<i])
            tokens.append(SqlToken(text: text, kind: .literal, spaceBefore: start > end))
            end = i
            continue
        }
        // Backtick identifier
        if c == "`" {
            let start = i
            i += 1
            while i < n && chars[i] != "`" { i += 1 }
            if i < n { i += 1 }
            tokens.append(SqlToken(text: String(chars[start..<i]), kind: .literal, spaceBefore: start > end))
            end = i
            continue
        }
        // Bracketed identifier [name]
        if c == "[" {
            let start = i
            i += 1
            while i < n && chars[i] != "]" { i += 1 }
            if i < n { i += 1 }
            tokens.append(SqlToken(text: String(chars[start..<i]), kind: .literal, spaceBefore: start > end))
            end = i
            continue
        }
        // Word
        if isSqlLetter(c) {
            let start = i
            i += 1
            while i < n && (chars[i].isLetter || chars[i].isNumber || chars[i] == "_" || chars[i] == "$") { i += 1 }
            let text = String(chars[start..<i])
            let before = tokens.last?.text
            let joined = start == end
            let kind: SqlKind = (before == "." || (joined && before != nil && sqlParameterMarks.contains(before!))) ? .name : .word
            tokens.append(SqlToken(text: text, kind: kind, spaceBefore: spaceBefore))
            end = i
            continue
        }
        // Number
        if c.isNumber || (c == "." && i + 1 < n && chars[i + 1].isNumber) {
            let start = i
            while i < n && chars[i].isNumber { i += 1 }
            if i < n && chars[i] == "." {
                i += 1
                while i < n && chars[i].isNumber { i += 1 }
            }
            if i < n && (chars[i] == "e" || chars[i] == "E") {
                let save = i
                i += 1
                if i < n && (chars[i] == "+" || chars[i] == "-") { i += 1 }
                if i < n && chars[i].isNumber {
                    while i < n && chars[i].isNumber { i += 1 }
                } else {
                    i = save
                }
            }
            tokens.append(SqlToken(text: String(chars[start..<i]), kind: .other, spaceBefore: spaceBefore))
            end = i
            continue
        }
        // Multi-char operators
        let two = i + 1 < n ? String([c, chars[i + 1]]) : ""
        let three = i + 2 < n ? String([c, chars[i + 1], chars[i + 2]]) : ""
        if three == "->>" {
            tokens.append(SqlToken(text: three, kind: .other, spaceBefore: spaceBefore))
            i += 3; end = i; continue
        }
        if two == "::" || two == "<=" || two == ">=" || two == "<>" || two == "!=" || two == "||" || two == "->" {
            tokens.append(SqlToken(text: two, kind: .other, spaceBefore: spaceBefore))
            i += 2; end = i; continue
        }
        tokens.append(SqlToken(text: String(c), kind: .other, spaceBefore: spaceBefore))
        i += 1
        end = i
    }
    return tokens
}

public func hasUnterminatedSql(_ input: String) -> Bool {
    for t in tokenizeSql(input) {
        switch t.kind {
        case .literal:
            let ch = Array(t.text)
            guard let first = ch.first, let last = ch.last, ch.count >= 2, first == last else { return true }
            if first == "[" && last != "]" { return true }
            if first == "`" && last != "`" { return true }
            // Ensure not ending with unescaped quote like 'abc''
            if (first == "'" || first == "\"") {
                var i = 1
                var closed = false
                while i < ch.count {
                    if ch[i] == first {
                        if i + 1 < ch.count && ch[i + 1] == first {
                            i += 2
                        } else if i == ch.count - 1 {
                            closed = true
                            i += 1
                        } else {
                            i += 1
                        }
                    } else {
                        i += 1
                    }
                }
                if !closed { return true }
            }
        case .blockComment:
            if t.text.count < 4 || !t.text.hasSuffix("*/") { return true }
        default:
            break
        }
    }
    return false
}

private func isWord(_ tok: SqlToken?, _ word: String) -> Bool {
    guard let t = tok, t.kind == .word else { return false }
    return t.text.caseInsensitiveCompare(word) == .orderedSame
}

private func wordsAt(_ tokens: [SqlToken], at: Int, words: [String]) -> Bool {
    for (idx, w) in words.enumerated() {
        let pos = at + idx
        guard pos < tokens.count, isWord(tokens[pos], w) else { return false }
    }
    return true
}

private func matchPhrase(_ tokens: [SqlToken], at: Int) -> (Int, PhraseKind)? {
    for (words, kind) in sqlPhrases where wordsAt(tokens, at: at, words: words) {
        return (words.count, kind)
    }
    return nil
}

private func matchInlinePhrase(_ tokens: [SqlToken], at: Int) -> Int {
    if isWord(tokens[at], "SET") && at >= 3 && isWord(tokens[at - 2], "COLUMN") && isWord(tokens[at - 3], "ALTER") {
        return 1
    }
    for words in sqlInlinePhrases where wordsAt(tokens, at: at, words: words) {
        return words.count
    }
    return 0
}

private func columnListStart(_ tokens: [SqlToken], start: Int) -> Int {
    var idx = start
    func next() -> Int {
        while idx < tokens.count {
            let k = tokens[idx].kind
            idx += 1
            if k != .lineComment && k != .blockComment { return idx - 1 }
        }
        return -1
    }
    guard isWord(tokens[safe: next()], "CREATE") else { return -1 }
    var i = next()
    while ["GLOBAL", "LOCAL", "TEMP", "TEMPORARY", "UNLOGGED"].contains(where: { isWord(tokens[safe: i], $0) }) {
        i = next()
    }
    guard isWord(tokens[safe: i], "TABLE") else { return -1 }
    i = next()
    if isWord(tokens[safe: i], "IF") {
        for _ in 0..<3 { i = next() }
    }
    var named = false
    while i >= 0 {
        let t = tokens[i]
        if t.text == "(" {
            return named ? i : -1
        } else if t.text == "." {
            named = false
        } else if t.text == "#" {
            // skip
        } else if t.kind == .other || named {
            return -1
        } else {
            named = true
        }
        i = next()
    }
    return -1
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        index >= 0 && index < count ? self[index] : nil
    }
}

private func setCase(_ word: String, _ c: SqlKeywordCase) -> String {
    switch c {
    case .keep: return word
    case .upper: return word.uppercased()
    case .lower: return word.lowercased()
    }
}

private func applyCase(_ word: String, _ c: SqlKeywordCase) -> String {
    sqlKeywords.contains(word.uppercased()) ? setCase(word, c) : word
}

private func sqlNeedsSpace(_ prev: String?, _ text: String, _ spaceBefore: Bool) -> Bool {
    guard let prev = prev else { return false }
    if prev == "(" || prev == "." { return false }
    if text == ")" || text == "," || text == ";" || text == "." { return false }
    if prev == "," { return true }
    return spaceBefore
}

private enum SqlFrameType {
    case block, inline, `case`, columns
}

private struct SqlFrame {
    let type: SqlFrameType
    let level: Int
    let closeLevel: Int

    init(_ type: SqlFrameType, _ level: Int, closeLevel: Int = 0) {
        self.type = type
        self.level = level
        self.closeLevel = closeLevel
    }
}

public func formatSql(_ input: String, indentWidth: Int = 2, keywordCase: SqlKeywordCase = .keep) -> String {
    let tokens = tokenizeSql(input)
    let unit = String(repeating: " ", count: indentWidth)
    var out = ""
    var frames: [SqlFrame] = [SqlFrame(.block, 0)]
    var lineLevel = 0
    var pendingBreak: Int? = nil
    var blankLine = false
    var prev: String? = nil
    var inBetween = false
    var columnList = columnListStart(tokens, start: 0)

    func emit(_ text: String, spaceBefore: Bool) {
        let level = pendingBreak
        if out.isEmpty {
            lineLevel = 0
        } else if let level = level {
            out += blankLine ? "\n\n" : "\n"
            if level > 0 {
                out += String(repeating: unit, count: level)
            }
            lineLevel = level
        } else if sqlNeedsSpace(prev, text, spaceBefore) {
            out += " "
        }
        out += text
        pendingBreak = nil
        blankLine = false
        prev = text
    }

    var i = 0
    while i < tokens.count {
        let t = tokens[i]
        let top = frames.last!
        let block = top.type == .block
        switch t.kind {
        case .lineComment:
            emit(t.text.trimmingCharacters(in: .whitespaces), spaceBefore: true)
            pendingBreak = lineLevel
        case .blockComment, .literal, .name:
            emit(t.text, spaceBefore: t.spaceBefore)
        case .other:
            switch t.text {
            case "(":
                var n = i + 1
                while n < tokens.count && (tokens[n].kind == .lineComment || tokens[n].kind == .blockComment) { n += 1 }
                let nextTok: SqlToken? = n < tokens.count ? tokens[n] : nil
                let subquery = nextTok?.kind == .word && (nextTok!.text.caseInsensitiveCompare("SELECT") == .orderedSame || nextTok!.text.caseInsensitiveCompare("WITH") == .orderedSame)
                emit("(", spaceBefore: t.spaceBefore)
                if subquery {
                    frames.append(SqlFrame(.block, lineLevel + 1, closeLevel: lineLevel))
                    pendingBreak = lineLevel + 1
                } else if i == columnList {
                    frames.append(SqlFrame(.columns, lineLevel + 1, closeLevel: lineLevel))
                    pendingBreak = lineLevel + 1
                } else {
                    frames.append(SqlFrame(.inline, lineLevel))
                }
            case ")":
                while frames.count > 1 && frames.last!.type == .case { frames.removeLast() }
                if frames.count > 1 {
                    let closed = frames.removeLast()
                    if closed.type == .block || closed.type == .columns {
                        pendingBreak = closed.closeLevel
                    }
                }
                emit(")", spaceBefore: t.spaceBefore)
            case ",":
                emit(",", spaceBefore: false)
                if block {
                    pendingBreak = top.level + 1
                } else if top.type == .columns {
                    pendingBreak = top.level
                }
            case ";":
                emit(";", spaceBefore: false)
                frames = [SqlFrame(.block, 0)]
                pendingBreak = 0
                blankLine = true
                inBetween = false
                columnList = columnListStart(tokens, start: i + 1)
            default:
                emit(t.text, spaceBefore: t.spaceBefore)
            }
        case .word:
            let inlineCount = block ? matchInlinePhrase(tokens, at: i) : 0
            if inlineCount > 0 {
                let text = tokens[i..<(i + inlineCount)].map { setCase($0.text, keywordCase) }.joined(separator: " ")
                emit(text, spaceBefore: t.spaceBefore)
                i += inlineCount
                continue
            }
            if block, let phrase = matchPhrase(tokens, at: i) {
                let (count, kind) = phrase
                let text = tokens[i..<(i + count)].map { applyCase($0.text, keywordCase) }.joined(separator: " ")
                switch kind {
                case .clause:
                    pendingBreak = top.level
                    emit(text, spaceBefore: t.spaceBefore)
                    pendingBreak = top.level + 1
                case .setOperator:
                    pendingBreak = top.level
                    emit(text, spaceBefore: t.spaceBefore)
                    pendingBreak = top.level
                case .join:
                    pendingBreak = top.level + 1
                    emit(text, spaceBefore: t.spaceBefore)
                }
                i += count
                continue
            }
            let upper = t.text.uppercased()
            let text = applyCase(t.text, keywordCase)
            if upper == "AND" && inBetween {
                inBetween = false
                emit(text, spaceBefore: t.spaceBefore)
            } else if (upper == "AND" || upper == "OR") && block {
                pendingBreak = top.level + 1
                emit(text, spaceBefore: t.spaceBefore)
            } else if upper == "BETWEEN" {
                inBetween = true
                emit(text, spaceBefore: t.spaceBefore)
            } else if upper == "CASE" {
                emit(text, spaceBefore: t.spaceBefore)
                frames.append(SqlFrame(.case, lineLevel + 1))
            } else if (upper == "WHEN" || upper == "ELSE") && top.type == .case {
                pendingBreak = top.level
                emit(text, spaceBefore: t.spaceBefore)
            } else if upper == "END" && top.type == .case {
                frames.removeLast()
                pendingBreak = top.level - 1
                emit(text, spaceBefore: t.spaceBefore)
            } else {
                emit(text, spaceBefore: t.spaceBefore)
            }
        }
        i += 1
    }
    return out
}

public func minifySql(_ input: String, keywordCase: SqlKeywordCase = .keep) -> String {
    var out = ""
    var prev: String? = nil
    var droppedComment = false
    for t in tokenizeSql(input) {
        let executed = t.text.hasPrefix("/*+") || t.text.hasPrefix("/*!")
        let hash = t.kind == .lineComment && t.text.hasPrefix("#")
        if (t.kind == .lineComment && !hash) || (t.kind == .blockComment && !executed) {
            droppedComment = true
            continue
        }
        let text = t.kind == .word ? applyCase(t.text, keywordCase) : t.text
        if sqlNeedsSpace(prev, text, t.spaceBefore || droppedComment) {
            out += " "
        }
        if hash {
            out += text.trimmingCharacters(in: .whitespaces) + "\n"
            prev = nil
        } else {
            out += text
            prev = text
        }
        droppedComment = false
    }
    return out
}

public struct SqlFormatterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "sql-formatter",
        title: "SQL Formatter",
        description: "Format or minify SQL queries",
        sfSymbol: "cylinder.split.1x2",
        category: .formatters,
        keywords: ["sql", "format", "minify", "query"],
        accepts: [.text],
        fileTypes: ["sql"]
    )
    public init() {}
}
