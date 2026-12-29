// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum UrlMode: String, CaseIterable, Sendable {
    case component = "COMPONENT"
    case full = "FULL"
    case form = "FORM"

    public var label: String {
        switch self {
        case .component: return "Component"
        case .full: return "Full URL"
        case .form: return "Form"
        }
    }
}

private func percentEncode(_ input: String, keep: String) -> String {
    var out = ""
    let keepSet = Set(keep.utf8)
    for b in input.utf8 {
        if (b >= 48 && b <= 57) || (b >= 65 && b <= 90) || (b >= 97 && b <= 122) || keepSet.contains(b) {
            out.append(Character(UnicodeScalar(b)))
        } else {
            out += String(format: "%%%02X", b)
        }
    }
    return out
}

public func urlEncode(_ input: String, mode: UrlMode = .component) -> String {
    switch mode {
    case .component:
        return percentEncode(input, keep: "-_.~")
    case .full:
        return percentEncode(input, keep: "-_.~!*'();/?:@&=+$,#")
    case .form:
        return percentEncode(input, keep: "-_.*").replacingOccurrences(of: "%20", with: "+")
    }
}

private let lonePercentRegex = try! NSRegularExpression(pattern: #"%(?![0-9A-Fa-f]{2})"#)

public func urlDecode(_ input: String) -> String {
    let ns = input as NSString
    let escaped = lonePercentRegex.stringByReplacingMatches(
        in: input,
        range: NSRange(location: 0, length: ns.length),
        withTemplate: "%25"
    )
    var bytes: [UInt8] = []
    let chars = Array(escaped.utf8)
    var i = 0
    while i < chars.count {
        let b = chars[i]
        if b == 43 { // '+'
            bytes.append(0x20)
            i += 1
        } else if b == 37 && i + 2 < chars.count, // '%'
                  let hi = hexDigitValue(Character(UnicodeScalar(chars[i + 1]))),
                  let lo = hexDigitValue(Character(UnicodeScalar(chars[i + 2]))) {
            bytes.append((hi << 4) | lo)
            i += 3
        } else {
            bytes.append(b)
            i += 1
        }
    }
    return String(decoding: bytes, as: UTF8.self)
}

public func urlDecodeLiteralPlus(_ input: String) -> String {
    urlDecode(input.replacingOccurrences(of: "+", with: "%2B"))
}

public func urlDecodeWarning(_ input: String) -> String? {
    let ns = input as NSString
    if lonePercentRegex.firstMatch(in: input, range: NSRange(location: 0, length: ns.length)) != nil {
        return "Some '%' signs are not followed by two hex digits; they were kept as they are."
    }
    var bytes: [UInt8] = []
    let chars = Array(input)
    var i = 0
    while i < chars.count {
        if chars[i] == "%" && i + 2 < chars.count {
            let s = String(chars[(i + 1)...(i + 2)])
            if let v = UInt8(s, radix: 16) {
                bytes.append(v)
            }
            i += 3
        } else {
            bytes.append(contentsOf: Array(String(chars[i]).utf8))
            i += 1
        }
    }
    if String(data: Data(bytes), encoding: .utf8) == nil {
        return "The escapes are not valid UTF-8; invalid bytes are shown as \u{FFFD}."
    }
    return nil
}

public func urlDecodeRepeatedly(_ input: String) -> String {
    var current = input
    for _ in 0..<10 {
        let next = urlDecode(current)
        if next == current { return current }
        current = next
    }
    return current
}

public struct UrlParts: Equatable, Sendable {
    public let scheme: String?
    public let userInfo: String?
    public let host: String?
    public let port: String?
    public let path: String
    public let query: String?
    public let fragment: String?

    public var params: [(String, String)] {
        guard let query = query else { return [] }
        return query.split(separator: "&", omittingEmptySubsequences: true).map { pair in
            let s = String(pair)
            if let eq = s.firstIndex(of: "=") {
                return (urlDecode(String(s[..<eq])), urlDecode(String(s[s.index(after: eq)...])))
            }
            return (urlDecode(s), "")
        }
    }
}

public func parseUrl(_ url: String) -> UrlParts? {
    let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
    let regex = try! NSRegularExpression(pattern: #"^(([^:/?#]+):)?(//([^/?#]*))?([^?#]*)(\?([^#]*))?(#(.*))?"#)
    let ns = trimmed as NSString
    guard let m = regex.firstMatch(in: trimmed, range: NSRange(location: 0, length: ns.length)) else {
        return nil
    }
    func group(_ i: Int) -> String? {
        guard i < m.numberOfRanges, m.range(at: i).location != NSNotFound else { return nil }
        return ns.substring(with: m.range(at: i))
    }
    let authority = group(4)
    let hostPort: String? = authority.flatMap { auth in
        if let at = auth.lastIndex(of: "@") {
            return String(auth[auth.index(after: at)...])
        }
        return auth
    }
    var portSep = -1
    if let hp = hostPort {
        if hp.hasPrefix("[") {
            if let range = hp.range(of: "]:") {
                portSep = hp.distance(from: hp.startIndex, to: range.lowerBound) + 1
            }
        } else if let colon = hp.lastIndex(of: ":") {
            portSep = hp.distance(from: hp.startIndex, to: colon)
        }
    }
    let hpChars = hostPort.map { Array($0) } ?? []
    let host: String?
    let port: String?
    if portSep >= 0 {
        host = String(hpChars[..<portSep])
        port = String(hpChars[(portSep + 1)...])
    } else {
        host = hostPort
        port = nil
    }
    let userInfo: String? = authority.flatMap { auth in
        guard let at = auth.lastIndex(of: "@") else { return nil }
        return String(auth[..<at])
    }
    return UrlParts(
        scheme: group(2),
        userInfo: userInfo,
        host: host,
        port: port,
        path: group(5) ?? "",
        query: group(7),
        fragment: group(9)
    )
}

private let trackingParams: Set<String> = [
    "fbclid", "gclid", "dclid", "gbraid", "wbraid", "msclkid", "yclid", "igshid",
    "mc_cid", "mc_eid", "_ga", "_gl"
]

public func isTrackingParam(_ name: String) -> Bool {
    name.hasPrefix("utm_") || trackingParams.contains(name)
}

public func stripTracking(_ url: String) -> String {
    let trimmed = url.trimmingCharacters(in: .whitespacesAndNewlines)
    let hashIdx = trimmed.firstIndex(of: "#")
    let beforeFragment = hashIdx != nil ? String(trimmed[..<hashIdx!]) : trimmed
    let fragment = hashIdx != nil ? String(trimmed[hashIdx!...]) : ""
    guard let qIdx = beforeFragment.firstIndex(of: "?") else { return trimmed }
    let base = String(beforeFragment[..<qIdx])
    let queryPart = String(beforeFragment[beforeFragment.index(after: qIdx)...])
    let kept = queryPart.split(separator: "&").map(String.init).filter { !$0.isEmpty }.filter { item in
        let key = item.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? ""
        return !isTrackingParam(urlDecode(key))
    }
    return base + (kept.isEmpty ? "" : "?" + kept.joined(separator: "&")) + fragment
}

public struct UrlEncoderTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "url",
        title: "URL Encoder / Decoder",
        description: "Percent-encode, decode and parse URLs",
        sfSymbol: "link",
        category: .encodersDecoders,
        keywords: ["url", "encode", "parse", "query", "utm", "percent"],
        accepts: [.text]
    )
    public init() {}
}
