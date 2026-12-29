// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let loremWords: [String] = (
    "lorem ipsum dolor sit amet consectetur adipiscing elit sed do eiusmod tempor incididunt ut " +
    "labore et dolore magna aliqua enim ad minim veniam quis nostrud exercitation ullamco laboris nisi aliquip ex ea " +
    "commodo consequat duis aute irure in reprehenderit voluptate velit esse cillum fugiat nulla pariatur excepteur " +
    "sint occaecat cupidatat non proident sunt culpa qui officia deserunt mollit anim id est laborum"
).split(separator: " ").map(String.init)

private let loremOpening = "Lorem ipsum dolor sit amet, consectetur adipiscing elit."

private func randomLoremSentence(_ rng: inout SystemRandomNumberGenerator) -> String {
    let len = 6 + Int(rng.next() % 10) // [6, 15]
    var parts: [String] = []
    parts.reserveCapacity(len)
    for _ in 0..<len {
        let idx = Int(rng.next() % UInt64(loremWords.count))
        parts.append(loremWords[idx])
    }
    let joined = parts.joined(separator: " ")
    let first = joined.prefix(1).uppercased()
    return first + joined.dropFirst() + "."
}

private func loremSentences(_ n: Int, classic: Bool, rng: inout SystemRandomNumberGenerator) -> [String] {
    (0..<n).map { i in
        if i == 0 && classic {
            return loremOpening
        }
        return randomLoremSentence(&rng)
    }
}

public func generateLorem(sentences: Int, rng: inout SystemRandomNumberGenerator) -> String {
    loremSentences(sentences, classic: true, rng: &rng).joined(separator: " ")
}

public enum LoremUnit: String, CaseIterable, Sendable {
    case words = "WORDS"
    case sentences = "SENTENCES"
    case paragraphs = "PARAGRAPHS"
    case characters = "CHARACTERS"

    public var label: String {
        switch self {
        case .words: return "Words"
        case .sentences: return "Sentences"
        case .paragraphs: return "Paragraphs"
        case .characters: return "Characters"
        }
    }

    public var maxCount: Int {
        switch self {
        case .words: return 2000
        case .sentences: return 500
        case .paragraphs: return 100
        case .characters: return 20_000
        }
    }
}

public enum LoremFormat: String, CaseIterable, Sendable {
    case plain = "PLAIN"
    case html = "HTML"
    case json = "JSON"

    public var label: String {
        switch self {
        case .plain: return "Plain"
        case .html: return "HTML"
        case .json: return "JSON"
        }
    }
}

public func loremBlocks(unit: LoremUnit, count: Int, classic: Bool, rng: inout SystemRandomNumberGenerator) -> [String] {
    guard count > 0 else { return [] }
    switch unit {
    case .sentences:
        return [loremSentences(count, classic: classic, rng: &rng).joined(separator: " ")]
    case .paragraphs:
        return (0..<count).map { p in
            let sentenceCount = 3 + Int(rng.next() % 5) // [3, 7]
            return loremSentences(sentenceCount, classic: classic && p == 0, rng: &rng).joined(separator: " ")
        }
    case .words:
        let opening: [String]
        if classic {
            let cleaned = loremOpening.lowercased()
                .replacingOccurrences(of: ",", with: "")
                .replacingOccurrences(of: ".", with: "")
            opening = cleaned.split(separator: " ").map(String.init)
        } else {
            opening = []
        }
        var words: [String] = []
        words.reserveCapacity(count)
        for i in 0..<count {
            if i < opening.count {
                words.append(opening[i])
            } else {
                words.append(loremWords[Int(rng.next() % UInt64(loremWords.count))])
            }
        }
        let joined = words.joined(separator: " ")
        let first = joined.prefix(1).uppercased()
        return [first + joined.dropFirst() + "."]
    case .characters:
        var sb = ""
        var i = 0
        while sb.count < count {
            if !sb.isEmpty { sb.append(" ") }
            sb += (i == 0 && classic) ? loremOpening : randomLoremSentence(&rng)
            i += 1
        }
        let text = String(sb.prefix(count))
        if text.hasSuffix(" ") && text.count >= 1 {
            return [String(text.dropLast()) + "."]
        }
        return [text]
    }
}

public func formatLorem(_ blocks: [String], format: LoremFormat) -> String {
    switch format {
    case .plain:
        return blocks.joined(separator: "\n\n")
    case .html:
        return blocks.map { "<p>\($0)</p>" }.joined(separator: "\n")
    case .json:
        return "[\n  " + blocks.map { "\"\($0)\"" }.joined(separator: ",\n  ") + "\n]"
    }
}

public final class LoremIpsumTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "lorem-ipsum",
        title: "Lorem Ipsum Generator",
        description: "Generate placeholder text",
        sfSymbol: "text.alignleft",
        category: .generators,
        keywords: ["lorem", "ipsum", "text", "placeholder", "dummy"]
    )
    public init() {}
}
