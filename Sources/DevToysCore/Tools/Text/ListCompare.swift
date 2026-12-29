// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct ListComparison: Equatable, Sendable {
    public let both: [String]
    public let onlyA: [String]
    public let onlyB: [String]
    public let union: [String]

    public var eitherNotBoth: [String] { onlyA + onlyB }

    public init(both: [String], onlyA: [String], onlyB: [String], union: [String]) {
        self.both = both
        self.onlyA = onlyA
        self.onlyB = onlyB
        self.union = union
    }

    public static let empty = ListComparison(both: [], onlyA: [], onlyB: [], union: [])
}

public enum ListCompareSet: String, CaseIterable, Sendable {
    case both = "BOTH"
    case onlyA = "ONLY_A"
    case onlyB = "ONLY_B"
    case union = "UNION"
    case eitherNotBoth = "EITHER_NOT_BOTH"

    public var label: String {
        switch self {
        case .both: return "In both"
        case .onlyA: return "Only in A"
        case .onlyB: return "Only in B"
        case .union: return "In either (union)"
        case .eitherNotBoth: return "In one, not both"
        }
    }

    public func pick(_ c: ListComparison) -> [String] {
        switch self {
        case .both: return c.both
        case .onlyA: return c.onlyA
        case .onlyB: return c.onlyB
        case .union: return c.union
        case .eitherNotBoth: return c.eitherNotBoth
        }
    }
}

public func compareLists(
    _ a: String,
    _ b: String,
    ignoreCase: Bool = false,
    trim: Bool = true,
    skipEmpty: Bool = true
) -> ListComparison {
    func parse(_ s: String) -> (keys: [String], map: [String: String]) {
        guard !s.isEmpty else { return ([], [:]) }
        var keys: [String] = []
        var map: [String: String] = [:]
        for raw in s.split(separator: "\n", omittingEmptySubsequences: false).map(String.init) {
            let line = trim ? raw.trimmingCharacters(in: .whitespacesAndNewlines) : raw
            if skipEmpty && line.isEmpty { continue }
            let key = ignoreCase ? line.lowercased() : line
            if map[key] == nil {
                keys.append(key)
                map[key] = line
            }
        }
        return (keys, map)
    }

    let (keysA, mapA) = parse(a)
    let (keysB, mapB) = parse(b)
    let setB = Set(keysB)
    let setA = Set(keysA)

    let both = keysA.filter { setB.contains($0) }.map { mapA[$0]! }
    let onlyA = keysA.filter { !setB.contains($0) }.map { mapA[$0]! }
    let onlyB = keysB.filter { !setA.contains($0) }.map { mapB[$0]! }
    let union = keysA.map { mapA[$0]! } + keysB.filter { !setA.contains($0) }.map { mapB[$0]! }
    return ListComparison(both: both, onlyA: onlyA, onlyB: onlyB, union: union)
}

public final class ListCompareTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "list-compare",
        title: "List Comparer",
        description: "Find lines in both lists or only in one",
        sfSymbol: "rectangle.split.2x1",
        category: .text,
        keywords: ["list", "compare", "set", "intersection", "union", "difference", "missing", "lines"]
    )
    public init() {}
}
