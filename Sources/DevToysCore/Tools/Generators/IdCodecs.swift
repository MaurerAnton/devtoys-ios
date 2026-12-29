// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit

public let crockford32Alphabet = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"
public let base58Alphabet = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"
public let base62Alphabet = "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
public let rfc4648Base32Alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"

public enum TokenEncoding: String, CaseIterable, Sendable {
    case hex = "HEX"
    case base64 = "BASE64"
    case base64Url = "BASE64URL"
    case base32 = "BASE32"
    case base58 = "BASE58"

    public var label: String {
        switch self {
        case .hex: return "Hex"
        case .base64: return "Base64"
        case .base64Url: return "Base64url"
        case .base32: return "Base32"
        case .base58: return "Base58"
        }
    }
}

public func encodeBaseBig(_ value: BigInt, alphabet: String, width: Int = 0) -> String {
    guard value > .zero else {
        return width > 0 ? String(repeating: alphabet.first!, count: width) : ""
    }
    let base = BigInt(alphabet.count)
    let chars = Array(alphabet)
    var v = value
    var out: [Character] = []
    while v > .zero {
        let qr = v.quotientAndRemainder(dividingBy: base)
        out.append(chars[qr.remainder.toInt()])
        v = qr.quotient
    }
    while out.count < width {
        out.append(chars[0])
    }
    return String(out.reversed())
}

public func decodeBaseBig(_ text: String, alphabet: String) -> BigInt? {
    let base = BigInt(alphabet.count)
    let chars = Array(alphabet)
    var map: [Character: Int] = [:]
    for (i, c) in chars.enumerated() { map[c] = i }
    var v = BigInt.zero
    for ch in text {
        guard let d = map[ch] else { return nil }
        v = v * base + BigInt(d)
    }
    return v
}

private func bigIntToFixedBytes(_ v: BigInt, size: Int) -> [UInt8] {
    var bytes = v.unsignedBigEndianBytes
    if bytes.count > size {
        bytes = Array(bytes.suffix(size))
    }
    if bytes.count < size {
        bytes = Array(repeating: 0, count: size - bytes.count) + bytes
    }
    return bytes
}

private func bytesToHex(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02x", $0) }.joined()
}

public func base32TokenEncode(_ bytes: [UInt8]) -> String {
    let chars = Array(rfc4648Base32Alphabet)
    var out = ""
    var buffer: UInt32 = 0
    var bits = 0
    for b in bytes {
        buffer = (buffer << 8) | UInt32(b)
        bits += 8
        while bits >= 5 {
            out.append(chars[Int((buffer >> UInt32(bits - 5)) & 31)])
            bits -= 5
        }
    }
    if bits > 0 {
        out.append(chars[Int((buffer << UInt32(5 - bits)) & 31)])
    }
    return out
}

public func base58TokenEncode(_ bytes: [UInt8]) -> String {
    let zeros = bytes.prefix(while: { $0 == 0 }).count
    let rest = encodeBaseBig(BigInt(positiveBytes: bytes), alphabet: base58Alphabet)
    return String(repeating: "1", count: zeros) + rest
}

public func encodeToken(_ bytes: [UInt8], encoding: TokenEncoding) -> String {
    switch encoding {
    case .hex:
        return bytesToHex(bytes)
    case .base64:
        return Data(bytes).base64EncodedString()
    case .base64Url:
        return Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    case .base32:
        return base32TokenEncode(bytes)
    case .base58:
        return base58TokenEncode(bytes)
    }
}

// ---- UUID ----

public enum UuidVersion: String, CaseIterable, Sendable {
    case v4 = "V4"
    case v7 = "V7"
    case v1 = "V1"
    case v5 = "V5"
    case v3 = "V3"
    case nilUuid = "NIL"
    case maxUuid = "MAX"

    public var label: String {
        switch self {
        case .v4: return "v4 random"
        case .v7: return "v7 time-ordered"
        case .v1: return "v1 time + node"
        case .v5: return "v5 name, SHA-1"
        case .v3: return "v3 name, MD5"
        case .nilUuid: return "Nil"
        case .maxUuid: return "Max"
        }
    }
}

