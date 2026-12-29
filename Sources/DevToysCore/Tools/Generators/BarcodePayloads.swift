// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum PayloadFieldKind: String, Sendable {
    case text = "TEXT"
    case multiline = "MULTILINE"
    case url = "URL"
    case email = "EMAIL"
    case phone = "PHONE"
    case decimal = "DECIMAL"
    case password = "PASSWORD"
}

public struct PayloadField: Equatable, Sendable {
    public let key: String
    public let label: String
    public let kind: PayloadFieldKind
    public let placeholder: String?

    public init(key: String, label: String, kind: PayloadFieldKind = .text, placeholder: String? = nil) {
        self.key = key
        self.label = label
        self.kind = kind
        self.placeholder = placeholder
    }
}

public enum PayloadType: String, CaseIterable, Sendable {
    case text = "TEXT"
    case url = "URL"
    case wifi = "WIFI"
    case contact = "CONTACT"
    case email = "EMAIL"
    case sms = "SMS"
    case phone = "PHONE"
    case geo = "GEO"
    case event = "EVENT"

    public var label: String {
        switch self {
        case .text: return "Text"
        case .url: return "Link"
        case .wifi: return "Wi-Fi"
        case .contact: return "Contact"
        case .email: return "Email"
        case .sms: return "SMS"
        case .phone: return "Phone"
        case .geo: return "Location"
        case .event: return "Event"
        }
    }

    public var fields: [PayloadField] {
        switch self {
        case .text:
            return []
        case .url:
            return [PayloadField(key: "url", label: "Link", kind: .url, placeholder: "https://example.com")]
        case .wifi:
            return [
                PayloadField(key: "ssid", label: "Network name"),
                PayloadField(key: "password", label: "Password", kind: .password)
            ]
        case .contact:
            return [
                PayloadField(key: "first", label: "First name"),
                PayloadField(key: "last", label: "Last name"),
                PayloadField(key: "phone", label: "Phone", kind: .phone),
                PayloadField(key: "email", label: "Email", kind: .email),
                PayloadField(key: "org", label: "Organization"),
                PayloadField(key: "title", label: "Job title"),
                PayloadField(key: "url", label: "Website", kind: .url),
                PayloadField(key: "address", label: "Address", kind: .multiline)
            ]
        case .email:
            return [
                PayloadField(key: "to", label: "To", kind: .email, placeholder: "name@example.com"),
                PayloadField(key: "subject", label: "Subject"),
                PayloadField(key: "body", label: "Message", kind: .multiline)
            ]
        case .sms:
            return [
                PayloadField(key: "number", label: "Phone number", kind: .phone),
                PayloadField(key: "message", label: "Message", kind: .multiline)
            ]
        case .phone:
            return [PayloadField(key: "number", label: "Phone number", kind: .phone, placeholder: "+31 20 123 4567")]
        case .geo:
            return [
                PayloadField(key: "lat", label: "Latitude", kind: .decimal, placeholder: "52.3731"),
                PayloadField(key: "lon", label: "Longitude", kind: .decimal, placeholder: "4.8922")
            ]
        case .event:
            return [
                PayloadField(key: "summary", label: "Title"),
                PayloadField(key: "location", label: "Location"),
                PayloadField(key: "start", label: "Starts", placeholder: "2026-10-17 18:00"),
                PayloadField(key: "end", label: "Ends (optional)", placeholder: "2026-10-17 19:00")
            ]
        }
    }
}

public let wifiSecurityOptions: [(String, String)] = [
    ("WPA", "WPA/WPA2"),
    ("WEP", "WEP"),
    ("nopass", "None")
]

public func wifiPasswordError(security: String, password: String) -> String? {
    if security == "nopass" { return nil }
    if password.isEmpty {
        return security == "WEP" ? "Enter the WEP key." : "Enter the Wi-Fi password."
    }
    if security == "WPA" && !(8...63).contains(password.count) {
        return "WPA passwords are 8 to 63 characters. This one has \(password.count)."
    }
    return nil
}

private func escapeWifi(_ s: String) -> String {
    var out = ""
    for ch in s {
        if ch == "\\" || ch == ";" || ch == "," || ch == ":" || ch == "\"" {
            out.append("\\")
        }
        out.append(ch)
    }
    return out
}

