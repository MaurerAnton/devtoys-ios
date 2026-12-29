// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let placeholderRegex = try! NSRegularExpression(pattern: "<([^<>\\s]+)>")

public func placeholdersIn(_ command: String) -> [String] {
    let ns = command as NSString
    var seen = Set<String>()
    var out: [String] = []
    for m in placeholderRegex.matches(in: command, range: NSRange(location: 0, length: ns.length)) {
        let name = ns.substring(with: m.range(at: 1))
        if seen.insert(name).inserted {
            out.append(name)
        }
    }
    return out
}

public func fillPlaceholders(_ command: String, values: [String: String]) -> String {
    let ns = command as NSString
    let matches = placeholderRegex.matches(in: command, range: NSRange(location: 0, length: ns.length))
    if matches.isEmpty { return command }
    var out = ""
    var last = 0
    for m in matches {
        out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
        let name = ns.substring(with: m.range(at: 1))
        if let val = values[name], !val.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            out += val
        } else {
            out += ns.substring(with: m.range)
        }
        last = m.range.location + m.range.length
    }
    out += ns.substring(from: last)
    return out
}

public func searchCheatsheets(_ sheets: [Cheatsheet], query: String) -> [CheatCategory] {
    let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
    if q.isEmpty {
        return sheets.first.map { sheet in
            sheet.categories.map { CheatCategory(name: "\(sheet.title) \u{00B7} \($0.name)", commands: $0.commands) }
        } ?? []
    }
    let lower = q.lowercased()
    var out: [CheatCategory] = []
    for sheet in sheets {
        for cat in sheet.categories {
            let named = sheet.title.lowercased().contains(lower) || cat.name.lowercased().contains(lower)
            let matching = cat.commands.filter { cmd in
                if named { return true }
                return cmd.title.lowercased().contains(lower) ||
                    cmd.command.lowercased().contains(lower) ||
                    cmd.description.lowercased().contains(lower)
            }
            if !matching.isEmpty {
                out.append(CheatCategory(name: "\(sheet.title) \u{00B7} \(cat.name)", commands: matching))
            }
        }
    }
    return out
}

public final class CheatsheetTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "cheatsheet",
        title: "Cheatsheets",
        description: "Look up common Git, shell and tool commands",
        sfSymbol: "book",
        category: .networkSystem,
        keywords: ["cheat", "sheet", "commands", "reference", "ssh", "curl", "openssl", "tmux"]
    )
    public init() {}
}
