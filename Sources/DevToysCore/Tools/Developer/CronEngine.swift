// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum CronDialect: String, CaseIterable, Sendable {
    case unix = "UNIX"
    case spring = "SPRING"
    case quartz = "QUARTZ"
    case cron4j = "CRON4J"
    case aws = "AWS"

    public var label: String {
        switch self {
        case .unix: return "Unix"
        case .spring: return "Spring"
        case .quartz: return "Quartz"
        case .cron4j: return "cron4j"
        case .aws: return "AWS EventBridge"
        }
    }

    public var hasSeconds: Bool {
        self == .spring || self == .quartz
    }

    public var needsBothDays: Bool {
        self == .spring || self == .cron4j
    }

    public var fieldsDescription: String {
        switch self {
        case .unix: return "@daily or 5 fields (minute hour day month weekday)"
        case .spring: return "6 fields (second minute hour day month weekday)"
        case .quartz: return "6 or 7 fields (second minute hour day month weekday [year]) with ? in day or weekday"
        case .cron4j: return "5 fields (minute hour day month weekday)"
        case .aws: return "cron(minute hour day month weekday year) with ? in day or weekday"
        }
    }

    public var sample: String {
        switch self {
        case .unix, .cron4j: return "*/5 * * * *"
        case .spring: return "0 */5 * * * *"
        case .quartz: return "0 0/5 * ? * *"
        case .aws: return "cron(0/5 * ? * * *)"
        }
    }

    public var hint: String { "\(fieldsDescription), like \(sample)" }
}

private let cronMacros: [String: String] = [
    "@yearly": "0 0 1 1 *", "@annually": "0 0 1 1 *", "@monthly": "0 0 1 * *",
    "@weekly": "0 0 * * 0", "@daily": "0 0 * * *", "@midnight": "0 0 * * *", "@hourly": "0 * * * *"
]

private let cronWeekdays = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
private let cronMonths = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]
private let cronFieldRanges = [0...59, 0...23, 1...31, 1...12]

public func normalizeCron(_ dialect: CronDialect, _ expr: String) -> String {
    let e = expr.trimmingCharacters(in: .whitespacesAndNewlines)
    switch dialect {
    case .unix:
        return cronMacros[e.lowercased()] ?? e
    case .spring:
        if let m = cronMacros[e.lowercased()] { return "0 \(m)" }
        return e
    case .aws:
        var inner = e
        if inner.hasPrefix("cron(") { inner.removeFirst(5) }
        if inner.hasSuffix(")") { inner.removeLast() }
        return writeOutWrapped("0 " + inner.trimmingCharacters(in: .whitespacesAndNewlines))
    case .quartz:
        return writeOutWrapped(e)
    case .cron4j:
        return e
    }
}

private func writeOutWrapped(_ expr: String) -> String {
    let fields = expr.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    return fields.enumerated().map { i, field in
        let range: ClosedRange<Int>
        if i == 0 {
            range = 0...59
        } else if i - 1 < cronFieldRanges.count {
            range = cronFieldRanges[i - 1]
        } else {
            return field
        }
        let names = i == 4 ? cronMonths : []
        return field.split(separator: ",").map { part -> String in
            wrappedRange(String(part), range: range, names: names) ?? String(part)
        }.joined(separator: ",")
    }.joined(separator: " ")
}

