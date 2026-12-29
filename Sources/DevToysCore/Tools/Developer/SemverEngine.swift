// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct Semver: Equatable, Comparable, Hashable, CustomStringConvertible, Sendable {
    public let major: Int64
    public let minor: Int64
    public let patch: Int64
    public let pre: [String]
    public let build: String

    public init(major: Int64, minor: Int64, patch: Int64, pre: [String] = [], build: String = "") {
        self.major = major
        self.minor = minor
        self.patch = patch
        self.pre = pre
        self.build = build
    }

    public var description: String {
        var s = "\(major).\(minor).\(patch)"
        if !pre.isEmpty { s += "-" + pre.joined(separator: ".") }
        if !build.isEmpty { s += "+\(build)" }
        return s
    }

    public static func < (lhs: Semver, rhs: Semver) -> Bool {
        if lhs.major != rhs.major { return lhs.major < rhs.major }
        if lhs.minor != rhs.minor { return lhs.minor < rhs.minor }
        if lhs.patch != rhs.patch { return lhs.patch < rhs.patch }
        return comparePre(lhs.pre, rhs.pre) < 0
    }
}

private let semverIdent = #"[0-9A-Za-z-]+(?:\.[0-9A-Za-z-]+)*"#
private let semverRegex = try! NSRegularExpression(pattern: #"^[vV=]?\s*(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-("# + semverIdent + #"))?(?:\+("# + semverIdent + #"))?$"#)

public func parseSemver(_ text: String) -> Semver? {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let ns = t as NSString
    guard let m = semverRegex.firstMatch(in: t, range: NSRange(location: 0, length: ns.length)) else { return nil }
    guard let ma = Int64(ns.substring(with: m.range(at: 1))),
          let mi = Int64(ns.substring(with: m.range(at: 2))),
          let pa = Int64(ns.substring(with: m.range(at: 3))) else { return nil }
    let preStr = m.range(at: 4).location != NSNotFound ? ns.substring(with: m.range(at: 4)) : ""
    let build = m.range(at: 5).location != NSNotFound ? ns.substring(with: m.range(at: 5)) : ""
    let pre = preStr.isEmpty ? [] : preStr.split(separator: ".").map(String.init)
    for id in pre where id.count > 1 && id.hasPrefix("0") && id.allSatisfy({ $0.isNumber }) {
        return nil
    }
    return Semver(major: ma, minor: mi, patch: pa, pre: pre, build: build)
}

private func isNumericId(_ s: String) -> Bool {
    !s.isEmpty && s.allSatisfy({ $0.isNumber })
}

private func compareIdent(_ a: String, _ b: String) -> Int {
    let an = isNumericId(a)
    let bn = isNumericId(b)
    if an && bn {
        if a.count != b.count { return a.count < b.count ? -1 : 1 }
        if a == b { return 0 }
        return a < b ? -1 : 1
    }
    if an != bn { return an ? -1 : 1 }
    if a == b { return 0 }
    return a < b ? -1 : 1
}

private func comparePre(_ a: [String], _ b: [String]) -> Int {
    if a.isEmpty || b.isEmpty {
        let av = min(a.count, 1)
        let bv = min(b.count, 1)
        return bv - av
    }
    for i in 0..<min(a.count, b.count) {
        let c = compareIdent(a[i], b[i])
        if c != 0 { return c }
    }
    if a.count == b.count { return 0 }
    return a.count < b.count ? -1 : 1
}

public func explainCompare(_ a: Semver, _ b: Semver) -> (headline: String, why: String) {
    let sign: String
    if a < b { sign = "<" } else if a > b { sign = ">" } else { sign = "=" }
    let why: String
    if a.major != b.major {
        why = "Major \(a.major) \(sign) \(b.major)"
    } else if a.minor != b.minor {
        why = "Minor \(a.minor) \(sign) \(b.minor)"
    } else if a.patch != b.patch {
        why = "Patch \(a.patch) \(sign) \(b.patch)"
    } else if a.pre.isEmpty != b.pre.isEmpty {
        why = "A pre-release sorts before its release"
    } else if a != b {
        let firstDiff = (0..<a.pre.count).first { $0 >= b.pre.count || a.pre[$0] != b.pre[$0] } ?? a.pre.count
        if firstDiff >= a.pre.count || firstDiff >= b.pre.count {
            why = "The longer pre-release wins when the shared identifiers are equal"
        } else {
            let extra = isNumericId(a.pre[firstDiff]) != isNumericId(b.pre[firstDiff]) ? " (numbers sort before text)" : ""
            why = "Pre-release identifier \(firstDiff + 1): \(a.pre[firstDiff]) \(sign) \(b.pre[firstDiff])\(extra)"
        }
    } else if a.build != b.build {
        why = "Same precedence; build metadata is ignored"
    } else {
        why = "Identical"
    }
    return ("\(a) \(sign) \(b)", why)
}

public struct RangeComparator: Equatable, CustomStringConvertible, Sendable {
    public let op: String
    public let v: Semver

    public init(op: String, v: Semver) {
        self.op = op
        self.v = v
    }

    public func test(_ x: Semver) -> Bool {
        if op == ">" { return x > v }
        if op == ">=" { return x >= v }
        if op == "<" { return x < v }
        if op == "<=" { return x <= v }
        return x == v
    }

    public var description: String { "\(op)\(v)" }
}

private struct PartialVersion {
    let major: Int64?
    let minor: Int64?
    let patch: Int64?
    let pre: [String]

    var floor: Semver { Semver(major: major ?? 0, minor: minor ?? 0, patch: patch ?? 0, pre: pre) }
    var full: Bool { patch != nil }
}

private let partialRegex = try! NSRegularExpression(pattern: #"^[vV]?(\d+|[xX*])(?:\.(\d+|[xX*]))?(?:\.(\d+|[xX*]))?(?:-("# + semverIdent + #"))?(?:\+"# + semverIdent + #")?$"#)

private func parsePartial(_ s: String) throws -> PartialVersion {
    if s.isEmpty { return PartialVersion(major: nil, minor: nil, patch: nil, pre: []) }
    let ns = s as NSString
    guard let m = partialRegex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else {
        throw ToolError("Can't read \"\(s)\" as a version.")
    }
    func num(_ range: NSRange) throws -> Int64? {
        if range.location == NSNotFound { return nil }
        let g = ns.substring(with: range)
        guard let first = g.first, first.isNumber else { return nil }
        guard let v = Int64(g) else { throw ToolError("The number \(g) is too large.") }
        return v
    }
    let ma = try num(m.range(at: 1))
    let mi = ma != nil ? try num(m.range(at: 2)) : nil
    let pa = mi != nil ? try num(m.range(at: 3)) : nil
    let preStr = m.range(at: 4).location != NSNotFound ? ns.substring(with: m.range(at: 4)) : ""
    let pre = preStr.isEmpty ? [] : preStr.split(separator: ".").map(String.init)
    return PartialVersion(major: ma, minor: mi, patch: pa, pre: pre)
}

private func upperBound(_ major: Int64, _ minor: Int64 = 0, _ patch: Int64 = 0) -> RangeComparator {
    RangeComparator(op: "<", v: Semver(major: major, minor: minor, patch: patch, pre: ["0"]))
}

private func nextAfter(_ p: PartialVersion) -> RangeComparator {
    if p.minor == nil { return upperBound((p.major ?? 0) + 1) }
    return upperBound(p.major ?? 0, (p.minor ?? 0) + 1)
}

private let desugarOpRegex = try! NSRegularExpression(pattern: #"^(<=|>=|<|>|=|\^|~)?(.*)$"#)

private func desugar(_ token: String, cargo: Bool) throws -> [RangeComparator] {
    let ns = token as NSString
    guard let m = desugarOpRegex.firstMatch(in: token, range: NSRange(location: 0, length: ns.length)) else {
        throw ToolError("Can't read \"\(token)\" as a version.")
    }
    let rawOp = m.range(at: 1).location != NSNotFound ? ns.substring(with: m.range(at: 1)) : ""
    let rest = ns.substring(with: m.range(at: 2))
    let p = try parsePartial(rest)
    let hasWildcard = rest.contains(where: { $0 == "x" || $0 == "X" || $0 == "*" })
    let op = (rawOp.isEmpty && cargo && !hasWildcard && p.major != nil) ? "^" : rawOp
    guard let major = p.major else {
        if op == "<" || op == ">" {
            return [RangeComparator(op: "<", v: Semver(major: 0, minor: 0, patch: 0, pre: ["0"]))]
        }
        return [RangeComparator(op: ">=", v: Semver(major: 0, minor: 0, patch: 0))]
    }
    switch op {
    case "^":
        let up: RangeComparator
        if major > 0 || p.minor == nil {
            up = upperBound(major + 1)
        } else if (p.minor ?? 0) > 0 || p.patch == nil {
            up = upperBound(0, (p.minor ?? 0) + 1)
        } else {
            up = upperBound(0, 0, (p.patch ?? 0) + 1)
        }
        return [RangeComparator(op: ">=", v: p.floor), up]
    case "~":
        return [RangeComparator(op: ">=", v: p.floor), nextAfter(PartialVersion(major: p.major, minor: p.minor, patch: nil, pre: []))]
    case ">":
        if p.full { return [RangeComparator(op: ">", v: p.floor)] }
        let na = nextAfter(p)
        return [RangeComparator(op: ">=", v: Semver(major: na.v.major, minor: na.v.minor, patch: na.v.patch, pre: [], build: na.v.build))]
    case ">=":
        return [RangeComparator(op: ">=", v: p.floor)]
    case "<":
        if p.full { return [RangeComparator(op: "<", v: p.floor)] }
        let f = p.floor
        return [RangeComparator(op: "<", v: Semver(major: f.major, minor: f.minor, patch: f.patch, pre: ["0"]))]
    case "<=":
        if p.full { return [RangeComparator(op: "<=", v: p.floor)] }
        return [nextAfter(p)]
    default:
        if p.full { return [RangeComparator(op: "=", v: p.floor)] }
        return [RangeComparator(op: ">=", v: p.floor), nextAfter(p)]
    }
}

public func parseRange(_ text: String, cargo: Bool = false) throws -> [[RangeComparator]] {
    let sets = cargo ? [text] : text.components(separatedBy: "||")
    return try sets.map { set in
        var s = set.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.replacingOccurrences(of: #"(<=|>=|<|>|=|\^|~)\s+"#, with: "$1", options: .regularExpression)
        if cargo { s = s.replacingOccurrences(of: ",", with: " ") }
        let hyphenRegex = try NSRegularExpression(pattern: #"^(\S+)\s+-\s+(\S+)$"#)
        let ns = s as NSString
        if !cargo, let m = hyphenRegex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) {
            let lo = ns.substring(with: m.range(at: 1))
            let hi = ns.substring(with: m.range(at: 2))
            let h = try parsePartial(hi)
            var comps: [RangeComparator] = [RangeComparator(op: ">=", v: try parsePartial(lo).floor)]
            if h.major != nil {
                comps.append(h.full ? RangeComparator(op: "<=", v: h.floor) : nextAfter(h))
            }
            return comps
        }
        let tokens = s.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        let effective = tokens.isEmpty ? ["*"] : tokens
        return try effective.flatMap { try desugar($0, cargo: cargo) }
    }
}

public func rangeFailure(_ v: Semver, range: [[RangeComparator]]) -> String? {
    var best: String? = nil
    for set in range {
        let failed = set.first { !$0.test(v) }
        let preBlocked = failed == nil && !v.pre.isEmpty && !set.contains { !$0.v.pre.isEmpty && $0.v.major == v.major && $0.v.minor == v.minor && $0.v.patch == v.patch }
        if failed == nil && !preBlocked { return nil }
        if preBlocked {
            best = "Pre-release excluded: the range names no pre-release of \(v.major).\(v.minor).\(v.patch)"
        } else if best == nil, let f = failed {
            best = "Fails \(f)"
        }
    }
    return best ?? "Fails the range"
}

public struct RangeCheck: Equatable, Sendable {
    public let best: Semver?
    public let total: Int
    public let rows: [(String, String)]

    public static func == (lhs: RangeCheck, rhs: RangeCheck) -> Bool {
        lhs.best == rhs.best && lhs.total == rhs.total && lhs.rows.map { "\($0.0)=\($0.1)" } == rhs.rows.map { "\($0.0)=\($0.1)" }
    }
}

public func checkRange(_ list: String, range: [[RangeComparator]], maxRows: Int) -> RangeCheck {
    var rows: [(String, String)] = []
    var best: Semver? = nil
    var total = 0
    for line in list.components(separatedBy: .newlines).map({ $0.trimmingCharacters(in: .whitespaces) }) where !line.isEmpty {
        total += 1
        let version = parseSemver(line)
        let failure = version.flatMap { rangeFailure($0, range: range) }
        if let v = version, failure == nil, best == nil || v > best! {
            best = v
        }
        if rows.count < maxRows {
            let reason: String
            if version == nil {
                reason = "Not SemVer. Use MAJOR.MINOR.PATCH."
            } else {
                reason = failure ?? "Satisfies"
            }
            rows.append((line, reason))
        }
    }
    return RangeCheck(best: best, total: total, rows: rows)
}

public func sortVersions(_ lines: [String], descending: Bool = false) -> (valid: [Semver], invalid: [String]) {
    let trimmed = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    var valid: [Semver] = []
    var invalid: [String] = []
    for line in trimmed {
        if let v = parseSemver(line) {
            valid.append(v)
        } else {
            invalid.append(line)
        }
    }
    valid.sort()
    if descending { valid.reverse() }
    return (valid, invalid)
}

public struct SemverTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "semver",
        title: "Semver Compare",
        description: "Compare, sort and range-check versions",
        sfSymbol: "tag",
        category: .text,
        keywords: ["semver", "version", "compare", "sort", "range", "npm", "cargo"]
    )
    public init() {}
}
