// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let passwordUpper = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
public let passwordLower = "abcdefghijklmnopqrstuvwxyz"
public let passwordDigits = "0123456789"
public let passwordSymbols = "!@#$%^&*()_+-=[]{}|;:,.<>?"
public let passwordLookalikes = "0O1lI|"
public let effWordlistResourceName = "eff_large_wordlist"

public func passwordSets(
    upper: Bool,
    lower: Bool,
    digits: Bool,
    symbols: String?,
    noLookalikes: Bool
) -> [String] {
    var fixed: [String] = []
    if upper { fixed.append(passwordUpper) }
    if lower { fixed.append(passwordLower) }
    if digits { fixed.append(passwordDigits) }

    var extra = ""
    var seen = Set<Character>()
    for ch in symbols ?? "" {
        if ch.isWhitespace || ch.unicodeScalars.contains(where: { $0.value > 0xFFFF }) { continue }
        if fixed.contains(where: { $0.contains(ch) }) { continue }
        if seen.insert(ch).inserted {
            extra.append(ch)
        }
    }
    var all = fixed
    if !extra.isEmpty { all.append(extra) }

    let lookalikeSet = Set(passwordLookalikes)
    return all.map { s in
        noLookalikes ? String(s.filter { !lookalikeSet.contains($0) }) : s
    }.filter { !$0.isEmpty }
}

private func shuffleArray<T>(_ arr: inout [T], rng: inout SystemRandomNumberGenerator) {
    guard arr.count > 1 else { return }
    for i in stride(from: arr.count - 1, through: 1, by: -1) {
        let j = Int(rng.next() % UInt64(i + 1))
        arr.swapAt(i, j)
    }
}

public func generatePassword(
    length: Int,
    sets: [String],
    rng: inout SystemRandomNumberGenerator,
    minEach: Int = 1,
    noRepeat: Bool = false
) -> String? {
    let nonEmpty = sets.filter { !$0.isEmpty }
    guard !nonEmpty.isEmpty else { return nil }
    var pool = Array(Set(nonEmpty.joined()))
    pool.sort()
    let len = max(length, nonEmpty.count * minEach)
    if noRepeat && len > pool.count { return nil }
    var result: [Character] = []
    result.reserveCapacity(len)

    func take(from source: [Character]) -> Character? {
        guard !source.isEmpty else { return nil }
        let c = source[Int(rng.next() % UInt64(source.count))]
        if noRepeat {
            pool.removeAll { $0 == c }
        }
        return c
    }

    for s in nonEmpty {
        let available: [Character]
        if noRepeat {
            let poolSet = Set(pool)
            available = s.filter { poolSet.contains($0) }
        } else {
            available = Array(s)
        }
        for _ in 0..<minEach {
            guard let ch = take(from: available) else { return nil }
            result.append(ch)
        }
    }
    while result.count < len {
        guard let ch = take(from: pool) else { return nil }
        result.append(ch)
    }
    shuffleArray(&result, rng: &rng)
    return String(result)
}

public func entropyBits(symbols: Int, poolSize: Int) -> Double {
    guard poolSize >= 2 else { return 0.0 }
    return Double(symbols) * log2(Double(poolSize))
}

private func logAdd(_ a: Double, _ b: Double) -> Double {
    let high = max(a, b)
    if high == -Double.infinity { return high }
    return high + log1p(exp(min(a, b) - high))
}

public func passwordBits(length: Int, sets: [String], minEach: Int = 1, noRepeat: Bool = false) -> Double {
    let nonEmpty = sets.filter { !$0.isEmpty }
    guard !nonEmpty.isEmpty else { return 0.0 }
    let n = max(length, nonEmpty.count * minEach)
    let maxLen = max(n, nonEmpty.map { $0.count }.max() ?? 0)
    var lnFact = [Double](repeating: 0.0, count: maxLen + 1)
    for i in 1...maxLen {
        lnFact[i] = lnFact[i - 1] + log(Double(i))
    }
    var ways = [Double](repeating: -Double.infinity, count: n + 1)
    ways[0] = 0.0
    for set in nonEmpty {
        var next = [Double](repeating: -Double.infinity, count: n + 1)
        let upperK = noRepeat ? min(n, set.count) : n
        guard minEach <= upperK else { ways = next; continue }
        for k in minEach...upperK {
            let picks = noRepeat
                ? lnFact[set.count] - lnFact[set.count - k]
                : Double(k) * log(Double(set.count))
            let add = picks - lnFact[k]
            if k <= n {
                for i in 0...(n - k) {
                    if ways[i] != -Double.infinity {
                        next[i + k] = logAdd(next[i + k], ways[i] + add)
                    }
                }
            }
        }
        ways = next
    }
    let bits = (ways[n] + lnFact[n]) / log(2.0)
    return max(0.0, bits)
}

