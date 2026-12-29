// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum Epoch: String, CaseIterable, Sendable {
    case unixS = "UNIX_S"
    case unixMs = "UNIX_MS"
    case unixUs = "UNIX_US"
    case unixNs = "UNIX_NS"
    case dotNet = "DOTNET"
    case fileTime = "FILETIME"
    case webKit = "WEBKIT"
    case cocoa = "COCOA"
    case hfs = "HFS"
    case gps = "GPS"
    case excel1900 = "EXCEL_1900"
    case excel1904 = "EXCEL_1904"
    case dos = "DOS"

    public var label: String {
        switch self {
        case .unixS: return "Unix seconds"
        case .unixMs: return "Unix milliseconds"
        case .unixUs: return "Unix microseconds"
        case .unixNs: return "Unix nanoseconds"
        case .dotNet: return ".NET ticks"
        case .fileTime: return "Windows FILETIME / LDAP"
        case .webKit: return "WebKit / Chrome"
        case .cocoa: return "Cocoa / Core Data"
        case .hfs: return "HFS+"
        case .gps: return "GPS (18 s leap offset)"
        case .excel1900: return "Excel serial, 1900"
        case .excel1904: return "Excel serial, 1904"
        case .dos: return "FAT / DOS packed"
        }
    }

    public var origin: Int64 {
        switch self {
        case .dotNet: return -62_135_596_800
        case .fileTime, .webKit: return -11_644_473_600
        case .cocoa: return 978_307_200
        case .hfs: return -2_082_844_800
        case .gps: return 315_964_800 - 18
        default: return 0
        }
    }

    public var unit: Double {
        switch self {
        case .unixMs: return 1e-3
        case .unixUs: return 1e-6
        case .unixNs: return 1e-9
        case .dotNet, .fileTime: return 1e-7
        case .webKit: return 1e-6
        default: return 1.0
        }
    }
}

private let daySeconds: Int64 = 86_400
private let gregorianOffsetTicks: Int64 = 621_355_968_000_000_000

public func decimalOf(_ s: String) throws -> Decimal {
    if s.count > 60 { throw ToolError("Number too long") }
    guard let d = Decimal(string: s, locale: Locale(identifier: "en_US_POSIX")) else {
        throw ToolError("Not a decimal number")
    }
    return d
}

private func utcCalendar() -> Calendar {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = TimeZone(secondsFromGMT: 0)!
    return cal
}

public func fromEpoch(_ epoch: Epoch, text: String, timeZone: TimeZone) -> Date? {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "_", with: "")
    if trimmed.isEmpty { return nil }
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone

    switch epoch {
    case .dos:
        let v: UInt64?
        if trimmed.lowercased().hasPrefix("0x") {
            v = UInt64(trimmed.dropFirst(2), radix: 16)
        } else {
            v = UInt64(trimmed)
        }
        guard let val = v, val <= 0xFFFFFFFF else { return nil }
        let date = Int((val >> 16) & 0xFFFF)
        let time = Int(val & 0xFFFF)
        let year = 1980 + ((date >> 9) & 0x7F)
        let month = (date >> 5) & 0x0F
        let day = date & 0x1F
        let hour = (time >> 11) & 0x1F
        let minute = (time >> 5) & 0x3F
        let second = (time & 0x1F) * 2
        var comps = DateComponents()
        comps.year = year
        comps.month = month
        comps.day = day
        comps.hour = hour
        comps.minute = minute
        comps.second = second
        return cal.date(from: comps)
    case .excel1900, .excel1904:
        guard let rawDays = Decimal(string: trimmed, locale: Locale(identifier: "en_US_POSIX")) else { return nil }
        let days = epoch == .excel1900 && rawDays < Decimal(61) ? rawDays + 1 : rawDays
        let totalSeconds = NSDecimalNumber(decimal: days * Decimal(daySeconds)).doubleValue
        let baseYear = epoch == .excel1900 ? 1899 : 1904
        let baseMonth = epoch == .excel1900 ? 12 : 1
        let baseDay = epoch == .excel1900 ? 30 : 1
        var comps = DateComponents()
        comps.year = baseYear; comps.month = baseMonth; comps.day = baseDay
        guard let baseDate = cal.date(from: comps) else { return nil }
        return baseDate.addingTimeInterval(totalSeconds)
    default:
        guard let num = Double(trimmed) else { return nil }
        let secSinceEpoch = Double(epoch.origin) + num * epoch.unit
        guard secSinceEpoch >= -62_135_596_800 && secSinceEpoch <= 253_402_300_800 else { return nil }
        return Date(timeIntervalSince1970: secSinceEpoch)
    }
}