private func escapeVcard(_ s: String) -> String {
    s.replacingOccurrences(of: "\\", with: "\\\\")
        .replacingOccurrences(of: ",", with: "\\,")
        .replacingOccurrences(of: ";", with: "\\;")
        .replacingOccurrences(of: "\n", with: "\\n")
}

private func encodeQueryComponent(_ s: String) -> String {
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-_.!~*'()")
    return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
}

private func parseLocalDateTime(_ value: String, label: String) throws -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone.current
    formatter.dateFormat = "yyyy-MM-dd HH:mm"
    formatter.isLenient = false
    let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
    guard let date = formatter.date(from: trimmed) else {
        throw IdInspectorError.invalid(
            "Enter \(label) as year-month-day hour:minute, for example 2026-10-17 18:00. The date must exist."
        )
    }
    return date
}

private func formatIcalUtc(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyyMMdd'T'HHmmss'Z'"
    return formatter.string(from: date)
}

private func plainDegrees(_ text: String, max: Double) -> String? {
    guard text.range(of: "^[+-]?[0-9]{1,3}(\\.[0-9]+)?$", options: .regularExpression) != nil,
          let val = Double(text), val >= -max && val <= max else {
        return nil
    }
    return text.hasPrefix("+") ? String(text.dropFirst()) : text
}

