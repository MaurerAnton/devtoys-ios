// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public func searchRank(title: String, description: String, keywords: [String], query: String) -> Int? {
    let words = query.lowercased()
        .split(whereSeparator: { $0.isWhitespace })
        .map(String.init)
        .filter { !$0.isEmpty }
    if words.isEmpty { return nil }
    let t = title.lowercased()
    let rest = keywords.map { $0.lowercased() } + [description.lowercased()]
    var total = 0
    for word in words {
        if t.hasPrefix(word) {
            total += 0
        } else if matchesWordStart(pattern: word, in: t) {
            total += 1
        } else if t.contains(word) {
            total += 2
        } else if rest.contains(where: { $0.contains(word) }) {
            total += 3
        } else {
            return nil
        }
    }
    return total
}

private func matchesWordStart(pattern: String, in text: String) -> Bool {
    let escaped = NSRegularExpression.escapedPattern(for: pattern)
    let regexPattern = "(?<![\\p{L}\\p{N}])\(escaped)"
    guard let regex = try? NSRegularExpression(pattern: regexPattern, options: []) else {
        return text.contains(pattern)
    }
    let ns = text as NSString
    return regex.firstMatch(in: text, options: [], range: NSRange(location: 0, length: ns.length)) != nil
}

public func searchTools(_ tools: [DevTool], query: String) -> [DevTool] {
    tools
        .enumerated()
        .compactMap { idx, tool -> (DevTool, Int, Int)? in
            let d = tool.descriptor
            guard let rank = searchRank(title: d.title, description: d.description, keywords: d.keywords, query: query) else {
                return nil
            }
            return (tool, rank, idx)
        }
        .sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 < rhs.1 }
            return lhs.2 < rhs.2
        }
        .map { $0.0 }
}