public let uuidNamespaces: [(String, String)] = [
    ("DNS", "6ba7b810-9dad-11d1-80b4-00c04fd430c8"),
    ("URL", "6ba7b811-9dad-11d1-80b4-00c04fd430c8"),
    ("OID", "6ba7b812-9dad-11d1-80b4-00c04fd430c8"),
    ("X.500", "6ba7b814-9dad-11d1-80b4-00c04fd430c8")
]

public let gregorianOffset100ns: Int64 = 0x01B21DD213814000

public struct UUID16: Equatable, Hashable, Sendable, CustomStringConvertible {
    public let bytes: [UInt8] // 16 bytes

    public init(bytes: [UInt8]) {
        precondition(bytes.count == 16)
        self.bytes = bytes
    }

    public init(msb: UInt64, lsb: UInt64) {
        var b = [UInt8](repeating: 0, count: 16)
        for i in 0..<8 {
            b[i] = UInt8((msb >> UInt64((7 - i) * 8)) & 0xFF)
            b[8 + i] = UInt8((lsb >> UInt64((7 - i) * 8)) & 0xFF)
        }
        self.bytes = b
    }

    public var msb: UInt64 {
        bytes[0..<8].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    }

    public var lsb: UInt64 {
        bytes[8..<16].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    }

    public static let nilUuid = UUID16(msb: 0, lsb: 0)
    public static let maxUuid = UUID16(msb: UInt64.max, lsb: UInt64.max)

    public var description: String {
        let hex = bytesToHex(bytes)
        let c = Array(hex)
        return "\(String(c[0..<8]))-\(String(c[8..<12]))-\(String(c[12..<16]))-\(String(c[16..<20]))-\(String(c[20..<32]))"
    }

    public var variant: Int {
        let b = bytes[8]
        if (b & 0x80) == 0 { return 0 }      // NCS
        if (b & 0xC0) == 0x80 { return 2 }   // RFC 9562
        if (b & 0xE0) == 0xC0 { return 6 }   // Microsoft
        return 7
    }

    public var version: Int {
        Int((bytes[6] >> 4) & 0x0F)
    }

    public var clockSequence: Int {
        let hi = Int(bytes[8] & 0x3F) << 8
        let lo = Int(bytes[9])
        return hi | lo
    }

    public var node: UInt64 {
        bytes[10..<16].reduce(UInt64(0)) { ($0 << 8) | UInt64($1) }
    }

    public func timestamp100ns() -> UInt64? {
        guard variant == 2 else { return nil }
        let v = version
        let m = msb
        switch v {
        case 1:
            let timeLow = UInt64((m >> 32) & 0xFFFF_FFFF)
            let timeMid = UInt64((m >> 16) & 0xFFFF)
            let timeHi = UInt64(m & 0x0FFF)
            return (timeHi << 48) | (timeMid << 32) | timeLow
        case 6:
            let timeHi = UInt64((m >> 32) & 0x0FFF)
            let timeMid = UInt64((m >> 12) & 0xFFFF)
            let timeLow = UInt64(m & 0x0FFF)
            return (timeHi << 48) | (timeMid << 28) | (timeLow << 12) // Note v6 stores 60 bits
        default:
            return nil
        }
    }
}

public func uuidV7(epochMs: Int64, rng: inout SystemRandomNumberGenerator) -> UUID16 {
    let msBits = UInt64(bitPattern: epochMs)
    let randA = UInt64(rng.next() & 0x0FFF)
    let msb = (msBits << 16) | 0x7000 | randA
    let variantMask: UInt64 = 0x3FFF_FFFF_FFFF_FFFF
    let lsb = (rng.next() & variantMask) | 0x8000_0000_0000_0000
    return UUID16(msb: msb, lsb: lsb)
}

