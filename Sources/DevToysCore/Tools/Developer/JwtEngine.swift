// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit
import Security

public let jwtSignAlgs = ["HS256", "HS384", "HS512", "RS256", "RS384", "RS512", "PS256", "PS384", "PS512", "ES256", "ES384", "ES512"]

private let jwtTokenRegex = try! NSRegularExpression(pattern: #"eyJ[\w-]+\.[\w-]*\.[\w-]+\.[\w-]+\.[\w-]+|eyJ[\w-]+\.[\w-]+\.[\w-]*"#)
private let bearerPrefixRegex = try! NSRegularExpression(pattern: #"^Bearer\s+"#, options: .caseInsensitive)
private let tokenLineBreakRegex = try! NSRegularExpression(pattern: #"[ \t]*[\r\n]+[ \t]*"#)

private func b64urlDecode(_ s: String) throws -> [UInt8] {
    var clean = s.trimmingCharacters(in: .whitespacesAndNewlines)
    while clean.hasSuffix("=") { clean.removeLast() }
    return try base64DecodeBytes(clean)
}

private func b64urlText(_ s: String) throws -> String {
    let bytes = try b64urlDecode(s)
    return String(data: Data(bytes), encoding: .utf8) ?? String(decoding: bytes, as: UTF8.self)
}

private func b64urlEncode(_ bytes: [UInt8]) -> String {
    base64EncodeBytes(bytes, urlSafe: true, padding: false)
}

private let jwtSignatureBytes: [String: [Int]] = [
    "none": [0], "HS256": [32], "HS384": [48], "HS512": [64],
    "ES256": [64], "ES384": [96], "ES512": [132], "EdDSA": [64]
]
private let rsaSignatureBytes = [128, 256, 384, 512]

private func unwrapToken(_ text: String) -> String? {
    guard text.hasPrefix("eyJ"), text.contains("\n") || text.contains("\r") else { return nil }
    let ns = text as NSString
    let lines = tokenLineBreakRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "").components(separatedBy: .newlines)
    // Actually split by blanking newlines
    let rawParts = tokenLineBreakRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "\u{0000}").components(separatedBy: "\u{0000}")
    let cleanedLines = rawParts.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    _ = lines
    let joined = cleanedLines.joined()
    let joinedNs = joined as NSString
    guard jwtTokenRegex.firstMatch(in: joined, range: NSRange(location: 0, length: joinedNs.length)).map({ $0.range.location == 0 && $0.range.length == joinedNs.length }) == true else {
        return nil
    }
    let dotCount = joined.filter { $0 == "." }.count
    let header: [String: Any]?
    if let headerPart = joined.split(separator: ".", maxSplits: 1).first,
       let hText = try? b64urlText(String(headerPart)),
       let hVal = try? parseJson(hText),
       case .object(let entries) = hVal {
        var dict: [String: Any] = [:]
        for (k, v) in entries { dict[k] = v.scalarText() }
        header = dict
    } else {
        header = nil
    }
    if dotCount != 2 {
        return (header != nil && header?["enc"] != nil) ? joined : nil
    }
    let alg = header?["alg"] as? String ?? ""
    let sizes = jwtSignatureBytes[alg] ?? rsaSignatureBytes
    let signatureStart = (joined.lastIndex(of: ".").map { joined.distance(from: joined.startIndex, to: $0) } ?? 0) + 1
    var cum = cleanedLines.map { $0.count }
    var running = 0
    for i in 0..<cum.count { running += cum[i]; cum[i] = running }
    if let end = cum.last(where: { end in sizes.contains(where: { signatureStart + ($0 * 4 + 2) / 3 == end }) }) {
        return String(joined.prefix(end))
    }
    return joined
}

public func extractTokens(_ text: String) -> [String] {
    let ns = text as NSString
    let stripped = bearerPrefixRegex.stringByReplacingMatches(in: text, range: NSRange(location: 0, length: ns.length), withTemplate: "").trimmingCharacters(in: .whitespacesAndNewlines)
    if let unwrapped = unwrapToken(stripped) { return [unwrapped] }
    let nsText = text as NSString
    var found: [String] = []
    for m in jwtTokenRegex.matches(in: text, range: NSRange(location: 0, length: nsText.length)) {
        let tok = nsText.substring(with: m.range)
        if !found.contains(tok) { found.append(tok) }
    }
    if !found.isEmpty { return found }
    return stripped.isEmpty ? [] : [stripped]
}

public struct DecodedJwt: Equatable, Sendable {
    public let header: [(String, JsonValue)]
    public let payload: [(String, JsonValue)]?
    public let signatureBytes: Int

    public var alg: String {
        header.first(where: { $0.0 == "alg" })?.1.scalarText() ?? ""
    }
    public var headerValue: JsonValue { .object(header) }
    public var payloadValue: JsonValue? { payload.map { .object($0) } }

    public static func == (lhs: DecodedJwt, rhs: DecodedJwt) -> Bool {
        lhs.headerValue == rhs.headerValue && lhs.payloadValue == rhs.payloadValue && lhs.signatureBytes == rhs.signatureBytes
    }
}

private func parseJsonRootObject(_ json: String) throws -> [(String, JsonValue)] {
    let val = try parseJson(json)
    guard case .object(let entries) = val else {
        throw ToolError("Expected a JSON object")
    }
    return entries
}

public func decodeJwt(_ token: String) throws -> DecodedJwt {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 3 || parts.count == 5 else {
        throw ToolError("Not a JWT. A token has dot-separated parts: header.payload.signature.")
    }
    let header: [(String, JsonValue)]
    do {
        let hStr = try b64urlText(parts[0])
        header = try parseJsonRootObject(hStr)
    } catch {
        throw ToolError("Could not decode the header. Check that the token is complete.")
    }
    if parts.count == 5 {
        return DecodedJwt(header: header, payload: nil, signatureBytes: 0)
    }
    let payload: [(String, JsonValue)]
    do {
        let pStr = try b64urlText(parts[1])
        payload = try parseJsonRootObject(pStr)
    } catch {
        throw ToolError("Could not decode the payload. Check that the token is complete.")
    }
    let sigBytes: [UInt8]
    do {
        sigBytes = try b64urlDecode(parts[2])
    } catch {
        throw ToolError("Could not decode the signature. Check that the token is complete.")
    }
    return DecodedJwt(header: header, payload: payload, signatureBytes: sigBytes.count)
}

public func jwtPrettyJson(_ entries: [(String, JsonValue)]) -> String {
    formatJson(.object(entries), indent: .two)
}

private let jwtTimeClaims = [
    ("exp", "Expires"), ("nbf", "Not before"), ("iat", "Issued at"),
    ("auth_time", "Signed in at"), ("updated_at", "Profile updated at")
]
private let jwtPayloadClaims = [
    ("iss", "Issuer"), ("sub", "Subject"), ("aud", "Audience"), ("azp", "Authorized party"),
    ("jti", "Token ID"), ("scope", "Scopes"), ("scp", "Scopes"), ("cnf", "Confirmation key")
]
private let jwtHeaderClaims = [("typ", "Type"), ("kid", "Key ID"), ("x5t", "Certificate thumbprint")]

private func jwtClaimText(_ v: JsonValue) -> String {
    switch v {
    case .array(let items):
        return items.map(jwtClaimText).joined(separator: ", ")
    case .object:
        return formatJson(v, indent: .minify)
    default:
        return v.scalarText()
    }
}

public func jwtClaimRows(_ jwt: DecodedJwt, now: Date = Date(), timeZone: TimeZone = .current) -> [(String, String)] {
    var rows: [(String, String)] = []
    let algText = jwt.alg.isEmpty ? "Missing" : jwt.alg
    let sigDesc = jwt.payload != nil ? ", signature " + (jwt.signatureBytes == 0 ? "empty" : "\(jwt.signatureBytes) bytes") : ", encrypted"
    rows.append(("Algorithm (alg)", algText + sigDesc))
    for (name, meaning) in jwtHeaderClaims {
        if let v = jwt.header.first(where: { $0.0 == name })?.1 {
            rows.append(("\(meaning) (\(name))", jwtClaimText(v)))
        }
    }
    guard let payload = jwt.payload else { return rows }
    let df = DateFormatter()
    df.locale = Locale(identifier: "en_US_POSIX")
    df.timeZone = timeZone
    df.dateFormat = "yyyy-MM-dd HH:mm:ss xxx"
    for (name, label) in jwtTimeClaims {
        guard let entry = payload.first(where: { $0.0 == name }), let secs = Double(entry.1.scalarText()) else { continue }
        let t = Date(timeIntervalSince1970: secs)
        let dateStr = df.string(from: t)
        let rel = relativeTime(then: t, now: now)
        let note: String
        if name == "exp" && t < now {
            note = "expired \(rel)"
        } else if name == "nbf" && t > now {
            note = "not valid yet, starts \(rel)"
        } else {
            note = rel
        }
        rows.append(("\(label) (\(name))", "\(dateStr) (\(note))"))
    }
    for (name, meaning) in jwtPayloadClaims {
        if let v = payload.first(where: { $0.0 == name })?.1 {
            rows.append(("\(meaning) (\(name))", jwtClaimText(v)))
        }
    }
    return rows
}

public func jwtWarning(_ jwt: DecodedJwt) -> String? {
    if jwt.alg.lowercased() == "none" { return "alg is none, so the token is unsigned. A server must reject it." }
    if jwt.alg.isEmpty { return "The header has no alg, so the signature cannot be checked." }
    return nil
}

public func jwtNote(_ jwt: DecodedJwt) -> String? {
    guard let payload = jwt.payload else { return nil }
    return payload.contains(where: { $0.0 == "exp" }) ? nil : "No exp claim, so the token never expires."
}

public func jwtUsesPublicKey(_ alg: String) -> Bool {
    let prefix = String(alg.prefix(2))
    return ["RS", "PS", "ES", "Ed"].contains(prefix)
}

public struct JwtVerdict: Equatable, Sendable {
    public let valid: Bool
    public let message: String

    public init(valid: Bool, message: String) {
        self.valid = valid
        self.message = message
    }
}

private func signJwtBytes(alg: String, data: [UInt8], keyData: [UInt8]) throws -> [UInt8] {
    let bits = String(alg.dropFirst(2))
    let hashAlg: SecKeyAlgorithm?
    switch alg {
    case "RS256": hashAlg = .rsaSignatureMessagePKCS1v15SHA256
    case "RS384": hashAlg = .rsaSignatureMessagePKCS1v15SHA384
    case "RS512": hashAlg = .rsaSignatureMessagePKCS1v15SHA512
    case "PS256": hashAlg = .rsaSignatureMessagePSSSHA256
    case "PS384": hashAlg = .rsaSignatureMessagePSSSHA384
    case "PS512": hashAlg = .rsaSignatureMessagePSSSHA512
    case "ES256": hashAlg = .ecdsaSignatureMessageX962SHA256
    case "ES384": hashAlg = .ecdsaSignatureMessageX962SHA384
    case "ES512": hashAlg = .ecdsaSignatureMessageX962SHA512
    default:
        throw ToolError("Unknown alg \"\(alg)\". Supported: HS, RS, PS, ES and EdDSA.")
    }
    guard let algorithm = hashAlg else { throw ToolError("Unknown alg \"\(alg)\".") }
    let keyType: CFString = alg.hasPrefix("ES") ? kSecAttrKeyTypeECSECPrimeRandom : kSecAttrKeyTypeRSA
    let attrs: [CFString: Any] = [kSecAttrKeyType: keyType, kSecAttrKeyClass: kSecAttrKeyClassPrivate]
    var err: Unmanaged<CFError>?
    guard let secKey = SecKeyCreateWithData(Data(keyData) as CFData, attrs as CFDictionary, &err) else {
        throw ToolError("This key cannot sign \(alg). RS and PS need an RSA key, ES an EC key, HS a shared secret.")
    }
    guard let sig = SecKeyCreateSignature(secKey, algorithm, Data(data) as CFData, &err) as Data? else {
        throw ToolError("This key cannot sign \(alg). RS and PS need an RSA key, ES an EC key, HS a shared secret.")
    }
    _ = bits
    var out = Array(sig)
    if alg.hasPrefix("ES"), let size = jwtEcSize(alg) {
        out = try derToJose(out, size: size)
    }
    return out
}

private func verifyJwtBytes(alg: String, data: [UInt8], sig: [UInt8], keyData: [UInt8]) throws -> Bool {
    let hashAlg: SecKeyAlgorithm?
    switch alg {
    case "RS256": hashAlg = .rsaSignatureMessagePKCS1v15SHA256
    case "RS384": hashAlg = .rsaSignatureMessagePKCS1v15SHA384
    case "RS512": hashAlg = .rsaSignatureMessagePKCS1v15SHA512
    case "PS256": hashAlg = .rsaSignatureMessagePSSSHA256
    case "PS384": hashAlg = .rsaSignatureMessagePSSSHA384
    case "PS512": hashAlg = .rsaSignatureMessagePSSSHA512
    case "ES256": hashAlg = .ecdsaSignatureMessageX962SHA256
    case "ES384": hashAlg = .ecdsaSignatureMessageX962SHA384
    case "ES512": hashAlg = .ecdsaSignatureMessageX962SHA512
    default:
        throw ToolError("Unknown alg \"\(alg)\". Supported: HS, RS, PS, ES and EdDSA.")
    }
    guard let algorithm = hashAlg else { throw ToolError("Unknown alg \"\(alg)\".") }
    let keyType: CFString = alg.hasPrefix("ES") ? kSecAttrKeyTypeECSECPrimeRandom : kSecAttrKeyTypeRSA
    let attrs: [CFString: Any] = [kSecAttrKeyType: keyType, kSecAttrKeyClass: kSecAttrKeyClassPublic]
    var err: Unmanaged<CFError>?
    guard let secKey = SecKeyCreateWithData(Data(keyData) as CFData, attrs as CFDictionary, &err) else {
        throw ToolError("This key cannot check \(alg). RS and PS need an RSA key, ES an EC key, HS a shared secret.")
    }
    if alg.hasPrefix("ES") {
        let size = jwtEcSize(alg) ?? 32
        guard sig.count == 2 * size else {
            throw ToolError("The signature has \(sig.count) bytes. \(alg) needs \(2 * size).")
        }
        let derSig = try joseToDer(sig)
        return SecKeyVerifySignature(secKey, algorithm, Data(data) as CFData, Data(derSig) as CFData, &err)
    }
    return SecKeyVerifySignature(secKey, algorithm, Data(data) as CFData, Data(sig) as CFData, &err)
}

private func jwtEcSize(_ alg: String) -> Int? {
    switch alg {
    case "ES256": return 32
    case "ES384": return 48
    case "ES512": return 66
    default: return nil
    }
}

private func hmacCompute(alg: String, secret: [UInt8], data: [UInt8]) throws -> [UInt8] {
    guard !secret.isEmpty else { throw ToolError("Enter the shared secret.") }
    let key = SymmetricKey(data: Data(secret))
    let msg = Data(data)
    switch alg {
    case "HS256": return Array(HMAC<SHA256>.authenticationCode(for: msg, using: key))
    case "HS384": return Array(HMAC<SHA384>.authenticationCode(for: msg, using: key))
    case "HS512": return Array(HMAC<SHA512>.authenticationCode(for: msg, using: key))
    default: throw ToolError("\(alg) is not supported.")
    }
}

private func parseJwks(_ text: String, kid: String, alg: String) throws -> [[String: JsonValue]] {
    guard let val = try? parseJson(text), case .object(let rootEntries) = val else {
        throw ToolError("The JWK is not valid JSON.")
    }
    var keyList: [[String: JsonValue]] = []
    if let keysVal = rootEntries.first(where: { $0.0 == "keys" })?.1 {
        guard case .array(let arr) = keysVal else { throw ToolError("The JWK is not valid JSON.") }
        for item in arr {
            if case .object(let entries) = item {
                var dict: [String: JsonValue] = [:]
                for (k, v) in entries { dict[k] = v }
                keyList.append(dict)
            }
        }
        if keyList.isEmpty { throw ToolError("The JWK set has no keys.") }
    } else {
        var dict: [String: JsonValue] = [:]
        for (k, v) in rootEntries { dict[k] = v }
        keyList.append(dict)
    }
    let kty = alg.hasPrefix("HS") ? "oct" : alg.hasPrefix("ES") ? "EC" : alg.hasPrefix("Ed") ? "OKP" : "RSA"
    let fitting = keyList.filter { $0["kty"]?.scalarText() == kty }
    let pool = fitting.isEmpty ? keyList : fitting
    if !kid.isEmpty {
        let matched = pool.filter { $0["kid"]?.scalarText() == kid }
        if !matched.isEmpty { return matched }
    }
    return pool
}

private let spkiPrefixes: [String: String] = [
    "P-256": "3059301306072a8648ce3d020106082a8648ce3d03010703420004",
    "P-384": "3076301006072a8648ce3d020106052b8104002203620004",
    "P-521": "30819b301006072a8648ce3d020106052b810400230381860004",
    "Ed25519": "302a300506032b6570032100"
]
private let curveSizes: [String: Int] = ["P-256": 32, "P-384": 48, "P-521": 66]

private func jwkPublicKey(_ jwk: [String: JsonValue]) throws -> [UInt8] {
    let kty = jwk["kty"]?.scalarText() ?? ""
    switch kty {
    case "RSA":
        guard let nStr = jwk["n"]?.scalarText(), let eStr = jwk["e"]?.scalarText() else {
            throw ToolError("RSA JWK is missing n or e.")
        }
        let n = BigInt.fromBytes(try b64urlDecode(nStr))
        let e = BigInt.fromBytes(try b64urlDecode(eStr))
        func derInt(_ v: BigInt) -> [UInt8] {
            let bytes = v.signedTwosComplementBytes()
            return [0x02] + derLen(bytes.count) + bytes
        }
        let seq = [0x30] + derLen(derInt(n).count + derInt(e).count) + derInt(n) + derInt(e)
        // SPKI: SEQUENCE { SEQUENCE { OID rsaEncryption, NULL }, BIT STRING seq }
        let algId: [UInt8] = [0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00]
        let bitStr = [0x03] + derLen(seq.count + 1) + [0x00] + seq
        return [0x30] + derLen(algId.count + bitStr.count) + algId + bitStr
    case "EC":
        let crv = jwk["crv"]?.scalarText() ?? ""
        guard let size = curveSizes[crv], let prefixHex = spkiPrefixes[crv] else {
            throw ToolError("Curve \"\(crv)\" is not supported. Use P-256, P-384 or P-521.")
        }
        guard let xStr = jwk["x"]?.scalarText(), let yStr = jwk["y"]?.scalarText() else {
            throw ToolError("EC JWK is missing x or y.")
        }
        let prefix = try hexDecodeBytes(prefixHex)
        let x = try b64urlDecode(xStr)
        let y = try b64urlDecode(yStr)
        var xPad = x
        while xPad.count < size { xPad.insert(0, at: 0) }
        var yPad = y
        while yPad.count < size { yPad.insert(0, at: 0) }
        return prefix + xPad + yPad
    case "OKP":
        guard let xStr = jwk["x"]?.scalarText() else { throw ToolError("OKP JWK is missing x.") }
        return try hexDecodeBytes(spkiPrefixes["Ed25519"]!) + (try b64urlDecode(xStr))
    case "oct":
        throw ToolError("This JWK is a shared secret (oct). It only checks HS tokens.")
    default:
        throw ToolError("JWK kty must be RSA, EC, OKP or oct.")
    }
}

private func derLen(_ len: Int) -> [UInt8] {
    if len < 128 { return [UInt8(len)] }
    if len < 256 { return [0x81, UInt8(len)] }
    return [0x82, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF)]
}

