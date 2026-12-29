// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

/// Arbitrary-precision signed integer using base 10^9 limbs (little-endian).
public struct BigInt: Equatable, Comparable, Hashable, CustomStringConvertible, Sendable {
    public var negative: Bool
    /// Little-endian limbs in base 1_000_000_000 (0..999_999_999). Zero is represented by `[0]` with negative == false.
    public var limbs: [UInt32]

    public static let zero = BigInt(0)
    public static let one = BigInt(1)
    private static let base: UInt64 = 1_000_000_000

    public init(_ value: Int) {
        if value < 0 {
            self.negative = true
            self.limbs = BigInt.limbsFromUInt64(UInt64(value.magnitude))
        } else {
            self.negative = false
            self.limbs = BigInt.limbsFromUInt64(UInt64(value))
        }
        normalize()
    }

    public init(_ value: Int64) {
        if value < 0 {
            self.negative = true
            self.limbs = BigInt.limbsFromUInt64(UInt64(bitPattern: ~value) &+ 1)
        } else {
            self.negative = false
            self.limbs = BigInt.limbsFromUInt64(UInt64(value))
        }
        normalize()
    }

    public init(_ value: UInt64) {
        self.negative = false
        self.limbs = BigInt.limbsFromUInt64(value)
        normalize()
    }

    public init(positiveBytes: [UInt8]) {
        self = BigInt.fromBytes(positiveBytes, signed: false)
    }

    public init(negative: Bool, limbs: [UInt32]) {
        self.negative = negative
        self.limbs = limbs.isEmpty ? [0] : limbs
        normalize()
    }

    private static func limbsFromUInt64(_ v: UInt64) -> [UInt32] {
        if v == 0 { return [0] }
        var out: [UInt32] = []
        var x = v
        while x > 0 {
            out.append(UInt32(x % base))
            x /= base
        }
        return out
    }

    private mutating func normalize() {
        while limbs.count > 1 && limbs.last == 0 {
            limbs.removeLast()
        }
        if limbs.isEmpty { limbs = [0] }
        if limbs.count == 1 && limbs[0] == 0 { negative = false }
    }

    public var isZero: Bool { limbs.count == 1 && limbs[0] == 0 }
    public var isNegative: Bool { negative && !isZero }
    public var signum: Int { isZero ? 0 : (negative ? -1 : 1) }

    public var description: String {
        let sign = isNegative ? "-" : ""
        var s = "\(limbs.last ?? 0)"
        if limbs.count > 1 {
            for i in stride(from: limbs.count - 2, through: 0, by: -1) {
                let part = "\(limbs[i])"
                s += String(repeating: "0", count: 9 - part.count) + part
            }
        }
        return sign + s
    }

