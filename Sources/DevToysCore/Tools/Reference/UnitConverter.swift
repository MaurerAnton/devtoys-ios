// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct ConvUnit: Equatable, Sendable {
    public let symbol: String
    public let name: String
    public let factor: Decimal
    public let offset: Decimal

    public init(symbol: String, name: String, factor: Decimal, offset: Decimal = 0) {
        self.symbol = symbol
        self.name = name
        self.factor = factor
        self.offset = offset
    }
}

public struct QuantityGroup: Equatable, Sendable {
    public let name: String
    public let units: [ConvUnit]
    public let defaultUnit: String

    public init(name: String, units: [ConvUnit], defaultUnit: String) {
        self.name = name
        self.units = units
        self.defaultUnit = defaultUnit
    }
}

private let siPrefixes: [(String, String)] = [
    ("k", "Kilo"), ("M", "Mega"), ("G", "Giga"), ("T", "Tera"), ("P", "Peta"), ("E", "Exa")
]
private let iecPrefixes: [(String, String)] = [
    ("Ki", "Kibi"), ("Mi", "Mebi"), ("Gi", "Gibi"), ("Ti", "Tebi"), ("Pi", "Pebi"), ("Ei", "Exbi")
]

private func decimalPowInt(_ base: Decimal, _ exp: Int) -> Decimal {
    var result: Decimal = 1
    for _ in 0..<max(0, exp) { result *= base }
    return result
}

private func dec(_ s: String) -> Decimal {
    return Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")) ?? 0
}

private func capitalized(_ s: String) -> String {
    guard let first = s.first else { return s }
    return String(first).uppercased() + s.dropFirst()
}

private func withPrefixes(_ symbol: String, _ name: String, _ factor: Decimal, suffix: String = "", nameSuffix: String = "") -> [ConvUnit] {
    var out: [ConvUnit] = [
        ConvUnit(symbol: symbol + suffix, name: capitalized(name) + nameSuffix, factor: factor)
    ]
    for (i, (p, n)) in siPrefixes.enumerated() {
        out.append(ConvUnit(symbol: p + symbol + suffix, name: n + name + nameSuffix, factor: factor * decimalPowInt(1000, i + 1)))
    }
    for (i, (p, n)) in iecPrefixes.enumerated() {
        out.append(ConvUnit(symbol: p + symbol + suffix, name: n + name + nameSuffix, factor: factor * decimalPowInt(1024, i + 1)))
    }
    return out
}

