// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public struct IpAddr: Equatable, Hashable, CustomStringConvertible, Sendable {
    public let value: BigInt
    public let v6: Bool

    public init(value: BigInt, v6: Bool) {
        self.value = value
        self.v6 = v6
    }

    public var bits: Int { v6 ? 128 : 32 }
    public var description: String { formatIp(self) }
}

public struct Cidr: Equatable, Hashable, CustomStringConvertible, Sendable {
    public let ip: IpAddr
    public let prefix: Int

    public init(ip: IpAddr, prefix: Int) {
        self.ip = ip
        self.prefix = prefix
    }

    public var first: IpAddr {
        IpAddr(value: ip.value.bitwiseAnd(prefixMask(ip.bits, prefix)), v6: ip.v6)
    }

    public var last: IpAddr {
        IpAddr(value: first.value.bitwiseOr(hostMask(ip.bits, prefix)), v6: ip.v6)
    }

    public var size: BigInt {
        BigInt.one << (ip.bits - prefix)
    }

    public func contains(_ a: IpAddr) -> Bool {
        a.v6 == ip.v6 && a.value >= first.value && a.value <= last.value
    }

    public var description: String { "\(formatIp(first))/\(prefix)" }
}

public func hostMask(_ bits: Int, _ prefix: Int) -> BigInt {
    (BigInt.one << (bits - prefix)) - BigInt.one
}

public func prefixMask(_ bits: Int, _ prefix: Int) -> BigInt {
    hostMask(bits, 0).bitwiseXor(hostMask(bits, prefix))
}

public func parseIpv4(_ s: String) -> UInt32? {
    let parts = s.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
    if parts.count != 4 { return nil }
    var v: UInt32 = 0
    for p in parts {
        if p.isEmpty || p.count > 3 || !p.allSatisfy({ $0 >= "0" && $0 <= "9" }) { return nil }
        guard let n = UInt32(p), n <= 255 else { return nil }
        v = (v << 8) | n
    }
    return v
}

public func parseIpv6Bytes(_ s: String) -> [UInt8]? {
    if s.hasSuffix("%") { return nil }
    var str = s
    if let pct = str.firstIndex(of: "%") {
        if pct == str.index(before: str.endIndex) { return nil }
        str = String(str[..<pct])
    }
    guard let lastColon = str.lastIndex(of: ":") else { return nil }
    let tail = String(str[str.index(after: lastColon)...])
    if tail.contains(".") {
        guard let v = parseIpv4(tail) else { return nil }
        let hi = String((v >> 16) & 0xFFFF, radix: 16)
        let lo = String(v & 0xFFFF, radix: 16)
        str = String(str[..<lastColon]) + ":" + hi + ":" + lo
    }
    func groups(_ part: String) -> [Int]? {
        if part.isEmpty { return [] }
        var out: [Int] = []
        for g in part.split(separator: ":", omittingEmptySubsequences: false) {
            if g.isEmpty || g.count > 4 { return nil }
            guard let v = Int(g, radix: 16) else { return nil }
            out.append(v)
        }
        return out
    }
    let hextets: [Int]
    if let dc = str.range(of: "::") {
        if str.range(of: "::", range: dc.upperBound..<str.endIndex) != nil { return nil }
        let headPart = String(str[..<dc.lowerBound])
        let restPart = String(str[dc.upperBound...])
        guard let head = groups(headPart), let rest = groups(restPart) else { return nil }
        if head.count + rest.count > 7 { return nil }
        let zeros = [Int](repeating: 0, count: 8 - head.count - rest.count)
        hextets = head + zeros + rest
    } else {
        guard let g = groups(str), g.count == 8 else { return nil }
        hextets = g
    }
    var bytes = [UInt8](repeating: 0, count: 16)
    for (i, h) in hextets.enumerated() {
        bytes[i * 2] = UInt8((h >> 8) & 0xFF)
        bytes[i * 2 + 1] = UInt8(h & 0xFF)
    }
    return bytes
}

public func parseIp(_ s: String) -> IpAddr? {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.contains(":") {
        guard let bytes = parseIpv6Bytes(t) else { return nil }
        return IpAddr(value: BigInt.fromBytes(bytes), v6: true)
    }
    guard let v4 = parseIpv4(t) else { return nil }
    return IpAddr(value: BigInt(Int64(v4)), v6: false)
}

