// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum MathEvalError: Error, LocalizedError, Equatable {
    case message(String)
    public var errorDescription: String? {
        switch self {
        case .message(let msg): return msg
        }
    }
}

public struct MathEvalResult: Equatable, Sendable {
    public let value: Double
    public let exact: Bool
    public let valueDecimal: Decimal

    public init(value: Double, exact: Bool = true, valueDecimal: Decimal? = nil) {
        self.value = value
        self.exact = exact
        self.valueDecimal = valueDecimal ?? Decimal(value)
    }
}

private let maxExpressionChars = 10_000
private let maxIntDigits = 1200
private let maxMagnitude = 100_000.0

private func formatDoubleResult(_ v: Double, exact: Bool) -> String {
    if exact && abs(v) < 1e100 && v == v.rounded() && abs(v) <= 9e15 {
        return String(Int64(v))
    }
    if v == 0 { return "0" }
    if !v.isFinite { return "Infinity" }
    let absV = abs(v)
    if absV >= 1e-9 && absV < 1e20 {
        var s = String(format: "%.20g", v)
        if s.contains("e") || s.contains("E") {
            // BigDecimal style plain
            let f = NumberFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.numberStyle = .decimal
            f.usesGroupingSeparator = false
            f.maximumSignificantDigits = exact ? 20 : 15
            f.maximumFractionDigits = 30
            if let plain = f.string(from: NSNumber(value: v)) {
                s = plain
            }
        }
        if s.contains(".") && !s.contains("e") && !s.contains("E") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s
    }
    let sci = String(format: exact ? "%.19E" : "%.14E", v)
    let parts = sci.split(separator: "E")
    if parts.count == 2 {
        var m = String(parts[0])
        while m.hasSuffix("0") { m.removeLast() }
        if m.hasSuffix(".") { m.removeLast() }
        let exp = Int(parts[1]) ?? 0
        return "\(m)E\(exp)"
    }
    return sci
}

public func formatMathResult(_ result: MathEvalResult) -> String {
    formatDoubleResult(result.value, exact: result.exact)
}

public func evaluateExpression(_ text: String) throws -> MathEvalResult {
    guard text.count <= maxExpressionChars else {
        throw MathEvalError.message("The expression is too long. The limit is \(maxExpressionChars) characters.")
    }
    var parser = MathExprParser(text: text)
    let v = try parser.parseOr()
    parser.skipWs()
    guard parser.pos >= parser.chars.count else {
        throw parser.unexpectedError()
    }
    return v
}

private struct MathExprParser {
    let chars: [Character]
    var pos = 0
    let original: String

    init(text: String) {
        self.original = text
        self.chars = Array(text)
    }

    mutating func skipWs() {
        while pos < chars.count && chars[pos].isWhitespace { pos += 1 }
    }

    mutating func eat(_ token: String) -> Bool {
        skipWs()
        let tok = Array(token.lowercased())
        // Avoid matching "<<" when eating "<"
        if token == "<" && pos + 1 < chars.count && chars[pos] == "<" && chars[pos + 1] == "<" {
            return false
        }
        if token == ">" && pos + 1 < chars.count && chars[pos] == ">" && chars[pos + 1] == ">" {
            return false
        }
        // Bitwise | must not match ||
        if token == "|" && pos + 1 < chars.count && chars[pos] == "|" && chars[pos + 1] == "|" {
            return false
        }
        guard pos + tok.count <= chars.count else { return false }
        for i in 0..<tok.count {
            if chars[pos + i].lowercased().first != tok[i] {
                return false
            }
        }
        let end = pos + tok.count
        if let last = token.last, last.isLetter, end < chars.count, chars[end].isLetter || chars[end].isNumber {
            return false
        }
        pos = end
        return true
    }

    func unexpectedError() -> MathEvalError {
        var p = pos
        while p < chars.count && chars[p].isWhitespace { p += 1 }
        if p >= chars.count {
            return .message("The expression ends too early. Add the missing number or closing parenthesis.")
        }
        return .message("Unexpected \"\(chars[p])\" at position \(p + 1). Check for a missing operator or parenthesis.")
    }

    func keep(_ v: Double) throws -> MathEvalResult {
        if v == 0 { return MathEvalResult(value: 0, exact: true) }
        if !v.isFinite { throw MathEvalError.message("Result is too large or too small.") }
        let absV = abs(v)
        if absV > 1e100_000 {
            throw MathEvalError.message("A number here is too large or too small. The limit is 1e100000.")
        }
        if absV < 1e-100_000 && v != 0 {
            throw MathEvalError.message("A number here is too large or too small. The limit is 1e100000.")
        }
        let whole = v == v.rounded() && absV < 1e100
        return MathEvalResult(value: v, exact: whole)
    }

