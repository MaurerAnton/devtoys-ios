// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit
import Security

private let x509KeyUsages = [
    "digitalSignature", "nonRepudiation", "keyEncipherment", "dataEncipherment", "keyAgreement",
    "keyCertSign", "cRLSign", "encipherOnly", "decipherOnly"
]

private let x509ExtendedKeyUsages: [String: String] = [
    "1.3.6.1.5.5.7.3.1": "serverAuth",
    "1.3.6.1.5.5.7.3.2": "clientAuth",
    "1.3.6.1.5.5.7.3.3": "codeSigning",
    "1.3.6.1.5.5.7.3.4": "emailProtection",
    "1.3.6.1.5.5.7.3.8": "timeStamping",
    "1.3.6.1.5.5.7.3.9": "OCSPSigning",
    "2.5.29.37.0": "anyExtendedKeyUsage"
]

private let x509SanPrefixes: [Int: String] = [
    0: "other", 1: "email", 2: "DNS", 3: "X400", 4: "DirName", 5: "EDI", 6: "URI", 7: "IP", 8: "RID"
]

private let oidNames: [String: String] = [
    "2.5.4.3": "CN", "2.5.4.6": "C", "2.5.4.7": "L", "2.5.4.8": "ST", "2.5.4.10": "O",
    "2.5.4.11": "OU", "2.5.4.5": "SERIALNUMBER", "2.5.4.9": "STREET", "2.5.4.12": "T",
    "2.5.4.4": "SN", "2.5.4.42": "GN", "1.2.840.113549.1.9.1": "EMAILADDRESS",
    "0.9.2342.19200300.100.1.25": "DC", "0.9.2342.19200300.100.1.1": "UID",
    "1.3.6.1.4.1.311.60.2.1.3": "jurisdictionC", "2.5.4.15": "businessCategory"
]

private func colonHex(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02X", $0) }.joined(separator: ":")
}

public func serialHex(_ bytes: [UInt8]) -> String {
    var arr = bytes
    while arr.count > 1 && arr.first == 0 { arr.removeFirst() }
    var hex = hexString(arr, upper: true)
    if hex.count % 2 == 1 { hex = "0" + hex }
    return hex
}

private struct DerNode {
    let tag: UInt8
    let content: [UInt8]
    let full: [UInt8]
    let end: Int

    var children: [DerNode] {
        var out: [DerNode] = []
        var i = 0
        while i < content.count {
            guard let n = DerNode.parse(content, at: i) else { break }
            out.append(n)
            i = n.end
        }
        return out
    }

    static func parse(_ b: [UInt8], at: Int) -> DerNode? {
        guard at + 2 <= b.count else { return nil }
        let tag = b[at]
        var i = at + 1
        var len = Int(b[i])
        i += 1
        if len >= 0x80 {
            let n = len & 0x7F
            guard n > 0 && i + n <= b.count else { return nil }
            len = 0
            for _ in 0..<n {
                len = (len << 8) | Int(b[i])
                i += 1
            }
        }
        guard i + len <= b.count else { return nil }
        return DerNode(tag: tag, content: Array(b[i..<(i + len)]), full: Array(b[at..<(i + len)]), end: i + len)
    }
}

private func decodeOid(_ bytes: [UInt8]) -> String {
    guard !bytes.isEmpty else { return "" }
    var parts: [Int] = []
    let first = Int(bytes[0])
    parts.append(first / 40)
    parts.append(first % 40)
    var value = 0
    for b in bytes.dropFirst() {
        value = (value << 7) | Int(b & 0x7F)
        if (b & 0x80) == 0 {
            parts.append(value)
            value = 0
        }
    }
    return parts.map(String.init).joined(separator: ".")
}

private func decodeAsnString(_ node: DerNode) -> String {
    switch node.tag {
    case 0x0C, 0x13, 0x16, 0x1A: // UTF8String, PrintableString, IA5String, VisibleString
        return String(data: Data(node.content), encoding: .utf8) ?? String(decoding: node.content, as: UTF8.self)
    case 0x14: // TeletexString / T61String
        return String(data: Data(node.content), encoding: .isoLatin1) ?? String(decoding: node.content, as: UTF8.self)
    case 0x1E: // BMPString (UTF-16BE)
        var swapped: [UInt8] = []
        for i in stride(from: 0, to: node.content.count - 1, by: 2) {
            swapped.append(node.content[i + 1])
            swapped.append(node.content[i])
        }
        return String(data: Data(swapped), encoding: .utf16LittleEndian) ?? ""
    case 0x1C: // UniversalString (UTF-32BE)
        let data = Data(node.content)
        return String(data: data, encoding: .utf32BigEndian) ?? ""
    default:
        return String(data: Data(node.content), encoding: .utf8) ?? hexString(node.content, upper: true)
    }
}