public let conversionQuantities: [QuantityGroup] = [
    QuantityGroup(
        name: "Data size",
        units: withPrefixes("bit", "bits", dec("0.125")) + withPrefixes("B", "bytes", 1),
        defaultUnit: "MB"
    ),
    QuantityGroup(
        name: "Data rate",
        units: withPrefixes("bit", "bits", 1, suffix: "/s", nameSuffix: " per second")
            + withPrefixes("B", "bytes", 8, suffix: "/s", nameSuffix: " per second"),
        defaultUnit: "Mbit/s"
    ),
    QuantityGroup(
        name: "Time",
        units: [
            ConvUnit(symbol: "ns", name: "Nanoseconds", factor: dec("1e-9")),
            ConvUnit(symbol: "\u{00B5}s", name: "Microseconds", factor: dec("1e-6")),
            ConvUnit(symbol: "ms", name: "Milliseconds", factor: dec("0.001")),
            ConvUnit(symbol: "s", name: "Seconds", factor: 1),
            ConvUnit(symbol: "min", name: "Minutes", factor: 60),
            ConvUnit(symbol: "h", name: "Hours", factor: 3600),
            ConvUnit(symbol: "d", name: "Days", factor: 86400),
            ConvUnit(symbol: "wk", name: "Weeks", factor: 604800),
            ConvUnit(symbol: "yr", name: "Years (365.25 days)", factor: 31557600)
        ],
        defaultUnit: "s"
    ),
    QuantityGroup(
        name: "Temperature",
        units: [
            ConvUnit(symbol: "\u{00B0}C", name: "Celsius", factor: 1, offset: dec("273.15")),
            ConvUnit(symbol: "\u{00B0}F", name: "Fahrenheit", factor: dec("5") / dec("9"), offset: dec("459.67")),
            ConvUnit(symbol: "K", name: "Kelvin", factor: 1)
        ],
        defaultUnit: "\u{00B0}C"
    ),
    QuantityGroup(
        name: "Length",
        units: [
            ConvUnit(symbol: "nm", name: "Nanometers", factor: dec("1e-9")),
            ConvUnit(symbol: "\u{00B5}m", name: "Micrometers", factor: dec("1e-6")),
            ConvUnit(symbol: "mm", name: "Millimeters", factor: dec("0.001")),
            ConvUnit(symbol: "cm", name: "Centimeters", factor: dec("0.01")),
            ConvUnit(symbol: "m", name: "Meters", factor: 1),
            ConvUnit(symbol: "km", name: "Kilometers", factor: 1000),
            ConvUnit(symbol: "in", name: "Inches", factor: dec("0.0254")),
            ConvUnit(symbol: "ft", name: "Feet", factor: dec("0.3048")),
            ConvUnit(symbol: "yd", name: "Yards", factor: dec("0.9144")),
            ConvUnit(symbol: "mi", name: "Miles", factor: dec("1609.344")),
            ConvUnit(symbol: "nmi", name: "Nautical miles", factor: 1852)
        ],
        defaultUnit: "m"
    ),
    QuantityGroup(
        name: "Mass",
        units: [
            ConvUnit(symbol: "mg", name: "Milligrams", factor: dec("0.000001")),
            ConvUnit(symbol: "g", name: "Grams", factor: dec("0.001")),
            ConvUnit(symbol: "kg", name: "Kilograms", factor: 1),
            ConvUnit(symbol: "t", name: "Tonnes", factor: 1000),
            ConvUnit(symbol: "oz", name: "Ounces", factor: dec("0.028349523125")),
            ConvUnit(symbol: "lb", name: "Pounds", factor: dec("0.45359237")),
            ConvUnit(symbol: "st", name: "Stones", factor: dec("6.35029318"))
        ],
        defaultUnit: "kg"
    ),
    QuantityGroup(
        name: "Speed",
        units: [
            ConvUnit(symbol: "m/s", name: "Meters per second", factor: 1),
            ConvUnit(symbol: "km/h", name: "Kilometers per hour", factor: dec("1000") / dec("3600")),
            ConvUnit(symbol: "mph", name: "Miles per hour", factor: dec("0.44704")),
            ConvUnit(symbol: "kn", name: "Knots", factor: dec("1852") / dec("3600")),
            ConvUnit(symbol: "ft/s", name: "Feet per second", factor: dec("0.3048"))
        ],
        defaultUnit: "km/h"
    ),
    QuantityGroup(
        name: "Volume",
        units: [
            ConvUnit(symbol: "mL", name: "Milliliters", factor: dec("0.001")),
            ConvUnit(symbol: "L", name: "Liters", factor: 1),
            ConvUnit(symbol: "m\u{00B3}", name: "Cubic meters", factor: 1000),
            ConvUnit(symbol: "tsp", name: "Teaspoons (US)", factor: dec("0.00492892159375")),
            ConvUnit(symbol: "tbsp", name: "Tablespoons (US)", factor: dec("0.01478676478125")),
            ConvUnit(symbol: "fl oz", name: "Fluid ounces (US)", factor: dec("0.0295735295625")),
            ConvUnit(symbol: "cup", name: "Cups (US)", factor: dec("0.2365882365")),
            ConvUnit(symbol: "gal", name: "Gallons (US)", factor: dec("3.785411784")),
            ConvUnit(symbol: "imp gal", name: "Gallons (imperial)", factor: dec("4.54609"))
        ],
        defaultUnit: "L"
    ),
    QuantityGroup(
        name: "Area",
        units: [
            ConvUnit(symbol: "mm\u{00B2}", name: "Square millimeters", factor: dec("1e-6")),
            ConvUnit(symbol: "cm\u{00B2}", name: "Square centimeters", factor: dec("1e-4")),
            ConvUnit(symbol: "m\u{00B2}", name: "Square meters", factor: 1),
            ConvUnit(symbol: "ha", name: "Hectares", factor: 10000),
            ConvUnit(symbol: "km\u{00B2}", name: "Square kilometers", factor: dec("1e6")),
            ConvUnit(symbol: "ft\u{00B2}", name: "Square feet", factor: dec("0.09290304")),
            ConvUnit(symbol: "ac", name: "Acres", factor: dec("4046.8564224")),
            ConvUnit(symbol: "mi\u{00B2}", name: "Square miles", factor: dec("2589988.110336"))
        ],
        defaultUnit: "m\u{00B2}"
    ),
    QuantityGroup(
        name: "Pressure",
        units: [
            ConvUnit(symbol: "Pa", name: "Pascals", factor: 1),
            ConvUnit(symbol: "kPa", name: "Kilopascals", factor: 1000),
            ConvUnit(symbol: "bar", name: "Bars", factor: 100000),
            ConvUnit(symbol: "atm", name: "Atmospheres", factor: 101325),
            ConvUnit(symbol: "psi", name: "Pounds per square inch", factor: dec("6894.757293168")),
            ConvUnit(symbol: "mmHg", name: "Millimeters of mercury", factor: dec("133.322387415"))
        ],
        defaultUnit: "bar"
    ),
    QuantityGroup(
        name: "Energy",
        units: [
            ConvUnit(symbol: "J", name: "Joules", factor: 1),
            ConvUnit(symbol: "kJ", name: "Kilojoules", factor: 1000),
            ConvUnit(symbol: "cal", name: "Calories", factor: dec("4.184")),
            ConvUnit(symbol: "kcal", name: "Kilocalories", factor: 4184),
            ConvUnit(symbol: "Wh", name: "Watt-hours", factor: 3600),
            ConvUnit(symbol: "kWh", name: "Kilowatt-hours", factor: 3600000),
            ConvUnit(symbol: "eV", name: "Electronvolts", factor: dec("1.602176634e-19"))
        ],
        defaultUnit: "kJ"
    )
]