public func uuidV1(epochMs: Int64, rng: inout SystemRandomNumberGenerator) -> UUID16 {
    let randSub = Int64(rng.next() % 10_000)
    let ts = UInt64(bitPattern: epochMs) &* 10_000 &+ UInt64(bitPattern: gregorianOffset100ns) &+ UInt64(bitPattern: randSub)
    let timeLow = (ts & 0xFFFF_FFFF) << 32
    let timeMid = ((ts >> 32) & 0xFFFF) << 16
    let timeHi = 0x1000 | ((ts >> 48) & 0x0FFF)
    let msb = timeLow | timeMid | timeHi
    let clockSeq = rng.next() & 0x3FFF
    let node = (rng.next() & 0xFFFF_FFFF_FFFF) | 0x0100_0000_0000
    let lsb = 0x8000_0000_0000_0000 | (clockSeq << 48) | node
    return UUID16(msb: msb, lsb: lsb)
}

public func uuidNameBased(namespace: UUID16, name: String, sha1: Bool) -> UUID16 {
    let input = Data(namespace.bytes) + Data(name.utf8)
    var hashBytes: [UInt8]
    if sha1 {
        let digest = Insecure.SHA1.hash(data: input)
        hashBytes = Array(digest.prefix(16))
        hashBytes[6] = (hashBytes[6] & 0x0F) | 0x50
        hashBytes[8] = (hashBytes[8] & 0x3F) | 0x80
    } else {
        let digest = Insecure.MD5.hash(data: input)
        hashBytes = Array(digest)
        hashBytes[6] = (hashBytes[6] & 0x0F) | 0x30
        hashBytes[8] = (hashBytes[8] & 0x3F) | 0x80
    }
    return UUID16(bytes: hashBytes)
}

public enum UuidFormat: String, CaseIterable, Sendable {
    case standard = "STANDARD"
    case braces = "BRACES"
    case urn = "URN"
    case base64 = "BASE64"

    public var label: String {
        switch self {
        case .standard: return "Plain"
        case .braces: return "Braces"
        case .urn: return "URN"
        case .base64: return "Base64"
        }
    }
}

public func formatUuid(_ u: UUID16, format: UuidFormat, uppercase: Bool = false, hyphens: Bool = true) -> String {
    if format == .base64 {
        return Data(u.bytes).base64EncodedString()
    }
    var s = u.description
    if !hyphens {
        s = s.replacingOccurrences(of: "-", with: "")
    }
    if uppercase {
        s = s.uppercased()
    }
    switch format {
    case .braces: return "{\(s)}"
    case .urn: return "urn:uuid:\(s)"
    default: return s
    }
}

public func parseUuid(_ text: String) -> UUID16? {
    var s = String(text.filter { !$0.isWhitespace })
    if s.lowercased().hasPrefix("urn:uuid:") {
        s = String(s.dropFirst(9))
    }
    if s.hasPrefix("{") { s.removeFirst() }
    if s.hasSuffix("}") { s.removeLast() }
    s = s.replacingOccurrences(of: "-", with: "")
    guard s.count == 32, s.allSatisfy({ $0.isHexDigit }) else { return nil }
    var bytes = [UInt8]()
    let chars = Array(s)
    for i in stride(from: 0, to: 32, by: 2) {
        let pair = String(chars[i..<(i + 2)])
        guard let b = UInt8(pair, radix: 16) else { return nil }
        bytes.append(b)
    }
    return UUID16(bytes: bytes)
}

public func parseUuidBase64(_ text: String) -> UUID16? {
    let trimmed = text
    guard trimmed.range(of: "^[A-Za-z0-9+/_-]{22}(==)?$", options: .regularExpression) != nil else {
        return nil
    }
    var b64 = trimmed.replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
    while b64.count % 4 != 0 { b64.append("=") }
    guard let data = Data(base64Encoded: b64, options: .ignoreUnknownCharacters), data.count == 16 else {
        return nil
    }
    return UUID16(bytes: Array(data))
}