public func toEpoch(_ epoch: Epoch, date: Date, timeZone: TimeZone) throws -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    switch epoch {
    case .dos:
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        guard let y = comps.year, let mo = comps.month, let d = comps.day, let h = comps.hour, let mi = comps.minute, let s = comps.second else {
            throw ToolError("Out of range")
        }
        guard (1980...2107).contains(y) else { throw ToolError("DOS date out of range (1980-2107)") }
        let datePart = ((y - 1980) << 9) | (mo << 5) | d
        let timePart = (h << 11) | (mi << 5) | (s / 2)
        let packed = (UInt32(datePart) << 16) | UInt32(timePart)
        return String(format: "0x%08X", packed)
    case .excel1900, .excel1904:
        let baseYear = epoch == .excel1900 ? 1899 : 1904
        let baseMonth = epoch == .excel1900 ? 12 : 1
        let baseDay = epoch == .excel1900 ? 30 : 1
        var comps = DateComponents()
        comps.year = baseYear; comps.month = baseMonth; comps.day = baseDay
        guard let base = cal.date(from: comps) else { throw ToolError("Out of range") }
        var days = date.timeIntervalSince(base) / Double(daySeconds)
        if epoch == .excel1900 && days < 61.0 { days -= 1.0 }
        if days < 0 { throw ToolError("Date before Excel epoch") }
        let rounded = (days * 1e8).rounded() / 1e8
        var s = String(format: "%.8f", rounded)
        while s.contains(".") && (s.hasSuffix("0") || s.hasSuffix(".")) {
            s.removeLast()
        }
        return s
    default:
        let unix = date.timeIntervalSince1970 - Double(epoch.origin)
        let v = unix / epoch.unit
        if epoch.unit < 1.0 {
            return String(Int64(v.rounded(.down)))
        }
        if v == v.rounded() {
            return String(Int64(v))
        }
        var s = String(format: "%.7f", v)
        while s.hasSuffix("0") || s.hasSuffix(".") { s.removeLast() }
        return s
    }
}

public func parseIsoDurationCalendar(_ text: String) -> (years: Int, months: Int, days: Int, hours: Int, minutes: Int, seconds: Double)? {
    var s = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    guard !s.isEmpty else { return nil }
    var sign = 1.0
    if s.hasPrefix("-") { sign = -1; s.removeFirst() }
    else if s.hasPrefix("+") { s.removeFirst() }
    guard s.hasPrefix("P") && s.count > 1 else { return nil }
    s.removeFirst()
    let parts = s.split(separator: "T", maxSplits: 1, omittingEmptySubsequences: false)
    let datePart = String(parts[0])
    let timePart = parts.count > 1 ? String(parts[1]) : ""
    if parts.count > 1 && timePart.isEmpty { return nil }

    func parseSegment(_ seg: String, allowed: String) -> [Character: Double]? {
        var out: [Character: Double] = [:]
        var numStr = ""
        for ch in seg {
            if ch.isNumber || ch == "." || (ch == "-" && numStr.isEmpty) || (ch == "+" && numStr.isEmpty) {
                numStr.append(ch)
            } else if allowed.contains(ch) {
                guard let v = Double(numStr) else { return nil }
                out[ch] = v
                numStr = ""
            } else {
                return nil
            }
        }
        if !numStr.isEmpty { return nil }
        return out
    }

    var years = 0, months = 0, days = 0, hours = 0, minutes = 0
    var seconds = 0.0
    if !datePart.isEmpty {
        if datePart.contains("W") {
            // P2W
            let wStr = datePart.replacingOccurrences(of: "W", with: "")
            guard let w = Double(wStr) else { return nil }
            days = Int(w * 7)
        } else {
            guard let d = parseSegment(datePart, allowed: "YMD") else { return nil }
            years = Int(d["Y"] ?? 0)
            months = Int(d["M"] ?? 0)
            days = Int(d["D"] ?? 0)
        }
    }
    if !timePart.isEmpty {
        guard let t = parseSegment(timePart, allowed: "HMS") else { return nil }
        hours = Int(t["H"] ?? 0)
        minutes = Int(t["M"] ?? 0)
        seconds = t["S"] ?? 0
    }
    return (Int(Double(years) * sign), Int(Double(months) * sign), Int(Double(days) * sign), Int(Double(hours) * sign), Int(Double(minutes) * sign), seconds * sign)
}