public func strengthLabel(_ bits: Double) -> String {
    if bits < 40 { return "Weak" }
    if bits < 60 { return "Fair" }
    if bits < 80 { return "Strong" }
    return "Very strong"
}

public func crackTime(_ bits: Double) -> String {
    let seconds = pow(2.0, bits - 1.0) / 1e10
    if seconds < 1 { return "less than a second" }
    if seconds >= 31_557_600.0 * 1e6 { return "more than a million years" }
    let units: [(String, Double)] = [
        ("seconds", 1.0),
        ("minutes", 60.0),
        ("hours", 3600.0),
        ("days", 86400.0),
        ("years", 31_557_600.0)
    ]
    let chosen = units.last(where: { seconds >= $0.1 }) ?? ("seconds", 1.0)
    let value = seconds / chosen.1
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.maximumFractionDigits = 0
    f.locale = Locale(identifier: "en_US_POSIX")
    let formatted = f.string(from: NSNumber(value: value)) ?? "\(Int64(value))"
    return "about \(formatted) \(chosen.0)"
}

public func parseWordlist(_ lines: [String]) -> [String] {
    lines.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty && !$0.hasPrefix("#") }
}

public func loadEffWordlist() -> [String] {
    if let url = Bundle.main.url(forResource: effWordlistResourceName, withExtension: "txt"),
       let content = try? String(contentsOf: url, encoding: .utf8) {
        let words = parseWordlist(content.components(separatedBy: .newlines))
        if !words.isEmpty { return words }
    }
    // Also check bundle private accessors across static library frameworks
    for bundle in Bundle.allBundles {
        if let url = bundle.url(forResource: effWordlistResourceName, withExtension: "txt"),
           let content = try? String(contentsOf: url, encoding: .utf8) {
            let words = parseWordlist(content.components(separatedBy: .newlines))
            if !words.isEmpty { return words }
        }
    }
    return fallbackWordlist
}

public let fallbackWordlist: [String] = loremWords

public func generatePassphrase(
    words: [String],
    count: Int,
    separator: String,
    capitalize: Bool,
    addDigit: Bool,
    rng: inout SystemRandomNumberGenerator
) -> String {
    guard !words.isEmpty, count > 0 else { return "" }
    var picked: [String] = (0..<count).map { _ in
        let w = words[Int(rng.next() % UInt64(words.count))]
        if capitalize {
            return w.prefix(1).uppercased() + w.dropFirst()
        }
        return w
    }
    if addDigit {
        let idx = Int(rng.next() % UInt64(count))
        let digit = Int(rng.next() % 10)
        picked[idx] += String(digit)
    }
    return picked.joined(separator: separator)
}

public func passphraseChunks(_ passphrase: String, separator: String) -> [String] {
    guard !separator.isEmpty else { return [passphrase] }
    let parts = passphrase.components(separatedBy: separator)
    guard parts.count > 1 else { return parts }
    return parts.enumerated().map { idx, w in
        idx < parts.count - 1 ? w + separator : w
    }
}

public func passphraseBits(listSize: Int, count: Int, addDigit: Bool) -> Double {
    entropyBits(symbols: count, poolSize: listSize) + (addDigit ? log2(10.0 * Double(count)) : 0.0)
}

public func isTrivialPin(_ pin: String) -> Bool {
    let chars = Array(pin)
    guard chars.count >= 2, let d0 = chars[0].wholeNumberValue, let d1 = chars[1].wholeNumberValue else {
        return false
    }
    let step = (d1 - d0 + 10) % 10
    guard step == 0 || step == 1 || step == 9 else { return false }
    for i in 1..<chars.count {
        guard let a = chars[i - 1].wholeNumberValue, let b = chars[i].wholeNumberValue else { return false }
        if (b - a + 10) % 10 != step { return false }
    }
    return true
}

public func generatePin(length: Int, rejectTrivial: Bool, rng: inout SystemRandomNumberGenerator) -> String {
    while true {
        var pin = ""
        pin.reserveCapacity(length)
        for _ in 0..<max(1, length) {
            pin.append(Character(String(Int(rng.next() % 10))))
        }
        if !rejectTrivial || !isTrivialPin(pin) {
            return pin
        }
    }
}

public final class PasswordGeneratorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "password-gen",
        title: "Password Generator",
        description: "Passwords, passphrases and PINs",
        sfSymbol: "lock.rectangle",
        category: .generators,
        keywords: ["password", "generator", "passphrase", "diceware", "pin", "entropy"]
    )
    public init() {}
}
