// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

private let jsonBigDecimalRegex = try! NSRegularExpression(pattern: #"^-?(0|[1-9]\d*)(\.\d+)?([eE][+-]?\d+)?$"#)

private func normalizeNumberLexeme(_ s: String) -> String {
    // Compare numbers by value: 1 == 1.0; use Decimal if possible
    if let d = Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")) {
        var norm = NSDecimalNumber(decimal: d).stringValue
        if norm == "-0" { norm = "0" }
        return norm
    }
    return s
}

public func canonicalJson(_ value: JsonValue, sortArrays: Bool) -> String {
    switch value {
    case .object(let entries):
        let sorted = entries.sorted { $0.0 < $1.0 }
        let body = sorted.map { quoteJsonString($0.0) + ":" + canonicalJson($0.1, sortArrays: sortArrays) }.joined(separator: ",")
        return "{\(body)}"
    case .array(let items):
        var parts = items.map { canonicalJson($0, sortArrays: sortArrays) }
        if sortArrays { parts.sort() }
        return "[" + parts.joined(separator: ",") + "]"
    case .number(let n):
        return normalizeNumberLexeme(n)
    default:
        return formatJson(value, indent: .minify)
    }
}

public struct JsonChange: Equatable, Sendable {
    public let kind: Character // '+', '-', '~'
    public let path: String
    public let oldValue: JsonValue?
    public let newValue: JsonValue?

    public init(kind: Character, path: String, oldValue: JsonValue?, newValue: JsonValue?) {
        self.kind = kind
        self.path = path
        self.oldValue = oldValue
        self.newValue = newValue
    }
}

public func diffJson(_ a: JsonValue, _ b: JsonValue, ignoreArrayOrder: Bool) -> [JsonChange] {
    var out: [JsonChange] = []
    func walk(_ a: JsonValue, _ b: JsonValue, path: String) {
        if let ao = a.objectEntries, let bo = b.objectEntries {
            let bMap = Dictionary(bo, uniquingKeysWith: { _, last in last })
            let aMap = Dictionary(ao, uniquingKeysWith: { _, last in last })
            for (k, v) in ao {
                let p = jsonChildPath(path, key: k)
                if let bv = bMap[k] {
                    walk(v, bv, path: p)
                } else {
                    out.append(JsonChange(kind: "-", path: p, oldValue: v, newValue: nil))
                }
            }
            for (k, v) in bo where aMap[k] == nil {
                out.append(JsonChange(kind: "+", path: jsonChildPath(path, key: k), oldValue: nil, newValue: v))
            }
            return
        }
        if let aa = a.arrayItems, let ba = b.arrayItems, ignoreArrayOrder {
            var unmatched: [String: [Int]] = [:]
            for (j, v) in ba.enumerated() {
                unmatched[canonicalJson(v, sortArrays: true), default: []].append(j)
            }
            for (i, v) in aa.enumerated() {
                let key = canonicalJson(v, sortArrays: true)
                if var list = unmatched[key], !list.isEmpty {
                    list.removeFirst()
                    unmatched[key] = list
                } else {
                    out.append(JsonChange(kind: "-", path: jsonChildPath(path, index: i), oldValue: v, newValue: nil))
                }
            }
            let leftover = unmatched.values.flatMap { $0 }.sorted()
            for j in leftover {
                out.append(JsonChange(kind: "+", path: jsonChildPath(path, index: j), oldValue: nil, newValue: ba[j]))
            }
            return
        }
        if let aa = a.arrayItems, let ba = b.arrayItems {
            let minCount = min(aa.count, ba.count)
            for i in 0..<minCount {
                walk(aa[i], ba[i], path: jsonChildPath(path, index: i))
            }
            if ba.count > aa.count {
                for i in aa.count..<ba.count {
                    out.append(JsonChange(kind: "+", path: jsonChildPath(path, index: i), oldValue: nil, newValue: ba[i]))
                }
            } else if aa.count > ba.count {
                for i in ba.count..<aa.count {
                    out.append(JsonChange(kind: "-", path: jsonChildPath(path, index: i), oldValue: aa[i], newValue: nil))
                }
            }
            return
        }
        if canonicalJson(a, sortArrays: ignoreArrayOrder) != canonicalJson(b, sortArrays: ignoreArrayOrder) {
            out.append(JsonChange(kind: "~", path: path, oldValue: a, newValue: b))
        }
    }
    walk(a, b, path: "$")
    return out
}

public func describeChanges(_ changes: [JsonChange]) -> String {
    changes.map { c in
        switch c.kind {
        case "+": return "+ \(c.path): \(summarizeJson(c.newValue!, max: 80))"
        case "-": return "- \(c.path): \(summarizeJson(c.oldValue!, max: 80))"
        default: return "~ \(c.path): \(summarizeJson(c.oldValue!, max: 80)) -> \(summarizeJson(c.newValue!, max: 80))"
        }
    }.joined(separator: "\n")
}

public func changeSummary(_ changes: [JsonChange]) -> String {
    if changes.isEmpty { return "No differences" }
    var added = 0, removed = 0, changed = 0
    for c in changes {
        switch c.kind {
        case "+": added += 1
        case "-": removed += 1
        default: changed += 1
        }
    }
    var parts: [String] = []
    if added > 0 { parts.append("\(added) added") }
    if removed > 0 { parts.append("\(removed) removed") }
    if changed > 0 { parts.append("\(changed) changed") }
    return parts.joined(separator: ", ")
}

public struct JsonDiffException: Error, LocalizedError {
    public let inOriginal: Bool
    public let reason: String
    public var message: String {
        let prefix = inOriginal ? "Original" : "Changed"
        let lowerFirst = reason.prefix(1).lowercased() + reason.dropFirst()
        return "\(prefix) JSON, \(lowerFirst)"
    }
    public var errorDescription: String? { message }
}

public func compareJson(original: String, changed: String, ignoreArrayOrder: Bool) throws -> (summary: String, lines: String) {
    let origVal: JsonValue
    do {
        origVal = try parseJson(original)
    } catch let e as JsonParseError {
        throw JsonDiffException(inOriginal: true, reason: e.message)
    }
    let changedVal: JsonValue
    do {
        changedVal = try parseJson(changed)
    } catch let e as JsonParseError {
        throw JsonDiffException(inOriginal: false, reason: e.message)
    }
    let changes = diffJson(origVal, changedVal, ignoreArrayOrder: ignoreArrayOrder)
    let lines = describeChanges(changes)
    return (changeSummary(changes), lines.isEmpty ? "The documents are equal." : lines)
}

public func diffNotice(original: String, changed: String) -> String? {
    var parts: [String] = []
    if let n = jsonNotice(original) { parts.append("Original JSON: \(n)") }
    if let n = jsonNotice(changed) { parts.append("Changed JSON: \(n)") }
    return parts.isEmpty ? nil : parts.joined(separator: "\n")
}

public struct JsonDiffTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "json-diff",
        title: "JSON Diff",
        description: "Compare two JSON documents by structure",
        sfSymbol: "arrow.left.arrow.right.square",
        category: .text,
        keywords: ["json", "diff", "compare"]
    )
    public init() {}
}