public func addIsoDuration(_ date: Date, timeZone: TimeZone, duration: (years: Int, months: Int, days: Int, hours: Int, minutes: Int, seconds: Double)) -> Date {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    var cur = date
    if duration.years != 0 || duration.months != 0 || duration.days != 0 {
        var comps = DateComponents()
        comps.year = duration.years
        comps.month = duration.months
        comps.day = duration.days
        if let d = cal.date(byAdding: comps, to: cur) { cur = d }
    }
    let delta = Double(duration.hours * 3600 + duration.minutes * 60) + duration.seconds
    cur = cur.addingTimeInterval(delta)
    return cur
}

public func calendarDiff(start: Date, end: Date, timeZone: TimeZone) -> String {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    var cursor = start
    let units: [(Calendar.Component, String)] = [
        (.year, "y"), (.month, "mo"), (.day, "d"), (.hour, "h"), (.minute, "min"), (.second, "s")
    ]
    var parts: [String] = []
    for (comp, name) in units {
        var n = cal.dateComponents([comp], from: cursor, to: end).value(for: comp) ?? 0
        if n > 0, let test = cal.date(byAdding: comp, value: n, to: cursor), test > end {
            n -= 1
        }
        if let next = cal.date(byAdding: comp, value: n, to: cursor) {
            cursor = next
        }
        if n != 0 { parts.append("\(n) \(name)") }
    }
    return parts.isEmpty ? "0 s" : parts.joined(separator: " ")
}

public func businessDays(from: Date, to: Date, timeZone: TimeZone) -> Int64 {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let startComp = cal.dateComponents([.year, .month, .day], from: from)
    let endComp = cal.dateComponents([.year, .month, .day], from: to)
    guard let sDate = cal.date(from: startComp), let eDate = cal.date(from: endComp) else { return 0 }
    let days = cal.dateComponents([.day], from: sDate, to: eDate).day ?? 0
    if days <= 0 { return 0 }
    var n = (days / 7) * 5
    var d = cal.date(byAdding: .day, value: (days / 7) * 7, to: sDate) ?? sDate
    while d < eDate {
        let weekday = cal.component(.weekday, from: d) // 1 = Sun, 2 = Mon ... 7 = Sat
        if weekday >= 2 && weekday <= 6 { n += 1 }
        d = cal.date(byAdding: .day, value: 1, to: d) ?? eDate
    }
    return Int64(n)
}

private func decimal2(_ v: Double) -> String {
    let r = (v * 100).rounded() / 100
    if r == r.rounded() { return String(Int64(r)) }
    var s = String(format: "%.2f", r)
    while s.hasSuffix("0") { s.removeLast() }
    if s.hasSuffix(".") { s.removeLast() }
    return s == "-0" ? "0" : s
}