private func cleanPemKey(_ keyText: String) -> String {
    let t = keyText.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.contains("-----BEGIN") {
        return t.trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
            .replacingOccurrences(of: "\\r", with: "")
            .replacingOccurrences(of: "\\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    return t
}

private func pemBody(_ pem: String) -> [UInt8] {
    // Extract between -----BEGIN...----- and -----END
    guard let beginRange = pem.range(of: "-----BEGIN") else { return [] }
    let afterBegin = pem[beginRange.upperBound...]
    guard let dashRange = afterBegin.range(of: "-----") else { return [] }
    let bodyStart = afterBegin[dashRange.upperBound...]
    let bodyEnd = bodyStart.range(of: "-----").map { bodyStart[..<$0.lowerBound] } ?? bodyStart
    return (try? base64DecodeBytes(String(bodyEnd))) ?? []
}

private func loadPublicKeyDer(_ keyText: String, alg: String) throws -> [UInt8] {
    let t = cleanPemKey(keyText)
    if t.isEmpty { throw ToolError("Enter the public key.") }
    if t.hasPrefix("-----BEGIN CERTIFICATE") {
        let parsed = try parseCertificates(t)
        guard let first = parsed.certificates.first else { throw ToolError("No certificate found") }
        // Find SPKI inside cert DER (tbs[5])
        if let spki = extractSpkiFromCertDer(first.der) {
            return spki
        }
    }
    if t.hasPrefix("-----BEGIN PUBLIC KEY") {
        return pemBody(t)
    }
    if t.hasPrefix("-----BEGIN RSA PUBLIC KEY") {
        throw ToolError("PKCS#1 key. Convert it: openssl rsa -RSAPublicKey_in -in key.pem -pubout")
    }
    if t.contains("PRIVATE KEY") {
        throw ToolError("This is a private key. Paste the public key or certificate.")
    }
    throw ToolError("\(alg) needs a PEM public key, a certificate or a JWK.")
}

private func extractSpkiFromCertDer(_ der: [UInt8]) -> [UInt8]? {
    var i = 0
    func readNode(_ b: [UInt8], _ pos: Int) -> (tag: UInt8, content: [UInt8], full: [UInt8], end: Int)? {
        guard pos + 2 <= b.count else { return nil }
        let tag = b[pos]
        var j = pos + 1
        var len = Int(b[j]); j += 1
        if len >= 0x80 {
            let n = len & 0x7F
            guard j + n <= b.count else { return nil }
            len = 0
            for _ in 0..<n { len = (len << 8) | Int(b[j]); j += 1 }
        }
        guard j + len <= b.count else { return nil }
        return (tag, Array(b[j..<(j + len)]), Array(b[pos..<(j + len)]), j + len)
    }
    func children(_ content: [UInt8]) -> [(tag: UInt8, content: [UInt8], full: [UInt8])] {
        var out: [(UInt8, [UInt8], [UInt8])] = []
        var p = 0
        while p < content.count {
            guard let n = readNode(content, p) else { break }
            out.append((n.tag, n.content, n.full))
            p = n.end
        }
        return out
    }
    _ = i
    guard let certSeq = readNode(der, 0), certSeq.tag == 0x30 else { return nil }
    let top = children(certSeq.content)
    guard let tbs = top.first, tbs.tag == 0x30 else { return nil }
    let tbsChildren = children(tbs.content)
    var idx = 0
    if idx < tbsChildren.count && tbsChildren[idx].tag == 0xA0 { idx += 1 }
    // serial, sigAlg, issuer, validity, subject, spki
    guard idx + 5 < tbsChildren.count else { return nil }
    return tbsChildren[idx + 5].full
}

private func loadPrivateKeyDer(_ keyText: String, alg: String) throws -> [UInt8] {
    let t = cleanPemKey(keyText)
    if t.isEmpty { throw ToolError("Enter the private key.") }
    if t.hasPrefix("-----BEGIN PRIVATE KEY") {
        return pemBody(t)
    }
    if t.hasPrefix("-----BEGIN ENCRYPTED") {
        throw ToolError("Encrypted key. Decrypt it: openssl pkcs8 -topk8 -nocrypt -in key.pem")
    }
    if t.hasPrefix("-----BEGIN RSA PRIVATE") || t.hasPrefix("-----BEGIN EC PRIVATE") {
        throw ToolError("Key is not PKCS#8. Convert it: openssl pkcs8 -topk8 -nocrypt -in key.pem")
    }
    throw ToolError("\(alg) needs a PEM private key (BEGIN PRIVATE KEY).")
}

private func hmacSecretCandidates(_ keyText: String, base64: Bool, alg: String, kid: String) throws -> [[UInt8]] {
    let t = keyText.trimmingCharacters(in: .whitespacesAndNewlines)
    if t.hasPrefix("-----BEGIN") { throw ToolError("\(alg) needs a shared secret, not a PEM key.") }
    if t.hasPrefix("{") {
        let jwks = try parseJwks(t, kid: kid, alg: alg)
        return try jwks.map { jwk in
            if jwk["kty"]?.scalarText() != "oct" {
                throw ToolError("\(alg) needs a shared secret. This JWK is not of type oct.")
            }
            guard let k = jwk["k"]?.scalarText() else { throw ToolError("This JWK is missing k.") }
            return try b64urlDecode(k)
        }
    }
    if !base64 { return [Array(keyText.utf8)] }
    if let dec = try? base64DecodeBytes(t) { return [dec] }
    if let dec = try? b64urlDecode(t) { return [dec] }
    throw ToolError("The secret is not valid Base64. Turn off Base64 secret or fix the text.")
}

private func publicKeyCandidates(_ keyText: String, alg: String, kid: String) throws -> [[UInt8]] {
    let t = cleanPemKey(keyText)
    if t.hasPrefix("{") {
        let jwks = try parseJwks(t, kid: kid, alg: alg)
        return try jwks.map { try jwkPublicKey($0) }
    }
    return [try loadPublicKeyDer(t, alg: alg)]
}

public func verifyJwt(_ token: String, keyText: String, secretIsBase64: Bool) -> JwtVerdict {
    let parts = token.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
    guard parts.count == 3 else { return JwtVerdict(valid: false, message: "Only signed tokens with 3 parts can be verified.") }
    guard let hStr = try? b64urlText(parts[0]),
          let hVal = try? parseJson(hStr),
          case .object(let hEntries) = hVal else {
        return JwtVerdict(valid: false, message: "Could not decode the header.")
    }
    let alg = hEntries.first(where: { $0.0 == "alg" })?.1.scalarText() ?? ""
    if alg.lowercased() == "none" { return JwtVerdict(valid: false, message: "alg is none: there is no signature to check.") }
    let data = Array("\(parts[0]).\(parts[1])".utf8)
    let kid = hEntries.first(where: { $0.0 == "kid" })?.1.scalarText() ?? ""
    do {
        let sig = try b64urlDecode(parts[2])
        func hmacVerify(_ k: String) -> Bool {
            guard let secrets = try? hmacSecretCandidates(k, base64: secretIsBase64, alg: alg, kid: kid) else { return false }
            for sec in secrets {
                if let mac = try? hmacCompute(alg: alg, secret: sec, data: data), mac == sig {
                    return true
                }
            }
            return false
        }
        let copiedLine = keyText.trimmingCharacters(in: CharacterSet(charactersIn: "\r\n"))
        let ok: Bool
        if alg.hasPrefix("HS") {
            ok = hmacVerify(keyText)
        } else {
            let candidates = try publicKeyCandidates(keyText, alg: alg, kid: kid)
            var verified = false
            var lastError: Error? = nil
            for keyDer in candidates {
                do {
                    if try verifyJwtBytes(alg: alg, data: data, sig: sig, keyData: keyDer) {
                        verified = true
                        break
                    }
                } catch {
                    lastError = error
                }
            }
            if !verified, let e = lastError { throw e }
            ok = verified
        }
        if ok { return JwtVerdict(valid: true, message: "Signature valid (\(alg))") }
        if alg.hasPrefix("HS"), copiedLine != keyText, !copiedLine.isEmpty, hmacVerify(copiedLine) {
            return JwtVerdict(valid: true, message: "Signature valid (\(alg)). The line break after the secret was ignored.")
        }
        return JwtVerdict(valid: false, message: "Signature invalid. The key does not match, or the token was changed.")
    } catch let e as ToolError {
        return JwtVerdict(valid: false, message: e.message)
    } catch {
        return JwtVerdict(valid: false, message: "This key cannot check \(alg). RS and PS need an RSA key, ES an EC key, HS a shared secret.")
    }
}

private func jsonObjectOnly(_ text: String, what: String) throws -> [(String, JsonValue)] {
    do {
        let val = try parseJson(text)
        guard case .object(let entries) = val else {
            throw ToolError("The \(what) is not a JSON object. Check braces and quotes.")
        }
        return entries
    } catch let e as JsonParseError {
        if e.reason.contains("Unexpected content after") {
            throw ToolError("The \(what) has text after the closing brace. Remove it.")
        }
        throw ToolError("The \(what) is not a JSON object. Check braces and quotes.")
    } catch let e as ToolError {
        throw e
    } catch {
        throw ToolError("The \(what) is not a JSON object. Check braces and quotes.")
    }
}

public func signJwt(headerJson: String, payloadJson: String, alg: String, keyText: String, secretIsBase64: Bool) throws -> String {
    var header = try jsonObjectOnly(headerJson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "{}" : headerJson, what: "header")
    let payload = try jsonObjectOnly(payloadJson, what: "payload")
    // Set alg
    if let idx = header.firstIndex(where: { $0.0 == "alg" }) {
        header[idx] = ("alg", .string(alg))
    } else {
        header.insert(("alg", .string(alg)), at: 0)
    }
    if !header.contains(where: { $0.0 == "typ" }) {
        header.append(("typ", .string("JWT")))
    }
    func encodePart(_ obj: [(String, JsonValue)]) -> String {
        b64urlEncode(Array(formatJson(.object(obj), indent: .minify).utf8))
    }
    let input = encodePart(header) + "." + encodePart(payload)
    let data = Array(input.utf8)
    let sig: [UInt8]
    if alg.hasPrefix("HS") {
        let kid = header.first(where: { $0.0 == "kid" })?.1.scalarText() ?? ""
        let secrets = try hmacSecretCandidates(keyText, base64: secretIsBase64, alg: alg, kid: kid)
        sig = try hmacCompute(alg: alg, secret: secrets.first ?? [], data: data)
    } else {
        let privDer = try loadPrivateKeyDer(keyText, alg: alg)
        sig = try signJwtBytes(alg: alg, data: data, keyData: privDer)
    }
    return input + "." + b64urlEncode(sig)
}

public func setJwtClaim(payloadJson: String, claim: String, value: Int64) throws -> String {
    var payload = try jsonObjectOnly(payloadJson.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "{}" : payloadJson, what: "payload")
    let jsonVal = JsonValue.number(String(value))
    if let idx = payload.firstIndex(where: { $0.0 == claim }) {
        payload[idx] = (claim, jsonVal)
    } else {
        payload.append((claim, jsonVal))
    }
    return jwtPrettyJson(payload)
}

public func joseToDer(_ raw: [UInt8]) throws -> [UInt8] {
    guard !raw.isEmpty && raw.count % 2 == 0 else {
        throw ToolError("Signature length does not fit an ES algorithm.")
    }
    let n = raw.count / 2
    var body: [UInt8] = []
    for half in [Array(raw[0..<n]), Array(raw[n..<raw.count])] {
        // Strip leading zeros then add sign byte if MSB set
        var b = half
        while b.count > 1 && b[0] == 0 { b.removeFirst() }
        if b.isEmpty || (b[0] & 0x80) != 0 { b.insert(0, at: 0) }
        body.append(0x02)
        body.append(UInt8(b.count))
        body.append(contentsOf: b)
    }
    let len = body.count < 128 ? [UInt8(body.count)] : [0x81, UInt8(body.count)]
    return [0x30] + len + body
}

public func derToJose(_ der: [UInt8], size: Int) throws -> [UInt8] {
    var p = 1
    guard p < der.count else { throw ToolError("Unexpected ECDSA signature encoding.") }
    if (der[p] & 0x80) != 0 { p += Int(der[p] & 0x7F) }
    p += 1
    func readInt() throws -> [UInt8] {
        guard p + 2 <= der.count, der[p] == 0x02 else {
            throw ToolError("Unexpected ECDSA signature encoding.")
        }
        let len = Int(der[p + 1])
        guard p + 2 + len <= der.count else {
            throw ToolError("Unexpected ECDSA signature encoding.")
        }
        var v = Array(der[(p + 2)..<(p + 2 + len)])
        p += 2 + len
        while v.count > size && v.first == 0 { v.removeFirst() }
        if v.count < size { v = [UInt8](repeating: 0, count: size - v.count) + v }
        return v
    }
    return try readInt() + readInt()
}

public struct JwtDecoderTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "jwt",
        title: "JWT Decoder",
        description: "Decode, verify and sign JSON Web Tokens",
        sfSymbol: "key.viewfinder",
        category: .encodersDecoders,
        keywords: ["jwt", "decode", "encode", "verify", "sign", "jws", "token", "bearer"],
        accepts: [.text],
        fileTypes: ["jwt"]
    )
    public init() {}
}