public func hextets(_ v: BigInt) -> [Int] {
    (0..<8).map { i in
        let shifted = v >> ((7 - i) * 16)
        return Int((shifted % BigInt(65536)).description) ?? 0
    }
}

public func formatIpv4(_ v: UInt32) -> String {
    "\((v >> 24) & 0xFF).\((v >> 16) & 0xFF).\((v >> 8) & 0xFF).\(v & 0xFF)"
}

public func formatIpv6Hextets(_ hextets: [Int]) -> String {
    var bestStart = -1
    var bestLen = 0
    var i = 0
    while i < hextets.count {
        if hextets[i] == 0 {
            var j = i
            while j < hextets.count && hextets[j] == 0 { j += 1 }
            if j - i > bestLen {
                bestStart = i
                bestLen = j - i
            }
            i = j
        } else {
            i += 1
        }
    }
    let hex = hextets.map { String($0, radix: 16) }
    if bestLen < 2 { return hex.joined(separator: ":") }
    let head = hex[0..<bestStart].joined(separator: ":")
    let tail = hex[(bestStart + bestLen)...].joined(separator: ":")
    return "\(head)::\(tail)"
}

public func expandIpv6(_ v: BigInt) -> String {
    hextets(v).map { String(format: "%04x", $0) }.joined(separator: ":")
}

public func formatIp(_ a: IpAddr) -> String {
    if a.v6 {
        return formatIpv6Hextets(hextets(a.value))
    }
    let v = UInt32(a.value.description) ?? 0
    return formatIpv4(v)
}

public func maskToPrefix(_ s: String) -> Int? {
    guard let m = parseIpv4(s) else { return nil }
    let prefix = m.nonzeroBitCount
    let expected = UInt32(prefixMask(32, prefix).description) ?? 0
    return expected == m ? prefix : nil
}

public func parseCidr(_ text: String) throws -> Cidr {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.isEmpty { throw ToolError("Enter an address and prefix, like 192.168.1.0/24.") }
    let parts = t.components(separatedBy: CharacterSet(charactersIn: " \t\r\n/")).filter { !$0.isEmpty }
    guard let first = parts.first else {
        throw ToolError("Enter an address and prefix, like 192.168.1.0/24.")
    }
    guard let ip = parseIp(first) else {
        throw ToolError("\"\(first)\" is not an IPv4 or IPv6 address. Use a form like 192.168.1.0/24 or 2001:db8::/32.")
    }
    if parts.count == 1 { return Cidr(ip: ip, prefix: ip.bits) }
    if parts.count != 2 {
        throw ToolError("Enter one address and one prefix, like 192.168.1.0/24.")
    }
    let p = parts[1]
    let prefix: Int?
    if let n = Int(p) {
        prefix = n
    } else if !ip.v6 && p.contains(".") {
        prefix = maskToPrefix(p)
    } else {
        prefix = nil
    }
    guard let pref = prefix else {
        throw ToolError("\"\(p)\" is not a prefix length or a contiguous netmask like 255.255.255.0.")
    }
    if pref < 0 || pref > ip.bits {
        throw ToolError("The prefix length must be from 0 to \(ip.bits).")
    }
    return Cidr(ip: ip, prefix: pref)
}

public func ipv4Class(_ v: UInt32) -> String {
    switch (v >> 24) & 0xFF {
    case 0...127: return "A"
    case 128...191: return "B"
    case 192...223: return "C"
    case 224...239: return "D (multicast)"
    default: return "E (reserved)"
    }
}