public func convertUnit(value: Decimal, from: ConvUnit, to: ConvUnit) -> Decimal {
    let base = (value + from.offset) * from.factor
    return base / to.factor - to.offset
}

public func formatQuantity(_ value: Decimal) -> String {
    // Round to 12 significant digits like MathContext(12) + stripTrailingZeros
    if value == 0 { return "0" }
    var v = value
    var rounded = Decimal()
    NSDecimalRound(&rounded, &v, 12, .plain)
    // Determine magnitude
    let dbl = NSDecimalNumber(decimal: rounded).doubleValue
    if !dbl.isFinite || dbl == 0 { return "0" }
    let absDbl = abs(dbl)
    // Avoid scientific notation issues by checking range like Java BigDecimal
    if absDbl >= 1e-7 && absDbl < 1e16 {
        // Format up to 12 significant digits
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.numberStyle = .decimal
        formatter.usesGroupingSeparator = false
        formatter.maximumSignificantDigits = 12
        formatter.maximumFractionDigits = 20
        formatter.minimumFractionDigits = 0
        if let s = formatter.string(from: NSDecimalNumber(decimal: rounded)) {
            return s
        }
    }
    let sci = String(format: "%.11e", absDbl)
    // Trim trailing zeros in mantissa and leading zeros in exponent
    let parts = sci.split(separator: "e")
    if parts.count == 2 {
        var mantissa = String(parts[0])
        while mantissa.hasSuffix("0") { mantissa.removeLast() }
        if mantissa.hasSuffix(".") { mantissa.removeLast() }
        let exp = Int(parts[1]) ?? 0
        let prefix = rounded < 0 ? "-" : ""
        return "\(prefix)\(mantissa)e\(exp)"
    }
    return sci
}

private let numberPattern = "^[+-]?([0-9]+\\.?[0-9]*|\\.[0-9]+)(e[+-]?[0-9]+)?$"
private let groupedPattern = "^[+-]?[0-9]{1,3}(,[0-9]{2,3})*,[0-9]{3}$"
private let oneGroupPattern = "^[+-]?[1-9][0-9]{0,2}[.,][0-9]{3}$"
private let maxExponent = 400

