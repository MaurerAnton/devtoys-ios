// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let caseFoldMap: [Character: String] = [
    "\u{00DF}": "ss", // sharp s
    "\u{00E6}": "ae", "\u{00C6}": "AE",
    "\u{0153}": "oe", "\u{0152}": "OE",
    "\u{00F8}": "o",  "\u{00D8}": "O",
    "\u{0142}": "l",  "\u{0141}": "L",
    "\u{0111}": "d",  "\u{0110}": "D",
    "\u{00F0}": "d",  "\u{00D0}": "D",
    "\u{00FE}": "th", "\u{00DE}": "Th",
    "\u{0131}": "i"
]

public func asciiFold(_ s: String) -> String {
    let decomposed = s.decomposedStringWithCanonicalMapping
    var out = ""
    out.reserveCapacity(decomposed.utf8.count)
    for scalar in decomposed.unicodeScalars {
        if scalar.properties.generalCategory == .nonspacingMark || scalar.properties.generalCategory == .enclosingMark {
            continue
        }
        if let ch = Character(scalar).unicodeScalars.first, scalar.value < 0x10000,
           let mapped = caseFoldMap[Character(scalar)] {
            _ = ch
            out.append(mapped)
        } else {
            out.unicodeScalars.append(scalar)
        }
    }
    return out
}

public func slugify(_ s: String) -> String {
    let folded = asciiFold(s).lowercased()
    var out = ""
    var lastWasDash = false
    for scalar in folded.unicodeScalars {
        if (scalar.value >= 97 && scalar.value <= 122) || (scalar.value >= 48 && scalar.value <= 57) {
            out.unicodeScalars.append(scalar)
            lastWasDash = false
        } else if !lastWasDash {
            out.append("-")
            lastWasDash = true
        }
    }
    return out.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
}

private func splitWords(_ line: String) -> [String] {
    let nfc = line.precomposedStringWithCanonicalMapping
    let scalars = Array(nfc.unicodeScalars)
    var words: [String] = []
    var i = 0
    let n = scalars.count

    func isMark(_ s: UnicodeScalar) -> Bool {
        s.properties.generalCategory == .nonspacingMark || s.properties.generalCategory == .enclosingMark
    }
    func isUpper(_ s: UnicodeScalar) -> Bool { s.properties.isUppercase }
    func isLower(_ s: UnicodeScalar) -> Bool { s.properties.isLowercase }
    func isLetter(_ s: UnicodeScalar) -> Bool { s.properties.generalCategory.rawValue.first == "L" }
    func isDigit(_ s: UnicodeScalar) -> Bool {
        let cat = s.properties.generalCategory
        return cat == .decimalNumber
    }

    while i < n {
        let c = scalars[i]
        if isUpper(c) {
            let start = i
            i += 1
            while i < n && isUpper(scalars[i]) { i += 1 }
            while i < n && isMark(scalars[i]) { i += 1 }
            // Single uppercase letter followed directly by lowercase starts a new word unless only digit
            if i < n && isLower(scalars[i]) && i - start > 1 {
                // Back up: last capital belongs with the following lowercase word (HTTPServer -> HTTP + Server)
                var back = i - 1
                while back > start && (isMark(scalars[back]) || isUpper(scalars[back])) { back -= 1 }
                if back > start {
                    let nextIdx = back + (isUpper(scalars[back]) ? 1 : 0)
                    if nextIdx > start && isUpper(scalars[back]) {
                        i = nextIdx
                    }
                }
            }
            while i < n && isDigit(scalars[i]) { i += 1 }
            let slice = scalars[start..<i].map { String($0) }.joined()
            if !slice.isEmpty { words.append(slice.lowercased()) }
        } else if (isUpper(c) || isLower(c) || isLetter(c)) {
            let start = i
            if isUpper(c) { i += 1 }
            while i < n && isMark(scalars[i]) { i += 1 }
            if i < n && isLower(scalars[i]) {
                i += 1
                while i < n && (isLower(scalars[i]) || isMark(scalars[i])) { i += 1 }
            } else if i == start {
                i += 1
            }
            while i < n && isDigit(scalars[i]) { i += 1 }
            let slice = scalars[start..<i].map { String($0) }.joined()
            if !slice.isEmpty { words.append(slice.lowercased()) }
        } else if isDigit(c) {
            let start = i
            while i < n && isDigit(scalars[i]) { i += 1 }
            let slice = scalars[start..<i].map { String($0) }.joined()
            if !slice.isBlank { words.append(slice.lowercased()) }
        } else {
            i += 1
        }
    }
    return words
}

private func capFirst(_ s: String) -> String {
    guard let first = s.first else { return s }
    return String(first).uppercased() + s.dropFirst()
}