public func uuidTimestampMs(_ u: UUID16) -> Int64? {
    guard u.variant == 2 else { return nil }
    let v = u.version
    let m = u.msb
    if v == 7 {
        return Int64(bitPattern: m >> 16)
    }
    let gregorian: Int64
    if v == 1 {
        let timeLow = Int64((m >> 32) & 0xFFFF_FFFF)
        let timeMid = Int64((m >> 16) & 0xFFFF)
        let timeHi = Int64(m & 0x0FFF)
        gregorian = Int64(bitPattern: UInt64(bitPattern: timeHi << 48 | timeMid << 32 | timeLow))
    } else if v == 6 {
        let timeHi = Int64((m >> 32) & 0x0FFF)
        let timeMid = Int64((m >> 12) & 0xFFFF)
        let timeLow = Int64(m & 0x0FFF)
        gregorian = (timeHi << 48) | (timeMid << 28) | (timeLow << 12)
    } else {
        return nil
    }
    let delta = gregorian - gregorianOffset100ns
    return floorDiv(delta, 10_000)
}

private func floorDiv(_ a: Int64, _ b: Int64) -> Int64 {
    let q = a / b
    let r = a % b
    return (r != 0 && (a < 0) != (b < 0)) ? q - 1 : q
}

// ---- ULID ----

public func ulid(epochMs: Int64, rng: inout SystemRandomNumberGenerator) -> String {
    let ms = BigInt(epochMs) << 80
    var random = BigInt.zero
    for _ in 0..<10 {
        random = (random << 8) | BigInt(Int(rng.next() & 0xFF))
    }
    let value = ms | random
    return encodeBaseBig(value, alphabet: crockford32Alphabet, width: 26)
}

public func parseUlid(_ text: String) -> BigInt? {
    var s = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    s = s.replacingOccurrences(of: "I", with: "1")
        .replacingOccurrences(of: "L", with: "1")
        .replacingOccurrences(of: "O", with: "0")
    guard s.count == 26, let first = s.first, first <= "7" else { return nil }
    return decodeBaseBig(s, alphabet: crockford32Alphabet)
}

public func ulidTimestampMs(_ text: String) -> Int64? {
    guard let v = parseUlid(text) else { return nil }
    return (v >> 80).toInt64()
}

// ---- NanoID ----

public let nanoIdUrlAlphabet = "_-0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"
public let nanoIdNoLookalikesAlphabet = "346789ABCDEFGHJKLMNPQRTUVWXYabcdefghijkmnpqrtwxyz"

public func nanoAlphabet(_ text: String) -> String {
    var seen = Set<Character>()
    var out = ""
    for ch in text {
        if ch.isWhitespace || ch.unicodeScalars.contains(where: { $0.value > 0xFFFF }) { continue }
        if seen.insert(ch).inserted {
            out.append(ch)
        }
    }
    return out
}

public func nanoId(size: Int, alphabet: String, rng: inout SystemRandomNumberGenerator) -> String {
    let chars = Array(alphabet)
    guard !chars.isEmpty else { return "" }
    var out = ""
    out.reserveCapacity(size)
    for _ in 0..<max(0, size) {
        let idx = Int(rng.next() % UInt64(chars.count))
        out.append(chars[idx])
    }
    return out
}

public func idEntropyBits(size: Int, alphabetSize: Int) -> Double {
    guard alphabetSize > 1 else { return 0.0 }
    return Double(size) * log2(Double(alphabetSize))
}

public func idsForOnePercentCollision(bits: Double) -> Double {
    sqrt(2.0 * log(1.0 / 0.99)) * pow(2.0, bits / 2.0)
}

// ---- Snowflake ----

public let twitterEpochMs: Int64 = 1_288_834_974_657
public let discordEpochMs: Int64 = 1_420_070_400_000
public let ksuidEpochSeconds: Int64 = 1_400_000_000

public func snowflake(epochMs: Int64, customEpoch: Int64, machine: Int, sequence: Int) -> Int64 {
    let t = (epochMs - customEpoch) << 22
    let m = Int64(machine & 0x3FF) << 12
    let s = Int64(sequence & 0xFFF)
    return t | m | s
}

public struct SnowflakeParts: Equatable, Sendable {
    public let epochMs: Int64
    public let machine: Int
    public let sequence: Int
}