    func intValue(_ r: MathEvalResult, op: String) throws -> BigInt {
        guard r.exact && abs(r.value) < 1e300 else {
            throw MathEvalError.message("\"\(op)\" needs whole numbers, but got \(formatMathResult(r)). Wrap it in round().")
        }
        // Convert via formatted string to preserve exactness
        let str = formatDoubleResult(r.value, exact: true)
        guard let bi = BigInt(str) else {
            throw MathEvalError.message("\"\(op)\" needs whole numbers, but got \(formatMathResult(r)). Wrap it in round().")
        }
        return bi
    }

    mutating func parseOr() throws -> MathEvalResult {
        var v = try parseXor()
        while eat("|") {
            let a = try intValue(v, op: "|")
            let b = try intValue(try parseXor(), op: "|")
            v = MathEvalResult(value: (a | b).toDouble(), exact: true)
        }
        return v
    }

    mutating func parseXor() throws -> MathEvalResult {
        var v = try parseAnd()
        while eat("xor") {
            let a = try intValue(v, op: "xor")
            let b = try intValue(try parseAnd(), op: "xor")
            v = MathEvalResult(value: (a ^ b).toDouble(), exact: true)
        }
        return v
    }

    mutating func parseAnd() throws -> MathEvalResult {
        var v = try parseShift()
        while eat("&") {
            let a = try intValue(v, op: "&")
            let b = try intValue(try parseShift(), op: "&")
            v = MathEvalResult(value: (a & b).toDouble(), exact: true)
        }
        return v
    }

    mutating func parseShift() throws -> MathEvalResult {
        var v = try parseAdd()
        while true {
            let left: Bool
            if eat("<<") { left = true }
            else if eat(">>") { left = false }
            else { return v }
            let n = try intValue(try parseAdd(), op: "shift")
            let amt = n.toInt()
            if abs(n.toDouble()) > 4096 {
                throw MathEvalError.message("Shift amounts above 4096 are not supported.")
            }
            let a = try intValue(v, op: "shift")
            let res = left ? (a << amt) : (a >> amt)
            v = MathEvalResult(value: res.toDouble(), exact: true)
        }
    }

    mutating func parseAdd() throws -> MathEvalResult {
        var v = try parseMul()
        while true {
            if eat("+") {
                let r = try parseMul()
                v = try keep(v.value + r.value)
            } else if eat("-") {
                let r = try parseMul()
                v = try keep(v.value - r.value)
            } else {
                return v
            }
        }
    }

    mutating func parseMul() throws -> MathEvalResult {
        var v = try parseUnary()
        while true {
            if eat("*") {
                let r = try parseUnary()
                v = try keep(v.value * r.value)
            } else if eat("/") {
                let r = try parseUnary()
                if r.value == 0 {
                    throw MathEvalError.message("Division by zero. Change the divisor to a non-zero value.")
                }
                v = try keep(v.value / r.value)
            } else if eat("%") {
                let r = try parseUnary()
                if r.value == 0 {
                    throw MathEvalError.message("Division by zero. Change the divisor to a non-zero value.")
                }
                v = try keep(v.value.truncatingRemainder(dividingBy: r.value))
            } else {
                return v
            }
        }
    }

    mutating func parseUnary() throws -> MathEvalResult {
        if eat("-") {
            let r = try parseUnary()
            return MathEvalResult(value: -r.value, exact: r.exact)
        }
        if eat("+") {
            return try parseUnary()
        }
        if eat("~") {
            let bi = try intValue(try parseUnary(), op: "~")
            return MathEvalResult(value: (~bi).toDouble(), exact: true)
        }
        return try parsePower()
    }

    mutating func parsePower() throws -> MathEvalResult {
        let base = try parsePrimary()
        if !eat("^") { return base }
        let exp = try parseUnary()
        return try power(base, exp)
    }

