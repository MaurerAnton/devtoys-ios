// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit
import CommonCrypto

public let hashAlgorithms: [String] = [
    "MD5", "SHA-1", "SHA-224", "SHA-256", "SHA-384", "SHA-512", "CRC32", "CRC32C", "Adler-32"
]
public let defaultHashAlgorithms: [String] = ["MD5", "SHA-1", "SHA-256", "SHA-512"]

public final class DevToysHasher {
    private let algorithm: String
    private var md5: Insecure.MD5?
    private var sha1: Insecure.SHA1?
    private var sha224Ctx = CC_SHA256_CTX()
    private var useSHA224 = false
    private var sha256: SHA256?
    private var sha384: SHA384?
    private var sha512: SHA512?
    private var crc32: UInt32 = 0xFFFFFFFF
    private var crc32c: UInt32 = 0xFFFFFFFF
    private var adlerA: UInt32 = 1
    private var adlerB: UInt32 = 0

    public init(algorithm: String) throws {
        self.algorithm = algorithm
        switch algorithm {
        case "MD5": md5 = Insecure.MD5()
        case "SHA-1": sha1 = Insecure.SHA1()
        case "SHA-224":
            CC_SHA224_Init(&sha224Ctx)
            useSHA224 = true
        case "SHA-256": sha256 = SHA256()
        case "SHA-384": sha384 = SHA384()
        case "SHA-512": sha512 = SHA512()
        case "CRC32", "CRC32C", "Adler-32": break
        default: throw ToolError("Unsupported hash algorithm: \(algorithm)")
        }
    }

    public func update(_ bytes: [UInt8]) {
        update(bytes, offset: 0, length: bytes.count)
    }

    public func update(_ bytes: [UInt8], offset: Int, length: Int) {
        let slice = Array(bytes[offset..<(offset + length)])
        let data = Data(slice)
        switch algorithm {
        case "MD5": md5?.update(data: data)
        case "SHA-1": sha1?.update(data: data)
        case "SHA-224":
            if useSHA224 && !slice.isEmpty {
                slice.withUnsafeBytes { raw in
                    _ = CC_SHA224_Update(&sha224Ctx, raw.baseAddress, CC_LONG(slice.count))
                }
            }
        case "SHA-256": sha256?.update(data: data)
        case "SHA-384": sha384?.update(data: data)
        case "SHA-512": sha512?.update(data: data)
        case "CRC32":
            for b in slice {
                crc32 = crc32Table[(Int(crc32) ^ Int(b)) & 0xFF] ^ (crc32 >> 8)
            }
        case "CRC32C":
            for b in slice {
                crc32c = crc32cTable[(Int(crc32c) ^ Int(b)) & 0xFF] ^ (crc32c >> 8)
            }
        case "Adler-32":
            for b in slice {
                adlerA = (adlerA + UInt32(b)) % 65521
                adlerB = (adlerB + adlerA) % 65521
            }
        default: break
        }
    }

    public func result() -> [UInt8] {
        switch algorithm {
        case "MD5": return Array((md5?.finalize() ?? Insecure.MD5.hash(data: Data())).map { $0 })
        case "SHA-1": return Array((sha1?.finalize() ?? Insecure.SHA1.hash(data: Data())).map { $0 })
        case "SHA-224":
            var ctxCopy = sha224Ctx
            var digest = [UInt8](repeating: 0, count: CC_SHA224_DIGEST_LENGTH)
            _ = CC_SHA224_Final(&digest, &ctxCopy)
            return digest
        case "SHA-256": return Array((sha256?.finalize() ?? SHA256.hash(data: Data())).map { $0 })
        case "SHA-384": return Array((sha384?.finalize() ?? SHA384.hash(data: Data())).map { $0 })
        case "SHA-512": return Array((sha512?.finalize() ?? SHA512.hash(data: Data())).map { $0 })
        case "CRC32": return bigEndian32(crc32 ^ 0xFFFFFFFF)
        case "CRC32C": return bigEndian32(crc32c ^ 0xFFFFFFFF)
        case "Adler-32": return bigEndian32((adlerB << 16) | adlerA)
        default: return []
        }
    }

