// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import CryptoKit
import CommonCrypto

private let openSslMagic: [UInt8] = Array("Salted__".utf8)
public let defaultPbkdf2Iterations = 600_000

private func randomBytes(_ n: Int) -> [UInt8] {
    var rng = SystemRandomNumberGenerator()
    var out = [UInt8](repeating: 0, count: n)
    for i in 0..<n { out[i] = UInt8.random(in: 0...255, using: &rng) }
    return out
}

public func pbkdf2Sha256(password: String, salt: [UInt8], iterations: Int, bytes: Int) -> [UInt8] {
    let pw = Array(password.utf8)
    var derived = [UInt8](repeating: 0, count: bytes)
    let status = derived.withUnsafeMutableBytes { outPtr in
        salt.withUnsafeBytes { saltPtr in
            password.withCString { pwPtr in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    pwPtr,
                    pw.count,
                    saltPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    salt.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    UInt32(iterations),
                    outPtr.baseAddress?.assumingMemoryBound(to: UInt8.self),
                    bytes
                )
            }
        }
    }
    precondition(status == kCCSuccess, "PBKDF2 failed: \(status)")
    return derived
}

public func parseRawAesKey(_ text: String) throws -> [UInt8] {
    let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
    var bytes: [UInt8]?
    if (t.count == 32 || t.count == 48 || t.count == 64) && t.allSatisfy({ isHexDigit($0) }) {
        bytes = try? hexDecodeBytes(t)
    } else {
        bytes = try? base64DecodeBytes(t)
    }
    guard let b = bytes, b.count == 16 || b.count == 24 || b.count == 32 else {
        throw ToolError("The key must be 16, 24 or 32 bytes: 32, 48 or 64 hex digits, or Base64.")
    }
    return b
}

private func aesGcmEncrypt(key: [UInt8], nonce: [UInt8], plain: [UInt8]) throws -> [UInt8] {
    let symKey = SymmetricKey(data: Data(key))
    let nonceObj = try AES.GCM.Nonce(data: Data(nonce))
    let sealed = try AES.GCM.seal(Data(plain), using: symKey, nonce: nonceObj)
    return Array(sealed.ciphertext) + Array(sealed.tag)
}

private func aesGcmDecrypt(key: [UInt8], nonce: [UInt8], cipherAndTag: [UInt8]) throws -> [UInt8] {
    guard cipherAndTag.count >= 16 else {
        throw ToolError("Authentication failed: wrong key or password, or the data was changed.")
    }
    let symKey = SymmetricKey(data: Data(key))
    let nonceObj = try AES.GCM.Nonce(data: Data(nonce))
    let ct = Array(cipherAndTag.dropLast(16))
    let tag = Array(cipherAndTag.suffix(16))
    do {
        let box = try AES.GCM.SealedBox(nonce: nonceObj, ciphertext: Data(ct), tag: Data(tag))
        return Array(try AES.GCM.open(box, using: symKey))
    } catch {
        throw ToolError("Authentication failed: wrong key, wrong password or iteration count, or the data was changed.")
    }
}

private func aesCbcEncrypt(key: [UInt8], iv: [UInt8], plain: [UInt8]) throws -> [UInt8] {
    var out = [UInt8](repeating: 0, count: plain.count + kCCBlockSizeAES128)
    var outLen = 0
    let status = CCCrypt(
        CCOperation(kCCEncrypt),
        CCAlgorithm(kCCAlgorithmAES),
        CCOptions(kCCOptionPKCS7Padding),
        key, key.count,
        iv,
        plain, plain.count,
        &out, out.count,
        &outLen
    )
    guard status == kCCSuccess else {
        throw ToolError("The cipher failed (\(status)). Check the key and the input.")
    }
    return Array(out.prefix(outLen))
}

private func aesCbcDecrypt(key: [UInt8], iv: [UInt8], cipher: [UInt8]) throws -> [UInt8] {
    var out = [UInt8](repeating: 0, count: cipher.count + kCCBlockSizeAES128)
    var outLen = 0
    let status = CCCrypt(
        CCOperation(kCCDecrypt),
        CCAlgorithm(kCCAlgorithmAES),
        CCOptions(kCCOptionPKCS7Padding),
        key, key.count,
        iv,
        cipher, cipher.count,
        &out, out.count,
        &outLen
    )
    guard status == kCCSuccess else {
        throw ToolError("Decryption failed: wrong key or password or iteration count, or the data is corrupted.")
    }
    return Array(out.prefix(outLen))
}