    mutating func power(_ base: MathEvalResult, _ exp: MathEvalResult) throws -> MathEvalResult {
        if base.value == 0 && exp.value < 0 {
            throw MathEvalError.message("Division by zero. Change the divisor to a non-zero value.")
        }
        if exp.exact && exp.value == exp.value.rounded() && abs(exp.value) <= 9999 {
            let n = Int(exp.value)
            if n == 0 { return MathEvalResult(value: 1, exact: true) }
            if base.value == base.value.rounded() && base.exact && abs(base.value) < 1e50 && abs(n) <= 1000 {
                guard let bInt = BigInt(formatDoubleResult(base.value, exact: true)) else {
                    let r = pow(base.value, Double(n))
                    return try keep(r)
                }
                let absN = abs(n)
                // Avoid giant loops
                if bInt.bitLength * absN <= 4000 {
                    var p = BigInt.one
                    for _ in 0..<absN { p = p * bInt }
                    if n < 0 {
                        let d = p.toDouble()
                        if d == 0 { throw MathEvalError.message("Division by zero. Change the divisor to a non-zero value.") }
                        return try keep(1.0 / d)
                    }
                    return MathEvalResult(value: p.toDouble(), exact: true)
                }
            }
            let r = pow(base.value, Double(n))
            if !r.isFinite {
                throw MathEvalError.message("\(formatMathResult(base)) ^ \(formatMathResult(exp)) is undefined or too large.")
            }
            return try keep(r)
        }
        let r = pow(base.value, exp.value)
        if r.isNaN || r.isInfinite {
            throw MathEvalError.message("\(formatMathResult(base)) ^ \(formatMathResult(exp)) is undefined or too large.")
        }
        return try keep(r)
    }

    mutating func parsePrimary() throws -> MathEvalResult {
        skipWs()
        if eat("(") {
            let v = try parseOr()
            if !eat(")") {
                throw MathEvalError.message("A \"(\" is never closed. Add the missing \")\".")
            }
            return v
        }
        if pos < chars.count && (chars[pos].isNumber || chars[pos] == ".") {
            return try parseNumber()
        }
        if pos < chars.count && chars[pos].isLetter {
            let start = pos
            while pos < chars.count && (chars[pos].isLetter || chars[pos].isNumber) { pos += 1 }
            let name = String(chars[start..<pos]).lowercased()
            if !eat("(") {
                switch name {
                case "pi": return try keep(Double.pi)
                case "e": return try keep(M_E)
                default: throw MathEvalError.message("Unknown name \"\(name)\". Use pi, e or a function such as sqrt(2).")
                }
            }
            var args: [MathEvalResult] = [try parseOr()]
            while eat(",") {
                args.append(try parseOr())
            }
            if !eat(")") {
                throw MathEvalError.message("The call to \(name)( is never closed. Add the missing \")\".")
            }
            return try call(name, args)
        }
        throw unexpectedError()
    }

    mutating func parseNumber() throws -> MathEvalResult {
        var radix = 10
        if chars[pos] == "0" && pos + 1 < chars.count {
            switch chars[pos + 1].lowercased() {
            case "x": radix = 16
            case "b": radix = 2
            case "o": radix = 8
            default: break
            }
        }
        if radix != 10 {
            pos += 2
            let start = pos
            while pos < chars.count && (chars[pos].isLetter || chars[pos].isNumber || chars[pos] == "_") { pos += 1 }
            let digits = String(chars[start..<pos]).replacingOccurrences(of: "_", with: "")
            guard let bi = BigInt(digits, radix: radix) else {
                let raw = String(chars[(start - 2)..<pos])
                throw MathEvalError.message("\"\(raw)\" is not a valid base-\(radix) number.")
            }
            return try keep(bi.toDouble())
        }
        let start = pos
        while pos < chars.count && (chars[pos].isNumber || chars[pos] == "." || chars[pos] == "_") { pos += 1 }
        if pos < chars.count && chars[pos].lowercased() == "e" {
            let mark = pos
            pos += 1
            if pos < chars.count && (chars[pos] == "+" || chars[pos] == "-") { pos += 1 }
            if pos < chars.count && chars[pos].isNumber {
                while pos < chars.count && chars[pos].isNumber { pos += 1 }
            } else {
                pos = mark
            }
        }
        let raw = String(chars[start..<pos])
        let cleaned = raw.replacingOccurrences(of: "_", with: "")
        guard let d = Double(cleaned) else {
            throw MathEvalError.message("\"\(raw)\" is not a valid number.")
        }
        return try keep(d)
    }

