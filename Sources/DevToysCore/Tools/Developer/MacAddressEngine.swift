// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let minOuiPrefixes = 1000

public func isOuiListing(_ map: [String: String]) -> Bool {
    map.count >= minOuiPrefixes
}

public func parseOui(_ lines: [String]) -> [String: String] {
    var map: [String: String] = [:]
    for line in lines {
        guard let range = line.range(of: "(base 16)") else { continue }
        let idx = line.distance(from: line.startIndex, to: range.lowerBound)
        if idx < 6 { continue }
        let prefix = String(line.prefix(6))
        if !prefix.allSatisfy({ ($0 >= "0" && $0 <= "9") || ($0 >= "A" && $0 <= "F") }) { continue }
        let vendorStart = line.index(range.lowerBound, offsetBy: 9, limitedBy: line.endIndex) ?? line.endIndex
        let vendor = String(line[vendorStart...]).trimmingCharacters(in: .whitespacesAndNewlines)
        if !vendor.isEmpty && map[prefix] == nil {
            map[prefix] = vendor
        }
    }
    return map
}

private let macRegex = try! NSRegularExpression(
    pattern: #"(?i)(?<![0-9a-f:])(?:[0-9a-f]{1,2}(?::[0-9a-f]{1,2}){5}|[0-9a-f]{2}(?:-[0-9a-f]{2}){5}|[0-9a-f]{4}\.[0-9a-f]{4}\.[0-9a-f]{4}|[0-9a-f]{12})(?![0-9a-f:])"#
)

public struct MacInput: Equatable, Sendable {
    public let macs: [String]
    public let fromIpv6: Bool

    public init(macs: [String], fromIpv6: Bool = false) {
        self.macs = macs
        self.fromIpv6 = fromIpv6
    }
}

public func macsFromInput(_ text: String) -> MacInput {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let ns = t as NSString
    var found: [String] = []
    for m in macRegex.matches(in: t, range: NSRange(location: 0, length: ns.length)) {
        let raw = ns.substring(with: m.range)
        // Format into 12 uppercase hex digits
        let cleaned: String
        if raw.contains(":") {
            cleaned = raw.split(separator: ":").map { part -> String in
                let p = String(part)
                return p.count == 1 ? "0" + p : p
            }.joined().uppercased()
        } else if raw.contains("-") {
            cleaned = raw.replacingOccurrences(of: "-", with: "").uppercased()
        } else if raw.contains(".") {
            cleaned = raw.replacingOccurrences(of: ".", with: "").uppercased()
        } else {
            cleaned = raw.uppercased()
        }
        if !found.contains(cleaned) { found.append(cleaned) }
    }
    if !found.isEmpty { return MacInput(macs: found, fromIpv6: false) }
    let tokens = t.components(separatedBy: CharacterSet(charactersIn: " \t\r\n,")).filter { $0.contains(":") }
    var fromV6: [String] = []
    for tok in tokens {
        let beforeSlash = tok.split(separator: "/", maxSplits: 1).first.map(String.init) ?? tok
        if let bytes = parseIpv6Bytes(beforeSlash), let mac = eui64ToMac(bytes) {
            if !fromV6.contains(mac) { fromV6.append(mac) }
        }
    }
    if !fromV6.isEmpty { return MacInput(macs: fromV6, fromIpv6: true) }
    let hex = t.uppercased().filter { ($0 >= "0" && $0 <= "9") || ($0 >= "A" && $0 <= "F") }
    if hex.count == 12 { return MacInput(macs: [hex], fromIpv6: false) }
    return MacInput(macs: [], fromIpv6: false)
}

public func firstOctet(_ mac: String) -> Int {
    Int(mac.prefix(2), radix: 16) ?? 0
}

public func isLocalMac(_ mac: String) -> Bool {
    (firstOctet(mac) & 2) != 0
}

public func macKind(_ mac: String) -> String {
    if mac == "FFFFFFFFFFFF" { return "broadcast" }
    if (firstOctet(mac) & 1) != 0 { return "multicast" }
    return "unicast"
}

