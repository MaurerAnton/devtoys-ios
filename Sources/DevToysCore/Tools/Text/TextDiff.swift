// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct DiffOptions: Equatable, Sendable {
    public var ignoreCase: Bool
    public var trim: Bool
    public var ignoreAllSpace: Bool
    public var ignoreBlankLines: Bool
    public var charLevel: Bool

    public init(
        ignoreCase: Bool = false,
        trim: Bool = false,
        ignoreAllSpace: Bool = false,
        ignoreBlankLines: Bool = false,
        charLevel: Bool = false
    ) {
        self.ignoreCase = ignoreCase
        self.trim = trim
        self.ignoreAllSpace = ignoreAllSpace
        self.ignoreBlankLines = ignoreBlankLines
        self.charLevel = charLevel
    }

    public var plain: Bool { !ignoreCase && !trim && !ignoreAllSpace }

    public func normalize(_ line: String) -> String {
        var s = line
        if ignoreAllSpace {
            s = s.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        } else if trim {
            s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if ignoreCase {
            s = s.lowercased()
        }
        return s
    }
}

public struct DiffResult: Equatable, Sendable {
    public let text: String
    public let summary: String?
    public let fullText: String

    public init(text: String, summary: String?, fullText: String? = nil) {
        self.text = text
        self.summary = summary
        self.fullText = fullText ?? text
    }
}

public struct LineChange: Equatable, Sendable {
    public let oldStart: Int
    public let oldEnd: Int
    public let newStart: Int
    public let newEnd: Int

    public init(oldStart: Int, oldEnd: Int, newStart: Int, newEnd: Int) {
        self.oldStart = oldStart
        self.oldEnd = oldEnd
        self.newStart = newStart
        self.newEnd = newEnd
    }
}

private let maxInlineTokens = 4000
private let maxShownLines = 3000
private let noneWithOptions = "No differences with the current ignore options."
private let noFinalBreak = "\n\\ No newline at end of file"

private func splitLines(_ s: String) -> [String] {
    if s.isEmpty { return [""] }
    var out: [String] = []
    var cur = ""
    for ch in s {
        if ch == "\n" {
            out.append(cur)
            cur = ""
        } else {
            cur.append(ch)
        }
    }
    out.append(cur)
    return out
}

private func tokenizeWord(_ s: String) -> [String] {
    let regex = try! NSRegularExpression(pattern: "[\\p{L}\\p{N}_]+|\\s+|.")
    let ns = s as NSString
    return regex.matches(in: s, range: NSRange(location: 0, length: ns.length)).map { ns.substring(with: $0.range) }
}

private func tokenizeChar(_ s: String) -> [String] {
    s.map { String($0) }
}