private func formatX500Name(_ seqNode: DerNode) -> String {
    // Name ::= SEQUENCE OF RelativeDistinguishedName -> SET OF AttributeTypeAndValue
    var rdnParts: [String] = []
    for rdn in seqNode.children {
        var atvParts: [String] = []
        for atv in rdn.children {
            let fields = atv.children
            if fields.count >= 2 {
                let oid = fields[0].tag == 0x06 ? decodeOid(fields[0].content) : ""
                let name = oidNames[oid] ?? oid
                let val = decodeAsnString(fields[1])
                atvParts.append("\(name)=\(val)")
            }
        }
        if !atvParts.isEmpty {
            // Java X500Principal prints multi-valued RDNs joined with +
            rdnParts.append(atvParts.joined(separator: "+"))
        }
    }
    return rdnParts.joined(separator: ",")
}

private func parseAsnTime(_ node: DerNode) -> Date? {
    let s = String(data: Data(node.content), encoding: .ascii) ?? ""
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: "en_US_POSIX")
    fmt.timeZone = TimeZone(secondsFromGMT: 0)
    if node.tag == 0x17 { // UTCTime YYMMDDHHMMSSZ
        fmt.dateFormat = "yyMMddHHmmss'Z'"
        if let d = fmt.date(from: s) { return d }
        fmt.dateFormat = "yyMMddHHmm'Z'"
        return fmt.date(from: s)
    } else if node.tag == 0x18 { // GeneralizedTime YYYYMMDDHHMMSSZ
        fmt.dateFormat = "yyyyMMddHHmmss'Z'"
        if let d = fmt.date(from: s) { return d }
        fmt.dateFormat = "yyyyMMddHHmm'Z'"
        return fmt.date(from: s)
    }
    return nil
}

private func isoInstant(_ date: Date) -> String {
    let fmt = ISO8601DateFormatter()
    fmt.formatOptions = [.withInternetDateTime]
    return fmt.string(from: date)
}

public struct DecodedCertificate: Equatable, Sendable {
    public let der: [UInt8]
    public let fields: [(String, String)]

    public static func == (lhs: DecodedCertificate, rhs: DecodedCertificate) -> Bool {
        lhs.der == rhs.der
    }

    public var text: String {
        fields.map { "\($0.0): \($0.1)" }.joined(separator: "\n")
    }

    public var fileName: String {
        let subject = fields.first { $0.0 == "Subject" }?.1 ?? ""
        var cn = "certificate"
        if let range = subject.range(of: #"CN=([^,]+)"#, options: .regularExpression) {
            let matched = String(subject[range])
            cn = String(matched.dropFirst(3))
        }
        return cn.map { c in
            (c.isLetter && c.isASCII) || (c.isNumber && c.isASCII) || c == "." || c == "_" || c == "-" ? c : "_"
        }.reduce(into: "") { $0.append($1) }
    }

    public var pem: String {
        toPem(label: "CERTIFICATE", der: der)
    }
}

public final class ParsedCertificates {
    public let certificates: [DecodedCertificate]
    public let unreadable: Int

    public init(certificates: [DecodedCertificate], unreadable: Int) {
        self.certificates = certificates
        self.unreadable = unreadable
    }
}