private func perLine(_ join: ([String]) -> String) -> (String) -> String {
    return { s in
        s.split(separator: "\n", omittingEmptySubsequences: false)
            .map { join(splitWords(String($0))) }
            .joined(separator: "\n")
    }
}

private func titleCase(_ s: String, locale: Locale) -> String {
    let lower = s.lowercased(with: locale)
    let scalars = Array(lower.unicodeScalars)
    var out = ""
    out.reserveCapacity(scalars.count)
    var prevWasWordChar = false
    var prevPrevWasWordChar = false
    for (idx, sc) in scalars.enumerated() {
        let isL = sc.properties.generalCategory.rawValue.first == "L"
        if isL && !prevWasWordChar && !(prevPrevWasWordChar && (sc == "'" || sc == "\u{2019}")) {
            out.append(String(sc).uppercased(with: locale))
        } else {
            out.append(String(sc))
        }
        let isW = isL || sc.properties.generalCategory == .decimalNumber || sc.properties.generalCategory == .nonspacingMark
        if sc == "'" || sc == "\u{2019}" {
            // apostrophe does not clear prevPrevWasWordChar
        } else {
            prevPrevWasWordChar = prevWasWordChar
        }
        prevWasWordChar = isW
    }
    return out
}

private func sentenceCase(_ s: String, locale: Locale) -> String {
    let lower = s.lowercased(with: locale)
    let scalars = Array(lower.unicodeScalars)
    var out = ""
    out.reserveCapacity(scalars.count)
    var startOfSentence = true
    var pendingClosingAfterStop = false
    var i = 0
    while i < scalars.count {
        let sc = scalars[i]
        let cat = sc.properties.generalCategory
        let isL = cat.rawValue.first == "L"
        let isN = cat == .decimalNumber
        if startOfSentence {
            if sc == "\n" {
                // Check if blank line or list item follows; keep working as sentence boundary if separate paragraph
                i += 1
                continue
            }
            if isL {
                out.append(String(sc).uppercased(with: locale))
                startOfSentence = false
                pendingClosingAfterStop = false
                i += 1
                continue
            }
            if isN && !pendingClosingAfterStop {
                // List item number followed by `.` or `)` then space
                let start = i
                var j = i
                while j < scalars.count && scalars[j].properties.generalCategory == .decimalNumber { j += 1 }
                if j < scalars.count && (scalars[j] == "." || scalars[j] == ")") {
                    var k = j + 1
                    while k < scalars.count && (scalars[k] == " " || scalars[k] == "\t") { k += 1 }
                    if k > j + 1 {
                        out.append(contentsOf: scalars[start..<k].map { String($0) }.joined())
                        i = k
                        continue
                    }
                }
            }
            if !isL && !isN && sc != "\n" {
                out.append(String(sc))
                i += 1
                continue
            }
        }
        if isL && pendingClosingAfterStop {
            out.append(String(sc).uppercased(with: locale))
            pendingClosingAfterStop = false
            i += 1
            continue
        }
        out.append(String(sc))
        if sc == "." {
            pendingClosingAfterStop = true
            startOfSentence = true
        } else if sc == "!" || sc == "?" {
            pendingClosingAfterStop = false
            startOfSentence = true
        } else if pendingClosingAfterStop {
            let closing: Set<UnicodeScalar> = ["\"", "'", "\u{201D}", "\u{2019}", ")", "]"]
            if closing.contains(sc) {
                // stay pending
            } else if sc == " " || sc == "\t" || sc == "\n" {
                pendingClosingAfterStop = false
                // keep startOfSentence true
            } else {
                pendingClosingAfterStop = false
                startOfSentence = false
            }
        } else if startOfSentence && sc == " " {
            // stay startOfSentence
        } else if sc == "\n" {
            // stay check blank line: only trigger sentence start on blank line or list prefix
            let nextIdx = i + 1
            if nextIdx < scalars.count && scalars[nextIdx] == "\n" {
                startOfSentence = true
            }
        } else if startOfSentence {
            startOfSentence = false
        }
        i += 1
    }
    return out
}