private func myersDiff<T: Hashable>(_ a: [T], _ b: [T]) -> [LineChange] {
    let n = a.count
    let m = b.count
    if n == 0 && m == 0 { return [] }
    if n == 0 { return [LineChange(oldStart: 0, oldEnd: 0, newStart: 0, newEnd: m)] }
    if m == 0 { return [LineChange(oldStart: 0, oldEnd: n, newStart: 0, newEnd: 0)] }

    // Trim common prefix and suffix for efficiency
    var prefix = 0
    while prefix < n && prefix < m && a[prefix] == b[prefix] { prefix += 1 }
    var suffix = 0
    while suffix < (n - prefix) && suffix < (m - prefix) && a[n - 1 - suffix] == b[m - 1 - suffix] { suffix += 1 }

    let nMid = n - prefix - suffix
    let mMid = m - prefix - suffix
    if nMid == 0 && mMid == 0 { return [] }
    if nMid == 0 {
        return [LineChange(oldStart: prefix, oldEnd: prefix, newStart: prefix, newEnd: prefix + mMid)]
    }
    if mMid == 0 {
        return [LineChange(oldStart: prefix, oldEnd: prefix + nMid, newStart: prefix, newEnd: prefix)]
    }

    let maxD = nMid + mMid
    let offset = maxD + 1
    var v = Array(repeating: 0, count: 2 * maxD + 3)
    var trace: [[Int]] = []
    trace.reserveCapacity(min(maxD, 1024) + 1)

    var foundD = -1
    for d in 0...min(maxD, 1024) {
        // Record array slice for backtracking
        let lo = max(0, offset - d - 1)
        let hi = min(v.count, offset + d + 2)
        trace.append(Array(v[lo..<hi]))
        var k = -d
        while k <= d {
            let idx = offset + k
            var x: Int
            if k == -d || (k != d && v[idx - 1] < v[idx + 1]) {
                x = v[idx + 1]
            } else {
                x = v[idx - 1] + 1
            }
            var y = x - k
            while x < nMid && y < mMid && a[prefix + x] == b[prefix + y] {
                x += 1
                y += 1
            }
            v[idx] = x
            if x >= nMid && y >= mMid {
                foundD = d
                break
            }
            k += 2
        }
        if foundD >= 0 { break }
    }

    if foundD < 0 {
        // Fallback for pathologically large diffs: single whole change
        return [LineChange(oldStart: prefix, oldEnd: prefix + nMid, newStart: prefix, newEnd: prefix + mMid)]
    }

    // Backtrack matches
    var matches: [(Int, Int)] = []
    var x = nMid
    var y = mMid
    for d in stride(from: foundD, through: 1, by: -1) {
        let saved = trace[d]
        let savedOffset = offset - d - 1
        func savedAt(_ k: Int) -> Int {
            let i = k - savedOffset
            if i >= 0 && i < saved.count { return saved[i] }
            return 0
        }
        let k = x - y
        let prevK: Int
        if k == -d || (k != d && savedAt(k - 1) < savedAt(k + 1)) {
            prevK = k + 1
        } else {
            prevK = k - 1
        }
        let prevX = savedAt(prevK)
        let prevY = prevX - prevK
        while x > prevX && y > prevY {
            x -= 1
            y -= 1
            matches.append((prefix + x, prefix + y))
        }
        x = prevX
        y = prevY
    }
    while x > 0 && y > 0 {
        x -= 1
        y -= 1
        matches.append((prefix + x, prefix + y))
    }
    matches.reverse()

    // Convert matched diagonal points to changes
    var changes: [LineChange] = []
    var lastA = 0
    var lastB = 0
    for (ma, mb) in matches {
        if ma > lastA || mb > lastB {
            changes.append(LineChange(oldStart: lastA, oldEnd: ma, newStart: lastB, newEnd: mb))
        }
        lastA = ma + 1
        lastB = mb + 1
    }
    if lastA < n || lastB < m {
        changes.append(LineChange(oldStart: lastA, oldEnd: n, newStart: lastB, newEnd: m))
    }
    return changes
}

public func diffLines(_ a: [String], _ b: [String]) -> [LineChange] {
    let inA = Set(a)
    let inB = Set(b)
    let commonA = a.indices.filter { inB.contains(a[$0]) }
    let commonB = b.indices.filter { inA.contains(b[$0]) }
    var keptA = Array(repeating: false, count: a.count)
    var keptB = Array(repeating: false, count: b.count)
    for idx in commonA { keptA[idx] = true }
    for idx in commonB { keptB[idx] = true }

    let subDeltas = myersDiff(commonA.map { a[$0] }, commonB.map { b[$0] })
    for d in subDeltas {
        for k in d.oldStart..<d.oldEnd { keptA[commonA[k]] = false }
        for k in d.newStart..<d.newEnd { keptB[commonB[k]] = false }
    }

    var changes: [LineChange] = []
    var i = 0
    var j = 0
    while i < a.count || j < b.count {
        let oldStart = i
        let newStart = j
        while i < a.count && !keptA[i] { i += 1 }
        while j < b.count && !keptB[j] { j += 1 }
        if i > oldStart || j > newStart {
            changes.append(LineChange(oldStart: oldStart, oldEnd: i, newStart: newStart, newEnd: j))
        } else {
            i += 1
            j += 1
        }
    }
    return changes
}

public func changedRanges(_ a: String, _ b: String, byChar: Bool) -> ([Range<Int>], [Range<Int>]) {
    let ta = byChar ? tokenizeChar(a) : tokenizeWord(a)
    let tb = byChar ? tokenizeChar(b) : tokenizeWord(b)
    if ta.count + tb.count > maxInlineTokens { return ([], []) }
    var offA = [0]
    for t in ta { offA.append(offA[offA.count - 1] + t.count) }
    var offB = [0]
    for t in tb { offB.append(offB[offB.count - 1] + t.count) }

    let deltas = myersDiff(ta, tb)
    var ra: [Range<Int>] = []
    var rb: [Range<Int>] = []
    for d in deltas {
        if d.oldEnd > d.oldStart {
            ra.append(offA[d.oldStart]..<offA[d.oldEnd])
        }
        if d.newEnd > d.newStart {
            rb.append(offB[d.newStart]..<offB[d.newEnd])
        }
    }
    return (ra, rb)
}