private func withoutGrouping(_ text: String, decimal: Character) -> String? {
    var s = ""
    for ch in text {
        if ch.isWhitespace || ch == "_" || ch == "\u{00A0}" || ch == "\u{2009}" || ch == "\u{202F}" { continue }
        if ch == "\u{2212}" { s.append("-") } else { s.append(ch) }
    }
    let endIdx = s.firstIndex(where: { $0 == "e" || $0 == "E" }) ?? s.endIndex
    let number = String(s[..<endIdx])
    let suffix = String(s[endIdx...])
    guard let last = number.lastIndex(where: { $0 == "." || $0 == "," }) else { return s }
    let mark = number[last]
    let other: Character = (mark == ".") ? "," : "."
    let grouped: String
    let markCount = number.filter { $0 == mark }.count
    if markCount > 1 {
        if number.contains(other) { return nil }
        grouped = number
    } else if number.contains(other) {
        grouped = String(number[..<last])
    } else if mark == "," && decimal == "." && number.range(of: oneGroupPattern, options: .regularExpression) != nil {
        grouped = number
    } else {
        return number.replacingOccurrences(of: ",", with: ".") + suffix
    }
    let normalized = grouped.replacingOccurrences(of: ".", with: ",")
    guard normalized.range(of: groupedPattern, options: .regularExpression) != nil else { return nil }
    let fraction = String(number.dropFirst(grouped.count)).replacingOccurrences(of: ",", with: ".")
    let plainInt = grouped.filter { $0 != "." && $0 != "," }
    return plainInt + fraction + suffix
}

public enum QuantityParseError: Error, LocalizedError, Equatable {
    case outOfRange
    public var errorDescription: String? { "Out of range" }
}

public func parseQuantity(_ text: String, decimal: Character = ".") throws -> Decimal? {
    guard let cleaned = withoutGrouping(text, decimal: decimal),
          cleaned.range(of: numberPattern, options: .regularExpression) != nil else {
        return nil
    }
    // Check exponent range before converting
    if let eIdx = cleaned.firstIndex(where: { $0 == "e" || $0 == "E" }) {
        let expStr = String(cleaned[cleaned.index(after: eIdx)...])
        if let expVal = Int(expStr), abs(expVal) > maxExponent {
            throw QuantityParseError.outOfRange
        }
    }
    guard let v = Decimal(string: cleaned, locale: Locale(identifier: "en_US_POSIX")) else {
        throw QuantityParseError.outOfRange
    }
    if v == 0 { return 0 }
    if cleaned.count > 420 {
        throw QuantityParseError.outOfRange
    }
    return v
}

public func hasAmbiguousSeparator(_ text: String, decimal: Character = ".") -> Bool {
    var s = ""
    for ch in text {
        if ch.isWhitespace || ch == "_" || ch == "\u{00A0}" || ch == "\u{2009}" || ch == "\u{202F}" { continue }
        s.append(ch)
    }
    let lower = s.lowercased()
    let beforeE = String(lower.split(separator: "e", maxSplits: 1).first ?? "")
    let seps = beforeE.filter { $0 == "." || $0 == "," }
    if seps.count > 1 { return true }
    if seps.count == 1 && seps.first != decimal && beforeE.range(of: oneGroupPattern, options: .regularExpression) != nil {
        return true
    }
    return false
}

private let isoDurationPattern = "^[+-]?P(?=.*[0-9])[0-9YMWDTHS.,+-]*$"
private let isoWeeksPattern = "^([+-]?)P([+-]?[0-9]+(?:[.,][0-9]+)?)W$"

public enum IsoDurationError: Error, LocalizedError, Equatable {
    case yearsOrMonths
    public var errorDescription: String? {
        "Years and months have no fixed length. Use days, hours, minutes or seconds."
    }
}