public func caseConversions(locale: Locale = Locale(identifier: "en_US_POSIX")) -> [(String, (String) -> String)] {
    return [
        ("Uppercase", { $0.uppercased(with: locale) }),
        ("Lowercase", { $0.lowercased(with: locale) }),
        ("Title case", { titleCase($0, locale: locale) }),
        ("Sentence case", { sentenceCase($0, locale: locale) }),
        ("camelCase", perLine { w in
            w.enumerated().map { idx, x in idx == 0 ? x : capFirst(x) }.joined()
        }),
        ("PascalCase", perLine { w in w.map(capFirst).joined() }),
        ("snake_case", perLine { $0.joined(separator: "_") }),
        ("kebab-case", perLine { $0.joined(separator: "-") }),
        ("CONSTANT_CASE", perLine { $0.joined(separator: "_").uppercased() }),
        ("Train-Case", perLine { $0.map(capFirst).joined(separator: "-") }),
        ("COBOL-CASE", perLine { $0.joined(separator: "-").uppercased() }),
        ("dot.case", perLine { $0.joined(separator: ".") }),
        ("path/case", perLine { $0.joined(separator: "/") }),
        ("flatcase", perLine { $0.joined() }),
        ("UPPERFLATCASE", perLine { $0.joined().uppercased() }),
        ("Slug", { s in
            s.split(separator: "\n", omittingEmptySubsequences: false)
                .map { slugify(String($0)) }
                .joined(separator: "\n")
        }),
        ("ASCII fold", asciiFold),
        ("Swap case", { s in
            var out = ""
            for ch in s {
                if ch.isUppercase {
                    out.append(String(ch).lowercased())
                } else if ch.isLowercase {
                    out.append(String(ch).uppercased())
                } else {
                    out.append(ch)
                }
            }
            return out
        }),
        ("Alternating case", { s in
            var upper = false
            var out = ""
            for ch in s {
                if ch.isLetter {
                    upper.toggle()
                    out.append(upper ? String(ch).lowercased() : String(ch).uppercased())
                } else {
                    out.append(ch)
                }
            }
            return out
        })
    ]
}

private let casePatterns: [(String, NSRegularExpression)] = [
    ("camelCase", try! NSRegularExpression(pattern: "^[a-z][a-z0-9]*(?:[A-Z][a-z0-9]*)+$")),
    ("PascalCase", try! NSRegularExpression(pattern: "^[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+$")),
    ("snake_case", try! NSRegularExpression(pattern: "^[a-z0-9]+(?:_[a-z0-9]+)+$")),
    ("CONSTANT_CASE", try! NSRegularExpression(pattern: "^[A-Z0-9]+(?:_[A-Z0-9]+)+$")),
    ("kebab-case", try! NSRegularExpression(pattern: "^[a-z0-9]+(?:-[a-z0-9]+)+$")),
    ("COBOL-CASE", try! NSRegularExpression(pattern: "^[A-Z0-9]+(?:-[A-Z0-9]+)+$")),
    ("Train-Case", try! NSRegularExpression(pattern: "^[A-Z][a-z0-9]*(?:-[A-Z][a-z0-9]*)+$")),
    ("dot.case", try! NSRegularExpression(pattern: "^[a-z0-9]+(?:\\.[a-z0-9]+)+$")),
    ("path/case", try! NSRegularExpression(pattern: "^[a-z0-9]+(?:/[a-z0-9]+)+$")),
    ("flatcase", try! NSRegularExpression(pattern: "^[a-z][a-z0-9]*$")),
    ("UPPERFLATCASE", try! NSRegularExpression(pattern: "^[A-Z][A-Z0-9]*$"))
]

private let titlePattern = try! NSRegularExpression(pattern: "^[A-Z]\\S*(?:\\s+[A-Z]\\S*)+$")
private let sentencePattern = try! NSRegularExpression(pattern: "^[A-Z](?:[^A-Z]|(?<=[.!?]\\s)[A-Z])*$")

private func matchesWhole(_ regex: NSRegularExpression, _ line: String) -> Bool {
    let ns = line as NSString
    return regex.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)) != nil
}

public func detectCase(_ text: String) -> String? {
    guard let nonBlank = text.split(separator: "\n", omittingEmptySubsequences: false)
        .map({ $0.trimmingCharacters(in: .whitespacesAndNewlines) })
        .first(where: { !$0.isEmpty }) else { return nil }
    for (name, rx) in casePatterns {
        if matchesWhole(rx, nonBlank) {
            return name
        }
    }
    let upper = nonBlank.uppercased()
    let lower = nonBlank.lowercased()
    if nonBlank == upper && nonBlank != lower { return "Uppercase" }
    if nonBlank == lower && nonBlank != upper { return "Lowercase" }
    if matchesWhole(titlePattern, nonBlank) { return "Title case" }
    if matchesWhole(sentencePattern, nonBlank) { return "Sentence case" }
    return nil
}

public final class CaseConverterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "case",
        title: "Case Converter",
        description: "Convert text to upper, lower, title, camel, snake or kebab case",
        sfSymbol: "character.cursor.ibeam",
        category: .text,
        keywords: ["case", "upper", "lower", "camel", "snake", "kebab", "title", "slug", "slugify", "train", "dot"],
        accepts: [.text]
    )
    public init() {}
}