public func decodeSnowflake(_ id: Int64, customEpoch: Int64) -> SnowflakeParts {
    let ms = Int64(bitPattern: UInt64(bitPattern: id) >> 22) + customEpoch
    let machine = Int((id >> 12) & 0x3FF)
    let seq = Int(id & 0xFFF)
    return SnowflakeParts(epochMs: ms, machine: machine, sequence: seq)
}

// ---- KSUID ----

public func ksuid(epochSeconds: Int64, rng: inout SystemRandomNumberGenerator) -> String {
    let delta = UInt32(truncatingIfNeeded: epochSeconds - ksuidEpochSeconds)
    var bytes = [UInt8]()
    bytes.append(UInt8((delta >> 24) & 0xFF))
    bytes.append(UInt8((delta >> 16) & 0xFF))
    bytes.append(UInt8((delta >> 8) & 0xFF))
    bytes.append(UInt8(delta & 0xFF))
    for _ in 0..<16 { bytes.append(UInt8(rng.next() & 0xFF)) }
    return encodeBaseBig(BigInt(positiveBytes: bytes), alphabet: base62Alphabet, width: 27)
}

public func parseKsuid(_ text: String) -> [UInt8]? {
    let s = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard s.count == 27, let v = decodeBaseBig(s, alphabet: base62Alphabet) else { return nil }
    if v.bitLength > 160 { return nil }
    return bigIntToFixedBytes(v, size: 20)
}

// ---- Generation & Inspector ----

public enum IdKind: String, CaseIterable, Sendable {
    case ulid = "ULID"
    case nanoId = "NANOID"
    case snowflake = "SNOWFLAKE"
    case ksuid = "KSUID"
    case token = "TOKEN"

    public var label: String {
        switch self {
        case .ulid: return "ULID"
        case .nanoId: return "NanoID"
        case .snowflake: return "Snowflake"
        case .ksuid: return "KSUID"
        case .token: return "Random token"
        }
    }
}

public struct IdOptions: Equatable, Sendable {
    public var nanoSize: Int = 21
    public var alphabet: String = nanoIdUrlAlphabet
    public var snowflakeEpoch: Int64 = discordEpochMs
    public var machine: Int = 0
    public var tokenBytes: Int = 32
    public var encoding: TokenEncoding = .base64Url
    public var prefix: String = ""

    public init(
        nanoSize: Int = 21,
        alphabet: String = nanoIdUrlAlphabet,
        snowflakeEpoch: Int64 = discordEpochMs,
        machine: Int = 0,
        tokenBytes: Int = 32,
        encoding: TokenEncoding = .base64Url,
        prefix: String = ""
    ) {
        self.nanoSize = nanoSize
        self.alphabet = alphabet
        self.snowflakeEpoch = snowflakeEpoch
        self.machine = machine
        self.tokenBytes = tokenBytes
        self.encoding = encoding
        self.prefix = prefix
    }
}

public func generateIds(kind: IdKind, count: Int, options: IdOptions = IdOptions(), nowMs: Int64, rng: inout SystemRandomNumberGenerator) -> [String] {
    switch kind {
    case .ulid:
        return (0..<count).map { _ in ulid(epochMs: nowMs, rng: &rng) }.sorted()
    case .nanoId:
        return (0..<count).map { _ in nanoId(size: options.nanoSize, alphabet: options.alphabet, rng: &rng) }
    case .snowflake:
        return (0..<count).map { snowflake(epochMs: nowMs, customEpoch: options.snowflakeEpoch, machine: options.machine, sequence: $0) }.map(String.init)
    case .ksuid:
        return (0..<count).map { _ in ksuid(epochSeconds: nowMs / 1000, rng: &rng) }.sorted()
    case .token:
        return (0..<count).map { _ in
            var bytes = [UInt8](repeating: 0, count: options.tokenBytes)
            for i in 0..<options.tokenBytes { bytes[i] = UInt8(rng.next() & 0xFF) }
            return options.prefix + encodeToken(bytes, encoding: options.encoding)
        }
    }
}