private let specialRanges: [(Cidr, String)] = [
    ("0.0.0.0/8", "\"This\" network"),
    ("10.0.0.0/8", "Private (RFC 1918)"),
    ("100.64.0.0/10", "Shared address space, CGNAT (RFC 6598)"),
    ("127.0.0.0/8", "Loopback"),
    ("169.254.0.0/16", "Link-local"),
    ("172.16.0.0/12", "Private (RFC 1918)"),
    ("192.0.0.0/24", "IETF protocol assignments"),
    ("192.0.2.0/24", "Documentation (TEST-NET-1)"),
    ("192.88.99.0/24", "6to4 relay anycast, deprecated (RFC 7526)"),
    ("192.168.0.0/16", "Private (RFC 1918)"),
    ("198.18.0.0/15", "Benchmarking (RFC 2544)"),
    ("198.51.100.0/24", "Documentation (TEST-NET-2)"),
    ("203.0.113.0/24", "Documentation (TEST-NET-3)"),
    ("224.0.0.0/4", "Multicast"),
    ("255.255.255.255/32", "Limited broadcast"),
    ("240.0.0.0/4", "Reserved"),
    ("::/128", "Unspecified"),
    ("::1/128", "Loopback"),
    ("::ffff:0:0/96", "IPv4-mapped"),
    ("64:ff9b::/96", "NAT64 (RFC 6052)"),
    ("64:ff9b:1::/48", "Local-use NAT64 (RFC 8215)"),
    ("100::/64", "Discard-only (RFC 6666)"),
    ("2001::/32", "Teredo"),
    ("2001:db8::/32", "Documentation"),
    ("3fff::/20", "Documentation"),
    ("2002::/16", "6to4"),
    ("fc00::/7", "Unique local (ULA)"),
    ("fe80::/10", "Link-local"),
    ("ff00::/8", "Multicast"),
    ("2000::/3", "Global unicast")
].compactMap { raw, label in
    guard let c = try? parseCidr(raw) else { return nil }
    return (c, label)
}

public func classifyIp(_ a: IpAddr) -> String {
    for (cidr, label) in specialRanges where cidr.contains(a) {
        return label
    }
    return a.v6 ? "Reserved" : "Public"
}

public func ptrName(_ a: IpAddr) -> String {
    if a.v6 {
        var hex = a.value.toString(radix: 16)
        if hex.count < 32 { hex = String(repeating: "0", count: 32 - hex.count) + hex }
        return hex.reversed().map(String.init).joined(separator: ".") + ".ip6.arpa"
    }
    let octets = formatIp(a).split(separator: ".").reversed().map(String.init)
    return octets.joined(separator: ".") + ".in-addr.arpa"
}

public func reverseZone(_ c: Cidr) -> String {
    if c.ip.v6 {
        var hex = c.first.value.toString(radix: 16)
        if hex.count < 32 { hex = String(repeating: "0", count: 32 - hex.count) + hex }
        let chars = Array(hex.prefix(c.prefix / 4))
        return (chars.map(String.init).reversed() + ["ip6", "arpa"]).joined(separator: ".")
    }
    let octets = formatIp(c.first).split(separator: ".").prefix(c.prefix / 8).map(String.init)
    return (octets.reversed() + ["in-addr", "arpa"]).joined(separator: ".")
}

public func rangeToCidrs(start: IpAddr, end: IpAddr) throws -> [Cidr] {
    if start.v6 != end.v6 { throw ToolError("Start and end must both be IPv4 or both IPv6.") }
    if start.value > end.value { throw ToolError("The start address is after the end address. Swap them.") }
    var out: [Cidr] = []
    var cur = start.value
    while cur <= end.value {
        var size = 0
        if cur != .zero {
            // lowest set bit count
            while ((cur >> size) % BigInt(2)) == .zero {
                size += 1
                if size > start.bits { break }
            }
        } else {
            size = start.bits
        }
        let remaining = end.value - cur + BigInt.one
        while (BigInt.one << size) > remaining {
            size -= 1
        }
        out.append(Cidr(ip: IpAddr(value: cur, v6: start.v6), prefix: start.bits - size))
        cur = cur + (BigInt.one << size)
    }
    return out
}

public func mergeCidrs(_ list: [Cidr]) throws -> [Cidr] {
    let v4 = list.filter { !$0.ip.v6 }
    let v6 = list.filter { $0.ip.v6 }
    var result: [Cidr] = []
    for group in [v4, v6] where !group.isEmpty {
        let ranges = group.map { ($0.first.value, $0.last.value) }.sorted { $0.0 < $1.0 }
        var merged: [(BigInt, BigInt)] = []
        for r in ranges {
            if let last = merged.last, r.0 <= last.1 + BigInt.one {
                merged[merged.count - 1] = (last.0, max(last.1, r.1))
            } else {
                merged.append(r)
            }
        }
        let isV6 = group[0].ip.v6
        for (a, b) in merged {
            result.append(contentsOf: try rangeToCidrs(start: IpAddr(value: a, v6: isV6), end: IpAddr(value: b, v6: isV6)))
        }
    }
    return result
}