public func parseIsoDuration(_ text: String) throws -> Decimal? {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    guard s.range(of: isoDurationPattern, options: .regularExpression) != nil else { return nil }
    if let rx = try? NSRegularExpression(pattern: isoWeeksPattern),
       let m = rx.firstMatch(in: s, range: NSRange(location: 0, length: (s as NSString).length)) {
        let ns = s as NSString
        let sign = ns.substring(with: m.range(at: 1))
        let numStr = ns.substring(with: m.range(at: 2)).replacingOccurrences(of: ",", with: ".")
        if let v = Decimal(string: numStr, locale: Locale(identifier: "en_US_POSIX")) {
            let seconds = v * Decimal(604_800)
            return sign == "-" ? -seconds : seconds
        }
    }
    let beforeT = s.split(separator: "T", maxSplits: 1).first.map(String.init) ?? s
    if beforeT.contains("Y") || beforeT.contains("M") {
        throw IsoDurationError.yearsOrMonths
    }
    // Parse weeks/days/hours/minutes/seconds components
    let chars = Array(s)
    var idx = 0
    var negative = false
    if idx < chars.count && (chars[idx] == "-" || chars[idx] == "+") {
        negative = chars[idx] == "-"
        idx += 1
    }
    guard idx < chars.count && chars[idx] == "P" else { return nil }
    idx += 1
    var inTime = false
    var totalSeconds: Decimal = 0
    var currentNum = ""
    while idx < chars.count {
        let c = chars[idx]
        if c == "T" {
            inTime = true
            idx += 1
            continue
        }
        if c.isNumber || c == "." || c == "," || c == "+" || c == "-" {
            currentNum.append(c == "," ? "." : c)
            idx += 1
            continue
        }
        guard let val = Decimal(string: currentNum, locale: Locale(identifier: "en_US_POSIX")) else {
            return nil
        }
        currentNum = ""
        switch c {
        case "W": totalSeconds += val * Decimal(604_800)
        case "D": totalSeconds += val * Decimal(86400)
        case "H": totalSeconds += val * Decimal(3600)
        case "S": totalSeconds += val
        default: return nil
        }
        idx += 1
    }
    return negative ? -totalSeconds : totalSeconds
}

public func isoDuration(seconds: Decimal) -> String? {
    let dbl = NSDecimalNumber(decimal: seconds).doubleValue
    guard dbl.isFinite, abs(dbl) < 9e18 else { return nil }
    let totalWhole = Int64(floor(dbl))
    let frac = dbl - floor(dbl)
    let nanos = Int64((frac * 1_000_000_000.0).rounded())
    var sec = totalWhole
    var extraNanos = nanos
    if extraNanos >= 1_000_000_000 {
        sec += 1
        extraNanos -= 1_000_000_000
    }
    var sign = ""
    if sec < 0 {
        sign = "-"
        sec = -sec
        if extraNanos != 0 {
            sec -= 1
            extraNanos = 1_000_000_000 - extraNanos
        }
    }
    let days = sec / 86400
    let remAfterDays = sec % 86400
    let hours = remAfterDays / 3600
    let remAfterHours = remAfterDays % 3600
    let minutes = remAfterHours / 60
    let secs = remAfterHours % 60

    var out = sign + "PT"
    var added = false
    if days > 0 {
        var h = days * 24 + hours
        let s = Int(secs)
        let fracStr = extraNanos > 0 ? "." + String(format: "%09d", extraNanos).replacingOccurrences(of: "0+$", with: "", options: .regularExpression) : ""
        if h > 0 || minutes > 0 || s > 0 || !fracStr.isEmpty {
            out = sign + "PT" + "\(h)H" + (minutes > 0 ? "\(minutes)M" : "") + (s > 0 || !fracStr.isEmpty ? "\(s)\(fracStr)S" : "")
        } else {
            out = sign + "P\(days)D"
        }
        return out
    }
    if hours > 0 { out += "\(hours)H"; added = true }
    if minutes > 0 { out += "\(minutes)M"; added = true }
    let fracStr = extraNanos > 0 ? "." + String(format: "%09d", extraNanos).replacingOccurrences(of: "0+$", with: "", options: .regularExpression) : ""
    if secs > 0 || !fracStr.isEmpty || !added {
        if secs > 0 || !fracStr.isEmpty {
            out += "\(secs)\(fracStr)S"
        }
    }
    return out
}

public func toggleSignText(_ text: String) -> String {
    let trimmed = text.drop(while: { $0 == " " || $0 == "\t" })
    if trimmed.hasPrefix("-") || trimmed.hasPrefix("\u{2212}") {
        return String(trimmed.dropFirst())
    }
    if trimmed.hasPrefix("+") {
        return "-" + trimmed.dropFirst()
    }
    return "-" + trimmed
}

public final class UnitConverterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "unit-converter",
        title: "Unit Converter",
        description: "Convert data size, time, temperature and more",
        sfSymbol: "ruler",
        category: .converters,
        keywords: ["unit", "convert", "bytes", "mib", "temperature", "celsius", "length", "mass", "speed", "duration", "bandwidth"]
    )
    public init() {}
}