private func summaryOfChanges(_ changes: [LineChange]) -> String {
    let added = changes.reduce(0) { $0 + ($1.newEnd - $1.newStart) }
    let removed = changes.reduce(0) { $0 + ($1.oldEnd - $1.oldStart) }
    let word = changes.count == 1 ? "change" : "changes"
    return "+\(added) \u{2212}\(removed) lines, \(changes.count) \(word)"
}

private func formatNum(_ n: Int, width: Int) -> String {
    let s = String(n)
    return String(repeating: " ", count: max(0, width - s.count)) + s
}

private func truncateToShown(_ full: String) -> String {
    let limit = previewOf(full).count
    var lines = 0
    var count = 0
    for ch in full {
        if count >= limit { break }
        count += 1
        if ch == "\n" {
            lines += 1
            if lines == maxShownLines {
                return String(full.prefix(count))
            }
        }
    }
    return count == full.count ? full : String(full.prefix(min(count, limit)))
}

public func computeDiff(_ oldText: String, _ newText: String, options: DiffOptions = DiffOptions()) -> DiffResult {
    if oldText.isEmpty && newText.isEmpty {
        return DiffResult(text: "Please enter text to compare.", summary: nil)
    }
    if oldText == newText {
        return DiffResult(text: "Texts are identical.", summary: nil)
    }
    let oldAll = splitLines(oldText)
    let newAll = splitLines(newText)
    let oldIdx = oldAll.indices.filter { !options.ignoreBlankLines || !oldAll[$0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    let newIdx = newAll.indices.filter { !options.ignoreBlankLines || !newAll[$0].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    let normOld = oldIdx.map { options.normalize(oldAll[$0]) }
    let normNew = newIdx.map { options.normalize(newAll[$0]) }
    let changes = diffLines(normOld, normNew)
    if changes.isEmpty {
        return DiffResult(text: oldAll == newAll ? "All lines match. Only the line endings differ." : noneWithOptions, summary: nil)
    }

    var full = ""
    var printed = 0
    var offset = 0

    func appendGap() {
        full += " ... |  ... | \n"
    }
    func appendContext(from: Int, to: Int) {
        guard from < to else { return }
        for i in from..<to {
            full += "\(formatNum(oldIdx[i] + 1, width: 4)) | \(formatNum(newIdx[i + offset] + 1, width: 4)) |   "
            full += oldAll[oldIdx[i]]
            full += "\n"
        }
    }
    func appendChanged(prefix: String, line: String) {
        full += prefix
        full += line
        full += "\n"
    }

    for (index, change) in changes.enumerated() {
        let start = max(printed, change.oldStart - 3)
        if start > printed { appendGap() }
        appendContext(from: start, to: change.oldStart)

        let oldLines = (change.oldStart..<change.oldEnd).map { oldAll[oldIdx[$0]] }
        let newLines = (change.newStart..<change.newEnd).map { newAll[newIdx[$0]] }
        for (i, line) in oldLines.enumerated() {
            let numCol = formatNum(oldIdx[change.oldStart + i] + 1, width: 4)
            let blankCol = "    "
            appendChanged(prefix: "\(numCol) | \(blankCol) | - ", line: line)
        }
        for (i, line) in newLines.enumerated() {
            let blankCol = "    "
            let numCol = formatNum(newIdx[change.newStart + i] + 1, width: 4)
            appendChanged(prefix: "\(blankCol) | \(numCol) | + ", line: line)
        }

        offset = change.newEnd - change.oldEnd
        let nextOldStart = index + 1 < changes.count ? changes[index + 1].oldStart : oldIdx.count
        let end = min(change.oldEnd + 3, nextOldStart)
        appendContext(from: change.oldEnd, to: end)
        printed = end
    }
    if printed < oldIdx.count { appendGap() }
    return DiffResult(text: truncateToShown(full), summary: summaryOfChanges(changes), fullText: full)
}

public func unifiedDiff(_ oldText: String, _ newText: String, options: DiffOptions = DiffOptions()) -> (String, [LineChange]) {
    func splitUnified(_ s: String) -> [String] {
        var lines = s.components(separatedBy: "\n")
        if lines.last == "" {
            lines.removeLast()
        } else if !lines.isEmpty {
            lines[lines.count - 1] += noFinalBreak
        }
        return lines
    }
    let a = splitUnified(oldText)
    let b = splitUnified(newText)
    let changes: [LineChange]
    if options.plain {
        changes = diffLines(a, b)
    } else {
        let normA = a.map { options.normalize($0.replacingOccurrences(of: noFinalBreak, with: "")) }
        let normB = b.map { options.normalize($0.replacingOccurrences(of: noFinalBreak, with: "")) }
        changes = diffLines(normA, normB)
    }
    if changes.isEmpty { return ("", changes) }

    // Build unified hunks with 3 lines context
    struct Hunk {
        var oldStart: Int
        var oldCount: Int
        var newStart: Int
        var newCount: Int
        var lines: [String]
    }
    var hunks: [Hunk] = []
    let context = 3
    var i = 0
    while i < changes.count {
        var startIdx = i
        var endIdx = i
        while endIdx + 1 < changes.count {
            let cur = changes[endIdx]
            let next = changes[endIdx + 1]
            let gap = next.oldStart - cur.oldEnd
            let gapNew = next.newStart - cur.newEnd
            if gap <= context * 2 && gapNew <= context * 2 {
                endIdx += 1
            } else {
                break
            }
        }
        let first = changes[startIdx]
        let last = changes[endIdx]
        let oldFrom = max(0, first.oldStart - context)
        let oldTo = min(a.count, last.oldEnd + context)
        let newFrom = max(0, first.newStart - context)
        let newTo = min(b.count, last.newEnd + context)

        var hunkLines: [String] = []
        var oldPos = oldFrom
        var newPos = newFrom
        for ci in startIdx...endIdx {
            let ch = changes[ci]
            while oldPos < ch.oldStart {
                hunkLines.append(" " + a[oldPos])
                oldPos += 1
                newPos += 1
            }
            for oi in ch.oldStart..<ch.oldEnd {
                hunkLines.append("-" + a[oi])
                oldPos += 1
            }
            for ni in ch.newStart..<ch.newEnd {
                hunkLines.append("+" + b[ni])
                newPos += 1
            }
        }
        while oldPos < oldTo {
            hunkLines.append(" " + a[oldPos])
            oldPos += 1
            newPos += 1
        }
        let oldCount = oldTo - oldFrom
        let newCount = newTo - newFrom
        // diff/git apply expects "-0,0" when empty range starting at 0
        let oldHeaderStart = oldCount == 0 ? max(0, oldFrom - 1) : oldFrom + 1
        let newHeaderStart = newCount == 0 ? max(0, newFrom - 1) : newFrom + 1
        hunks.append(Hunk(
            oldStart: oldHeaderStart,
            oldCount: oldCount,
            newStart: newHeaderStart,
            newCount: newCount,
            lines: hunkLines
        ))
        i = endIdx + 1
        startIdx = i
    }

    var output: [String] = []
    output.append("--- a/text")
    output.append("+++ b/text")
    for h in hunks {
        output.append("@@ -\(h.oldStart),\(h.oldCount) +\(h.newStart),\(h.newCount) @@")
        output.append(contentsOf: h.lines)
    }
    return (output.joined(separator: "\n") + "\n", changes)
}

public func unifiedDiffResult(_ oldText: String, _ newText: String, options: DiffOptions = DiffOptions()) -> DiffResult {
    if oldText.isEmpty && newText.isEmpty {
        return DiffResult(text: "Please enter text to compare.", summary: nil)
    }
    if oldText == newText {
        return DiffResult(text: "Texts are identical.", summary: nil)
    }
    let (text, changes) = unifiedDiff(oldText, newText, options: options)
    if changes.isEmpty {
        return DiffResult(text: noneWithOptions, summary: nil)
    }
    let full = text.hasSuffix("\n") ? String(text.dropLast()) : text
    return DiffResult(text: truncateToShown(full), summary: summaryOfChanges(changes), fullText: text)
}

public func buildDiff(_ oldText: String, _ newText: String, options: DiffOptions = DiffOptions()) -> String {
    computeDiff(oldText, newText, options: options).text
}

public final class TextDiffTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "text-diff",
        title: "Text Comparer",
        description: "Compare two texts line by line",
        sfSymbol: "arrow.left.arrow.right.square",
        category: .text,
        keywords: ["diff", "compare", "patch", "unified"]
    )
    public init() {}
}