private let cronRangePartRegex = try! NSRegularExpression(pattern: #"^(\w+)-(\w+)(?:/(\d+))?$"#)

private func wrappedRange(_ part: String, range: ClosedRange<Int>, names: [String]) -> String? {
    let ns = part as NSString
    guard let m = cronRangePartRegex.firstMatch(in: part, range: NSRange(location: 0, length: ns.length)),
          m.range(at: 1).location != NSNotFound,
          m.range(at: 2).location != NSNotFound else { return nil }
    func num(_ s: String) -> Int? {
        if let idx = names.firstIndex(of: s.uppercased()) {
            return idx + range.lowerBound
        }
        guard let n = Int(s), range.contains(n) else { return nil }
        return n
    }
    guard let from = num(ns.substring(with: m.range(at: 1))),
          let to = num(ns.substring(with: m.range(at: 2))) else { return nil }
    let stepStr = m.range(at: 3).location != NSNotFound ? ns.substring(with: m.range(at: 3)) : "1"
    guard let step = Int(stepStr), step >= 1 else { return nil }
    if from <= to { return nil }
    let size = range.upperBound - range.lowerBound + 1
    var vals: [Int] = []
    var x = from
    while x <= to + size {
        vals.append((x - range.lowerBound) % size + range.lowerBound)
        x += step
    }
    return Array(Set(vals)).sorted().map(String.init).joined(separator: ",")
}

private struct CronFieldSpec {
    let name: String
    let range: ClosedRange<Int>
    let allowsQuestion: Bool
    let allowsLast: Bool
    let allowsHash: Bool
    let allowsWeekdayNames: Bool
    let allowsMonthNames: Bool
    let allowsLInDay: Bool // L or LW
}

private func cronSpecs(for dialect: CronDialect) -> [CronFieldSpec] {
    let isQuartz = dialect == .quartz || dialect == .aws
    switch dialect {
    case .unix, .cron4j:
        return [
            CronFieldSpec(name: "Minute", range: 0...59, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Hour", range: 0...23, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Day of month", range: 1...31, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Month", range: 1...12, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: true, allowsLInDay: false),
            CronFieldSpec(name: "Day of week", range: dialect == .cron4j ? 0...6 : 0...7, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false)
        ]
    case .spring:
        return [
            CronFieldSpec(name: "Second", range: 0...59, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Minute", range: 0...59, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Hour", range: 0...23, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Day of month", range: 1...31, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Month", range: 1...12, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: true, allowsLInDay: false),
            CronFieldSpec(name: "Day of week", range: 0...7, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: true, allowsMonthNames: false, allowsLInDay: false)
        ]
    case .quartz, .aws:
        return [
            CronFieldSpec(name: "Second", range: 0...59, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Minute", range: 0...59, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Hour", range: 0...23, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Day of month", range: 1...31, allowsQuestion: true, allowsLast: isQuartz, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: isQuartz),
            CronFieldSpec(name: "Month", range: 1...12, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: true, allowsLInDay: false),
            CronFieldSpec(name: "Day of week", range: 0...7, allowsQuestion: true, allowsLast: isQuartz, allowsHash: isQuartz, allowsWeekdayNames: true, allowsMonthNames: false, allowsLInDay: false),
            CronFieldSpec(name: "Year", range: 1970...2299, allowsQuestion: false, allowsLast: false, allowsHash: false, allowsWeekdayNames: false, allowsMonthNames: false, allowsLInDay: false)
        ]
    }
}

private struct CronMatcher {
    let dialect: CronDialect
    let seconds: Set<Int>
    let minutes: Set<Int>
    let hours: Set<Int>
    let days: Set<Int>
    let months: Set<Int>
    let weekdays: Set<Int> // 0=Sun..6=Sat
    let daysRestricted: Bool
    let weekdaysRestricted: Bool
    let dayAnyOrWildcard: Bool
    let weekdayAnyOrWildcard: Bool
    let weekdaysRaw: String
    let daysRaw: String
    let hasSeconds: Bool
    let hasYear: Bool
    let year: Set<Int>?
}

private func parseCronField(_ field: String, range: ClosedRange<Int>, names: [String] = [], isWeekday: Bool = false) throws -> (values: Set<Int>, restricted: Bool, wildcard: Bool) {
    let trimmed = field.trimmingCharacters(in: .whitespaces)
    if trimmed == "?" || trimmed == "*" {
        return (Set(range), false, true)
    }
    var result = Set<Int>()
    var wildcard = false
    let parts = trimmed.split(separator: ",").map(String.init)
    for part in parts {
        let stepParts = part.split(separator: "/", maxSplits: 1).map(String.init)
        let base = stepParts[0]
        let step = stepParts.count > 1 ? (Int(stepParts[1]) ?? -1) : 1
        if step <= 0 { throw ToolError("Invalid step '\(part)'") }
        var lo: Int
        var hi: Int
        if base == "*" || base == "?" {
            wildcard = true
            lo = range.lowerBound
            hi = range.upperBound
        } else if base.contains("-") {
            let bounds = base.split(separator: "-", maxSplits: 1).map(String.init)
            guard bounds.count == 2, let a = parseCronNumber(bounds[0], names: names, range: range), let b = parseCronNumber(bounds[1], names: names, range: range) else {
                throw ToolError("Invalid range '\(part)'")
            }
            lo = a; hi = b
            if isWeekday && lo == 7 { lo = 0 }
            if hi < lo { hi += (range.upperBound - range.lowerBound + 1) }
        } else {
            guard let v = parseCronNumber(base, names: names, range: range) else {
                throw ToolError("Invalid value '\(part)'")
            }
            if isWeekday && v == 7 {
                result.insert(0)
                if stepParts.count > 1 {
                    // 7/n
                    for x in stride(from: 0, through: 6, by: step) { result.insert(x) }
                }
                continue
            }
            lo = v
            hi = stepParts.count > 1 ? range.upperBound : v
        }
        let normalizedLo = max(lo, range.lowerBound)
        let normalizedHi = min(hi, range.upperBound + (hi > range.upperBound ? range.upperBound - range.lowerBound + 1 : 0))
        var x = normalizedLo
        while x <= normalizedHi {
            let mod = isWeekday ? (x % 7) : x
            if range.contains(mod) { result.insert(mod) }
            x += step
        }
    }
    if isWeekday { result.remove(7) }
    return (result, true, wildcard)
}

private func parseCronNumber(_ s: String, names: [String], range: ClosedRange<Int>) -> Int? {
    if let idx = names.firstIndex(of: s.uppercased()) {
        return idx + range.lowerBound
    }
    return Int(s)
}

private func compileCronMatcher(_ dialect: CronDialect, expr: String) throws -> CronMatcher {
    let e = expr.trimmingCharacters(in: .whitespacesAndNewlines)
    if e.lowercased() == "@reboot" {
        throw ToolError("Cron '@reboot' has no fixed schedule and cannot be previewed.")
    }
    let normalized = normalizeCron(dialect, e)
    var fields = normalized.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    let specs = cronSpecs(for: dialect)

    if dialect == .quartz || dialect == .aws {
        guard fields.count == 6 || fields.count == 7 else {
            throw ToolError("Invalid \(dialect.label) cron expression: expected 6 or 7 fields, like \(dialect.sample).")
        }
        // Validate ? rule: at most one of day/weekday may be ?, or one must be ?
        let dayIdx = dialect == .aws ? 2 : 3
        let wdIdx = dayIdx + 1
        if fields[dayIdx] == "?" && fields[wdIdx] == "?" {
            throw ToolError("Both day of month and day of week are '?'. One of them must specify a value or '*'.")
        }
    } else if dialect == .spring {
        guard fields.count == 6 else {
            throw ToolError("Invalid Spring cron expression: expected 6 fields, like \(dialect.sample).")
        }
    } else {
        // Unix/cron4j might have @yearly macro handled already
        if !normalized.contains(" ") && !normalized.contains("\t") {
            throw ToolError("Invalid \(dialect.label) cron expression: expected 5 fields, like \(dialect.sample).")
        }
        guard fields.count == 5 else {
            throw ToolError("Invalid \(dialect.label) cron expression: expected 5 fields, like \(dialect.sample).")
        }
    }

    var secondVal = 0
    var hasSec = false
    if dialect.hasSeconds {
        hasSec = true
        let secField = fields.removeFirst()
        let parsedSec = try parseCronField(secField, range: 0...59)
        secondVal = parsedSec.values.min() ?? 0
    } else if dialect == .aws {
        // skip synthetic 0
    } else {
        // unix / cron4j
    }
    if dialect == .aws {
        // AWS already has 6 fields without seconds, representing min hour day month wd year
    }
    let minField = fields[0]
    let hourField = fields[1]
    let dayField = fields[2]
    let monthField = fields[3]
    let wdField = fields[4]
    let yearField: String? = fields.count > 5 ? fields[5] : nil

    let mins = try parseCronField(minField, range: 0...59)
    let hrs = try parseCronField(hourField, range: 0...23)
    let (dayVals, dayRestricted, dayWildcard) = try parseCronField(dayField, range: 1...31)
    let (monthVals, _, _) = try parseCronField(monthField, range: 1...12, names: cronMonths)
    let (wdVals, wdRestricted, wdWildcard) = try parseCronField(wdField, range: 0...7, names: cronWeekdays, isWeekday: true)
    var yearVals: Set<Int>? = nil
    if let yf = yearField {
        let yp = try parseCronField(yf, range: 1970...2299)
        if !yp.wildcard { yearVals = yp.values }
    }
    return CronMatcher(
        dialect: dialect,
        seconds: [secondVal],
        minutes: mins.values,
        hours: hrs.values,
        days: dayVals.values,
        months: monthVals.values,
        weekdays: wdVals.values,
        daysRestricted: dayRestricted,
        weekdaysRestricted: wdRestricted,
        dayAnyOrWildcard: dayWildcard,
        weekdayAnyOrWildcard: wdWildcard,
        weekdaysRaw: wdField,
        daysRaw: dayField,
        hasSeconds: hasSec,
        hasYear: yearVals != nil,
        year: yearVals
    )
}

private func cronMatches(_ m: CronMatcher, date: Date, calendar: Calendar) -> Bool {
    if let year = m.year, !year.contains(calendar.component(.year, from: date)) { return false }
    if !m.months.contains(calendar.component(.month, from: date)) { return false }
    if !m.hours.contains(calendar.component(.hour, from: date)) { return false }
    if !m.minutes.contains(calendar.component(.minute, from: date)) { return false }
    let sec = calendar.component(.second, from: date)
    let requiredSec = m.seconds.min() ?? 0
    if m.hasSeconds && sec != requiredSec { return false }

    let dom = calendar.component(.day, from: date)
    let wd = calendar.component(.weekday, from: date) - 1 // 0=Sun..6=Sat
    let dayOk = m.days.contains(dom)
    let wdOk = m.weekdays.contains(wd)

    if m.dayAnyOrWildcard || m.weekdayAnyOrWildcard {
        if m.dayAnyOrWildcard && m.weekdayAnyOrWildcard {
            // Both * -> every day
            return true
        }
        // If a field uses */n (wildcard with step), it's still restricted!
    }

    let daysSet = m.daysRestricted
    let wdSet = m.weekdaysRestricted
    if !daysSet && !wdSet { return true }
    if !daysSet { return wdOk }
    if !wdSet { return dayOk }
    if m.dialect.needsBothDays {
        return dayOk && wdOk
    }
    // Unix cron semantics: when both restricted, either matches (unless starts with *? Actually Vixie cron OR semantics)
    if m.dialect == .unix {
        return dayOk || wdOk
    }
    // Quartz / AWS: one of them is ?, so one isn't restricted
    return dayOk && wdOk
}

private func matchNextRun(_ m: CronMatcher, after start: Date, calendar: Calendar, maxSteps: Int = 100_000) -> Date? {
    var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: start)
    comps.second = (m.seconds.min() ?? 0) + 1
    if comps.second! >= 60 {
        comps.second = m.seconds.min() ?? 0
        comps.minute = (comps.minute ?? 0) + 1
    }
    guard var candidate = calendar.date(from: comps) else { return nil }
    let startYear = calendar.component(.year, from: candidate)
    var steps = 0
    while steps < maxSteps && steps < 200_000 {
        steps += 1
        if calendar.component(.year, from: candidate) > startYear + 8 { return nil }
        if let year = m.year, !year.contains(calendar.component(.year, from: candidate)) {
            guard let nextYear = year.sorted().first(where: { $0 > calendar.component(.year, from: candidate) }) else { return nil }
            var c2 = DateComponents()
            c2.year = nextYear; c2.month = 1; c2.day = 1; c2.hour = 0; c2.minute = 0; c2.second = 0
            guard let d2 = calendar.date(from: c2) else { return nil }
            candidate = d2
            continue
        }
        let mo = calendar.component(.month, from: candidate)
        if !m.months.contains(mo) {
            guard let nextMo = m.months.sorted().first(where: { $0 > mo }) else {
                var c2 = DateComponents()
                c2.year = calendar.component(.year, from: candidate) + 1; c2.month = 1; c2.day = 1; c2.hour = 0; c2.minute = 0; c2.second = 0
                if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
                continue
            }
            var c2 = DateComponents()
            c2.year = calendar.component(.year, from: candidate); c2.month = nextMo; c2.day = 1; c2.hour = 0; c2.minute = 0; c2.second = 0
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        let day = calendar.component(.day, from: candidate)
        let wd = calendar.component(.weekday, from: candidate) - 1
        let dom = m.days.contains(day)
        let wdOk = m.weekdays.contains(wd)
        var dayMatches = true
        if m.daysRestricted || m.weekdaysRestricted {
            if !m.daysRestricted { dayMatches = wdOk }
            else if !m.weekdaysRestricted { dayMatches = dom }
            else if m.dialect.needsBothDays { dayMatches = dom && wdOk }
            else if m.dialect == .unix { dayMatches = dom || wdOk }
            else { dayMatches = dom && wdOk }
        }
        if !dayMatches {
            guard let d2 = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: candidate)) else { return nil }
            candidate = d2
            continue
        }
        let hr = calendar.component(.hour, from: candidate)
        if !m.hours.contains(hr) {
            guard let nextHr = m.hours.sorted().first(where: { $0 > hr }) else {
                guard let d2 = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: candidate)) else { return nil }
                candidate = d2
                continue
            }
            var c2 = calendar.dateComponents([.year, .month, .day], from: candidate)
            c2.hour = nextHr; c2.minute = 0; c2.second = 0
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        let mn = calendar.component(.minute, from: candidate)
        if !m.minutes.contains(mn) {
            guard let nextMn = m.minutes.sorted().first(where: { $0 > mn }) else {
                var c2 = calendar.dateComponents([.year, .month, .day], from: candidate)
                c2.hour = (c2.hour ?? 0) + 1; c2.minute = 0; c2.second = 0
                if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
                continue
            }
            var c2 = calendar.dateComponents([.year, .month, .day, .hour], from: candidate)
            c2.minute = nextMn; c2.second = m.seconds.min() ?? 0
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        let sc = calendar.component(.second, from: candidate)
        let reqSec = m.seconds.min() ?? 0
        if m.hasSeconds && sc != reqSec {
            candidate = candidate.addingTimeInterval(1)
            continue
        }
        if cronMatches(m, date: candidate, calendar: calendar) {
            return candidate
        }
        candidate = candidate.addingTimeInterval(1)
    }
    return nil
}

private func matchPreviousRun(_ m: CronMatcher, before start: Date, calendar: Calendar, maxSteps: Int = 100_000) -> Date? {
    var comps = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: start)
    let reqSec = m.seconds.min() ?? 0
    if (comps.second ?? 0) > reqSec {
        comps.second = reqSec
    } else {
        comps.second = reqSec
        comps.minute = (comps.minute ?? 0) - 1
    }
    guard var candidate = calendar.date(from: comps) else { return nil }
    let startYear = calendar.component(.year, from: candidate)
    var steps = 0
    while steps < maxSteps && steps < 200_000 {
        steps += 1
        if calendar.component(.year, from: candidate) < startYear - 8 { return nil }
        if let year = m.year, !year.contains(calendar.component(.year, from: candidate)) {
            guard let prevYear = year.sorted().last(where: { $0 < calendar.component(.year, from: candidate) }) else { return nil }
            var c2 = DateComponents()
            c2.year = prevYear; c2.month = 12; c2.day = 31; c2.hour = 23; c2.minute = 59; c2.second = 59
            guard let d2 = calendar.date(from: c2) else { return nil }
            candidate = d2
            continue
        }
        let mo = calendar.component(.month, from: candidate)
        if !m.months.contains(mo) {
            guard let prevMo = m.months.sorted().last(where: { $0 < mo }) else {
                var c2 = DateComponents()
                c2.year = calendar.component(.year, from: candidate) - 1; c2.month = 12; c2.day = 31; c2.hour = 23; c2.minute = 59; c2.second = 59
                if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
                continue
            }
            let range = calendar.range(of: .day, in: .month, for: calendar.date(from: DateComponents(year: calendar.component(.year, from: candidate), month: prevMo, day: 1))!)!
            var c2 = DateComponents()
            c2.year = calendar.component(.year, from: candidate); c2.month = prevMo; c2.day = range.upperBound - 1
            c2.hour = 23; c2.minute = 59; c2.second = 59
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        let day = calendar.component(.day, from: candidate)
        let wd = calendar.component(.weekday, from: candidate) - 1
        let dom = m.days.contains(day)
        let wdOk = m.weekdays.contains(wd)
        var dayMatches = true
        if m.daysRestricted || m.weekdaysRestricted {
            if !m.daysRestricted { dayMatches = wdOk }
            else if !m.weekdaysRestricted { dayMatches = dom }
            else if m.dialect.needsBothDays { dayMatches = dom && wdOk }
            else if m.dialect == .unix { dayMatches = dom || wdOk }
            else { dayMatches = dom && wdOk }
        }
        if !dayMatches {
            guard let d2 = calendar.date(byAdding: .second, value: -1, to: calendar.startOfDay(for: candidate)) else { return nil }
            candidate = d2
            continue
        }
        let hr = calendar.component(.hour, from: candidate)
        if !m.hours.contains(hr) {
            guard let prevHr = m.hours.sorted().last(where: { $0 < hr }) else {
                guard let d2 = calendar.date(byAdding: .second, value: -1, to: calendar.startOfDay(for: candidate)) else { return nil }
                candidate = d2
                continue
            }
            var c2 = calendar.dateComponents([.year, .month, .day], from: candidate)
            c2.hour = prevHr; c2.minute = 59; c2.second = 59
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        let mn = calendar.component(.minute, from: candidate)
        if !m.minutes.contains(mn) {
            guard let prevMn = m.minutes.sorted().last(where: { $0 < mn }) else {
                var c2 = calendar.dateComponents([.year, .month, .day], from: candidate)
                c2.hour = (c2.hour ?? 0) - 1; c2.minute = 59; c2.second = 59
                if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
                continue
            }
            var c2 = calendar.dateComponents([.year, .month, .day, .hour], from: candidate)
            c2.minute = prevMn; c2.second = reqSec
            if let d2 = calendar.date(from: c2) { candidate = d2 } else { return nil }
            continue
        }
        if cronMatches(m, date: candidate, calendar: calendar) {
            return candidate
        }
        candidate = candidate.addingTimeInterval(-1)
    }
    return nil
}

public struct CronRuns: Equatable, Sendable {
    public let next: [Date]
    public let previous: [Date]
    public init(next: [Date], previous: [Date]) {
        self.next = next
        self.previous = previous
    }
}

public func cronRuns(dialect: CronDialect, expr: String, now: Date = Date(), timeZone: TimeZone = .current, count: Int = 5) throws -> CronRuns {
    let matcher = try compileCronMatcher(dialect, expr: expr)
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = timeZone
    let truncatedStart: Date
    if matcher.hasSeconds {
        var c = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        c.nanosecond = 0
        truncatedStart = cal.date(from: c) ?? now
    } else {
        var c = cal.dateComponents([.year, .month, .day, .hour, .minute], from: now)
        c.second = 0; c.nanosecond = 0
        truncatedStart = cal.date(from: c) ?? now
    }
    var nextRuns: [Date] = []
    var cursor = truncatedStart
    for _ in 0..<count {
        guard let next = matchNextRun(matcher, after: cursor, calendar: cal) else { break }
        nextRuns.append(next)
        cursor = next
    }
    var prevRuns: [Date] = []
    var prevCursor = truncatedStart
    for _ in 0..<count {
        guard let prev = matchPreviousRun(matcher, before: prevCursor, calendar: cal) else { break }
        prevRuns.append(prev)
        prevCursor = prev.addingTimeInterval(-1)
    }
    return CronRuns(next: nextRuns, previous: prevRuns)
}

private func isEveryDayCronField(_ field: String) -> Bool {
    field == "*" || field == "?" || field == "*/1"
}

public func cronDayRule(_ dialect: CronDialect, expr: String) -> String? {
    var f = normalizeCron(dialect, expr).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if dialect.hasSeconds && !f.isEmpty { f.removeFirst() }
    if dialect == .aws && !f.isEmpty { f.removeFirst() }
    guard f.count == 5 else { return nil }
    if isEveryDayCronField(f[2]) || isEveryDayCronField(f[4]) { return nil }
    if dialect.needsBothDays {
        return "Runs only when both the day of month and the weekday match."
    }
    if dialect != .unix { return nil }
    if f[2].hasPrefix("*") || f[4].hasPrefix("*") {
        return "crontab runs this only when both day and weekday match; Kubernetes when either does."
    }
    return "Runs when either the day of month or the weekday matches."
}

public struct CronFieldError: Equatable, Sendable {
    public let field: String
    public let message: String
}

public func cronRangeError(_ dialect: CronDialect, expr: String) -> CronFieldError? {
    let specs = cronSpecs(for: dialect)
    let fields = normalizeCron(dialect, expr).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if fields.isEmpty { return nil }
    for (i, value) in fields.enumerated() {
        if i >= specs.count { break }
        if dialect == .aws && i == 0 { continue }
        let spec = specs[i]
        let parts = value.split(separator: ",").map(String.init)
        for part in parts {
            let beforeSlash = part.split(separator: "/", maxSplits: 1).first.map(String.init) ?? part
            let beforeHash = beforeSlash.split(separator: "#", maxSplits: 1).first.map(String.init) ?? beforeSlash
            for seg in beforeHash.split(separator: "-").map(String.init) {
                if let num = Int(seg), !spec.range.contains(num) {
                    return CronFieldError(
                        field: spec.name,
                        message: "\(spec.name) \(num) is out of range. \(dialect.label) allows \(spec.range.lowerBound)-\(spec.range.upperBound)."
                    )
                }
            }
        }
    }
    return nil
}

public func buildCron(dialect: CronDialect, sec: String, min: String, hour: String, day: String, month: String, weekday: String) -> String {
    var d = day
    var w = weekday
    if dialect == .quartz || dialect == .aws {
        if w == "*" || w == "?" {
            w = "?"
            if d == "?" { d = "*" }
        } else if d == "*" {
            d = "?"
        }
    } else if !dialect.hasSeconds {
        if d == "?" { d = "*" }
        if w == "?" { w = "*" }
    }
    switch dialect {
    case .unix, .cron4j: return "\(min) \(hour) \(d) \(month) \(w)"
    case .aws: return "cron(\(min) \(hour) \(d) \(month) \(w) *)"
    default: return "\(sec) \(min) \(hour) \(d) \(month) \(w)"
    }
}

private let cronDayNumberRegex = try! NSRegularExpression(pattern: #"(?<![/#\d])\d+"#)

public func cronWeekdayFor(from: CronDialect, to: CronDialect, field: String) -> String {
    let fromQuartz = from == .quartz || from == .aws
    let toQuartz = to == .quartz || to == .aws
    if fromQuartz == toQuartz { return field }
    let test = buildCron(dialect: from, sec: "0", min: "0", hour: "0", day: "*", month: "*", weekday: field)
    if (try? compileCronMatcher(from, expr: test)) == nil { return field }
    func shift(_ s: String) -> String {
        let ns = s as NSString
        var out = ""
        var last = 0
        for m in cronDayNumberRegex.matches(in: s, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let v = Int(ns.substring(with: m.range)) ?? 0
            let nv = fromQuartz ? (v - 1) : (v % 7 + 1)
            out += "\(nv)"
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }
    let unix = unixWeekday(field, base: fromQuartz ? 1 : 0, everyDay: "0-6")
    if fromQuartz {
        return unix ?? shift(field)
    }
    return shift(unix ?? field)
}

public func cronBuilderFields(dialect: CronDialect, expr: String) -> [String]? {
    if (try? compileCronMatcher(dialect, expr: expr)) == nil { return nil }
    let t = expr.trimmingCharacters(in: .whitespacesAndNewlines)
    let expanded: String
    if dialect == .aws {
        expanded = normalizeCron(dialect, t)
    } else if dialect.hasSeconds {
        expanded = t
    } else {
        expanded = "0 " + t
    }
    let f = expanded.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if f.count == 7 && isEveryDayCronField(f[6]) {
        return Array(f.dropLast())
    }
    if f.count == 6 { return f }
    return nil
}

public func toUnixFields(dialect: CronDialect, expr: String) throws -> [String] {
    var f = normalizeCron(dialect, expr).split(whereSeparator: { $0.isWhitespace }).map(String.init)
    let isQuartz = dialect == .quartz || dialect == .aws
    if dialect == .unix || dialect == .cron4j {
        guard f.count == 5 else { throw ToolError("Needs 5 fields.") }
    } else if dialect == .aws {
        guard f.count == 6 else { throw ToolError("Needs 6 fields.") }
        guard f[0] == "0" else { throw ToolError("Runs at a second other than 0; Unix cron has minute precision.") }
        if f.count == 6 && !isEveryDayCronField(f[5]) {
            throw ToolError("Fixed to year \(f[5]); Unix cron has no year field.")
        }
        f.removeFirst()
        f = Array(f.prefix(5))
    } else {
        guard f.count == 6 || f.count == 7 else { throw ToolError("Needs 6 or 7 fields.") }
        guard f[0] == "0" else { throw ToolError("Runs at a second other than 0; Unix cron has minute precision.") }
        if f.count == 7 {
            guard isEveryDayCronField(f[6]) else { throw ToolError("Fixed to year \(f[6]); Unix cron has no year field.") }
            f.removeLast()
        }
        f.removeFirst()
    }
    f = f.map { isEveryDayCronField($0) ? "*" : $0 }
    // Check L, W, # excluding month/weekday names
    for field in f {
        var upp = field.uppercased()
        for name in cronWeekdays + cronMonths { upp = upp.replacingOccurrences(of: name, with: "") }
        if upp.range(of: #"[LW#]"#, options: .regularExpression) != nil {
            throw ToolError("Uses L, W or #, which Unix cron does not have.")
        }
    }
    var five: [String] = []
    for (i, v) in f.prefix(4).enumerated() {
        let names = i == 3 ? cronMonths : []
        let starStep = i != 2 || f[4] == "*"
        five.append(unixField(v, range: cronFieldRanges[i], names: names, starStep: starStep))
    }
    let everyDay: String = (f[2] == "*" || dialect.needsBothDays) ? "*" : "0-6"
    five.append(unixWeekday(f[4], base: isQuartz ? 1 : 0, everyDay: everyDay))
    let result = five.joined(separator: " ")
    if (try? compileCronMatcher(.unix, expr: result)) == nil {
        throw ToolError("Can't be written for Unix cron.")
    }
    return five
}

private let cronUnixFieldStepRegex = try! NSRegularExpression(pattern: #"^(\w+)/(\d+)$"#)

private func unixField(_ field: String, range: ClosedRange<Int>, names: [String], starStep: Bool) -> String {
    field.split(separator: ",").map { partSub -> String in
        let part = String(partSub)
        let ns = part as NSString
        if let m = cronUnixFieldStepRegex.firstMatch(in: part, range: NSRange(location: 0, length: ns.length)) {
            let start = ns.substring(with: m.range(at: 1))
            let step = ns.substring(with: m.range(at: 2))
            let first: Int
            if let idx = names.firstIndex(of: start.uppercased()) {
                first = idx + range.lowerBound
            } else {
                first = Int(start) ?? range.lowerBound
            }
            return (first == range.lowerBound && starStep) ? "*/\(step)" : "\(first)-\(range.upperBound)/\(step)"
        }
        return wrappedRange(part, range: range, names: names) ?? part
    }.joined(separator: ",")
}

private func unixWeekday(_ field: String, base: Int, everyDay: String) -> String {
    func number(_ s: String) -> Int {
        if let idx = cronWeekdays.firstIndex(of: s.uppercased()) { return idx }
        return (Int(s) ?? 0) - base
    }
    var portable = true
    var days = Set<Int>()
    let text = field.split(separator: ",").map { partSub -> String in
        let part = String(partSub)
        let stepStr = part.split(separator: "/", maxSplits: 1).count > 1 ? String(part.split(separator: "/", maxSplits: 1)[1]) : ""
        let by = Int(stepStr) ?? 1
        if part.hasPrefix("*") {
            var x = 0
            while x <= 6 { days.insert(x); x += by }
            return part
        }
        let basePart = part.split(separator: "/", maxSplits: 1)[0].map(String.init).joined(separator: "/")
        let names = basePart.split(separator: "-").map(String.init)
        let ends = names.map(number)
        let to: Int
        if ends.count == 2 { to = ends[1] }
        else if !stepStr.isEmpty { to = 6 }
        else { to = ends[0] }
        let from = (ends[0] == 7 && to != 7) ? 0 : ends[0]
        if ends.contains(where: { $0 > 6 }) || to < from || (ends.count == 1 && !stepStr.isEmpty) {
            portable = false
        }
        let upper = to < from ? to + 7 : to
        var x = from
        while x <= upper {
            days.insert(x % 7)
            x += by
        }
        let rebuilt = names.enumerated().map { idx, nm -> String in
            if Int(nm) == nil && (from > 0 || to == 0) {
                return nm
            }
            return "\(number(nm))"
        }.joined(separator: "-")
        return rebuilt + (stepStr.isEmpty ? "" : "/\(stepStr)")
    }.joined(separator: ",")
    if portable { return text }
    if days.count == 7 { return everyDay }
    return days.sorted().map(String.init).joined(separator: ",")
}

public enum CronTarget: String, CaseIterable, Sendable {
    case crontab = "CRONTAB"
    case kubernetes = "KUBERNETES"
    case github = "GITHUB"
    case spring = "SPRING"
    case systemd = "SYSTEMD"

    public var label: String {
        switch self {
        case .crontab: return "crontab line"
        case .kubernetes: return "Kubernetes CronJob"
        case .github: return "GitHub Actions"
        case .spring: return "Spring @Scheduled"
        case .systemd: return "systemd OnCalendar"
        }
    }
}

private func requireSameDayRule(target: CronTarget, dialect: CronDialect, five: [String]) throws {
    if five[2] == "*" || five[4] == "*" { return }
    let sameRule: Bool
    switch target {
    case .spring, .systemd: sameRule = dialect.needsBothDays
    case .crontab: sameRule = !dialect.needsBothDays || five[2].hasPrefix("*") || five[4].hasPrefix("*")
    case .kubernetes, .github: sameRule = !dialect.needsBothDays
    }
    if !sameRule {
        let strict = dialect.needsBothDays ? dialect.label : target.label
        throw ToolError("Sets both day and weekday; \(strict) needs both to match, Unix cron either.")
    }
}

public func cronSnippet(target: CronTarget, dialect: CronDialect, expr: String, zoneId: String) throws -> String {
    if target == .spring {
        let six: String
        if dialect == .spring {
            six = expr.trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            let five = try toUnixFields(dialect: dialect, expr: expr)
            try requireSameDayRule(target: target, dialect: dialect, five: five)
            six = "0 " + five.joined(separator: " ")
        }
        return "@Scheduled(cron = \"\(six)\", zone = \"\(zoneId)\")"
    }
    let fiveArr = try toUnixFields(dialect: dialect, expr: expr)
    try requireSameDayRule(target: target, dialect: dialect, five: fiveArr)
    let five = fiveArr.joined(separator: " ")
    switch target {
    case .crontab:
        return "CRON_TZ=\(zoneId)\n\(five) /path/to/command"
    case .kubernetes:
        return """
        apiVersion: batch/v1
        kind: CronJob
        metadata:
          name: my-job
        spec:
          schedule: "\(five)"
          timeZone: "\(zoneId)"
          jobTemplate:
            spec:
              template:
                spec:
                  containers:
                    - name: my-job
                      image: busybox
                      command: ["/bin/sh", "-c", "echo hello"]
                  restartPolicy: OnFailure
        """
    case .github:
        return "on:\n  schedule:\n    # GitHub runs schedules in UTC.\n    - cron: \"\(five)\""
    case .systemd:
        return "[Timer]\nOnCalendar=\(try toOnCalendar(fiveArr)) \(zoneId)\nPersistent=true"
    case .spring:
        return ""
    }
}

private let systemdDays = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

public func toOnCalendar(_ f: [String]) throws -> String {
    func numbers(_ v: String, names: [String], first: Int) -> String {
        guard let regex = try? NSRegularExpression(pattern: "[A-Za-z]{3}") else { return v }
        let ns = v as NSString
        var out = ""
        var last = 0
        for m in regex.matches(in: v, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let token = ns.substring(with: m.range)
            if let idx = names.firstIndex(of: token.uppercased()) {
                out += "\(idx + first)"
            } else {
                out += token
            }
            last = m.range.location + m.range.length
        }
        out += ns.substring(from: last)
        return out
    }
    func field(_ v: String, stepStart: Int) throws -> String {
        try v.split(separator: ",").map { partSub -> String in
            let part = String(partSub)
            if part == "*" { return "*" }
            if let range = part.range(of: #"^\*/\d+$"#, options: .regularExpression) {
                let step = String(part[range.upperBound...])
                return "\(stepStart)/\(step)"
            }
            if part.range(of: #"^\d+(-\d+)?$"#, options: .regularExpression) != nil {
                return part.replacingOccurrences(of: "-", with: "..")
            }
            throw ToolError("Uses \(part), which this conversion does not handle.")
        }.joined(separator: ",")
    }
    let minF = f[0], hourF = f[1], dayF = f[2], monthF = f[3], wdF = f[4]
    let month = numbers(monthF, names: cronMonths, first: 1)
    var days: [String] = []
    if wdF != "*" {
        for part in numbers(wdF, names: cronWeekdays, first: 0).split(separator: ",").map(String.init) {
            let r = part.split(separator: "-").map(String.init)
            guard r.count <= 2 && r.allSatisfy({ $0.range(of: #"^[0-7]$"#, options: .regularExpression) != nil }) else {
                throw ToolError("Uses weekday \(part), which this conversion does not handle.")
            }
            let from = Int(r[0])!
            var to = Int(r.last!)!
            if to == 0 && from > 0 { to = 7 }
            guard from <= to else { throw ToolError("Uses weekday \(part), which this conversion does not handle.") }
            if to - from >= 6 { days.append("") }
            else if from == to { days.append(systemdDays[from]) }
            else if from == 0 { days.append("Sun,Mon" + (to > 1 ? "..\(systemdDays[to])" : "")) }
            else { days.append("\(systemdDays[from])..\(systemdDays[to])") }
        }
    }
    let weekday = (days.isEmpty || days.contains("")) ? "" : days.joined(separator: ",") + " "
    return "\(weekday)*-\(try field(month, stepStart: 1))-\(try field(dayF, stepStart: 1)) \(try field(hourF, stepStart: 0)):\(try field(minF, stepStart: 0)):00"
}

public func describeCronEnglish(_ dialect: CronDialect, expr: String) -> String {
    let norm = normalizeCron(dialect, expr)
    var f = norm.split(whereSeparator: { $0.isWhitespace }).map(String.init)
    if dialect.hasSeconds && !f.isEmpty { f.removeFirst() }
    if dialect == .aws && !f.isEmpty { f.removeFirst() }
    guard f.count == 5 else { return "Custom schedule: \(expr)" }
    let minF = f[0], hrF = f[1], dayF = f[2], moF = f[3], wdF = f[4]
    var parts: [String] = []
    if minF == "*" && hrF == "*" {
        parts.append("Every minute")
    } else if minF.hasPrefix("*/") {
        let step = String(minF.dropFirst(2))
        if hrF == "*" { parts.append("Every \(step) minutes") }
        else { parts.append("Every \(step) minutes past hour \(hrF)") }
    } else if hrF == "*" {
        parts.append("At minute \(minF) past every hour")
    } else if hrF.hasPrefix("*/") {
        let step = String(hrF.dropFirst(2))
        parts.append("At minute \(minF) every \(step) hours")
    } else {
        parts.append("At \(String(format: "%02d:%02d", Int(hrF) ?? 0, Int(minF) ?? 0))")
    }
    if dayF != "*" && dayF != "?" {
        if dayF == "L" { parts.append("on the last day of the month") }
        else if dayF == "LW" { parts.append("on the last weekday of the month") }
        else { parts.append("on day-of-month \(dayF)") }
    }
    if moF != "*" {
        parts.append("in month \(moF)")
    }
    if wdF != "*" && wdF != "?" {
        let names = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        if let d = Int(wdF), d >= 0, d <= 7 {
            parts.append("on \(names[d])")
        } else {
            let mapped = wdF.split(separator: ",").map { token -> String in
                let s = String(token)
                if s == "MON-FRI" || s == "1-5" { return "Monday through Friday" }
                if s == "SAT,SUN" || s == "SUN,SAT" { return "Saturday and Sunday" }
                if let d = Int(s), d >= 0, d <= 7 { return names[d] }
                return s
            }.joined(separator: ", ")
            parts.append("on \(mapped)")
        }
    }
    return parts.joined(separator: " ")
}

public struct CronTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "cron",
        title: "Cron Parser & Builder",
        description: "Read, build and preview cron schedules",
        sfSymbol: "calendar.badge.clock",
        category: .converters,
        keywords: ["cron", "crontab", "schedule", "quartz", "spring", "aws", "scheduler"]
    )
    public init() {}
}