public func buildPayload(type: PayloadType, fields: [String: String], timeZone: TimeZone = .current) throws -> String {
    func v(_ key: String) -> String {
        (fields[key] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
    switch type {
    case .text:
        return fields["text"] ?? ""
    case .url:
        let url = v("url")
        guard !url.isEmpty else { throw IdInspectorError.invalid("Enter a link.") }
        if url.range(of: "^([a-z][a-z0-9+.-]*://|(mailto|tel|sms|smsto|geo):)", options: [.regularExpression, .caseInsensitive]) != nil {
            return url
        }
        return "https://\(url)"
    case .wifi:
        let ssid = fields["ssid"] ?? ""
        let security = (fields["security"].flatMap { $0.isEmpty ? nil : $0 }) ?? "WPA"
        let password = fields["password"] ?? ""
        guard !ssid.isEmpty else { throw IdInspectorError.invalid("Enter the network name.") }
        if let err = wifiPasswordError(security: security, password: password) {
            throw IdInspectorError.invalid(err)
        }
        var out = "WIFI:T:\(security);S:\(escapeWifi(ssid));"
        if security != "nopass" {
            out += "P:\(escapeWifi(password));"
        }
        if fields["hidden"] == "true" {
            out += "H:true;"
        }
        out += ";"
        return out
    case .contact:
        let first = v("first")
        let last = v("last")
        let org = v("org")
        guard !first.isEmpty || !last.isEmpty || !org.isEmpty else {
            throw IdInspectorError.invalid("Enter a name or an organization.")
        }
        let combined = [first, last].filter { !$0.isEmpty }.joined(separator: " ")
        let full = combined.isEmpty ? org : combined
        var out = "BEGIN:VCARD\nVERSION:3.0\n"
        out += "N:\(escapeVcard(last));\(escapeVcard(first));;;\n"
        out += "FN:\(escapeVcard(full))\n"
        if !org.isEmpty { out += "ORG:\(escapeVcard(org))\n" }
        if !v("title").isEmpty { out += "TITLE:\(escapeVcard(v("title")))\n" }
        if !v("phone").isEmpty { out += "TEL:\(v("phone"))\n" }
        if !v("email").isEmpty { out += "EMAIL:\(v("email"))\n" }
        if !v("url").isEmpty { out += "URL:\(v("url"))\n" }
        if !v("address").isEmpty { out += "ADR:;;\(escapeVcard(v("address")));;;;\n" }
        out += "END:VCARD"
        return out
    case .email:
        let to = v("to")
        guard to.contains("@") && !to.contains(" ") else {
            throw IdInspectorError.invalid("Enter an email address, for example name@example.com.")
        }
        var params: [String] = []
        let subj = v("subject")
        if !subj.isEmpty { params.append("subject=\(encodeQueryComponent(subj))") }
        let body = v("body")
        if !body.isEmpty { params.append("body=\(encodeQueryComponent(body))") }
        return "mailto:\(to)" + (params.isEmpty ? "" : "?" + params.joined(separator: "&"))
    case .sms:
        let num = v("number")
        guard !num.isEmpty else { throw IdInspectorError.invalid("Enter a phone number.") }
        return "SMSTO:\(num.filter { $0 != " " }):\(fields["message"] ?? "")"
    case .phone:
        let number = v("number").filter { $0.isNumber || $0 == "+" || $0 == "*" || $0 == "#" }
        guard number.contains(where: { $0.isNumber }) else {
            throw IdInspectorError.invalid("Enter a phone number.")
        }
        return "tel:\(number)"
    case .geo:
        guard let lat = plainDegrees(v("lat"), max: 90.0) else {
            throw IdInspectorError.invalid("Latitude is a number from -90 to 90, for example 52.3731.")
        }
        guard let lon = plainDegrees(v("lon"), max: 180.0) else {
            throw IdInspectorError.invalid("Longitude is a number from -180 to 180, for example 4.8922.")
        }
        return "geo:\(lat),\(lon)"
    case .event:
        guard !v("summary").isEmpty else {
            throw IdInspectorError.invalid("Enter a title for the event.")
        }
        let start = try parseLocalDateTime(v("start"), label: "the start")
        let end = v("end").isEmpty ? start.addingTimeInterval(3600) : try parseLocalDateTime(v("end"), label: "the end")
        guard end >= start else {
            throw IdInspectorError.invalid("The event ends before it starts. Fix the end time.")
        }
        var out = "BEGIN:VEVENT\nSUMMARY:\(escapeVcard(v("summary")))\n"
        out += "DTSTART:\(formatIcalUtc(start))\nDTEND:\(formatIcalUtc(end))\n"
        if !v("location").isEmpty { out += "LOCATION:\(escapeVcard(v("location")))\n" }
        out += "END:VEVENT"
        return out
    }
}

// ---- Scan Interpretation ----

public struct BarcodeScanInfo: Equatable, Sendable {
    public let typeLabel: String
    public let rows: [(label: String, value: String)]

    public static func == (lhs: BarcodeScanInfo, rhs: BarcodeScanInfo) -> Bool {
        lhs.typeLabel == rhs.typeLabel && lhs.rows.count == rhs.rows.count &&
            zip(lhs.rows, rhs.rows).allSatisfy { $0.label == $1.label && $0.value == $1.value }
    }
}

private func parseWifiPayload(_ text: String) -> [String: String] {
    var res: [String: String] = [:]
    guard text.uppercased().hasPrefix("WIFI:") else { return res }
    let body = String(text.dropFirst(5))
    var i = body.startIndex
    while i < body.endIndex {
        while i < body.endIndex && (body[i] == ";" || body[i] == " ") { i = body.index(after: i) }
        guard i < body.endIndex else { break }
        let keyStart = i
        while i < body.endIndex && body[i] != ":" && body[i] != ";" { i = body.index(after: i) }
        let key = String(body[keyStart..<i]).uppercased()
        guard i < body.endIndex && body[i] == ":" else {
            if i < body.endIndex { i = body.index(after: i) }
            continue
        }
        i = body.index(after: i)
        var val = ""
        while i < body.endIndex {
            if body[i] == "\\", body.index(after: i) < body.endIndex {
                i = body.index(after: i)
                val.append(body[i])
                i = body.index(after: i)
            } else if body[i] == ";" {
                i = body.index(after: i)
                break
            } else {
                val.append(body[i])
                i = body.index(after: i)
            }
        }
        res[key] = val
    }
    return res
}

public func describeScan(format: String, text: String, timeZone: TimeZone = .current) -> BarcodeScanInfo {
    let cleaned = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
    let upper = cleaned.uppercased()

    // Wi-Fi
    if upper.hasPrefix("WIFI:") {
        let d = parseWifiPayload(cleaned)
        var rows: [(String, String)] = []
        if let ssid = d["S"], !ssid.isEmpty { rows.append(("Network", ssid)) }
        let enc = d["T"] ?? "nopass"
        rows.append(("Security", enc.lowercased() == "nopass" ? "None" : enc))
        if let pw = d["P"], !pw.isEmpty { rows.append(("Password", pw)) }
        if (d["H"] ?? "").lowercased() == "true" { rows.append(("Hidden network", "Yes")) }
        return BarcodeScanInfo(typeLabel: "Wi-Fi network", rows: rows)
    }

    // vCard / MECARD
    if upper.contains("BEGIN:VCARD") {
        var rows: [(String, String)] = []
        func unescapeV(_ v: String) -> String {
            v.replacingOccurrences(of: "\\n", with: "\n")
                .replacingOccurrences(of: "\\,", with: ",")
                .replacingOccurrences(of: "\\;", with: ";")
                .replacingOccurrences(of: "\\\\", with: "\\")
        }
        for rawLine in cleaned.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if let range = line.range(of: "FN:") , line.hasPrefix("FN:") {
                rows.append(("Name", unescapeV(String(line[range.upperBound...]))))
            } else if line.hasPrefix("N:") {
                let parts = String(line.dropFirst(2)).components(separatedBy: ";").map(unescapeV).filter { !$0.isEmpty }
                if parts.count >= 2 {
                    let name = [parts[1], parts[0]].filter { !$0.isEmpty }.joined(separator: " ")
                    if !rows.contains(where: { $0.0 == "Name" }) {
                        rows.append(("Name", name))
                    }
                }
            } else if line.hasPrefix("ORG:") {
                let val = unescapeV(String(line.dropFirst(4)))
                if !val.isEmpty { rows.append(("Organization", val)) }
            } else if line.hasPrefix("TITLE:") {
                let val = unescapeV(String(line.dropFirst(6)))
                if !val.isEmpty { rows.append(("Job title", val)) }
            } else if line.hasPrefix("TEL") , let idx = line.firstIndex(of: ":") {
                let val = String(line[line.index(after: idx)...])
                if !val.isEmpty { rows.append(("Phone", val)) }
            } else if line.hasPrefix("EMAIL") , let idx = line.firstIndex(of: ":") {
                let val = String(line[line.index(after: idx)...])
                if !val.isEmpty { rows.append(("Email", val)) }
            } else if line.hasPrefix("ADR") , let idx = line.firstIndex(of: ":") {
                let val = String(line[line.index(after: idx)...]).components(separatedBy: ";").map(unescapeV).filter { !$0.isEmpty }.joined(separator: ", ")
                if !val.isEmpty { rows.append(("Address", val)) }
            } else if line.hasPrefix("URL:") {
                let val = String(line.dropFirst(4))
                if !val.isEmpty { rows.append(("Website", val)) }
            }
        }
        return BarcodeScanInfo(typeLabel: "Contact", rows: rows)
    }

    // mailto:
    if upper.hasPrefix("MAILTO:") {
        let rest = String(cleaned.dropFirst(7))
        let parts = rest.components(separatedBy: "?")
        var rows: [(String, String)] = []
        if !parts[0].isEmpty {
            let decoded = parts[0].removingPercentEncoding ?? parts[0]
            rows.append(("To", decoded))
        }
        if parts.count > 1 {
            for kv in parts[1].components(separatedBy: "&") {
                let pair = kv.components(separatedBy: "=")
                if pair.count == 2 {
                    let key = pair[0].lowercased()
                    let val = pair[1].replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? pair[1]
                    if key == "subject" && !val.isEmpty { rows.append(("Subject", val)) }
                    else if key == "cc" && !val.isEmpty { rows.append(("Cc", val)) }
                    else if key == "body" && !val.isEmpty { rows.append(("Message", val)) }
                }
            }
        }
        return BarcodeScanInfo(typeLabel: "Email", rows: rows)
    }

    // SMSTO: / SMS:
    if upper.hasPrefix("SMSTO:") || upper.hasPrefix("SMS:") {
        let rest = String(cleaned.drop(while: { $0 != ":" }).dropFirst())
        let parts = rest.components(separatedBy: ":")
        var rows: [(String, String)] = []
        if !parts[0].isEmpty { rows.append(("To", parts[0])) }
        if parts.count > 1 {
            let msg = parts[1...].joined(separator: ":")
            if !msg.isEmpty { rows.append(("Message", msg)) }
        }
        return BarcodeScanInfo(typeLabel: "SMS", rows: rows)
    }

    // tel:
    if upper.hasPrefix("TEL:") {
        let num = (String(cleaned.dropFirst(4)).removingPercentEncoding ?? String(cleaned.dropFirst(4)))
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return BarcodeScanInfo(typeLabel: "Phone number", rows: [("Number", num)])
    }

    // geo:
    if upper.hasPrefix("GEO:") {
        let rest = String(cleaned.dropFirst(4))
        let parts = rest.components(separatedBy: "?")
        let coords = parts[0].components(separatedBy: ",")
        var rows: [(String, String)] = []
        if coords.count >= 2 {
            rows.append(("Latitude", coords[0].trimmingCharacters(in: .whitespaces)))
            rows.append(("Longitude", coords[1].trimmingCharacters(in: .whitespaces)))
            if coords.count >= 3, let alt = Double(coords[2]), alt > 0 {
                rows.append(("Altitude", "\(coords[2]) m"))
            }
        }
        if parts.count > 1 && !parts[1].isEmpty {
            rows.append(("Query", parts[1]))
        }
        return BarcodeScanInfo(typeLabel: "Location", rows: rows)
    }

    // VEVENT
    if upper.contains("BEGIN:VEVENT") {
        var rows: [(String, String)] = []
        func parseIcal(_ s: String) -> String {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            for fmt in ["yyyyMMdd'T'HHmmss'Z'", "yyyyMMdd'T'HHmmss", "yyyyMMdd"] {
                f.dateFormat = fmt
                f.timeZone = fmt.hasSuffix("Z") ? TimeZone(secondsFromGMT: 0) : timeZone
                if let d = f.date(from: s) {
                    if fmt == "yyyyMMdd" {
                        f.dateFormat = "yyyy-MM-dd"
                    } else {
                        f.dateFormat = "yyyy-MM-dd HH:mm"
                    }
                    return f.string(from: d)
                }
            }
            return s
        }
        for rawLine in cleaned.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if let idx = line.firstIndex(of: ":") {
                let key = String(line[..<idx]).uppercased()
                let val = String(line[line.index(after: idx)...])
                switch key {
                case "SUMMARY": rows.append(("Title", val))
                case "DTSTART": rows.append(("Starts", parseIcal(val)))
                case "DTEND": rows.append(("Ends", parseIcal(val)))
                case "LOCATION": rows.append(("Location", val))
                case "DESCRIPTION": rows.append(("Description", val))
                default: break
                }
            }
        }
        return BarcodeScanInfo(typeLabel: "Event", rows: rows)
    }

    // ISBN (978/979 13-digit)
    var digitsOnly = ""
    if cleaned.hasPrefix("978") || cleaned.hasPrefix("979") {
        digitsOnly = cleaned.filter { $0.isNumber || $0 == "-" }
        if digitsOnly.count == 13 {
            return BarcodeScanInfo(typeLabel: "Book (ISBN)", rows: [("ISBN", digitsOnly)])
        }
    }

    // URL vs plain text
    if upper.hasPrefix("HTTP://") || upper.hasPrefix("HTTPS://") || cleaned.contains("://"),
       let url = URL(string: cleaned), let scheme = url.scheme, !scheme.isEmpty {
        var rows: [(String, String)] = [("Link", cleaned)]
        if let host = url.host, !host.isEmpty {
            rows.append(("Title", host))
        }
        return BarcodeScanInfo(typeLabel: "Link", rows: rows)
    }

    return BarcodeScanInfo(typeLabel: "Text", rows: [])
}

