// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Security
import CryptoKit
import CommonCrypto

public enum KeyType: String, CaseIterable, Sendable {
    case rsa2048 = "RSA_2048"
    case rsa3072 = "RSA_3072"
    case rsa4096 = "RSA_4096"
    case ecP256 = "EC_P256"
    case ecP384 = "EC_P384"
    case ecP521 = "EC_P521"

    public var label: String {
        switch self {
        case .rsa2048: return "RSA 2048"
        case .rsa3072: return "RSA 3072"
        case .rsa4096: return "RSA 4096"
        case .ecP256: return "EC P-256"
        case .ecP384: return "EC P-384"
        case .ecP521: return "EC P-521"
        }
    }

    public var isRSA: Bool {
        switch self {
        case .rsa2048, .rsa3072, .rsa4096: return true
        default: return false
        }
    }

    public var bitSize: Int {
        switch self {
        case .rsa2048: return 2048
        case .rsa3072: return 3072
        case .rsa4096: return 4096
        case .ecP256: return 256
        case .ecP384: return 384
        case .ecP521: return 521
        }
    }

    public var curveBits: Int? {
        switch self {
        case .ecP256: return 256
        case .ecP384: return 384
        case .ecP521: return 521
        default: return nil
        }
    }

    var secKeyType: CFString {
        isRSA ? kSecAttrKeyTypeRSA : kSecAttrKeyTypeECSECPrimeRandom
    }

    var spkiPrefixHex: String {
        switch self {
        case .ecP256:
            return "3059301306072a8648ce3d020106082a8648ce3d03010703420004"
        case .ecP384:
            return "3076301006072a8648ce3d020106052b8104002203620004"
        case .ecP521:
            return "30819b301006072a8648ce3d020106052b810400230381860004"
        default:
            return ""
        }
    }
}

public struct GeneratedKeyPair {
    public let keyType: KeyType
    public let publicKey: SecKey
    public let privateKey: SecKey
    public let privatePem: String
    public let publicPem: String
    public let publicJwk: String
    public let privateJwk: String
    public let sshPublicKey: String
    public let sshFingerprint: String
}

private func derLength(_ len: Int) -> [UInt8] {
    if len < 128 { return [UInt8(len)] }
    if len < 256 { return [0x81, UInt8(len)] }
    return [0x82, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF)]
}

private func derWrap(tag: UInt8, content: [UInt8]) -> [UInt8] {
    [tag] + derLength(content.count) + content
}

private func derSequence(_ items: [[UInt8]]) -> [UInt8] {
    var body: [UInt8] = []
    for item in items { body.append(contentsOf: item) }
    return derWrap(tag: 0x30, content: body)
}

public func toPem(label: String, der: [UInt8]) -> String {
    let b64 = base64EncodeBytes(der, urlSafe: false, padding: true)
    var lines: [String] = []
    var idx = b64.startIndex
    while idx < b64.endIndex {
        let next = b64.index(idx, offsetBy: 64, limitedBy: b64.endIndex) ?? b64.endIndex
        lines.append(String(b64[idx..<next]))
        idx = next
    }
    return "-----BEGIN \(label)-----\n" + lines.joined(separator: "\n") + "\n-----END \(label)-----\n"
}

private func readDerElement(_ b: [UInt8], at: Int) -> (tag: UInt8, content: [UInt8], end: Int, start: Int)? {
    guard at + 2 <= b.count else { return nil }
    let tag = b[at]
    var i = at + 1
    var len = Int(b[i])
    i += 1
    if len >= 0x80 {
        let n = len & 0x7F
        guard i + n <= b.count else { return nil }
        len = 0
        for _ in 0..<n {
            len = (len << 8) | Int(b[i])
            i += 1
        }
    }
    guard i + len <= b.count else { return nil }
    return (tag, Array(b[i..<(i + len)]), i + len, at)
}

private func derChildren(_ content: [UInt8]) -> [(tag: UInt8, content: [UInt8], full: [UInt8])] {
    var out: [(UInt8, [UInt8], [UInt8])] = []
    var i = 0
    while i < content.count {
        guard let el = readDerElement(content, at: i) else { break }
        out.append((el.tag, el.content, Array(content[el.start..<el.end])))
        i = el.end
    }
    return out
}

private func rsaPKCS1PublicToSPKI(_ pkcs1: [UInt8]) -> [UInt8] {
    // SEQUENCE { SEQUENCE { OID 1.2.840.113549.1.1.1, NULL }, BIT STRING pkcs1 }
    let algId: [UInt8] = [0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00]
    let bitString = derWrap(tag: 0x03, content: [0x00] + pkcs1)
    return derSequence([algId, bitString])
}