    private func bigEndian32(_ v: UInt32) -> [UInt8] {
        [
            UInt8((v >> 24) & 0xFF),
            UInt8((v >> 16) & 0xFF),
            UInt8((v >> 8) & 0xFF),
            UInt8(v & 0xFF)
        ]
    }

    private static let crc32Table: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    private static let crc32cTable: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0x82F63B78 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    private var crc32Table: [UInt32] { DevToysHasher.crc32Table }
    private var crc32cTable: [UInt32] { DevToysHasher.crc32cTable }
}

public func hashBytes(_ bytes: [UInt8], algorithms: [String]) throws -> [String: [UInt8]] {
    var out: [String: [UInt8]] = [:]
    for alg in algorithms {
        let h = try DevToysHasher(algorithm: alg)
        h.update(bytes)
        out[alg] = h.result()
    }
    return out
}

public struct FileHashes: Equatable, Sendable {
    public let name: String
    public let digests: [String: [UInt8]]

    public init(name: String, digests: [String: [UInt8]]) {
        self.name = name
        self.digests = digests
    }
}

public func mergeHashes(_ old: [FileHashes], _ added: [FileHashes]) -> [FileHashes] {
    if old.isEmpty { return added }
    return zip(old, added).map { a, b in
        var combined = a.digests
        for (k, v) in b.digests { combined[k] = v }
        return FileHashes(name: a.name, digests: combined)
    }
}