// ---- Barcode Metadata & Validation ----

public enum BarcodeKind: String, CaseIterable, Sendable {
    case qr = "QR"
    case dataMatrix = "DATA_MATRIX"
    case aztec = "AZTEC"
    case pdf417 = "PDF_417"
    case code128 = "CODE_128"
    case code39 = "CODE_39"
    case code93 = "CODE_93"
    case ean13 = "EAN_13"
    case ean8 = "EAN_8"
    case upcA = "UPC_A"
    case upcE = "UPC_E"
    case itf = "ITF"
    case codabar = "CODABAR"

    public var label: String {
        switch self {
        case .qr: return "QR code"
        case .dataMatrix: return "Data Matrix"
        case .aztec: return "Aztec"
        case .pdf417: return "PDF417"
        case .code128: return "Code 128"
        case .code39: return "Code 39"
        case .code93: return "Code 93"
        case .ean13: return "EAN-13"
        case .ean8: return "EAN-8"
        case .upcA: return "UPC-A"
        case .upcE: return "UPC-E"
        case .itf: return "ITF"
        case .codabar: return "Codabar"
        }
    }

    public var is2D: Bool {
        switch self {
        case .qr, .dataMatrix, .aztec, .pdf417: return true
        default: return false
        }
    }

    public var quiet: Int { is2D ? 2 : 10 }