private func pkcs1PrivateToPKCS8(_ pkcs1: [UInt8]) -> [UInt8] {
    // PrivateKeyInfo { version 0, algId rsaEncryption, OCTET STRING pkcs1 }
    let version: [UInt8] = [0x02, 0x01, 0x00]
    let algId: [UInt8] = [0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01, 0x01, 0x05, 0x00]
    let octet = derWrap(tag: 0x04, content: pkcs1)
    return derSequence([version, algId, octet])
}

private func ecPrivateToPKCS8(scalar: [UInt8], publicPoint: [UInt8], keyType: KeyType) -> [UInt8] {
    let curveOID: [UInt8]
    switch keyType {
    case .ecP384: curveOID = [0x06, 0x05, 0x2B, 0x81, 0x04, 0x00, 0x22]
    case .ecP521: curveOID = [0x06, 0x05, 0x2B, 0x81, 0x04, 0x00, 0x23]
    default: curveOID = [0x06, 0x08, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07]
    }
    let ecPublicKeyOID: [UInt8] = [0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01]
    let algId = derSequence([ecPublicKeyOID, curveOID])
    // SEC1 ECPrivateKey
    let version: [UInt8] = [0x02, 0x01, 0x01]
    let privOctet = derWrap(tag: 0x04, content: scalar)
    let pubBitString = derWrap(tag: 0x03, content: [0x00] + publicPoint)
    let ctx0 = derWrap(tag: 0xA0, content: curveOID)
    let ctx1 = derWrap(tag: 0xA1, content: pubBitString)
    let sec1 = derSequence([version, privOctet, ctx0, ctx1])
    // PKCS#8 PrivateKeyInfo
    let pkcs8Version: [UInt8] = [0x02, 0x01, 0x00]
    let keyOctet = derWrap(tag: 0x04, content: sec1)
    return derSequence([pkcs8Version, algId, keyOctet])
}

private func unsignedCoordinate(_ bytes: [UInt8], to length: Int) -> [UInt8] {
    var arr = bytes
    while arr.count > length && arr.first == 0 { arr.removeFirst() }
    if arr.count < length {
        arr = [UInt8](repeating: 0, count: length - arr.count) + arr
    }
    return arr
}

private func coordinateLength(bits: Int) -> Int {
    (bits + 7) / 8
}