public func dateDiffRows(_ a: Date, _ b: Date, timeZone: TimeZone) -> [(String, String)] {
    let diff = a.timeIntervalSince(b)
    let negative = diff < 0
    let absDiff = abs(diff)
    let start = negative ? a : b
    let end = negative ? b : a
    func signed(_ text: String) -> String {
        (negative && !text.hasPrefix("0")) ? "-\(text)" : text
    }
    let totalSecs = Int64(diff) // truncates toward zero like Kotlin Duration.seconds
    let totalHours = diff / 3600.0
    let totalDays = diff / 86400.0
    let bdays = businessDays(from: start, to: end, timeZone: timeZone)
    let iso = formatIsoDuration(diff)
    let calStr = calendarDiff(start: start, end: end, timeZone: timeZone)
    return [
        ("Duration (ISO 8601)", iso),
        ("Calendar difference", signed(calStr)),
        ("Total seconds", "\(totalSecs)"),
        ("Total hours", decimal2(totalHours)),
        ("Total days", decimal2(totalDays)),
        ("Business days (Mon-Fri)", signed("\(bdays)"))
    ]
}

public func formatIsoDuration(_ interval: TimeInterval) -> String {
    let neg = interval < 0
    var rem = abs(interval)
    let hours = Int(rem / 3600)
    rem -= Double(hours * 3600)
    let minutes = Int(rem / 60)
    rem -= Double(minutes * 60)
    let secs = rem
    var out = "PT"
    if hours > 0 { out += "\(hours)H" }
    if minutes > 0 { out += "\(minutes)M" }
    if secs > 0 || (hours == 0 && minutes == 0) {
        if secs == secs.rounded() {
            out += "\(Int(secs))S"
        } else {
            var s = String(format: "%.3f", secs)
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
            out += "\(s)S"
        }
    }
    return (neg ? "-" : "") + out
}

public struct ParsedTime: Equatable, Sendable {
    public let kind: String
    public let instant: Date

    public init(kind: String, instant: Date) {
        self.kind = kind
        self.instant = instant
    }
}

private let ticksEpoch: Int64 = 621_355_968_000_000_000

private func toIsoForm(_ s: String) -> String {
    var out = s
    // Space between date and time
    out = out.replacingOccurrences(of: #"^([+-]?\d{4,}-\d{2}-\d{2}) "#, with: "$1T", options: .regularExpression)
    // UTC/GMT/Z suffix
    out = out.replacingOccurrences(of: #"(T[\d:.]+)\s*(?:UTC|GMT|Z)$"#, with: "$1Z", options: [.regularExpression, .caseInsensitive])
    // Offset +0200 or +02
    if let regex = try? NSRegularExpression(pattern: #"(T[\d:.]+)\s*([+-]\d{2})(?::?(\d{2}))?$"#) {
        let ns = out as NSString
        if let m = regex.firstMatch(in: out, range: NSRange(location: 0, length: ns.length)) {
            let tPart = ns.substring(with: m.range(at: 1))
            let hh = ns.substring(with: m.range(at: 2))
            let mm = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)) : "00"
            out = tPart + hh + ":" + mm
        }
    }
    return out
}

public func cityName(_ tz: TimeZone) -> String {
    let id = tz.identifier
    if id == "UTC" { return "UTC" }
    let last = id.split(separator: "/").last.map(String.init) ?? id
    return last.replacingOccurrences(of: "_", with: " ")
}