public func vendorName(_ mac: String, vendors: [String: String]?) -> String {
    if macKind(mac) == "broadcast" { return "None: broadcast address" }
    if isLocalMac(mac) {
        return macKind(mac) == "multicast" ? "None: multicast address" : "None: locally administered"
    }
    guard let v = vendors else { return "Looking up..." }
    if v.isEmpty { return "No vendor list imported" }
    return v[String(mac.prefix(6))] ?? "Not in the imported list"
}

public func formatMac(_ mac: String, separator: String) -> String {
    let chars = Array(mac)
    var parts: [String] = []
    var i = 0
    while i + 1 < chars.count {
        parts.append(String(chars[i...i+1]))
        i += 2
    }
    return parts.joined(separator: separator)
}

public func macToEui64(_ mac: String) -> [Int] {
    var bytes = stridedHexBytes(mac)
    bytes[0] ^= 2
    let e = Array(bytes[0..<3]) + [0xFF, 0xFE] + Array(bytes[3..<6])
    var out: [Int] = []
    for i in stride(from: 0, to: 8, by: 2) {
        out.append((e[i] << 8) | e[i + 1])
    }
    return out
}

private func stridedHexBytes(_ mac: String) -> [Int] {
    let chars = Array(mac)
    var out: [Int] = []
    var i = 0
    while i + 1 < chars.count {
        if let v = Int(String(chars[i...i+1]), radix: 16) {
            out.append(v)
        }
        i += 2
    }
    return out
}

public func eui64ToMac(_ addr: [UInt8]) -> String? {
    guard addr.count == 16, addr[11] == 0xFF, addr[12] == 0xFE else { return nil }
    var b = [8, 9, 10, 13, 14, 15].map { Int(addr[$0]) }
    b[0] ^= 2
    return b.map { String(format: "%02X", $0) }.joined()
}

public func macRows(_ mac: String, vendor: String, fromIpv6: Bool) -> [(String, String)] {
    let eui = macToEui64(mac)
    var rows: [(String, String)] = []
    if fromIpv6 { rows.append(("MAC address", formatMac(mac, separator: ":"))) }
    rows.append(("Vendor", vendor))
    let kind = macKind(mac)
    rows.append(("Type", kind.prefix(1).uppercased() + kind.dropFirst()))
    rows.append(("Administration", isLocalMac(mac) ? "Local (U/L bit set)" : "Universal (vendor assigned)"))
    rows.append(("Colon separated", formatMac(mac, separator: ":")))
    rows.append(("Hyphen separated", formatMac(mac, separator: "-")))
    let cisco = stride(from: 0, to: 12, by: 4).map { start -> String in
        let s = mac.index(mac.startIndex, offsetBy: start)
        let e = mac.index(s, offsetBy: 4)
        return String(mac[s..<e])
    }.joined(separator: ".").lowercased()
    rows.append(("Cisco dot format", cisco))
    rows.append(("EUI-64 interface ID", eui.map { String($0, radix: 16) }.joined(separator: ":")))
    rows.append(("IPv6 link-local (SLAAC)", formatIpv6Hextets([0xFE80, 0, 0, 0] + eui)))
    return rows
}

public func macListCsv(_ macs: [String], vendors: [String: String]?) -> String {
    var lines = ["mac,vendor,type,administration"]
    for m in macs {
        let cols = [formatMac(m, separator: ":"), vendorName(m, vendors: vendors), macKind(m), isLocalMac(m) ? "local" : "universal"]
        lines.append(cols.map { v in
            if v.contains(",") || v.contains("\"") {
                return "\"" + v.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return v
        }.joined(separator: ","))
    }
    return lines.joined(separator: "\n")
}

public struct MacAddressTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "mac",
        title: "MAC Address Lookup",
        description: "Format a MAC address and find its vendor",
        sfSymbol: "cable.connector",
        category: .networkSystem,
        keywords: ["mac", "address", "format", "oui", "vendor", "eui-64", "arp"]
    )
    public init() {}
}