    public var example: String {
        switch self {
        case .qr, .dataMatrix, .aztec, .pdf417: return ""
        case .code128: return "DEVTOYS-128"
        case .code39: return "DEVTOYS 39"
        case .code93: return "DEVTOYS93"
        case .ean13: return "590123412345"
        case .ean8: return "9638507"
        case .upcA: return "03600029145"
        case .upcE: return "0123456"
        case .itf: return "12345678"
        case .codabar: return "A40156B"
        }
    }

    public var hasErrorCorrection: Bool {
        self == .qr || self == .aztec || self == .pdf417
    }

    public var supportsGs1: Bool {
        self == .code128 || self == .dataMatrix
    }

    public var digitsOnly: Bool {
        self == .ean13 || self == .ean8 || self == .upcA || self == .upcE || self == .itf
    }
}

public enum EcLevel: String, CaseIterable, Sendable {
    case l = "L"
    case m = "M"
    case q = "Q"
    case h = "H"

    public var qrPercent: Int {
        switch self { case .l: return 7; case .m: return 15; case .q: return 25; case .h: return 30 }
    }
    public var aztecPercent: Int {
        switch self { case .l: return 10; case .m: return 23; case .q: return 36; case .h: return 50 }
    }
    public var pdfLevel: Int {
        switch self { case .l: return 1; case .m: return 2; case .q: return 4; case .h: return 6 }
    }

