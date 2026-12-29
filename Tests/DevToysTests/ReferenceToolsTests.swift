// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class ReferenceToolsTests: XCTestCase {

    // MARK: - Unit Converter

    func testUnitConverterQuantitiesTemperaturesAndDuration() throws {
        XCTAssertEqual(conversionQuantities.count, 11)
        let temp = conversionQuantities.first { $0.name == "Temperature" }!
        let c = temp.units.first { $0.symbol == "\u{00B0}C" }!
        let f = temp.units.first { $0.symbol == "\u{00B0}F" }!
        let k = temp.units.first { $0.symbol == "K" }!
        let fVal = convertUnit(value: 100, from: c, to: f)
        XCTAssertEqual(NSDecimalNumber(decimal: fVal).doubleValue, 212.0, accuracy: 0.001)
        let kVal = convertUnit(value: 0, from: c, to: k)
        XCTAssertEqual(NSDecimalNumber(decimal: kVal).doubleValue, 273.15, accuracy: 0.001)

        let dataSize = conversionQuantities.first { $0.name == "Data size" }!
        let mb = dataSize.units.first { $0.symbol == "MB" }!
        let mib = dataSize.units.first { $0.symbol == "MiB" }!
        let v = convertUnit(value: 1, from: mib, to: mb)
        XCTAssertEqual(NSDecimalNumber(decimal: v).doubleValue, 1.048576, accuracy: 0.0001)

        // Parse numbers with grouping and ambiguity
        XCTAssertEqual(NSDecimalNumber(decimal: try parseQuantity("1,500")!).doubleValue, 1500.0, accuracy: 0.001)
        XCTAssertEqual(NSDecimalNumber(decimal: try parseQuantity("0,500")!).doubleValue, 0.5, accuracy: 0.001)
        XCTAssertTrue(hasAmbiguousSeparator("1,500"))
        XCTAssertEqual(try parseQuantity("1 000")?.description, "1000")
        XCTAssertNil(try parseQuantity("not-a-number"))

        // ISO 8601 durations
        let oneHourHalf = try parseIsoDuration("PT1H30M")
        XCTAssertEqual(NSDecimalNumber(decimal: oneHourHalf!).doubleValue, 5400.0, accuracy: 0.001)
        let twoWeeks = try parseIsoDuration("P2W")
        XCTAssertEqual(NSDecimalNumber(decimal: twoWeeks!).doubleValue, 1209600.0, accuracy: 0.001)
        XCTAssertThrowsError(try parseIsoDuration("P1Y"))
        XCTAssertEqual(isoDuration(seconds: 5400), "PT1H30M")
        XCTAssertEqual(formatQuantity(Decimal(string: "0.125")!), "0.125")
    }

    // MARK: - Math Evaluator

    func testMathEvaluatorPrecedenceRadixAndBitwise() throws {
        let r1 = try evaluateExpression("(0xFF + 1) * 2 ^ 3")
        XCTAssertEqual(r1.value, 2048, accuracy: 0.001)
        XCTAssertEqual(formatMathResult(r1), "2048")

        let r2 = try evaluateExpression("0b1010 | 0o7")
        XCTAssertEqual(r2.value, 15, accuracy: 0.001)
        let r3 = try evaluateExpression("255 & 0x0F")
        XCTAssertEqual(r3.value, 15, accuracy: 0.001)
        let r4 = try evaluateExpression("1 << 10")
        XCTAssertEqual(r4.value, 1024, accuracy: 0.001)
        let r5 = try evaluateExpression("~0")
        XCTAssertEqual(r5.value, -1, accuracy: 0.001)
        let r6 = try evaluateExpression("sqrt(16) + cbrt(27)")
        XCTAssertEqual(r6.value, 7, accuracy: 0.001)
        let r7 = try evaluateExpression("max(3, 9, 5) - min(2, 1)")
        XCTAssertEqual(r7.value, 8, accuracy: 0.001)

        let rows = mathResultRows(try evaluateExpression("255"))
        XCTAssertTrue(rows.contains { $0.0 == "Decimal" && $0.1 == "255" })
        XCTAssertTrue(rows.contains { $0.0 == "Hex" && $0.1 == "0xFF" })
        XCTAssertTrue(rows.contains { $0.0 == "Binary" && $0.1 == "0b11111111" })

        XCTAssertThrowsError(try evaluateExpression("1 / 0"))
        XCTAssertThrowsError(try evaluateExpression("unknown(2)"))
        XCTAssertThrowsError(try evaluateExpression("(1 + 2"))
    }

    // MARK: - MIME Types

    func testMimeLookupAndMagicBytes() {
        XCTAssertTrue(mimeTypeTable.count > 120)
        XCTAssertEqual(mimeQuery("Content-Type: image/png; charset=utf-8"), "image/png")
        let png = lookupMime("png")
        XCTAssertEqual(png.first?.type, "image/png")
        let json = lookupMime("json")
        XCTAssertTrue(json.contains { $0.type == "application/json" })
        XCTAssertTrue(lookupMime("image/").count >= 10)

        XCTAssertEqual(detectSignatureType([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "PNG image (image/png)")
        XCTAssertEqual(detectSignatureType([0x25, 0x50, 0x44, 0x46, 0x2D]), "PDF document (application/pdf)")
        XCTAssertEqual(detectSignatureType(Array("GIF89a".utf8)), "GIF image (image/gif)")
        XCTAssertNil(detectSignatureType([0x01, 0x02, 0x03, 0x04]))

        let info = inspectFileHeader(name: "test.png", reportedType: "image/png", data: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
        XCTAssertTrue(info.contains { $0.0 == "Detected" && $0.1 == "PNG image (image/png)" })
    }

    // MARK: - Port Reference

    func testPortFilterAndRandomFreePort() {
        XCTAssertTrue(wellKnownPorts.count > 100)
        XCTAssertTrue(filterPorts("5432").contains { $0.service == "postgresql" })
        XCTAssertTrue(filterPorts("redis").contains { $0.number == 6379 })
        XCTAssertTrue(filterPorts("HTTPS").contains { $0.number == 443 })
        var rng = SystemRandomNumberGenerator()
        for _ in 0..<20 {
            let p = randomFreePort(rng: &rng)
            XCTAssertTrue((49152...65535).contains(p))
            XCTAssertFalse(wellKnownPorts.contains { $0.number == p })
        }
        XCTAssertEqual(portRangeLabel(80), "System ports (0-1023)")
        XCTAssertEqual(portRangeLabel(8080), "Registered ports (1024-49151)")
        XCTAssertEqual(portRangeLabel(50000), "Dynamic ports (49152-65535)")
    }

    // MARK: - HTTP Reference

    func testHttpStatusMethodsHeaders() {
        XCTAssertEqual(httpSpec(404), "RFC 9110 \u{00A7}15.5.5")
        XCTAssertEqual(httpSpec(429), "RFC 6585")
        XCTAssertEqual(httpHasBody(200), true)
        XCTAssertEqual(httpHasBody(204), false)
        XCTAssertEqual(httpHasBody(304), false)
        XCTAssertTrue(cacheableByDefaultStatuses.contains(200))
        XCTAssertTrue(worthRetryingStatuses.contains(503))
        XCTAssertEqual(httpStatusHeaders[401], "WWW-Authenticate")
        XCTAssertNotNil(httpStatusTips[404])

        XCTAssertEqual(filterStatuses("404").first?.1.first?.code, 404)
        XCTAssertFalse(filterStatuses("redirect").isEmpty)
        XCTAssertEqual(httpMethods.count, 9)
        XCTAssertTrue(httpMethods.first { $0.name == "GET" }?.safe == true)
        XCTAssertFalse(httpHeaderGroups.isEmpty)
        XCTAssertTrue(filterHeaders("cors").first?.1.contains { $0.name == "Access-Control-Allow-Origin" } == true)
    }

    // MARK: - Basic Auth

    func testBasicAuthEncodeDecodeAndValidation() throws {
        let token = try basicAuthToken(user: "Aladdin", password: "open sesame")
        XCTAssertEqual(token, "QWxhZGRpbjpvcGVuIHNlc2FtZQ==")
        let parsed = try parseBasicAuth("Authorization: Basic QWxhZGRpbjpvcGVuIHNlc2FtZQ==")
        XCTAssertEqual(parsed.0, "Aladdin")
        XCTAssertEqual(parsed.1, "open sesame")
        XCTAssertThrowsError(try basicAuthToken(user: "a:b", password: "c"))
        XCTAssertThrowsError(try parseBasicAuth("not-base64!"))
        let noColon = Data("hello".utf8).base64EncodedString()
        XCTAssertThrowsError(try parseBasicAuth(noColon))
    }

    // MARK: - Device Info & Cheatsheets

    func testDeviceInfoHelpers() {
        XCTAssertEqual(formatBinarySize(1536), "1.5 KiB")
        XCTAssertEqual(formatBinarySize(512), "512 B")
        XCTAssertEqual(densityBucket(320), "xhdpi")
        let sections = collectIOSDeviceInfo()
        XCTAssertGreaterThanOrEqual(sections.count, 5)
        let md = infoMarkdown(sections)
        XCTAssertTrue(md.contains("### Device"))
    }

    func testCheatsheetsPlaceholdersAndSearch() {
        XCTAssertTrue(cheatsheets.count >= 15)
        XCTAssertEqual(placeholdersIn("git checkout -b <name> <url> <name>"), ["name", "url"])
        XCTAssertEqual(fillPlaceholders("git checkout -b <name>", values: ["name": "feature"]), "git checkout -b feature")
        XCTAssertEqual(fillPlaceholders("git checkout -b <name>", values: ["name": " "]), "git checkout -b <name>")
        let results = searchCheatsheets(cheatsheets, query: "rebase")
        XCTAssertFalse(results.isEmpty)
    }
}
