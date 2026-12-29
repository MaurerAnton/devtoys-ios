// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public func parseBig(_ s: String, radix: Int) -> BigInt? {
    var t = String(s.filter { !$0.isWhitespace && $0 != "_" })
    let negative = t.hasPrefix("-")
    if negative { t.removeFirst() }
    if radix == 16 {
        if t.hasPrefix("0x") || t.hasPrefix("0X") { t.removeFirst(2) }
    } else if radix == 2 {
        if t.hasPrefix("0b") || t.hasPrefix("0B") { t.removeFirst(2) }
    } else if radix == 8 {
        if t.hasPrefix("0o") || t.hasPrefix("0O") { t.removeFirst(2) }
    }
    if t.isEmpty || t.count > 4096 || t.hasPrefix("-") || t.hasPrefix("+") { return nil }
    guard let v = BigInt(t, radix: radix) else { return nil }
    return negative ? -v : v
}

public func toWidth(_ v: BigInt, bits: Int) -> BigInt? {
    let limit = BigInt.one << bits
    let minVal = -(BigInt.one << (bits - 1))
    if v >= limit || v < minVal { return nil }
    return v.and(mask: bits)
}

public func signedOf(_ pattern: BigInt, bits: Int) -> BigInt {
    let half = BigInt.one << (bits - 1)
    if pattern >= half {
        return pattern - (BigInt.one << bits)
    }
    return pattern
}

private let radixPrefixes: [Int: String] = [16: "0x", 2: "0b", 8: "0o"]

public func formatRadix(_ v: BigInt, radix: Int, group: Bool = false, prefix: Bool = false, padTo: Int = 0) -> String {
    var digits = v.abs.toString(radix: radix, uppercase: radix == 16)
    if digits.count < padTo {
        digits = String(repeating: "0", count: padTo - digits.count) + digits
    }
    if group {
        let size = (radix == 10 || radix == 8) ? 3 : 4
        var revDigits = Array(digits.reversed())
        var parts: [String] = []
        var idx = 0
        while idx < revDigits.count {
            let end = min(idx + size, revDigits.count)
            parts.append(String(revDigits[idx..<end]))
            idx = end
        }
        digits = parts.joined(separator: "_")
        digits = String(digits.reversed())
        revDigits.removeAll()
    }
    let p = prefix ? (radixPrefixes[radix] ?? "") : ""
    let sign = v.signum < 0 ? "-" : ""
    return sign + p + digits
}

public func byteOrder(_ pattern: BigInt, bits: Int, littleEndian: Bool) -> String {
    var hex = pattern.toString(radix: 16, uppercase: true)
    let target = bits / 4
    if hex.count < target {
        hex = String(repeating: "0", count: target - hex.count) + hex
    }
    let chars = Array(hex)
    var bytes: [String] = []
    var i = 0
    while i + 1 < chars.count {
        bytes.append(String(chars[i...i+1]))
        i += 2
    }
    if littleEndian { bytes.reverse() }
    return bytes.joined(separator: " ")
}

public struct NumberBaseConverterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "base-converter",
        title: "Number Base Converter",
        description: "Convert numbers between bin, oct, dec and hex",
        sfSymbol: "number.square",
        category: .converters,
        keywords: ["base", "converter", "binary", "hex", "two's complement", "signed", "endian", "radix"]
    )
    public init() {}
}