public func generateUuids(version: UuidVersion, count: Int, namespace: UUID16?, name: String, nowMs: Int64, rng: inout SystemRandomNumberGenerator) -> [UUID16] {
    switch version {
    case .v4:
        return (0..<count).map { _ in
            var b = [UInt8](repeating: 0, count: 16)
            for i in 0..<16 { b[i] = UInt8(rng.next() & 0xFF) }
            b[6] = (b[6] & 0x0F) | 0x40
            b[8] = (b[8] & 0x3F) | 0x80
            return UUID16(bytes: b)
        }
    case .v7:
        return (0..<count).map { _ in uuidV7(epochMs: nowMs, rng: &rng) }.sorted { $0.description < $1.description }
    case .v1:
        return (0..<count).map { _ in uuidV1(epochMs: nowMs, rng: &rng) }
    case .v5:
        return namespace.map { [uuidNameBased(namespace: $0, name: name, sha1: true)] } ?? []
    case .v3:
        return namespace.map { [uuidNameBased(namespace: $0, name: name, sha1: false)] } ?? []
    case .nilUuid:
        return [UUID16.nilUuid]
    case .maxUuid:
        return [UUID16.maxUuid]
    }
}

public func uuidListAsJson(_ items: [String]) -> String {
    "[\n  " + items.map { "\"\($0)\"" }.joined(separator: ",\n  ") + "\n]"
}

public func roughCount(_ n: Double) -> String {
    if n >= 1e15 {
        let s = String(format: "%.1e", n)
        let parts = s.split(separator: "e")
        if parts.count == 2 {
            let exp = Int(parts[1]) ?? 0
            return "\(parts[0]) \u{00D7} 10^\(exp)"
        }
        return s
    }
    if n >= 1e12 { return String(format: "%.1f trillion", n / 1e12) }
    if n >= 1e9 { return String(format: "%.1f billion", n / 1e9) }
    if n >= 1e6 { return String(format: "%.1f million", n / 1e6) }
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "en_US_POSIX")
    return f.string(from: NSNumber(value: Int64(n))) ?? "\(Int64(n))"
}

private func isoUtcMillis(_ ms: Int64) -> String {
    let date = Date(timeIntervalSince1970: Double(ms) / 1000.0)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    return formatter.string(from: date)
}

private func localOffsetMillis(_ ms: Int64) -> String {
    let date = Date(timeIntervalSince1970: Double(ms) / 1000.0)
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime]
    formatter.timeZone = TimeZone.current
    return formatter.string(from: date)
}

private func timeRows(_ ms: Int64) -> [(String, String)] {
    [
        ("Time (UTC)", isoUtcMillis(ms)),
        ("Local time", localOffsetMillis(ms)),
        ("Unix ms", String(ms))
    ]
}

private func uuidRows(_ u: UUID16, type: String) -> [(String, String)] {
    let variantName: String
    switch u.variant {
    case 0: variantName = "NCS (legacy)"
    case 2: variantName = "RFC 9562"
    case 6: variantName = "Microsoft (legacy)"
    default: variantName = "Reserved"
    }
    let versionName: String
    if u == UUID16.nilUuid {
        versionName = "Nil"
    } else if u == UUID16.maxUuid {
        versionName = "Max"
    } else if u.variant == 2 {
        versionName = "v\(u.version)"
    } else {
        versionName = "n/a"
    }
    var rows: [(String, String)] = [("Type", type), ("Version", versionName), ("Variant", variantName)]
    if let ms = uuidTimestampMs(u) {
        rows.append(contentsOf: timeRows(ms))
    }
    if u.variant == 2 && u.version == 1 {
        rows.append(("Clock sequence", String(u.clockSequence)))
        let nodeHex = String(format: "%012x", u.node)
        let pairs = stride(from: 0, to: 12, by: 2).map { i -> String(nodeHex.dropFirst(i).prefix(2)) }
        rows.append(("Node", pairs.joined(separator: ":")))
    }
    rows.append(("Canonical", u.description))
    rows.append(("Braced, uppercase", "{\(u.description.uppercased())}"))
    rows.append(("Base64", formatUuid(u, format: .base64)))
    rows.append(("As ULID", encodeBaseBig(BigInt(positiveBytes: u.bytes), alphabet: crockford32Alphabet, width: 26)))
    return rows
}