public func parseTimestamp(_ text: String, timeZone: TimeZone) -> ParsedTime? {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty { return nil }
    if let v = Int64(s) {
        let a: Int64 = (v == Int64.min) ? Int64.max : abs(v)
        if a < 100_000_000_000 {
            return ParsedTime(kind: "Unix seconds", instant: Date(timeIntervalSince1970: TimeInterval(v)))
        }
        if a < 100_000_000_000_000 {
            return ParsedTime(kind: "Unix milliseconds", instant: Date(timeIntervalSince1970: TimeInterval(v) / 1000.0))
        }
        if a < 100_000_000_000_000_000 {
            return ParsedTime(kind: "Unix microseconds", instant: Date(timeIntervalSince1970: TimeInterval(v) / 1_000_000.0))
        }
        if v >= 100_000_000_000_000_000 && v < 300_000_000_000_000_000 {
            if let d = fromEpoch(.fileTime, text: s, timeZone: timeZone) {
                return ParsedTime(kind: Epoch.fileTime.label, instant: d)
            }
            return nil
        }
        if v >= 300_000_000_000_000_000 && v < 1_000_000_000_000_000_000 {
            let ticks = v - ticksEpoch
            return ParsedTime(kind: ".NET ticks", instant: Date(timeIntervalSince1970: TimeInterval(ticks) / 10_000_000.0))
        }
        return ParsedTime(kind: "Unix nanoseconds", instant: Date(timeIntervalSince1970: TimeInterval(v) / 1_000_000_000.0))
    }
    if s.range(of: #"^-?\d+\.\d+$"#, options: .regularExpression) != nil {
        guard let d = Double(s) else { return nil }
        let a = abs(d)
        let epoch: Epoch?
        if a < 100_000_000_000 { epoch = .unixS }
        else if a < 100_000_000_000_000 { epoch = .unixMs }
        else if a < 100_000_000_000_000_000 { epoch = .unixUs }
        else { epoch = nil }
        if let e = epoch, let dt = fromEpoch(e, text: s, timeZone: timeZone) {
            return ParsedTime(kind: e.label, instant: dt)
        }
        return nil
    }

    let iso = toIsoForm(s)
    // Try ISO 8601 with offset
    let isoFmt = ISO8601DateFormatter()
    isoFmt.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let d = isoFmt.date(from: iso) { return ParsedTime(kind: "ISO 8601", instant: d) }
    let isoFmtNoFrac = ISO8601DateFormatter()
    isoFmtNoFrac.formatOptions = [.withInternetDateTime]
    if let d = isoFmtNoFrac.date(from: iso) { return ParsedTime(kind: "ISO 8601", instant: d) }

    // Local DateTime without offset
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let city = cityName(timeZone)
    let df = DateFormatter()
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = timeZone
    for fmt in ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm", "yyyy-MM-dd"] {
        df.dateFormat = fmt
        if let d = df.date(from: iso) {
            if fmt == "yyyy-MM-dd" {
                return ParsedTime(kind: "Date, start of day in \(city)", instant: d)
            }
            return ParsedTime(kind: "ISO 8601 without offset, read as \(city) time", instant: d)
        }
    }

    // RFC 1123
    let rfcFmt = DateFormatter()
    rfcFmt.locale = Locale(identifier: "en_US_POSIX")
    rfcFmt.timeZone = TimeZone(secondsFromGMT: 0)
    rfcFmt.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
    if let d = rfcFmt.date(from: s) {
        return ParsedTime(kind: "RFC 1123", instant: d)
    }
    rfcFmt.dateFormat = "EEE, d MMM yyyy HH:mm:ss zzz"
    if let d = rfcFmt.date(from: s) {
        return ParsedTime(kind: "RFC 1123", instant: d)
    }
    return nil
}

public func parseAs(_ text: String, epoch: Epoch?, timeZone: TimeZone) -> ParsedTime? {
    if let e = epoch {
        if let d = fromEpoch(e, text: text, timeZone: timeZone) {
            return ParsedTime(kind: e.label, instant: d)
        }
        return nil
    }
    return parseTimestamp(text, timeZone: timeZone)
}

public func relativeTime(then: Date, now: Date = Date()) -> String {
    let secs = Int64(then.timeIntervalSince(now))
    if secs == 0 { return "now" }
    let a = abs(secs)
    let units: [(Int64, String)] = [
        (31_536_000, "year"), (60, "month"), (604_800, "week"), (86_400, "day"),
        (3_600, "hour"), (60, "minute"), (1, "second")
    ]
    let (size, unit) = units.first { a >= $0.0 } ?? (1, "second")
    let n = a / size
    let text = "\(n) \(unit)" + (n == 1 ? "" : "s")
    return secs > 0 ? "in \(text)" : "\(text) ago"
}