public func encryptText(plain: String, gcm: Bool, usePassword: Bool, secret: String, iterations: Int) throws -> String {
    let data = Array(plain.utf8)
    if !usePassword {
        let iv = randomBytes(gcm ? 12 : 16)
        let key = try parseRawAesKey(secret)
        let ct = gcm ? try aesGcmEncrypt(key: key, nonce: iv, plain: data) : try aesCbcEncrypt(key: key, iv: iv, plain: data)
        return base64EncodeBytes(iv + ct, urlSafe: false, padding: true)
    }
    guard !secret.isEmpty else {
        throw ToolError("Enter a password.")
    }
    if !gcm {
        let salt = randomBytes(8)
        let km = pbkdf2Sha256(password: secret, salt: salt, iterations: iterations, bytes: 48)
        let key = Array(km[0..<32])
        let iv = Array(km[32..<48])
        let ct = try aesCbcEncrypt(key: key, iv: iv, plain: data)
        let full = openSslMagic + salt + ct
        let b64 = base64EncodeBytes(full, urlSafe: false, padding: true)
        return wrapBase64(b64, lineLength: 64)
    }
    let salt = randomBytes(16)
    let iv = randomBytes(12)
    let key = pbkdf2Sha256(password: secret, salt: salt, iterations: iterations, bytes: 32)
    let ct = try aesGcmEncrypt(key: key, nonce: iv, plain: data)
    return base64EncodeBytes(salt + iv + ct, urlSafe: false, padding: true)
}

private func wrapBase64(_ text: String, lineLength: Int) -> String {
    var lines: [String] = []
    var idx = text.startIndex
    while idx < text.endIndex {
        let next = text.index(idx, offsetBy: lineLength, limitedBy: text.endIndex) ?? text.endIndex
        lines.append(String(text[idx..<next]))
        idx = next
    }
    return lines.joined(separator: "\n")
}

public func decryptBytes(blob: String, gcm: Bool, usePassword: Bool, secret: String, iterations: Int) throws -> [UInt8] {
    let cleaned = blob.filter { !$0.isWhitespace }
    guard cleaned.count % 4 == 0 else {
        throw ToolError("The input is not valid Base64. Paste the whole encrypted text.")
    }
    let data: [UInt8]
    do {
        data = try base64DecodeBytes(cleaned)
    } catch {
        throw ToolError("The input is not valid Base64. Paste the whole encrypted text.")
    }
    if !usePassword {
        let ivLen = gcm ? 12 : 16
        guard data.count > ivLen else {
            throw ToolError("The input is too short to hold an IV and ciphertext.")
        }
        let iv = Array(data[0..<ivLen])
        let ct = Array(data[ivLen...])
        let key = try parseRawAesKey(secret)
        return gcm ? try aesGcmDecrypt(key: key, nonce: iv, cipherAndTag: ct) : try aesCbcDecrypt(key: key, iv: iv, cipher: ct)
    }
    guard !secret.isEmpty else {
        throw ToolError("Enter a password.")
    }
    if !gcm {
        guard data.count >= 32 && Array(data[0..<8]) == openSslMagic else {
            throw ToolError("The input has no OpenSSL Salted__ header. Was it encrypted with AES-GCM or a raw key?")
        }
        let salt = Array(data[8..<16])
        let km = pbkdf2Sha256(password: secret, salt: salt, iterations: iterations, bytes: 48)
        let key = Array(km[0..<32])
        let iv = Array(km[32..<48])
        return try aesCbcDecrypt(key: key, iv: iv, cipher: Array(data[16...]))
    }
    guard data.count >= 16 + 12 + 16 else {
        throw ToolError("The input is too short to hold a salt, IV and tag.")
    }
    let salt = Array(data[0..<16])
    let iv = Array(data[16..<28])
    let key = pbkdf2Sha256(password: secret, salt: salt, iterations: iterations, bytes: 32)
    return try aesGcmDecrypt(key: key, nonce: iv, cipherAndTag: Array(data[28...]))
}

public struct CipherText: Equatable, Sendable {
    public let text: String
    public let isUtf8: Bool

    public init(text: String, isUtf8: Bool = true) {
        self.text = text
        self.isUtf8 = isUtf8
    }
}

public func decryptedText(_ bytes: [UInt8]) -> CipherText {
    if let s = utf8OrNull(bytes) {
        return CipherText(text: s, isUtf8: true)
    }
    return CipherText(text: String(decoding: bytes, as: UTF8.self), isUtf8: false)
}

public struct TextEncryptionTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "encrypt",
        title: "Text Encryption",
        description: "Encrypt and decrypt text with AES",
        sfSymbol: "lock",
        category: .cryptography,
        keywords: ["aes", "gcm", "cbc", "encrypt", "decrypt", "cipher", "openssl", "pbkdf2", "password"]
    )
    public init() {}
}