private let checksumPrefixRegex = try! NSRegularExpression(pattern: #"^(sha(1|256|384|512)-|(md5|sha-?\d+|crc32c?|adler-?32)[:=])"#, options: .caseInsensitive)
private let nextSriHashRegex = try! NSRegularExpression(pattern: #"\s+(?=sha\d+-)"#, options: .caseInsensitive)

public func checksumMatches(_ pasted: String, digest: [UInt8]) -> Bool {
    let lowerHex = hexString(digest, upper: false)
    if parseChecksumFile(pasted).contains(where: { $0.hex == lowerHex }) { return true }
    let trimmed = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
    let ns = trimmed as NSString
    var splits: [String] = []
    var last = 0
    for m in nextSriHashRegex.matches(in: trimmed, range: NSRange(location: 0, length: ns.length)) {
        splits.append(ns.substring(with: NSRange(location: last, length: m.range.location - last)))
        last = m.range.location + m.range.length
    }
    splits.append(ns.substring(from: last))
    for hash in splits {
        var clean = hash.split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first.map(String.init) ?? hash
        let nsClean = clean as NSString
        clean = checksumPrefixRegex.stringByReplacingMatches(in: clean, range: NSRange(location: 0, length: nsClean.length), withTemplate: "")
        clean = clean.filter { !$0.isWhitespace && $0 != ":" }
        if clean.lowercased() == lowerHex { return true }
        if let decoded = try? base64DecodeBytes(clean), decoded == digest { return true }
    }
    return false
}

public struct SumEntry: Equatable, Sendable {
    public let algorithm: String
    public let name: String
    public let hex: String
    public let guessedName: Bool

    public init(algorithm: String, name: String, hex: String, guessedName: Bool = false) {
        self.algorithm = algorithm
        self.name = name
        self.hex = hex
        self.guessedName = guessedName
    }
}

public enum VerifyStatus: String, Sendable {
    case ok = "OK"
    case failed = "Failed"
    case pending = "Checking"
    case missing = "Missing"

    public var label: String { rawValue }
}

private let gnuLineRegex = try! NSRegularExpression(pattern: #"^([0-9a-fA-F]+) [ *](.+)$"#)
private let bsdLineRegex = try! NSRegularExpression(pattern: #"^([A-Za-z0-9-]+) ?\((.+)\) ?= ?([0-9a-fA-F]+)$"#)
private let algorithmByHexLength: [Int: String] = [32: "MD5", 40: "SHA-1", 56: "SHA-224", 64: "SHA-256", 96: "SHA-384", 128: "SHA-512"]

private func bsdTag(_ algorithm: String) -> String {
    algorithm.replacingOccurrences(of: "-", with: "").uppercased()
}

public func parseChecksumFile(_ text: String) -> [SumEntry] {
    var entries: [SumEntry] = []
    for rawLine in text.components(separatedBy: .newlines) {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        if line.isEmpty { continue }
        let ns = line as NSString
        let fullRange = NSRange(location: 0, length: ns.length)
        if let m = bsdLineRegex.firstMatch(in: line, range: fullRange),
           let alg = hashAlgorithms.first(where: { bsdTag($0) == bsdTag(ns.substring(with: m.range(at: 1))) }) {
            entries.append(SumEntry(
                algorithm: alg,
                name: ns.substring(with: m.range(at: 2)),
                hex: ns.substring(with: m.range(at: 3)).lowercased()
            ))
            continue
        }
        if let m = gnuLineRegex.firstMatch(in: line, range: fullRange) {
            let hex = ns.substring(with: m.range(at: 1)).lowercased()
            if let alg = algorithmByHexLength[hex.count] {
                entries.append(SumEntry(
                    algorithm: alg,
                    name: ns.substring(with: m.range(at: 2)),
                    hex: hex
                ))
            }
        }
    }
    return entries
}

public func checksumEntries(_ text: String, fileName: String) -> [SumEntry] {
    let parsed = parseChecksumFile(text)
    if !parsed.isEmpty { return parsed }
    let hex = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    if let alg = algorithmByHexLength[hex.count], hex.allSatisfy({ ($0 >= "0" && $0 <= "9") || ($0 >= "a" && $0 <= "f") }) {
        let baseName = fileName.split(separator: ".").first.map(String.init) ?? fileName
        return [SumEntry(algorithm: alg, name: baseName, hex: hex, guessedName: true)]
    }
    return []
}

public func verifyChecksums(_ entries: [SumEntry], files: [FileHashes], hashing: Bool = false) -> [(String, VerifyStatus)] {
    entries.map { e in
        let targetName = e.name.split(separator: "/").last.map(String.init) ?? e.name
        let file: FileHashes?
        if e.guessedName && files.count == 1 {
            file = files.first
        } else {
            file = files.first { $0.name == targetName }
        }
        let displayName = (e.guessedName && file != nil) ? file!.name : e.name
        let status: VerifyStatus
        if file == nil {
            status = hashing ? .pending : .missing
        } else if let digest = file?.digests[e.algorithm] {
            status = hexString(digest, upper: false) == e.hex ? .ok : .failed
        } else {
            status = .pending
        }
        return (displayName, status)
    }
}

public func checksumList(_ files: [FileHashes], algorithms: [String]) -> String {
    var lines: [String] = []
    for f in files {
        for a in algorithms {
            guard let digest = f.digests[a] else { continue }
            let hex = hexString(digest, upper: false)
            if algorithms.count == 1 {
                lines.append("\(hex)  \(f.name)")
            } else {
                lines.append("\(bsdTag(a)) (\(f.name)) = \(hex)")
            }
        }
    }
    return lines.isEmpty ? "" : lines.joined(separator: "\n") + "\n"
}

public func verifyRows(_ entries: [(String, VerifyStatus)]) -> ([(String, VerifyStatus)], String?) {
    let openStatus: VerifyStatus = entries.contains(where: { $0.1 == .missing }) ? .missing : .pending
    let open = entries.filter { $0.1 == openStatus }
    let listed = entries.filter { $0.1 != openStatus }
    if open.count <= 10 { return (listed + open, nil) }
    let count = NumberFormatter.localizedString(from: NSNumber(value: open.count), number: .decimal)
    return (listed, openStatus == .pending ? "\(count) listed files are being checked" : "\(count) listed files were not chosen")
}

public struct HashCalculatorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "hash",
        title: "Hash / Checksum",
        description: "Hash text or files with MD5, SHA and CRC",
        sfSymbol: "lock.shield",
        category: .cryptography,
        keywords: ["hash", "md5", "sha", "checksum", "file", "crc32", "sha256sum", "verify"],
        accepts: [.text, .file],
        fileTypes: ["*"]
    )
    public init() {}
}