public func timestampRows(_ date: Date, timeZone: TimeZone, allEpochs: Bool = false) -> [(String, String)] {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let df = DateFormatter()
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = timeZone
    let ms = date.timeIntervalSince1970 != floor(date.timeIntervalSince1970) ? ".SSS" : ""

    df.dateFormat = "yyyy-MM-dd HH:mm:ss\(ms) xxx"
    let localStr = df.string(from: date)

    df.dateFormat = "yyyy-MM-dd HH:mm:ss\(ms) 'UTC'"
    df.timeZone = TimeZone(secondsFromGMT: 0)
    let utcStr = df.string(from: date)

    let isoFmt = ISO8601DateFormatter()
    isoFmt.timeZone = timeZone
    isoFmt.formatOptions = ms.isEmpty ? [.withInternetDateTime] : [.withInternetDateTime, .withFractionalSeconds]
    let isoStr = isoFmt.string(from: date)

    let rfc = DateFormatter()
    rfc.locale = Locale(identifier: "en_US_POSIX")
    rfc.timeZone = timeZone
    rfc.dateFormat = "EEE, dd MMM yyyy HH:mm:ss Z"
    let rfcStr = rfc.string(from: date)

    let epochSec = Int64(date.timeIntervalSince1970.rounded(.down))
    let epochMs = Int64((date.timeIntervalSince1970 * 1000.0).rounded(.down))

    let dayFmt = DateFormatter()
    dayFmt.locale = Locale(identifier: "en_US_POSIX")
    dayFmt.timeZone = timeZone
    dayFmt.dateFormat = "EEEE"
    let dayName = dayFmt.string(from: date).prefix(1).uppercased() + dayFmt.string(from: date).dropFirst()
    // ISO week year & week
    let isoCal = Calendar(identifier: .iso8601)
    var isoCalTz = isoCal
    isoCalTz.timeZone = timeZone
    let weekYear = isoCalTz.component(.yearForWeekOfYear, from: date)
    let weekOfYear = isoCalTz.component(.weekOfYear, from: date)
    let weekStr = String(format: "%@, %d-W%02d", dayName, weekYear, weekOfYear)

    var rows: [(String, String)] = [
        ("Local, \(cityName(timeZone))", localStr),
        ("UTC", utcStr),
        ("ISO 8601", isoStr),
        ("RFC 1123", rfcStr),
        ("Unix seconds", "\(epochSec)"),
        ("Unix milliseconds", "\(epochMs)"),
        ("Day and ISO week", weekStr)
    ]
    if allEpochs {
        for e in Epoch.allCases where e != .unixS && e != .unixMs {
            rows.append((e.label, (try? toEpoch(e, date: date, timeZone: timeZone)) ?? "Out of range"))
        }
    }
    return rows
}

public func calculateDates(lines: [String], epoch: Epoch?, timeZone: TimeZone) -> (String, String) {
    func resolve(_ idx: Int) -> String {
        guard idx < lines.count else { return "" }
        let line = lines[idx]
        if let e = epoch {
            if let p = parseAs(line, epoch: e, timeZone: timeZone) {
                return ISO8601DateFormatter().string(from: p.instant)
            }
            return line
        }
        return line
    }
    return (resolve(0), resolve(1))
}

public func handOver(current: String, handed: String, next: String) -> (String, String) {
    if current.trimmingCharacters(in: .whitespaces).isEmpty || current == handed {
        return (next, next)
    }
    return (current, handed)
}

public func withNow(_ input: String, now: String) -> String {
    let nonBlank = input.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
    if nonBlank.count > 1 {
        let trimmed = input.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
        return trimmed + "\n" + now
    }
    return now
}

public func availableTimeZoneIds() -> [String] {
    let zones = TimeZone.knownTimeZoneIdentifiers.filter {
        $0.contains("/") && !$0.hasPrefix("Etc/") && !$0.hasPrefix("SystemV/")
    } + ["UTC"]
    return zones.sorted()
}

public struct TimestampTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "timestamp",
        title: "Timestamp Converter",
        description: "Convert timestamps and calculate dates",
        sfSymbol: "clock",
        category: .converters,
        keywords: ["time", "stamp", "date", "unix", "epoch", "iso", "zone", "excel", "filetime", "ldap", "webkit", "cocoa", "gps", "duration", "difference", "calculator"]
    )
    public init() {}
}
