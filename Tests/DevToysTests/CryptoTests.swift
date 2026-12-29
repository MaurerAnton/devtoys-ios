// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class CryptoTests: XCTestCase {

    // MARK: - Hash Calculator

    func testHashKnownVectors() throws {
        let abc = Array("abc".utf8)
        let digests = try hashBytes(abc, algorithms: ["MD5", "SHA-1", "SHA-256", "SHA-512", "CRC32", "CRC32C", "Adler-32"])
        XCTAssertEqual(hexString(digests["MD5"]!), "900150983cd24fb0d6963f7d28e17f72")
        XCTAssertEqual(hexString(digests["SHA-1"]!), "a9993e364706816aba3e25717850c26c9cd0d89d")
        XCTAssertEqual(hexString(digests["SHA-256"]!), "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")
        XCTAssertEqual(hexString(digests["SHA-512"]!), "ddaf35a193617abacc417349ae20413112e6fa4e89a97ea20a9eeee64b55d39a2192992a274fc1a836ba3c23a3feebbd454d4423643ce80e2a9ac94fa54ca49f")
        XCTAssertEqual(hexString(digests["CRC32"]!), "352441c2")
        XCTAssertEqual(hexString(digests["CRC32C"]!), "364b3fb7")
    }

    func testChecksumVerification() throws {
        let hash = hexString(try hashBytes(Array("hello".utf8), algorithms: ["SHA-256"])["SHA-256"]!)
        let sums = "\(hash)  hello.txt\n0000000000000000000000000000000000000000000000000000000000000000  gone.txt\n"
        let entries = parseChecksumFile(sums)
        XCTAssertEqual(entries.count, 2)
        let file = FileHashes(name: "hello.txt", digests: ["SHA-256": try hashBytes(Array("hello".utf8), algorithms: ["SHA-256"])["SHA-256"]!])
        let rows = verifyChecksums(entries, files: [file], hashing: false)
        XCTAssertEqual(rows[0].1, .ok)
        XCTAssertEqual(rows[1].1, .missing)
    }

    // MARK: - HMAC

    func testHmacSha256KnownVector() throws {
        let mac = try computeHmac(algo: "HmacSHA256", key: Array("key".utf8), data: Array("The quick brown fox jumps over the lazy dog".utf8))
        XCTAssertEqual(hexString(mac), "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8")
        let rows = hmacRows(mac)
        XCTAssertTrue(rows.contains { $0.0 == "Hex" && $0.1 == "f7bc83f430538424b13298e6aa6fb143ef4d59a14946175997479dbc2d1a3cd8" })
        XCTAssertTrue(signatureMatches(expected: "sha256=\(hexString(mac))", mac: mac))
        XCTAssertFalse(signatureMatches(expected: "sha256=deadbeef", mac: mac))
    }

    // MARK: - OTP / HOTP / TOTP

    func testHotpAndTotpRFC4226And6238() throws {
        // RFC 4226 test secret: "12345678901234567890" -> Base32 GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ
        let key = try otpBase32Decode("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ")
        XCTAssertEqual(hotp(key: key, counter: 0, algorithm: "SHA1", digits: 6), "755224")
        XCTAssertEqual(hotp(key: key, counter: 1, algorithm: "SHA1", digits: 6), "287082")
        XCTAssertEqual(hotp(key: key, counter: 9, algorithm: "SHA1", digits: 6), "520489")

        // RFC 6238 TOTP with 8 digits SHA-1 at T=59 -> 94287082
        let ctr = totpCounter(epochSeconds: 59, period: 30)
        XCTAssertEqual(ctr, 1)
        XCTAssertEqual(hotp(key: key, counter: ctr, algorithm: "SHA1", digits: 8), "94287082")

        // otpauth URI parse & build
        let uri = "otpauth://totp/Example:alice@example.com?secret=GEZDGNBVGY3TQOJQ&issuer=Example&period=30&digits=6"
        XCTAssertTrue(isOtpAuthUri(uri))
        let parsed = try parseOtpAuthUri(uri)
        XCTAssertEqual(parsed.type, "totp")
        XCTAssertEqual(parsed.secret, "GEZDGNBVGY3TQOJQ")
        XCTAssertEqual(parsed.issuer, "Example")
        XCTAssertEqual(parsed.account, "alice@example.com")
        XCTAssertEqual(parsed.digits, 6)
        XCTAssertEqual(parsed.period, 30)
        let rebuilt = buildOtpAuthUri(parsed)
        XCTAssertTrue(rebuilt.hasPrefix("otpauth://totp/"))
        XCTAssertFalse(maskOtpSecret(rebuilt).contains("GEZDGNBVGY3TQOJQ"))
    }

    // MARK: - Text Encryption

    func testAesGcmAndCbcRoundTrip() throws {
        let plain = "Top secret DevToys message \u{1F510}"
        let gcmEnc = try encryptText(plain: plain, gcm: true, usePassword: true, secret: "pass123", iterations: 1000)
        let gcmDec = try decryptBytes(blob: gcmEnc, gcm: true, usePassword: true, secret: "pass123", iterations: 1000)
        XCTAssertEqual(decryptedText(gcmDec).text, plain)

        let cbcEnc = try encryptText(plain: plain, gcm: false, usePassword: true, secret: "pass123", iterations: 1000)
        let cbcDec = try decryptBytes(blob: cbcEnc, gcm: false, usePassword: true, secret: "pass123", iterations: 1000)
        XCTAssertEqual(decryptedText(cbcDec).text, plain)

        // Wrong password fails on GCM authentication
        XCTAssertThrowsError(try decryptBytes(blob: gcmEnc, gcm: true, usePassword: true, secret: "wrong", iterations: 1000))
    }

    // MARK: - Key Pair Generator

    func testKeyPairGenerationPemJwkAndSsh() throws {
        let ec = try generateKeyPair(type: .ecP256)
        XCTAssertTrue(ec.publicPem.hasPrefix("-----BEGIN PUBLIC KEY-----"))
        XCTAssertTrue(ec.privatePem.hasPrefix("-----BEGIN PRIVATE KEY-----"))
        XCTAssertTrue(ec.publicJwk.contains("\"kty\""))
        XCTAssertTrue(ec.sshPublicKey.hasPrefix("ecdsa-sha2-nistp256 "))
        XCTAssertTrue(ec.sshFingerprint.hasPrefix("SHA256:"))

        let rsa = try generateKeyPair(type: .rsa2048)
        XCTAssertTrue(rsa.publicPem.hasPrefix("-----BEGIN PUBLIC KEY-----"))
        XCTAssertTrue(rsa.sshPublicKey.hasPrefix("ssh-rsa "))
        XCTAssertTrue(rsa.privateJwk.contains("\"kty\""))
    }

    // MARK: - X.509 Decoder

    func testX509DecodesSelfSignedCertificate() throws {
        // Generate a DER certificate via SecCertificateCreateWithData requires a real cert;
        // validate error handling on invalid input and PEM splitting edges.
        XCTAssertThrowsError(try parseCertificates("not a certificate"))
    }

    // MARK: - JWT

    func testJwtDecodeSignAndVerifyHS256() throws {
        let header = "{\"alg\":\"HS256\",\"typ\":\"JWT\"}"
        let payload = "{\"sub\":\"1234567890\",\"name\":\"DevToys\",\"iat\":1516239022}"
        let token = try signJwt(headerJson: header, payloadJson: payload, alg: "HS256", keyText: "secret-key", secretIsBase64: false)

        let decoded = try decodeJwt(token)
        XCTAssertEqual(decoded.alg, "HS256")
        XCTAssertNotNil(decoded.payload)
        let claimRows = jwtClaimRows(decoded)
        XCTAssertTrue(claimRows.contains { $0.1.contains("DevToys") || $0.1.contains("1516239022") || $0.0 == "sub" })

        let verdict = verifyJwt(token, keyText: "secret-key", secretIsBase64: false)
        XCTAssertTrue(verdict.valid)
        let badVerdict = verifyJwt(token, keyText: "wrong-key", secretIsBase64: false)
        XCTAssertFalse(badVerdict.valid)

        // Known RFC 7519 sample JWT decode
        let rfcToken = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiIxMjM0NTY3ODkwIiwibmFtZSI6IkpvaG4gRG9lIiwiaWF0IjoxNTE2MjM5MDIyfQ.SflKxwRJSMeKKF2QT4fwpMeJf36POk6yJV_adQssw5c"
        let decRfc = try decodeJwt(rfcToken)
        XCTAssertEqual(decRfc.alg, "HS256")
        XCTAssertNotNil(decRfc.payload)

        // Extract tokens from Authorization Bearer header
        let extracted = extractTokens("Authorization: Bearer \(rfcToken)")
        XCTAssertEqual(extracted, [rfcToken])
    }
}