    public func describe(_ kind: BarcodeKind) -> String {
        switch kind {
        case .qr: return "Recovers about \(qrPercent)% of damaged modules."
        case .aztec: return "\(aztecPercent)% of the symbol is error correction."
        case .pdf417: return "Error correction level \(pdfLevel) of 8."
        default: return ""
        }
    }
}

public enum DmShape: String, CaseIterable, Sendable {
    case auto = "AUTO"
    case square = "SQUARE"
    case rectangle = "RECTANGLE"

    public var label: String {
        switch self { case .auto: return "Auto"; case .square: return "Square"; case .rectangle: return "Rectangle" }
    }
}

public struct BarcodeOptions: Equatable, Sendable {
    public var ec: EcLevel
    public var dmShape: DmShape
    public var pdfCompact: Bool
    public var gs1: Bool

    public init(ec: EcLevel = .m, dmShape: DmShape = .auto, pdfCompact: Bool = false, gs1: Bool = false) {
        self.ec = ec
        self.dmShape = dmShape
        self.pdfCompact = pdfCompact
        self.gs1 = gs1
    }
}

private let max1DChars = 80
private let code39Chars = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ -.$/+%"
private let codabarBody = "0123456789-$:/.+"
private let codabarGuards = "ABCDTN*E"

public func needsUtf8(_ input: String) -> Bool {
    input.unicodeScalars.contains { $0.value > 0xFF }
}

public func gtinCheckDigit(_ data: String) -> Character {
    var sum = 0
    let rev = Array(data.reversed())
    for (i, c) in rev.enumerated() {
        let d = Int(c.asciiValue ?? 48) - 48
        sum += d * ((i % 2 == 0) ? 3 : 1)
    }
    let check = (10 - (sum % 10)) % 10
    return Character(String(check))
}

private func gtinDataLength(_ kind: BarcodeKind) -> Int? {
    switch kind {
    case .ean13: return 12
    case .ean8, .upcE: return 7
    case .upcA: return 11
    default: return nil
    }
}