    func call(_ name: String, _ args: [MathEvalResult]) throws -> MathEvalResult {
        func checkArity(_ n: Int) throws {
            guard args.count == n else {
                let word = n == 1 ? "argument" : "arguments"
                throw MathEvalError.message("\(name) takes \(n) \(word), not \(args.count).")
            }
        }
        func unary(_ f: (Double) -> Double) throws -> MathEvalResult {
            try checkArity(1)
            let r = f(args[0].value)
            guard !r.isNaN && !r.isInfinite else {
                throw MathEvalError.message("\(name)(\(formatMathResult(args[0]))) is undefined. Check the argument's range.")
            }
            return try keep(r)
        }
        func whole(_ mode: FloatingPointRoundingRule) throws -> MathEvalResult {
            try checkArity(1)
            let x = args[0]
            let rounded = x.value.rounded(mode)
            return MathEvalResult(value: rounded, exact: true)
        }

        switch name {
        case "sqrt":
            try checkArity(1)
            guard args[0].value >= 0 else {
                throw MathEvalError.message("sqrt(\(formatMathResult(args[0]))) is undefined. Check the argument's range.")
            }
            let r = sqrt(args[0].value)
            // Check exact perfect square integer
            if args[0].exact && args[0].value == args[0].value.rounded() && args[0].value >= 0 && args[0].value < 9e15 {
                let ri = Int64(r)
                if ri * ri == Int64(args[0].value) {
                    return MathEvalResult(value: Double(ri), exact: true)
                }
            }
            return try keep(r)
        case "cbrt":
            try checkArity(1)
            let r = cbrt(args[0].value)
            if args[0].exact && args[0].value == args[0].value.rounded() && abs(args[0].value) < 9e15 {
                let ri = Int64(r)
                if ri * ri * ri == Int64(args[0].value) {
                    return MathEvalResult(value: Double(ri), exact: true)
                }
            }
            return try keep(r)
        case "ln":
            try checkArity(1)
            guard args[0].value > 0 else {
                throw MathEvalError.message("ln(\(formatMathResult(args[0]))) is undefined. Check the argument's range.")
            }
            return try keep(log(args[0].value))
        case "log", "log10":
            try checkArity(1)
            guard args[0].value > 0 else {
                throw MathEvalError.message("\(name)(\(formatMathResult(args[0]))) is undefined. Check the argument's range.")
            }
            return try keep(log10(args[0].value))
        case "log2":
            try checkArity(1)
            guard args[0].value > 0 else {
                throw MathEvalError.message("log2(\(formatMathResult(args[0]))) is undefined. Check the argument's range.")
            }
            let x = args[0].value
            let r = log(x) / log(2.0)
            let nearest = r.rounded()
            if pow(2.0, nearest) == x {
                return MathEvalResult(value: nearest, exact: true)
            }
            return try keep(r)
        case "exp":
            return try unary(exp)
        case "sin":
            return try unary(sin)
        case "cos":
            return try unary(cos)
        case "tan":
            return try unary(tan)
        case "asin":
            return try unary(asin)
        case "acos":
            return try unary(acos)
        case "atan":
            return try unary(atan)
        case "abs":
            try checkArity(1)
            return MathEvalResult(value: abs(args[0].value), exact: args[0].exact)
        case "floor":
            return try whole(.down)
        case "ceil":
            return try whole(.up)
        case "round":
            return try whole(.toNearestOrAwayFromZero)
        case "min":
            guard !args.isEmpty else { throw MathEvalError.message("min needs at least 1 argument.") }
            return args.min(by: { $0.value < $1.value }) ?? args[0]
        case "max":
            guard !args.isEmpty else { throw MathEvalError.message("max needs at least 1 argument.") }
            return args.max(by: { $0.value < $1.value }) ?? args[0]
        default:
            throw MathEvalError.message("Unknown function \"\(name)\". Try sqrt, ln, log, log2, sin, abs, round, min or max.")
        }
    }
}

public func mathRadixRows(_ v: Double) -> [(String, String)] {
    guard v.isFinite, v == v.rounded(), abs(v) < 1e300 else { return [] }
    let s = formatDoubleResult(v, exact: true)
    guard let bi = BigInt(s) else { return [] }
    if bi < .zero && bi.bitLength < 64 {
        let u = UInt64(bitPattern: Int64(clamping: bi.toInt()))
        let hex = String(u, radix: 16, uppercase: true)
        let bin = String(u, radix: 2)
        let oct = String(u, radix: 8)
        return [
            ("Hex (64-bit)", "0x" + hex),
            ("Binary (64-bit)", "0b" + bin),
            ("Octal (64-bit)", "0o" + oct)
        ]
    }
    let sign = bi < .zero ? "-" : ""
    let a = bi.abs
    return [
        ("Hex", sign + "0x" + a.toString(radix: 16, uppercase: true)),
        ("Binary", sign + "0b" + a.toString(radix: 2)),
        ("Octal", sign + "0o" + a.toString(radix: 8))
    ]
}

public func mathResultRows(_ r: MathEvalResult) -> [(String, String)] {
    let base: [(String, String)] = [("Decimal", formatMathResult(r))]
    if r.exact {
        return base + mathRadixRows(r.value)
    }
    return base
}

public final class MathEvaluatorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "math-evaluator",
        title: "Math Evaluator",
        description: "Evaluate math with hex, binary and bitwise ops",
        sfSymbol: "plus.forwardslash.minus",
        category: .converters,
        keywords: ["math", "calculator", "expression", "programmer", "hex", "binary", "bitwise", "evaluate"]
    )
    public init() {}
}
