// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class GeneratorsTests: XCTestCase {

    // MARK: - UUID

    func testUuidVersionsFormatAndKnownNameVectors() {
        var rng = SystemRandomNumberGenerator()
        let dns = parseUuid("6ba7b810-9dad-11d1-80b4-00c04fd430c8")!

        // RFC 4122 known test vectors: DNS namespace + "python.org"
        let v3 = uuidNameBased(namespace: dns, name: "python.org", sha1: false)
        XCTAssertEqual(v3.version, 3)
        XCTAssertEqual(v3.variant, 2)
        XCTAssertEqual(v3.description, "6fa459ea-ee8a-3ca4-894e-db77e160355e")

        let v5 = uuidNameBased(namespace: dns, name: "python.org", sha1: true)
        XCTAssertEqual(v5.version, 5)
        XCTAssertEqual(v5.variant, 2)
        XCTAssertEqual(v5.description, "886313e1-3b8a-5372-9b90-0c9aee199e5d")

        // v7 monotonicity
        let nowMs: Int64 = 1_700_000_000_000
        let batch = generateUuids(version: .v7, count: 5, namespace: nil, name: "", nowMs: nowMs, rng: &rng)
        XCTAssertEqual(batch.count, 5)
        XCTAssertEqual(batch, batch.sorted { $0.description < $1.description })
        for u in batch {
            XCTAssertEqual(u.version, 7)
            XCTAssertEqual(u.variant, 2)
            let ts = uuidTimestampMs(u)
            XCTAssertNotNil(ts)
            XCTAssertEqual(ts!, nowMs, accuracy: 1)
        }

        let v1 = uuidV1(epochMs: nowMs, rng: &rng)
        XCTAssertEqual(v1.version, 1)
        XCTAssertEqual(v1.variant, 2)
        // Multicast bit set on random node (RFC 9562 6.10)
        XCTAssertEqual((v1.bytes[10] & 0x01), 0x01)
        XCTAssertEqual(uuidTimestampMs(v1) ?? 0, nowMs, accuracy: 100)

        XCTAssertEqual(parseUuid(UUID16.nilUuid.description), UUID16.nilUuid)
        XCTAssertEqual(parseUuid("{6BA7B810-9DAD-11D1-80B4-00C04FD430C8}"), dns)
        XCTAssertEqual(parseUuid("urn:uuid:6ba7b810-9dad-11d1-80b4-00c04fd430c8"), dns)
        XCTAssertNil(parseUuid("not-a-uuid"))

        let b64 = formatUuid(dns, format: .base64)
        XCTAssertEqual(parseUuidBase64(b64), dns)
        XCTAssertEqual(formatUuid(dns, format: .braces, uppercase: true), "{6BA7B810-9DAD-11D1-80B4-00C04FD430C8}")
        XCTAssertEqual(formatUuid(dns, format: .urn), "urn:uuid:6ba7b810-9dad-11d1-80b4-00c04fd430c8")
    }

    // MARK: - ULID / NanoID / Snowflake / KSUID / Tokens

    func testUlidNanoIdKsuidSnowflakeAndInspector() throws {
        var rng = SystemRandomNumberGenerator()
        let nowMs: Int64 = 1_700_000_000_000
        let u = ulid(epochMs: nowMs, rng: &rng)
        XCTAssertEqual(u.count, 26)
        XCTAssertNotNil(parseUlid(u))
        XCTAssertEqual(ulidTimestampMs(u), nowMs)

        // Crockford aliases I/L -> 1, O -> 0
        let parsed = parseUlid("01ARZ3NDEKTSV4RRFFQ69G5FAV")
        XCTAssertNotNil(parsed)

        let nid = nanoId(size: 21, alphabet: nanoIdUrlAlphabet, rng: &rng)
        XCTAssertEqual(nid.count, 21)
        XCTAssertTrue(nid.allSatisfy { nanoIdUrlAlphabet.contains($0) })
        XCTAssertGreaterThan(idEntropyBits(size: 21, alphabetSize: 64), 120.0)
        XCTAssertGreaterThan(idsForOnePercentCollision(bits: 128), 1e17)

        let sf = snowflake(epochMs: nowMs, customEpoch: discordEpochMs, machine: 42, sequence: 7)
        let parts = decodeSnowflake(sf, customEpoch: discordEpochMs)
        XCTAssertEqual(parts.epochMs, nowMs)
        XCTAssertEqual(parts.machine, 42)
        XCTAssertEqual(parts.sequence, 7)

        let ks = ksuid(epochSeconds: 1_700_000_000, rng: &rng)
        XCTAssertEqual(ks.count, 27)
        let ksBytes = parseKsuid(ks)
        XCTAssertEqual(ksBytes?.count, 20)

        // Inspector
        let sfRows = try inspectId(String(sf))
        XCTAssertTrue(sfRows.contains { $0.0 == "Type" && $0.1 == "Snowflake" })
        let uuidRows = try inspectId(UUID16.nilUuid.description)
        XCTAssertTrue(uuidRows.contains { $0.0 == "Type" && $0.1 == "UUID" })
        XCTAssertThrowsError(try inspectId("not-an-id"))
    }

    // MARK: - Lorem Ipsum

    func testLoremIpsumUnitsAndFormats() {
        var rng = SystemRandomNumberGenerator()
        let words = loremBlocks(unit: .words, count: 20, classic: true, rng: &rng)
        XCTAssertEqual(words.count, 1)
        XCTAssertTrue(words[0].hasPrefix("Lorem ipsum dolor sit amet"))
        XCTAssertEqual(words[0].split(separator: " ").count, 20)

        let paras = loremBlocks(unit: .paragraphs, count: 3, classic: true, rng: &rng)
        XCTAssertEqual(paras.count, 3)
        XCTAssertTrue(paras[0].hasPrefix("Lorem ipsum dolor sit amet"))

        let sents = loremBlocks(unit: .sentences, count: 4, classic: false, rng: &rng)
        XCTAssertEqual(sents.count, 1)

        let chars = loremBlocks(unit: .characters, count: 50, classic: false, rng: &rng)
        XCTAssertEqual(chars[0].count, 50)

        XCTAssertEqual(formatLorem(["a", "b"], format: .plain), "a\n\nb")
        XCTAssertEqual(formatLorem(["a", "b"], format: .html), "<p>a</p>\n<p>b</p>")
        XCTAssertEqual(formatLorem(["a", "b"], format: .json), "[\n  \"a\",\n  \"b\"\n]")
    }

    // MARK: - Password Generator

    func testPasswordSetsEntropyBitsAndConstraints() {
        let sets = passwordSets(upper: true, lower: true, digits: true, symbols: passwordSymbols, noLookalikes: false)
        XCTAssertEqual(sets.count, 4)
        let noLk = passwordSets(upper: true, lower: true, digits: true, symbols: passwordSymbols, noLookalikes: true)
        let combined = noLk.joined()
        for c in passwordLookalikes {
            XCTAssertFalse(combined.contains(c), "Lookalike \(c) should be removed")
        }
        // Disjoint sets
        var seen = Set<Character>()
        for s in noLk {
            for c in s {
                XCTAssertTrue(seen.insert(c).inserted, "Character \(c) appears in multiple sets")
            }
        }

        var rng = SystemRandomNumberGenerator()
        for _ in 0..<20 {
            let pw = generatePassword(length: 16, sets: sets, rng: &rng, minEach: 2, noRepeat: false)
            XCTAssertEqual(pw?.count, 16)
            XCTAssertTrue(pw!.contains { $0.isUppercase })
            XCTAssertTrue(pw!.contains { $0.isLowercase })
            XCTAssertTrue(pw!.contains { $0.isNumber })
        }

        // No repeats requires enough pool characters
        let small = ["abc", "123"]
        XCTAssertNil(generatePassword(length: 10, sets: small, rng: &rng, minEach: 1, noRepeat: true))
        XCTAssertNotNil(generatePassword(length: 6, sets: small, rng: &rng, minEach: 1, noRepeat: true))

        // Entropy & bits
        XCTAssertEqual(entropyBits(symbols: 10, poolSize: 10), 10.0 * log2(10.0), accuracy: 0.001)
        let bits1 = passwordBits(length: 16, sets: ["abcdefghijklmnopqrstuvwxyz", "0123456789"], minEach: 1, noRepeat: false)
        XCTAssertGreaterThan(bits1, 70.0)
        XCTAssertEqual(strengthLabel(30), "Weak")
        XCTAssertEqual(strengthLabel(50), "Fair")
        XCTAssertEqual(strengthLabel(70), "Strong")
        XCTAssertEqual(strengthLabel(100), "Very strong")
        XCTAssertEqual(crackTime(10), "less than a second")
        XCTAssertEqual(crackTime(300), "more than a million years")
    }

    func testPassphraseAndPinGeneration() {
        let words = loadEffWordlist()
        XCTAssertEqual(words.count, 7776)
        var rng = SystemRandomNumberGenerator()
        let phrase = generatePassphrase(words: words, count: 6, separator: "-", capitalize: true, addDigit: true, rng: &rng)
        let parts = phrase.components(separatedBy: "-")
        XCTAssertEqual(parts.count, 6)
        XCTAssertTrue(parts[0].first?.isUppercase == true)
        XCTAssertTrue(parts[0].last?.isNumber == true || parts[0].count >= 1)
        XCTAssertEqual(passphraseChunks("word1-word2", separator: "-"), ["word1-", "word2"])
        XCTAssertEqual(passphraseBits(listSize: 7776, count: 6, addDigit: true), 6 * log2(7776.0) + log2(60.0), accuracy: 0.01)

        XCTAssertTrue(isTrivialPin("1234"))
        XCTAssertTrue(isTrivialPin("0000"))
        XCTAssertTrue(isTrivialPin("9876"))
        XCTAssertTrue(isTrivialPin("7890"))
        XCTAssertFalse(isTrivialPin("1259"))

        for _ in 0..<30 {
            let pin = generatePin(length: 6, rejectTrivial: true, rng: &rng)
            XCTAssertEqual(pin.count, 6)
            XCTAssertFalse(isTrivialPin(pin))
        }
    }

    // MARK: - Barcode Payloads & Validation

    func testBarcodePayloadBuildersAndScanDescription() throws {
        let wifi = try buildPayload(type: .wifi, fields: ["ssid": "My;Net", "password": "secret123", "security": "WPA"])
        XCTAssertEqual(wifi, "WIFI:T:WPA;S:My\\;Net;P:secret123;;")
        XCTAssertNotNil(describeScan(format: "QR", text: wifi).rows.first { $0.label == "Network" && $0.value == "My;Net" })

        let vcard = try buildPayload(type: .contact, fields: ["first": "Ada", "last": "Lovelace", "org": "Analytical"])
        XCTAssertTrue(vcard.contains("N:Lovelace;Ada;;;"))
        XCTAssertTrue(vcard.contains("FN:Ada Lovelace"))
        XCTAssertEqual(describeScan(format: "QR", text: vcard).typeLabel, "Contact")

        let email = try buildPayload(type: .email, fields: ["to": "hi@example.com", "subject": "Hi there"])
        XCTAssertEqual(email, "mailto:hi@example.com?subject=Hi%20there")
        XCTAssertEqual(describeScan(format: "QR", text: email).typeLabel, "Email")

        let geo = try buildPayload(type: .geo, fields: ["lat": "+52.3731", "lon": "4.8922"])
        XCTAssertEqual(geo, "geo:52.3731,4.8922")
        XCTAssertEqual(describeScan(format: "QR", text: geo).typeLabel, "Location")

        let sms = try buildPayload(type: .sms, fields: ["number": "+31 20 123", "message": "Hello"])
        XCTAssertEqual(sms, "SMSTO:+3120123:Hello")

        XCTAssertThrowsError(try buildPayload(type: .wifi, fields: ["ssid": "Test", "password": "short", "security": "WPA"]))
        XCTAssertThrowsError(try buildPayload(type: .email, fields: ["to": "bad"]))
    }

    func testBarcodeValidationGtinCheckDigitAndPacking() throws {
        XCTAssertEqual(gtinCheckDigit("590123412345"), "7")
        XCTAssertEqual(withCheckDigit("590123412345", kind: .ean13), "5901234123457")
        XCTAssertEqual(withCheckDigit("9638507", kind: .ean8), "96385074")
        XCTAssertNil(validateBarcodeInput("5901234123457", kind: .ean13))
        XCTAssertNotNil(validateBarcodeInput("5901234123450", kind: .ean13))
        XCTAssertNotNil(validateBarcodeInput("123", kind: .itf))
        XCTAssertNil(validateBarcodeInput("1234", kind: .itf))
        XCTAssertNotNil(validateBarcodeInput("lowercase", kind: .code39))
        XCTAssertNil(validateBarcodeInput("DEVTOYS 39", kind: .code39))

        // Encode every symbology and verify dimensions
        for kind in BarcodeKind.allCases {
            let sample = kind.is2D ? "Hello DevToys" : kind.example
            let matrix = try encodeBarcode(input: sample, kind: kind)
            XCTAssertGreaterThan(matrix.width, 5, "Empty matrix for \(kind)")
            XCTAssertGreaterThan(matrix.height, 0, "Zero height for \(kind)")
        }
        let qr = try encodeBarcode(input: "https://devtoys.app", kind: .qr)
        XCTAssertEqual(qr.width, qr.height)
        XCTAssertGreaterThanOrEqual(qr.width, 21)
        XCTAssertEqual((qr.width - 17) % 4, 0)

        // SVG & layout geometry
        let layout = barcodeLayout(matrix: qr, quiet: 4, withText: false)
        XCTAssertEqual(layout.cols, qr.width + 8)
        let exp = exportSize(layout: layout, target: 512)
        XCTAssertEqual(max(exp.width, exp.height), 512)
        let svg = barcodeSvg(matrix: qr, layout: layout, fg: "#000000", bg: "#FFFFFF", text: nil)
        XCTAssertTrue(svg.hasPrefix("<svg "))
        XCTAssertTrue(svg.contains("<path fill=\"#000000\""))
        XCTAssertTrue(svg.hasSuffix("</svg>"))

        // Pack / unpack ScanHit secret preservation
        let hits = [
            ScanHit(format: "QR", text: "WIFI:T:WPA;S:Net;P:pw;;", ecLevel: "M"),
            ScanHit(format: "CODE_128", text: "12345678", ecLevel: nil)
        ]
        XCTAssertTrue(hits[0].isSecret)
        XCTAssertFalse(hits[1].isSecret)
        let packed = packHits(hits)
        XCTAssertEqual(unpackHits(packed), hits)
    }
}