private func upceToUpca(_ upce7: String) -> String {
    let chars = Array(upce7)
    guard chars.count >= 7 else { return "0" + upce7 + "00000" }
    let ns = String(chars[0])
    let m1 = chars[1], m2 = chars[2], m3 = chars[3]
    let p1 = chars[4], p2 = chars[5], p3 = chars[6]
    switch p3 {
    case "0", "1", "2":
        return ns + m1 + m2 + p3 + "0000" + m3 + p1 + p2
    case "3":
        return ns + m1 + m2 + m3 + "00000" + p1 + p2
    case "4":
        return ns + m1 + m2 + m3 + p1 + "00000" + p2
    default: // 5..9
        return ns + m1 + m2 + m3 + p1 + p2 + "0000" + p3
    }
}

private func checkDigitFor(_ kind: BarcodeKind, data: String) -> Character {
    if kind == .upcE {
        let upca11 = upceToUpca(data + "0")
        let withoutCheck = String(upca11.prefix(11))
        return gtinCheckDigit(withoutCheck)
    }
    return gtinCheckDigit(data)
}

public func withCheckDigit(_ input: String, kind: BarcodeKind) -> String {
    guard let len = gtinDataLength(kind) else { return input }
    guard input.count == len, input.allSatisfy({ $0.isASCII && $0.isNumber }) else { return input }
    return input + String(checkDigitFor(kind, data: input))
}

public func validateBarcodeInput(_ input: String, kind: BarcodeKind) -> String? {
    if input.isEmpty { return nil }
    let digitsOnly = input.allSatisfy { $0.isASCII && $0.isNumber }
    if let len = gtinDataLength(kind) {
        if !digitsOnly { return "\(kind.label) takes digits only, for example \(kind.example)." }
        if kind == .upcE && input.first != "0" && input.first != "1" {
            return "UPC-E numbers start with 0 or 1."
        }
        if input.count != len && input.count != len + 1 {
            return "\(kind.label) takes \(len) digits, or \(len + 1) with the check digit. You entered \(input.count)."
        }
        if input.count == len + 1 {
            let expected = checkDigitFor(kind, data: String(input.dropLast()))
            if input.last != expected {
                return "The check digit should be \(expected), not \(input.last!). Fix it or remove it to have it added."
            }
        }
        return nil
    }
    switch kind {
    case .itf:
        if !digitsOnly { return "ITF takes digits only." }
        if input.count % 2 != 0 { return "ITF needs an even number of digits. Add a leading 0." }
    case .code39:
        if let bad = input.first(where: { !code39Chars.contains($0) }) {
            return "Code 39 supports 0-9, A-Z, space and - . $ / + %. Remove '\(bad)' or use Code 128."
        }
    case .code93, .code128:
        if let bad = input.first(where: { ($0.asciiValue ?? 128) > 127 }) {
            return "\(kind.label) supports ASCII characters only. Remove '\(bad)' or use a QR code."
        }
    case .codabar:
        let body: String
        if input.count >= 2,
           let f = input.first?.uppercased().first, let l = input.last?.uppercased().first,
           codabarGuards.contains(f) && codabarGuards.contains(l) {
            body = String(input.dropFirst().dropLast())
        } else {
            body = input
        }
        if let bad = body.first(where: { !codabarBody.contains($0) }) {
            return "Codabar supports 0-9 and - $ : / . +, with optional A-D start and stop characters. Remove '\(bad)'."
        }
    case .pdf417:
        if input.unicodeScalars.contains(where: { $0.value > 0xFFFF }) {
            return "\(kind.label) cannot encode emoji. Remove them or use a QR or Aztec code."
        }
    default:
        break
    }
    if !kind.is2D && input.count > max1DChars {
        return "\(kind.label) holds at most \(max1DChars) characters. You entered \(input.count)."
    }
    return nil
}

public struct BarcodeLayout: Equatable, Sendable {
    public let cols: Int
    public let rows: Int
    public let qx: Int
    public let qy: Int
    public let barRows: Int
    public let textRows: Int
}

public func barcodeLayout(matrix: BitMatrix, quiet: Int, withText: Bool) -> BarcodeLayout {
    let oneD = matrix.height == 1
    let bar = oneD ? max(matrix.width * 2 / 5, 20) : matrix.height
    let qy = oneD ? min(quiet, 4) : quiet
    let text = (oneD && withText) ? 12 : 0
    return BarcodeLayout(
        cols: matrix.width + 2 * quiet,
        rows: bar + 2 * qy + text,
        qx: quiet,
        qy: qy,
        barRows: bar,
        textRows: text
    )
}