public func parseCidrList(_ text: String) throws -> [Cidr] {
    var out: [Cidr] = []
    for (i, rawLine) in text.components(separatedBy: .newlines).enumerated() {
        let beforeComment = rawLine.split(separator: "#", maxSplits: 1).first.map(String.init) ?? ""
        for entry in beforeComment.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) where !entry.isEmpty {
            do {
                out.append(try parseCidr(entry))
            } catch let e as ToolError {
                throw ToolError("Line \(i + 1): \(e.message)")
            }
        }
    }
    return out
}

public func membership(_ addresses: String, blocks: [Cidr]) -> String {
    var index: [Cidr: Int] = [:]
    for (i, b) in blocks.enumerated() {
        let key = Cidr(ip: b.first, prefix: b.prefix)
        if index[key] == nil { index[key] = i }
    }
    let prefixes = Set(blocks.map { $0.prefix }).sorted()
    return addresses.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        .map { s -> String in
            guard let a = parseIp(s) else { return "\(s): not an IP address" }
            var hit: Int? = nil
            for p in prefixes where p <= a.bits {
                let key = Cidr(ip: Cidr(ip: a, prefix: p).first, prefix: p)
                if let idx = index[key] {
                    if hit == nil || idx < hit! { hit = idx }
                }
            }
            if let h = hit { return "\(s): in \(blocks[h])" }
            return "\(s): not in any range"
        }
        .joined(separator: "\n")
}

public func hasBroadcast(_ c: Cidr) -> Bool {
    !c.ip.v6 && c.prefix < 31
}

public func firstHost(_ c: Cidr) -> IpAddr {
    hasBroadcast(c) ? IpAddr(value: c.first.value + BigInt.one, v6: false) : c.first
}

public func lastHost(_ c: Cidr) -> IpAddr {
    hasBroadcast(c) ? IpAddr(value: c.last.value - BigInt.one, v6: false) : c.last
}

public func usableHosts(_ c: Cidr) -> BigInt {
    hasBroadcast(c) ? c.size - BigInt(2) : c.size
}

public struct Subnet: Equatable, Sendable {
    public let cidr: Cidr
    public let needed: Int?

    public init(cidr: Cidr, needed: Int? = nil) {
        self.cidr = cidr
        self.needed = needed
    }
}

public func splitByPrefix(_ c: Cidr, newPrefix: Int, limit: Int) throws -> (subnets: [Subnet], total: BigInt) {
    if newPrefix < c.prefix || newPrefix > c.ip.bits {
        throw ToolError("The new prefix must be from \(c.prefix) to \(c.ip.bits).")
    }
    let total = BigInt.one << (newPrefix - c.prefix)
    let step = BigInt.one << (c.ip.bits - newPrefix)
    let n = Int(min(total, BigInt(limit)).description) ?? 0
    var list: [Subnet] = []
    for i in 0..<n {
        let addr = IpAddr(value: c.first.value + step * BigInt(i), v6: c.ip.v6)
        list.append(Subnet(cidr: Cidr(ip: addr, prefix: newPrefix)))
    }
    return (list, total)
}

public func splitByHosts(_ c: Cidr, needs: [Int]) throws -> [Subnet] {
    if needs.isEmpty { throw ToolError("Enter host counts separated by commas, like 50, 20, 10.") }
    var cursor = c.first.value
    var out: [Subnet] = []
    for need in needs.sorted(by: >) {
        let overhead = c.ip.v6 ? 0 : 2
        var hostBits = 0
        while (BigInt.one << hostBits) < BigInt(need + overhead) { hostBits += 1 }
        if hostBits > c.ip.bits - c.prefix {
            throw ToolError("\(need) hosts do not fit in a /\(c.prefix). Use a shorter prefix.")
        }
        let block = Cidr(ip: IpAddr(value: cursor, v6: c.ip.v6), prefix: c.ip.bits - hostBits)
        if block.last.value > c.last.value {
            throw ToolError("Not enough room: \(need) hosts do not fit in what is left of \(c).")
        }
        cursor = block.last.value + BigInt.one
        out.append(Subnet(cidr: block, needed: need))
    }
    return out
}