public func generateKeyPair(type: KeyType) throws -> GeneratedKeyPair {
    var error: Unmanaged<CFError>?
    let attrs: [CFString: Any] = [
        kSecAttrKeyType: type.secKeyType,
        kSecAttrKeySizeInBits: type.bitSize,
        kSecAttrIsPermanent: false
    ]
    guard let priv = SecKeyCreateRandomKey(attrs as CFDictionary, &error),
          let pub = SecKeyCopyPublicKey(priv) else {
        let msg = error?.takeRetainedValue().localizedDescription ?? "Key generation failed"
        throw ToolError("Could not generate the key (\(msg)). Try another key type.")
    }
    guard let pubExt = SecKeyCopyExternalRepresentation(pub, &error) as Data?,
          let privExt = SecKeyCopyExternalRepresentation(priv, &error) as Data? else {
        throw ToolError("Could not export the generated key.")
    }
    let pubBytes = Array(pubExt)
    let privBytes = Array(privExt)

    let privPem: String
    let pubPem: String
    let sshPublic: String
    let sshFp: String
    let publicJwk: String
    let privateJwk: String

    if type.isRSA {
        let spki = rsaPKCS1PublicToSPKI(pubBytes)
        let pkcs8 = pkcs1PrivateToPKCS8(privBytes)
        pubPem = toPem(label: "PUBLIC KEY", der: spki)
        privPem = toPem(label: "PRIVATE KEY", der: pkcs8)

        let pubSeq = derChildren(pubBytes)
        guard pubSeq.count >= 2 else { throw ToolError("Unexpected RSA public key format.") }
        let modulus = BigInt.fromBytes(pubSeq[0].content)
        let exponent = BigInt.fromBytes(pubSeq[1].content)

        let privSeq = derChildren(privBytes)
        guard privSeq.count >= 9 else { throw ToolError("Unexpected RSA private key format.") }
        let d = BigInt.fromBytes(privSeq[3].content)
        let p = BigInt.fromBytes(privSeq[4].content)
        let q = BigInt.fromBytes(privSeq[5].content)
        let dp = BigInt.fromBytes(privSeq[6].content)
        let dq = BigInt.fromBytes(privSeq[7].content)
        let qi = BigInt.fromBytes(privSeq[8].content)

        let blob = sshRsaBlob(modulus: modulus, exponent: exponent)
        sshPublic = "ssh-rsa \(base64EncodeBytes(blob, urlSafe: false, padding: true))"
        let fpDigest = Array(SHA256.hash(data: Data(blob)))
        sshFp = "SHA256:" + base64EncodeBytes(fpDigest, urlSafe: true, padding: false)

        func b64u(_ v: BigInt) -> String {
            base64EncodeBytes(v.magnitudeBytes(), urlSafe: true, padding: false)
        }
        let pubFields: [(String, String)] = [
            ("kty", "RSA"),
            ("n", b64u(modulus)),
            ("e", b64u(exponent))
        ]
        let privFields: [(String, String)] = pubFields + [
            ("d", b64u(d)),
            ("p", b64u(p)),
            ("q", b64u(q)),
            ("dp", b64u(dp)),
            ("dq", b64u(dq)),
            ("qi", b64u(qi))
        ]
        publicJwk = formatJwk(pubFields)
        privateJwk = formatJwk(privFields)
    } else {
        let bits = type.curveBits ?? 256
        let coordLen = coordinateLength(bits: bits)
        let spkiPrefix = try hexDecodeBytes(type.spkiPrefixHex)
        let spki = spkiPrefix + pubBytes
        pubPem = toPem(label: "PUBLIC KEY", der: spki)

        // SecKeyCopyExternalRepresentation for EC is 0x04 || X || Y; private returns scalar (may be short or full)
        let scalar = unsignedCoordinate(privBytes, to: coordLen)
        let pkcs8 = ecPrivateToPKCS8(scalar: scalar, publicPoint: pubBytes, keyType: type)
        privPem = toPem(label: "PRIVATE KEY", der: pkcs8)

        guard pubBytes.count == 1 + 2 * coordLen && pubBytes[0] == 4 else {
            throw ToolError("Unexpected EC public key format.")
        }
        let xBytes = Array(pubBytes[1..<(1 + coordLen)])
        let yBytes = Array(pubBytes[(1 + coordLen)..<pubBytes.count])

        let curveName = "nistp\(bits)"
        let sshType = "ecdsa-sha2-\(curveName)"
        var blob: [UInt8] = []
        blob.append(contentsOf: sshString(Array(sshType.utf8)))
        blob.append(contentsOf: sshString(Array(curveName.utf8)))
        blob.append(contentsOf: sshString(pubBytes))
        sshPublic = "\(sshType) \(base64EncodeBytes(blob, urlSafe: false, padding: true))"
        let fpDigest = Array(SHA256.hash(data: Data(blob)))
        sshFp = "SHA256:" + base64EncodeBytes(fpDigest, urlSafe: true, padding: false)

        let crv = "P-\(bits)"
        let pubFields: [(String, String)] = [
            ("kty", "EC"),
            ("crv", crv),
            ("x", base64EncodeBytes(xBytes, urlSafe: true, padding: false)),
            ("y", base64EncodeBytes(yBytes, urlSafe: true, padding: false))
        ]
        let privFields: [(String, String)] = pubFields + [
            ("d", base64EncodeBytes(scalar, urlSafe: true, padding: false))
        ]
        publicJwk = formatJwk(pubFields)
        privateJwk = formatJwk(privFields)
    }

    return GeneratedKeyPair(
        keyType: type,
        publicKey: pub,
        privateKey: priv,
        privatePem: privPem,
        publicPem: pubPem,
        publicJwk: publicJwk,
        privateJwk: privateJwk,
        sshPublicKey: sshPublic,
        sshFingerprint: sshFp
    )
}

private func sshRsaBlob(modulus: BigInt, exponent: BigInt) -> [UInt8] {
    var blob: [UInt8] = []
    blob.append(contentsOf: sshString(Array("ssh-rsa".utf8)))
    blob.append(contentsOf: sshString(exponent.signedTwosComplementBytes()))
    blob.append(contentsOf: sshString(modulus.signedTwosComplementBytes()))
    return blob
}

private func sshString(_ bytes: [UInt8]) -> [UInt8] {
    let n = bytes.count
    var out: [UInt8] = [
        UInt8((n >> 24) & 0xFF),
        UInt8((n >> 16) & 0xFF),
        UInt8((n >> 8) & 0xFF),
        UInt8(n & 0xFF)
    ]
    out.append(contentsOf: bytes)
    return out
}

private func formatJwk(_ fields: [(String, String)]) -> String {
    let body = fields.map { "  \"\($0.0)\": \"\($0.1)\"" }.joined(separator: ",\n")
    return "{\n\(body)\n}"
}

public struct KeyPairGeneratorTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "keypair",
        title: "Key Pair Generator",
        description: "Generate RSA and EC keys as PEM, SSH or JWK",
        sfSymbol: "key",
        category: .cryptography,
        keywords: ["rsa", "ec", "ecdsa", "ssh", "pem", "jwk", "public key", "private key", "openssh"]
    )
    public init() {}
}