    public init?(_ text: String, radix: Int = 10) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, (2...36).contains(radix) else { return nil }
        var s = trimmed
        var neg = false
        if s.hasPrefix("-") {
            neg = true
            s.removeFirst()
        } else if s.hasPrefix("+") {
            s.removeFirst()
        }
        if s.isEmpty { return nil }
        var acc = BigInt.zero
        let baseBI = BigInt(radix)
        for ch in s {
            guard let d = ch.radixDigitValue, d < radix else { return nil }
            acc = acc * baseBI + BigInt(d)
        }
        if neg { acc.negative = !acc.isZero }
        self = acc
    }

    public static func < (lhs: BigInt, rhs: BigInt) -> Bool {
        if lhs.negative != rhs.negative {
            return lhs.negative
        }
        let cmp = lhs.compareMagnitude(rhs)
        return lhs.negative ? (cmp > 0) : (cmp < 0)
    }

    private func compareMagnitude(_ other: BigInt) -> Int {
        if limbs.count != other.limbs.count {
            return limbs.count < other.limbs.count ? -1 : 1
        }
        for i in stride(from: limbs.count - 1, through: 0, by: -1) {
            if limbs[i] != other.limbs[i] {
                return limbs[i] < other.limbs[i] ? -1 : 1
            }
        }
        return 0
    }

    public static prefix func - (v: BigInt) -> BigInt {
        var r = v
        if !r.isZero { r.negative = !r.negative }
        return r
    }

    public static func + (lhs: BigInt, rhs: BigInt) -> BigInt {
        if lhs.negative == rhs.negative {
            return BigInt(negative: lhs.negative, limbs: addMagnitudes(lhs.limbs, rhs.limbs))
        }
        let cmp = lhs.compareMagnitude(rhs)
        if cmp == 0 { return .zero }
        if cmp > 0 {
            return BigInt(negative: lhs.negative, limbs: subMagnitudes(lhs.limbs, rhs.limbs))
        } else {
            return BigInt(negative: rhs.negative, limbs: subMagnitudes(rhs.limbs, lhs.limbs))
        }
    }

    public static func - (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs + (-rhs)
    }

    public static func * (lhs: BigInt, rhs: BigInt) -> BigInt {
        if lhs.isZero || rhs.isZero { return .zero }
        var out = [UInt32](repeating: 0, count: lhs.limbs.count + rhs.limbs.count)
        for i in 0..<lhs.limbs.count {
            var carry: UInt64 = 0
            let a = UInt64(lhs.limbs[i])
            for j in 0..<rhs.limbs.count {
                let prod = a * UInt64(rhs.limbs[j]) + UInt64(out[i + j]) + carry
                out[i + j] = UInt32(prod % base)
                carry = prod / base
            }
            if carry > 0 {
                out[i + rhs.limbs.count] &+= UInt32(carry)
            }
        }
        return BigInt(negative: lhs.negative != rhs.negative, limbs: out)
    }

    /// Truncating division and remainder (sign of quotient matches dividend, remainder matches dividend).
    public func quotientAndRemainder(dividingBy divisor: BigInt) -> (quotient: BigInt, remainder: BigInt) {
        precondition(!divisor.isZero, "Division by zero")
        if self.isZero { return (.zero, .zero) }
        if self.abs < divisor.abs {
            return (.zero, self)
        }
        let magQ = BigInt.divMagnitudes(self.limbs, divisor.limbs)
        let q = BigInt(negative: self.negative != divisor.negative, limbs: magQ.quotient)
        let r = BigInt(negative: self.negative, limbs: magQ.remainder)
        return (q, r)
    }

    public static func / (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs.quotientAndRemainder(dividingBy: rhs).quotient
    }

    public static func % (lhs: BigInt, rhs: BigInt) -> BigInt {
        lhs.quotientAndRemainder(dividingBy: rhs).remainder
    }

    public var abs: BigInt {
        var r = self
        r.negative = false
        return r
    }

    private static func addMagnitudes(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        let n = max(a.count, b.count)
        var out = [UInt32](repeating: 0, count: n + 1)
        var carry: UInt64 = 0
        for i in 0..<n {
            let av = i < a.count ? UInt64(a[i]) : 0
            let bv = i < b.count ? UInt64(b[i]) : 0
            let sum = av + bv + carry
            out[i] = UInt32(sum % base)
            carry = sum / base
        }
        out[n] = UInt32(carry)
        return out
    }

    /// Requires a >= b.
    private static func subMagnitudes(_ a: [UInt32], _ b: [UInt32]) -> [UInt32] {
        var out = [UInt32](repeating: 0, count: a.count)
        var borrow: Int64 = 0
        for i in 0..<a.count {
            let av = Int64(a[i])
            let bv = i < b.count ? Int64(b[i]) : 0
            var diff = av - bv - borrow
            if diff < 0 {
                diff += Int64(base)
                borrow = 1
            } else {
                borrow = 0
            }
            out[i] = UInt32(diff)
        }
        return out
    }

    private static func divMagnitudes(_ a: [UInt32], _ b: [UInt32]) -> (quotient: [UInt32], remainder: [UInt32]) {
        if b.count == 1 {
            let d = UInt64(b[0])
            var q = [UInt32](repeating: 0, count: a.count)
            var rem: UInt64 = 0
            for i in stride(from: a.count - 1, through: 0, by: -1) {
                let cur = rem * base + UInt64(a[i])
                q[i] = UInt32(cur / d)
                rem = cur % d
            }
            return (q, [UInt32(rem)])
        }
        // Knuth / long binary-search per limb in base 10^9
        var q = [UInt32](repeating: 0, count: a.count)
        var rem = BigInt(negative: false, limbs: [0])
        let divisor = BigInt(negative: false, limbs: b)
        for i in stride(from: a.count - 1, through: 0, by: -1) {
            rem = rem * BigInt(1_000_000_000) + BigInt(a[i])
            var lo: UInt64 = 0
            var hi: UInt64 = 999_999_999
            while lo < hi {
                let mid = (lo + hi + 1) / 2
                let prod = divisor * BigInt(mid)
                if prod <= rem {
                    lo = mid
                } else {
                    hi = mid - 1
                }
            }
            q[i] = UInt32(lo)
            if lo > 0 {
                rem = rem - divisor * BigInt(lo)
            }
        }
        return (q, rem.limbs)
    }

    public static func pow(_ base: BigInt, _ exp: Int) -> BigInt {
        if exp <= 0 { return .one }
        var result = BigInt.one
        var b = base
        var e = exp
        while e > 0 {
            if (e & 1) == 1 { result = result * b }
            e >>= 1
            if e > 0 { b = b * b }
        }
        return result
    }

    public func power(_ exp: Int) -> BigInt {
        BigInt.pow(self, exp)
    }

    public static func shiftLeft(_ value: BigInt, by bits: Int) -> BigInt {
        if bits == 0 { return value }
        if bits > 0 {
            return value * BigInt.pow(BigInt(2), bits)
        } else {
            return BigInt.shiftRight(value, by: -bits)
        }
    }

    public static func shiftRight(_ value: BigInt, by bits: Int) -> BigInt {
        if bits == 0 { return value }
        if bits < 0 { return shiftLeft(value, by: -bits) }
        let two = BigInt(2)
        var cur = value.abs
        var b = bits
        // Fast path: shift by base-9e9 limbs (30 bits is not aligned; shift 29 bits = 2^29 <= base, or divide by 2^bits)
        if b >= 60 {
            let chunkBits = 30
            let factor = BigInt(1 << 30)
            while b >= chunkBits {
                cur = cur.quotientAndRemainder(dividingBy: factor).quotient
                b -= chunkBits
            }
        }
        if b > 0 {
            let factor = BigInt(1 << b)
            cur = cur.quotientAndRemainder(dividingBy: factor).quotient
        }
        if value.negative && cur != .zero {
            // Arithmetic right shift / floor division for negative numbers
            let check = cur * BigInt.shiftLeft(.one, by: bits)
            if check != value {
                cur = cur + .one
            }
            return -cur
        }
        return cur
    }

    // MARK: - Bitwise operations (two's complement semantics for negative numbers, arbitrary width)

    public var bitLength: Int {
        bitLengthExact()
    }

    public func bitLengthExact() -> Int {
        if isZero { return 0 }
        let a = self.abs
        var lo = 0
        var hi = (a.limbs.count + 1) * 30
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if (BigInt.one << mid) <= a {
                lo = mid
            } else {
                hi = mid - 1
            }
        }
        return lo
    }

    public static func << (lhs: BigInt, rhs: Int) -> BigInt {
        shiftLeft(lhs, by: rhs)
    }

    public static func >> (lhs: BigInt, rhs: Int) -> BigInt {
        shiftRight(lhs, by: rhs)
    }

    /// Two's complement bit extraction at `index` for arbitrary bit width.
    public func bit(index: Int, width: Int) -> Bool {
        guard index >= 0 && index < width else { return false }
        let a = self.and(mask: width)
        let divisor = BigInt.one << (index + 1)
        let (_, r) = a.quotientAndRemainder(dividingBy: divisor)
        return r >= (BigInt.one << index)
    }

    public func and(mask width: Int) -> BigInt {
        let m = (BigInt.one << width) - BigInt.one
        if !negative {
            return self % (BigInt.one << width)
        }
        let pos = (BigInt.one << width) - (abs % (BigInt.one << width))
        return pos % (BigInt.one << width)
    }

    private func toUInt32Words() -> [UInt32] {
        var v = self.abs
        if v.isZero { return [0] }
        var words: [UInt32] = []
        let baseWord = BigInt(UInt64(1) << 32)
        while !v.isZero {
            let (q, r) = v.quotientAndRemainder(dividingBy: baseWord)
            words.append(UInt32(truncatingIfNeeded: r.limbs[0]))
            v = q
        }
        return words
    }

    private static func fromUInt32Words(_ words: [UInt32], negative: Bool) -> BigInt {
        var acc = BigInt.zero
        let baseWord = BigInt(UInt64(1) << 32)
        for w in words.reversed() {
            acc = acc * baseWord + BigInt(Int(w))
        }
        if negative && !acc.isZero {
            acc.negative = true
        }
        return acc
    }

    private static func twosComplementWords(_ v: BigInt, width: Int) -> [UInt32] {
        var res = [UInt32](repeating: 0, count: width)
        let mag = v.toUInt32Words()
        for i in 0..<min(width, mag.count) {
            res[i] = mag[i]
        }
        if v.isNegative {
            for i in 0..<width { res[i] = ~res[i] }
            var carry: UInt64 = 1
            for i in 0..<width {
                let sum = UInt64(res[i]) + carry
                res[i] = UInt32(truncatingIfNeeded: sum)
                carry = sum >> 32
                if carry == 0 { break }
            }
        }
        return res
    }

    private static func fromTwosComplementWords(_ words: [UInt32], width: Int) -> BigInt {
        let isNeg = (words[width - 1] & 0x8000_0000) != 0
        if !isNeg {
            return fromUInt32Words(words, negative: false)
        }
        var mag = [UInt32](repeating: 0, count: width)
        for i in 0..<width { mag[i] = ~words[i] }
        var carry: UInt64 = 1
        for i in 0..<width {
            let sum = UInt64(mag[i]) + carry
            mag[i] = UInt32(truncatingIfNeeded: sum)
            carry = sum >> 32
            if carry == 0 { break }
        }
        return fromUInt32Words(mag, negative: true)
    }

    private func bitwiseOp(_ other: BigInt, _ op: (UInt32, UInt32) -> UInt32) -> BigInt {
        let wa = abs.toUInt32Words().count
        let wb = other.abs.toUInt32Words().count
        let width = max(wa, wb) + 2
        let a = BigInt.twosComplementWords(self, width: width)
        let b = BigInt.twosComplementWords(other, width: width)
        var res = [UInt32](repeating: 0, count: width)
        for i in 0..<width {
            res[i] = op(a[i], b[i])
        }
        return BigInt.fromTwosComplementWords(res, width: width)
    }

    public func bitwiseAnd(_ other: BigInt) -> BigInt {
        bitwiseOp(other) { $0 & $1 }
    }

    public func bitwiseOr(_ other: BigInt) -> BigInt {
        bitwiseOp(other) { $0 | $1 }
    }

    public func bitwiseXor(_ other: BigInt) -> BigInt {
        bitwiseOp(other) { $0 ^ $1 }
    }

    public func bitwiseNot() -> BigInt {
        -self - .one
    }

    public static func | (lhs: BigInt, rhs: BigInt) -> BigInt { lhs.bitwiseOr(rhs) }
    public static func & (lhs: BigInt, rhs: BigInt) -> BigInt { lhs.bitwiseAnd(rhs) }
    public static func ^ (lhs: BigInt, rhs: BigInt) -> BigInt { lhs.bitwiseXor(rhs) }
    public static prefix func ~ (v: BigInt) -> BigInt { v.bitwiseNot() }

    public func toInt64() -> Int64? {
        Int64(self.description)
    }

    public func toInt() -> Int {
        Int(self.description) ?? (negative ? Int.min : Int.max)
    }

    public func toDouble() -> Double {
        Double(self.description) ?? (negative ? -Double.infinity : Double.infinity)
    }

    public func toString(radix: Int, uppercase: Bool = false) -> String {
        let digits = Array("0123456789abcdefghijklmnopqrstuvwxyz")
        let upperDigits = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ")
        let table = uppercase ? upperDigits : digits
        if isZero { return "0" }
        var v = self.abs
        let baseBI = BigInt(radix)
        var chars: [Character] = []
        while !v.isZero {
            let (q, r) = v.quotientAndRemainder(dividingBy: baseBI)
            let remInt = Int(r.limbs[0])
            chars.append(table[remInt])
            v = q
        }
        if negative { chars.append("-") }
        return String(chars.reversed())
    }

    public static func fromBytes(_ bytes: [UInt8], signed: Bool = false) -> BigInt {
        if bytes.isEmpty { return .zero }
        var v = BigInt.zero
        for b in bytes {
            v = (v << 8) + BigInt(Int(b))
        }
        if signed && (bytes[0] & 0x80) != 0 {
            v = v - (BigInt.one << (bytes.count * 8))
        }
        return v
    }

    public func magnitudeBytes() -> [UInt8] {
        let a = self.abs
        if a.isZero { return [0] }
        var v = a
        var bytes: [UInt8] = []
        let mask = BigInt(255)
        while !v.isZero {
            let (q, r) = v.quotientAndRemainder(dividingBy: BigInt(256))
            bytes.append(UInt8(r.limbs[0] & 0xFF))
            v = q
        }
        return bytes.reversed()
    }

    public func signedTwosComplementBytes() -> [UInt8] {
        if isZero { return [0] }
        if !negative {
            var mag = magnitudeBytes()
            if (mag[0] & 0x80) != 0 {
                mag.insert(0, at: 0)
            }
            return mag
        }
        let bitLen = abs.bitLengthExact()
        let byteLen = bitLen / 8 + 1
        let mod = BigInt.one << (byteLen * 8)
        let tc = mod + self
        var bytes = tc.magnitudeBytes()
        while bytes.count < byteLen { bytes.insert(0, at: 0) }
        return bytes
    }

    /// Fixed-width unsigned big-endian bytes of length `size`.
    public func toFixedBytes(size: Int) -> [UInt8] {
        var bytes = abs.magnitudeBytes()
        if bytes.count > size {
            bytes = Array(bytes.suffix(size))
        }
        if bytes.count < size {
            bytes = [UInt8](repeating: 0, count: size - bytes.count) + bytes
        }
        return bytes
    }
}

extension Character {
    public var radixDigitValue: Int? {
        guard let scalar = unicodeScalars.first, unicodeScalars.count == 1 else { return nil }
        let v = scalar.value
        if v >= 48 && v <= 57 { return Int(v - 48) }
        if v >= 97 && v <= 122 { return Int(v - 87) }
        if v >= 65 && v <= 90 { return Int(v - 55) }
        return nil
    }
}