public func subnetRows(_ c: Cidr) -> [(String, String)] {
    let type = c.prefix == 0 ? "All addresses" : classifyIp(c.ip)
    let mask = IpAddr(value: prefixMask(c.ip.bits, c.prefix), v6: c.ip.v6)
    if !c.ip.v6 {
        let m = UInt32(mask.value.description) ?? 0
        let wildcard = UInt32(m ^ 0xFFFFFFFF)
        let bin = String(m, radix: 2)
        let paddedBin = String(repeating: "0", count: 32 - bin.count) + bin
        let chunks = stride(from: 0, to: 32, by: 8).map { start -> String in
            let s = paddedBin.index(paddedBin.startIndex, offsetBy: start)
            let e = paddedBin.index(s, offsetBy: 8)
            return String(paddedBin[s..<e])
        }.joined(separator: ".")
        let broadcastText: String
        if hasBroadcast(c) {
            broadcastText = formatIp(c.last)
        } else if c.prefix == 31 {
            broadcastText = "None (point-to-point link)"
        } else {
            broadcastText = "None (single host)"
        }
        return [
            ("Network", c.description),
            ("Netmask", formatIp(mask)),
            ("Wildcard mask", formatIpv4(wildcard)),
            ("Netmask hex", String(format: "0x%08X", m)),
            ("Netmask binary", chunks),
            ("Broadcast", broadcastText),
            ("First host", formatIp(firstHost(c))),
            ("Last host", formatIp(lastHost(c))),
            ("Usable hosts", usableHosts(c).description),
            ("Class", ipv4Class(UInt32(c.ip.value.description) ?? 0)),
            ("Address type", type),
            ("Reverse DNS zone", reverseZone(c))
        ]
    }
    var rows: [(String, String)] = [
        ("Network", c.description),
        ("Netmask", formatIp(mask)),
        ("First address", formatIp(c.first)),
        ("Last address", formatIp(c.last)),
        ("Total addresses", c.size.description)
    ]
    if c.prefix <= 64 {
        rows.append(("/64 subnets", (BigInt.one << (64 - c.prefix)).description))
    }
    rows.append(("Address type", type))
    rows.append(("Reverse DNS zone", reverseZone(c)))
    return rows
}

public func subnetsCsv(_ subnets: [Subnet]) -> String {
    var lines = ["network,prefix,first_host,last_host,broadcast,usable_hosts,needed"]
    for s in subnets {
        let c = s.cidr
        let vals: [String] = [
            c.first.description,
            "\(c.prefix)",
            firstHost(c).description,
            lastHost(c).description,
            hasBroadcast(c) ? c.last.description : "",
            usableHosts(c).description,
            s.needed.map(String.init) ?? ""
        ]
        lines.append(vals.joined(separator: ","))
    }
    return lines.joined(separator: "\n")
}

public func parseIpFlexible(_ s: String) -> IpAddr? {
    let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
    if let ip = parseIp(t) { return ip }
    let v: BigInt?
    if t.lowercased().hasPrefix("0x") {
        let hex = String(t.dropFirst(2))
        if !hex.isEmpty, hex.allSatisfy({ isHexDigit($0) || ($0.lowercased() >= "a" && $0.lowercased() <= "f") }) {
            v = BigInt(hex, radix: 16)
        } else {
            v = nil
        }
    } else if !t.isEmpty && t.allSatisfy({ $0 >= "0" && $0 <= "9" }) {
        v = BigInt(t, radix: 10)
    } else {
        v = nil
    }
    guard let val = v else { return nil }
    let bl = val.bitLengthExact()
    if bl <= 32 { return IpAddr(value: val, v6: false) }
    if bl <= 128 { return IpAddr(value: val, v6: true) }
    return nil
}

public func ulaPrefix(_ globalId: UInt64) -> String {
    let h0 = Int(0xFD00 | ((globalId >> 32) & 0xFF))
    let h1 = Int((globalId >> 16) & 0xFFFF)
    let h2 = Int(globalId & 0xFFFF)
    return formatIpv6Hextets([h0, h1, h2, 0, 0, 0, 0, 0]) + "/48"
}

public struct CidrCalculatorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "cidr",
        title: "CIDR Calculator",
        description: "Work out the address range of a subnet",
        sfSymbol: "network",
        category: .networkSystem,
        keywords: ["cidr", "ip", "subnet", "network", "netmask", "vlsm", "split", "range", "aggregate", "merge", "wildcard"]
    )
    public init() {}
}

public struct IpConverterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "ip-converter",
        title: "IP Address Converter",
        description: "Convert and inspect IPv4 and IPv6 addresses",
        sfSymbol: "globe",
        category: .networkSystem,
        keywords: ["ip", "ipv4", "ipv6", "address", "hex", "binary", "ptr", "ula", "nat64", "6to4"]
    )
    public init() {}
}