private func parseSingleCertificateDer(_ der: [UInt8], now: Date) -> DecodedCertificate? {
    guard let certSeq = DerNode.parse(der, at: 0), certSeq.tag == 0x30 else { return nil }
    let top = certSeq.children
    guard top.count >= 3, top[0].tag == 0x30 else { return nil }
    let tbs = top[0].children
    var idx = 0
    var version = 1
    if idx < tbs.count && tbs[idx].tag == 0xA0 {
        let vNode = tbs[idx].children.first
        if let vNode = vNode, vNode.tag == 0x02 {
            version = Int(BigInt.fromBytes(vNode.content).toInt64() ?? 0) + 1
        }
        idx += 1
    }
    guard idx + 6 <= tbs.count else { return nil }
    let serialNode = tbs[idx]
    let sigAlgNode = tbs[idx + 1]
    let issuerNode = tbs[idx + 2]
    let validityNode = tbs[idx + 3]
    let subjectNode = tbs[idx + 4]
    let spkiNode = tbs[idx + 5]

    let serial = serialHex(serialNode.content)
    let sigAlgOid = sigAlgNode.children.first.map { decodeOid($0.content) } ?? ""
    let sigAlgName: String
    switch sigAlgOid {
    case "1.2.840.113549.1.1.11": sigAlgName = "SHA256withRSA"
    case "1.2.840.113549.1.1.12": sigAlgName = "SHA384withRSA"
    case "1.2.840.113549.1.1.13": sigAlgName = "SHA512withRSA"
    case "1.2.840.113549.1.1.5": sigAlgName = "SHA1withRSA"
    case "1.2.840.113549.1.1.10": sigAlgName = "RSASSA-PSS"
    case "1.2.840.10045.4.3.2": sigAlgName = "SHA256withECDSA"
    case "1.2.840.10045.4.3.3": sigAlgName = "SHA384withECDSA"
    case "1.2.840.10045.4.3.4": sigAlgName = "SHA512withECDSA"
    case "1.3.101.112": sigAlgName = "Ed25519"
    default: sigAlgName = sigAlgOid.isEmpty ? "Unknown" : sigAlgOid
    }

    let issuer = formatX500Name(issuerNode)
    let subject = formatX500Name(subjectNode)
    let valChildren = validityNode.children
    guard valChildren.count >= 2, let notBefore = parseAsnTime(valChildren[0]), let notAfter = parseAsnTime(valChildren[1]) else {
        return nil
    }

    // Public key info
    let spkiChildren = spkiNode.children
    let keyAlgOid = spkiChildren.first?.children.first.map { decodeOid($0.content) } ?? ""
    let keyBitString = spkiChildren.count >= 2 ? Array(spkiChildren[1].content.dropFirst()) : []
    let pubKeyDescription: String
    if keyAlgOid == "1.2.840.113549.1.1.1" {
        // RSA SPKI: SEQUENCE { modulus INTEGER, exponent INTEGER }
        if let rsaSeq = DerNode.parse(keyBitString, at: 0) {
            let mod = rsaSeq.children.first.map { BigInt.fromBytes($0.content) }
            let bits = mod?.bitLengthExact() ?? 0
            pubKeyDescription = "RSA \(bits) bits"
        } else {
            pubKeyDescription = "RSA"
        }
    } else if keyAlgOid == "1.2.840.10045.2.1" {
        // EC SPKI: curve OID in alg params
        let curveOid = spkiChildren.first?.children.dropFirst().first.map { decodeOid($0.content) } ?? ""
        let bits: Int
        switch curveOid {
        case "1.2.840.10045.3.1.7": bits = 256
        case "1.3.132.0.34": bits = 384
        case "1.3.132.0.35": bits = 521
        default: bits = keyBitString.count > 1 ? (keyBitString.count - 1) * 4 : 0
        }
        pubKeyDescription = "EC \(bits) bits"
    } else if keyAlgOid == "1.3.101.112" {
        pubKeyDescription = "EdDSA"
    } else {
        pubKeyDescription = keyAlgOid.isEmpty ? "Unknown" : keyAlgOid
    }

    let status: String
    if now > notAfter {
        status = "Expired"
    } else if now < notBefore {
        status = "Not yet valid"
    } else {
        let days = Int(notAfter.timeIntervalSince(now) / 86400.0)
        status = "Valid, expires in \(days) days"
    }

    // Extensions
    var sanText: String?
    var keyUsageText: String?
    var extKeyUsageText: String?
    var basicConstraintsText: String?
    var subjectKeyId: String?
    var authorityKeyId: String?

    if idx + 6 < tbs.count {
        for node in tbs[(idx + 6)...] {
            if node.tag == 0xA3, let extSeq = node.children.first?.children.first {
                for ext in extSeq.children {
                    let parts = ext.children
                    guard parts.count >= 2 else { continue }
                    let oid = decodeOid(parts[0].content)
                    let maybeCriticalIsBool = parts[1].tag == 0x01
                    let valueNode = maybeCriticalIsBool ? parts.last : parts[1]
                    guard let valueNode = valueNode, valueNode.tag == 0x04,
                          let inner = DerNode.parse(valueNode.content, at: 0) else { continue }
                    switch oid {
                    case "2.5.29.17": // SubjectAltName
                        var entries: [String] = []
                        for gn in inner.children {
                            let kind = Int(gn.tag & 0x1F)
                            let prefix = x509SanPrefixes[kind] ?? "other"
                            let val: String
                            if gn.tag == 0x87 && gn.content.count == 4 { // iPAddress
                                val = gn.content.map(String.init).joined(separator: ".")
                            } else if gn.tag == 0x87 && gn.content.count == 16 {
                                val = gn.content.map { String(format: "%02x", $0) }.joined()
                            } else if gn.tag == 0x82 || gn.tag == 0x81 || gn.tag == 0x86 {
                                val = String(data: Data(gn.content), encoding: .utf8) ?? "(binary)"
                            } else {
                                val = "(binary)"
                            }
                            entries.append("\(prefix):\(val)")
                        }
                        sanText = entries.joined(separator: ", ")
                    case "2.5.29.15": // KeyUsage
                        let bits = inner.content
                        var used: [String] = []
                        for (bitIdx, name) in x509KeyUsages.enumerated() {
                            let byteIdx = bitIdx / 8
                            let bitPos = 7 - (bitIdx % 8)
                            if byteIdx < bits.count && (bits[byteIdx] & (1 << bitPos)) != 0 {
                                used.append(name)
                            }
                        }
                        keyUsageText = used.joined(separator: ", ")
                    case "2.5.29.37": // ExtendedKeyUsage
                        let eku = inner.children.compactMap { n -> String? in
                            guard n.tag == 0x06 else { return nil }
                            let o = decodeOid(n.content)
                            return x509ExtendedKeyUsages[o] ?? o
                        }
                        extKeyUsageText = eku.joined(separator: ", ")
                    case "2.5.29.19": // BasicConstraints
                        let bcChildren = inner.children
                        let isCA = bcChildren.first(where: { $0.tag == 0x01 }).map { $0.content.first != 0 } ?? false
                        let pathLen = bcChildren.first(where: { $0.tag == 0x02 }).map { Int(BigInt.fromBytes($0.content).toInt64() ?? 0) }
                        if !isCA {
                            basicConstraintsText = "Not a CA"
                        } else if let pl = pathLen {
                            basicConstraintsText = "CA, path length \(pl)"
                        } else {
                            basicConstraintsText = "CA, no path length limit"
                        }
                    case "2.5.29.14": // SubjectKeyIdentifier
                        subjectKeyId = colonHex(inner.content)
                    case "2.5.29.35": // AuthorityKeyIdentifier
                        for child in inner.children where child.tag == 0x80 {
                            authorityKeyId = colonHex(child.content)
                        }
                    default:
                        break
                    }
                }
            }
        }
    }

    let sha256Fp = colonHex(Array(SHA256.hash(data: Data(der))))
    let sha1Fp = colonHex(Array(Insecure.SHA1.hash(data: Data(der))))
    let pubPin = base64EncodeBytes(Array(SHA256.hash(data: Data(spkiNode.full))), urlSafe: false, padding: true)

    var fields: [(String, String)] = [
        ("Subject", subject)
    ]
    if let san = sanText { fields.append(("Subject alternative names", san)) }
    fields.append(("Issuer", issuer))
    fields.append(("Status", status))
    fields.append(("Valid from", isoInstant(notBefore)))
    fields.append(("Valid to", isoInstant(notAfter)))
    fields.append(("Public key", pubKeyDescription))
    if let ku = keyUsageText { fields.append(("Key usage", ku)) }
    if let eku = extKeyUsageText { fields.append(("Extended key usage", eku)) }
    if let bc = basicConstraintsText { fields.append(("Basic constraints", bc)) }
    fields.append(("Serial number", serial))
    fields.append(("Signature algorithm", sigAlgName))
    fields.append(("Version", String(version)))
    fields.append(("SHA-256 fingerprint", sha256Fp))
    fields.append(("SHA-1 fingerprint", sha1Fp))
    fields.append(("Public key pin (SHA-256)", pubPin))
    if let ski = subjectKeyId { fields.append(("Subject key identifier", ski)) }
    if let aki = authorityKeyId { fields.append(("Authority key identifier", aki)) }

    return DecodedCertificate(der: der, fields: fields)
}