public enum IdInspectorError: Error, LocalizedError, Equatable {
    case invalid(String)
    public var errorDescription: String? {
        switch self {
        case .invalid(let msg): return msg
        }
    }
}

public func inspectId(_ input: String) throws -> [(String, String)] {
    let s = String(input.filter { !$0.isWhitespace })
    guard !s.isEmpty else {
        throw IdInspectorError.invalid("Paste an ID to inspect it.")
    }
    let isHex = s.allSatisfy { $0.isHexDigit }
    if let u = parseUuid(s) {
        return uuidRows(u, type: "UUID")
    }
    if let u = parseUuidBase64(s) {
        return uuidRows(u, type: "UUID (Base64)")
    }
    if s.count == 24 && isHex {
        let chars = Array(s)
        let secHex = String(chars[0..<8])
        let seconds = Int64(secHex, radix: 16) ?? 0
        let randProc = String(chars[8..<18])
        let counterHex = String(chars[18..<24])
        let counter = Int64(counterHex, radix: 16) ?? 0
        return [("Type", "MongoDB ObjectId")] + timeRows(seconds * 1000) + [
            ("Random / process", randProc),
            ("Counter", String(counter))
        ]
    }
    if let v = parseUlid(s) {
        let bytes = bigIntToFixedBytes(v, size: 16)
        let uuid = UUID16(bytes: bytes)
        let ms = (v >> 80).toInt64()
        let chars = Array(s.uppercased())
        let randPart = String(chars[10..<26])
        return [("Type", "ULID")] + timeRows(ms) + [
            ("Randomness", randPart),
            ("As UUID", uuid.description)
        ]
    }
    if let b = parseKsuid(s) {
        let seconds = (Int64(b[0]) << 24) | (Int64(b[1]) << 16) | (Int64(b[2]) << 8) | Int64(b[3])
        return [("Type", "KSUID")] + timeRows((seconds + ksuidEpochSeconds) * 1000) + [
            ("Payload", bytesToHex(Array(b[4..<20])))
        ]
    }
    if s.count >= 15 && s.count <= 19 && s.allSatisfy({ $0.isASCII && $0.isNumber }) {
        guard let id = Int64(s) else {
            throw IdInspectorError.invalid("\(s) is too large for a 64-bit Snowflake ID.")
        }
        let d = decodeSnowflake(id, customEpoch: discordEpochMs)
        let t = decodeSnowflake(id, customEpoch: twitterEpochMs)
        return [
            ("Type", "Snowflake"),
            ("Discord time (UTC)", isoUtcMillis(d.epochMs)),
            ("Twitter / X time (UTC)", isoUtcMillis(t.epochMs)),
            ("Machine ID", "\(d.machine) (high 5 bits \(d.machine >> 5), low 5 bits \(d.machine & 31))"),
            ("Sequence", String(d.sequence))
        ]
    }
    throw IdInspectorError.invalid(
        "Not a recognized ID. Paste a UUID (32 hex digits or Base64), ULID (26 chars), KSUID (27 chars), ObjectId (24 hex digits) or Snowflake (15-19 digits)."
    )
}

public final class UUIDTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "uuid",
        title: "UUID Generator",
        description: "Generate and decode UUIDs v1-v7",
        sfSymbol: "number.circle",
        category: .generators,
        keywords: ["uuid", "guid", "generate", "v7", "v5", "decode"]
    )
    public init() {}
}

public final class IdGeneratorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "id-gen",
        title: "ID & Token Generator",
        description: "ULID, NanoID, Snowflake, KSUID, tokens",
        sfSymbol: "tag",
        category: .generators,
        keywords: ["ulid", "nanoid", "snowflake", "ksuid", "objectid", "token", "secret", "api key", "id", "inspect", "decode"]
    )
    public init() {}
}