public struct ExportSize: Equatable, Sendable {
    public let scale: Int
    public let padX: Int
    public let padY: Int
    public let width: Int
    public let height: Int
}

public func exportSize(layout: BarcodeLayout, target: Int) -> ExportSize {
    let long = max(layout.cols, layout.rows)
    let scale = max(1, target / max(1, long))
    let extra = max(0, target - long * scale)
    return ExportSize(
        scale: scale,
        padX: extra / 2,
        padY: extra / 2,
        width: layout.cols * scale + extra,
        height: layout.rows * scale + extra
    )
}

public func barcodeSvg(matrix: BitMatrix, layout: BarcodeLayout, fg: String, bg: String?, text: String?) -> String {
    var out = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(layout.cols) \(layout.rows)\" width=\"\(layout.cols * 8)\" height=\"\(layout.rows * 8)\" shape-rendering=\"crispEdges\">"
    if let bg = bg { out += "<rect width=\"100%\" height=\"100%\" fill=\"\(bg)\"/>" }
    out += "<path fill=\"\(fg)\" d=\""
    let runHeight = matrix.height == 1 ? layout.barRows : 1
    for y in 0..<matrix.height {
        var x = 0
        while x < matrix.width {
            if !matrix.get(x, y) { x += 1; continue }
            let start = x
            while x < matrix.width && matrix.get(x, y) { x += 1 }
            out += "M\(start + layout.qx),\(y + layout.qy)h\(x - start)v\(runHeight)h\(start - x)z"
        }
    }
    out += "\"/>"
    if let text = text, layout.textRows > 0 {
        let escaped = text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
        let fit = Double(text.count) * 9.0 * 0.6 > Double(matrix.width)
            ? " textLength=\"\(matrix.width)\" lengthAdjust=\"spacingAndGlyphs\""
            : ""
        out += "<text x=\"\(Double(layout.cols) / 2.0)\" y=\"\(layout.qy + layout.barRows + 10)\" font-family=\"monospace\" font-size=\"9\" text-anchor=\"middle\" fill=\"\(fg)\"\(fit)>\(escaped)</text>"
    }
    out += "</svg>"
    return out
}

public struct ScanHit: Equatable, Hashable, Sendable {
    public let format: String
    public let text: String
    public let ecLevel: String?

    public init(format: String, text: String, ecLevel: String? = nil) {
        self.format = format
        self.text = text
        self.ecLevel = ecLevel
    }

    public var isSecret: Bool {
        let t = text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text
        let lower = t.lowercased()
        return lower.hasPrefix("wifi:") || lower.hasPrefix("otpauth://") || lower.hasPrefix("otpauth-migration://")
    }
}

public func packHits(_ hits: [ScanHit]) -> String {
    hits.map { "\($0.format) \($0.ecLevel ?? "") \($0.text.utf16.count) \($0.text)" }.joined()
}

public func unpackHits(_ packed: String) -> [ScanHit] {
    let ns = packed as NSString
    var at = 0
    var hits: [ScanHit] = []
    while at < ns.length {
        let rest = ns.substring(from: at)
        let parts = rest.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 3, let len = Int(parts[2]) else { break }
        let start = at + parts[0].utf16.count + parts[1].utf16.count + parts[2].utf16.count + 3
        let end = min(ns.length, start + len)
        let text = ns.substring(with: NSRange(location: start, length: max(0, end - start)))
        at = end
        hits.append(ScanHit(format: parts[0], text: text, ecLevel: parts[1].isEmpty ? nil : parts[1]))
    }
    return hits
}

public func formatLabel(_ format: String) -> String {
    if let k = BarcodeKind(rawValue: format) { return k.label }
    return format
}

public final class QrGeneratorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "qr-gen",
        title: "QR & Barcode Generator",
        description: "Make and scan QR codes and barcodes",
        sfSymbol: "qrcode",
        category: .generators,
        keywords: ["qr", "barcode", "generator", "scanner", "scan", "ean", "upc", "datamatrix", "aztec", "pdf417", "code128", "wifi", "vcard"],
        accepts: [.text, .image]
    )
    public init() {}
}