private let pemBeginRegex = try! NSRegularExpression(pattern: #"-----BEGIN ([A-Z0-9 ]+)-----"#)
private let certLabels: Set<String> = ["CERTIFICATE", "X509 CERTIFICATE", "TRUSTED CERTIFICATE"]
private let bundleLabels: Set<String> = ["PKCS7", "CMS"]

private func extractCertificatesFromPkcs7Der(_ der: [UInt8], now: Date) -> [DecodedCertificate] {
    // Scan all DER nodes and return any node whose SEQUENCE parses as an X.509 certificate
    var found: [DecodedCertificate] = []
    func walk(_ bytes: [UInt8], depth: Int) {
        if depth > 12 { return }
        var i = 0
        while i < bytes.count {
            guard let node = DerNode.parse(bytes, at: i) else { break }
            if node.tag == 0x30, let cert = parseSingleCertificateDer(node.full, now: now) {
                found.append(cert)
            } else if node.tag == 0x30 || node.tag == 0xA0 {
                walk(node.content, depth: depth + 1)
            }
            i = node.end
        }
    }
    // First try direct
    if let cert = parseSingleCertificateDer(der, now: now) {
        return [cert]
    }
    walk(der, depth: 0)
    return found
}

private func derCertificates(_ der: [UInt8], now: Date) throws -> [DecodedCertificate] {
    let found = extractCertificatesFromPkcs7Der(der, now: now)
    guard !found.isEmpty else {
        throw ToolError("No certificate found")
    }
    return found
}

public func parseCertificates(_ text: String, now: Date = Date()) throws -> ParsedCertificates {
    if !text.contains("-----BEGIN") {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "\u{FEFF}", with: "")
        let der = try base64DecodeBytes(trimmed)
        return ParsedCertificates(certificates: try derCertificates(der, now: now), unreadable: 0)
    }
    let ns = text as NSString
    let markers = pemBeginRegex.matches(in: text, range: NSRange(location: 0, length: ns.length))
    var unreadable = 0
    var certs: [DecodedCertificate] = []
    for (idx, m) in markers.enumerated() {
        let label = ns.substring(with: m.range(at: 1))
        if !certLabels.contains(label) && !bundleLabels.contains(label) { continue }
        let bodyStart = m.range.location + m.range.length
        let bodyEnd = idx + 1 < markers.count ? markers[idx + 1].range.location : ns.length
        let body = ns.substring(with: NSRange(location: bodyStart, length: bodyEnd - bodyStart))
        do {
            let endMarker = "-----END \(label)-----"
            guard let endRange = body.range(of: endMarker) else {
                throw ToolError("The block has no end")
            }
            let b64Body = String(body[..<endRange.lowerBound])
            let der = try base64DecodeBytes(b64Body)
            if bundleLabels.contains(label) {
                certs.append(contentsOf: try derCertificates(der, now: now))
            } else if let cert = parseSingleCertificateDer(der, now: now) {
                certs.append(cert)
            } else {
                unreadable += 1
            }
        } catch {
            unreadable += 1
        }
    }
    guard !certs.isEmpty else {
        throw ToolError("No certificate found")
    }
    return ParsedCertificates(certificates: certs, unreadable: unreadable)
}

public func certificateFileToText(_ bytes: [UInt8], now: Date = Date()) -> String {
    if let text = utf8OrNull(bytes), text.contains("-----BEGIN") {
        return text
    }
    if let first = bytes.first, first == 0x30 {
        if let certs = try? derCertificates(bytes, now: now), !certs.isEmpty {
            return certs.map { $0.pem }.joined()
        }
    }
    return bytes.map { UInt8($0) }.isEmpty ? "" : (String(bytes: bytes, encoding: .utf8) ?? "")
}

public struct X509DecoderTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "x509",
        title: "X.509 Certificate Decoder",
        description: "Inspect PEM, DER and PKCS#7 certificates",
        sfSymbol: "checkmark.seal",
        category: .cryptography,
        keywords: ["x509", "certificate", "pem", "der", "crt", "cer", "p7b", "ssl", "tls", "pin"],
        accepts: [.file],
        fileTypes: ["pem", "crt", "cer", "der", "cert", "p7b", "p7c"]
    )
    public init() {}
}
