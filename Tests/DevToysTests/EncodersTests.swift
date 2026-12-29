// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class EncodersTests: XCTestCase {

    // MARK: - Base64

    func testBase64RoundTripAndVariants() {
        XCTAssertEqual(base64Encode(""), "")
        XCTAssertEqual(base64Encode("Hello"), "SGVsbG8=")
        XCTAssertEqual(base64Encode("Hello", padding: false), "SGVsbG8")
        XCTAssertEqual(base64Decode("SGVsbG8="), "Hello")
        XCTAssertEqual(base64Decode("SGVsbG8"), "Hello")
        // URL-safe uses - and _
        let urlSafe = base64Encode("??>", urlSafe: true, padding: false)
        XCTAssertEqual(urlSafe, "Pz8-")
        // Line wrap at 76 chars
        let wrapped = base64Encode(String(repeating: "A", count: 100), wrap: true)
        XCTAssertTrue(wrapped.contains("\n"))
        // Invalid char rejection
        XCTAssertNotNil(base64DecodeBytes("not valid base64!!!"))
        XCTAssertEqual(base64DecodeBytes("not valid base64!!!"), [])
    }

    // MARK: - BaseN

    func testBase32RFC4648() throws {
        let encoded = try BaseN.base32.encode(["f", "o", "o", "b", "a", "r"].map { UInt8($0.asciiValue!) })
        XCTAssertEqual(encoded, "MZXW6YTBOI")
        let decoded = try BaseN.base32.decode("MZXW6YTBOI======")
        XCTAssertEqual(String(decoding: decoded, as: UTF8.self), "foobar")
    }

    func testBase32Hex() throws {
        let bytes: [UInt8] = [0x00, 0x44, 0x32, 0x14, 0xC7, 0x42, 0x54, 0xB6, 0x35, 0xCF, 0x84, 0x65, 0x3A, 0x56]
        let enc = try BaseN.base32Hex.encode(bytes)
        XCTAssertEqual(enc, "0443214C74254B635CF84653A56")
        let dec = try BaseN.base32Hex.decode(enc)
        XCTAssertEqual(dec, bytes)
    }

    func testBase58Bitcoin() throws {
        let bytes: [UInt8] = [0x00, 0x00, 0x28, 0x7F, 0xB4, 0xCD]
        XCTAssertEqual(try BaseN.base58.encode(bytes), "11233QC4")
        let dec = try BaseN.base58.decode("11233QC4")
        XCTAssertEqual(dec, bytes)
    }

    func testAscii85AndZ85AndBase36RoundTrip() throws {
        let data = Array("Hello, DevToys!".utf8)
        for kind in [BaseN.ascii85, .z85, .base36, .base32, .base32Hex, .base58] {
            let enc = try kind.encode(data)
            XCTAssertFalse(enc.isEmpty)
            let dec = try kind.decode(enc)
            XCTAssertEqual(dec, data, "Round-trip failed for \(kind)")
        }
        XCTAssertEqual(try BaseN.ascii85.encode(Array("sure.".utf8)), "F*2M7+Ch6")
    }

    // MARK: - Hex

    func testHexFormatsAndLenientDecode() throws {
        let text = "Hi"
        XCTAssertEqual(hexEncode(text, format: .plain), "4869")
        XCTAssertEqual(hexEncode(text, format: .plain, upper: true), "4869")
        XCTAssertEqual(hexEncode("ab", format: .spaced), "61 62")
        XCTAssertEqual(hexEncode("ab", format: .colons, upper: true), "61:62")
        XCTAssertEqual(hexEncode("ab", format: .escaped), "\\x61\\x62")
        XCTAssertEqual(hexEncode("ab", format: .list), "0x61, 0x62")
        XCTAssertEqual(hexEncode("ab", format: .cArray), "{0x61, 0x62}")
        XCTAssertEqual(hexEncode("ab", format: .kotlin), "byteArrayOf(0x61, 0x62)")
        XCTAssertEqual(hexEncode("ab", format: .python), "b'\\x61\\x62'")
        XCTAssertTrue(hexEncode("Hello World!", format: .dump).contains("48 65 6C 6C 6F"))
        XCTAssertEqual(try hexDecodeBytes("48 65 6c 6c 6f"), Array("Hello".utf8))
        XCTAssertEqual(try hexDecodeBytes("0x48,0x65"), Array("He".utf8))
        XCTAssertEqual(try hexDecodeBytes("byteArrayOf(0x48, 0x69)"), Array("Hi".utf8))
        XCTAssertEqual(try hexDecodeBytes("b'\\x48\\x69'"), Array("Hi".utf8))
        XCTAssertThrowsError(try hexDecodeBytes("486"))
    }

    // MARK: - URL Codec

    func testUrlEncodeDecodeAndParsing() {
        XCTAssertEqual(urlEncode("a b+c/d?e=f&g"), "a%20b%2Bc%2Fd%3Fe%3Df%26g")
        XCTAssertEqual(urlEncode("a b+c", mode: .form), "a+b%2Bc")
        XCTAssertEqual(urlDecode("hello%20world%2B"), "hello world+")
        XCTAssertEqual(urlDecodeLiteralPlus("hello+world"), "hello world")
        XCTAssertNotNil(urlDecodeWarning("bad%ZZescape"))
        XCTAssertNil(urlDecodeWarning("euro%20%E2%82%AC"))
        XCTAssertEqual(urlDecodeRepeatedly("a%2520b"), "a b")

        let parts = parseUrl("https://user@example.com:8443/path/to?a=1&b=hello%20world#sec")
        XCTAssertEqual(parts?.scheme, "https")
        XCTAssertEqual(parts?.host, "example.com")
        XCTAssertEqual(parts?.port, "8443")
        XCTAssertEqual(parts?.path, "/path/to")
        XCTAssertEqual(parts?.params.count, 2)
        XCTAssertEqual(parts?.params[1].1, "hello world")

        XCTAssertTrue(isTrackingParam("utm_source"))
        XCTAssertTrue(isTrackingParam("fbclid"))
        let stripped = stripTracking("https://example.com/page?id=42&utm_source=news&fbclid=abc")
        XCTAssertEqual(stripped, "https://example.com/page?id=42")
    }

    // MARK: - Classic Ciphers

    func testRotAndCiphers() {
        XCTAssertEqual(rotN("Hello, World!", shift: 13), "Uryyb, Jbeyq!")
        XCTAssertEqual(rotN(rotN("Hello!", shift: 5), shift: 21), "Hello!")
        XCTAssertEqual(rot47("Hello!"), "w6==@P")
        XCTAssertEqual(rot18("Hello 123!"), "Uryyb 678!")
        XCTAssertEqual(atbash("Hello!"), "Svool!")
        XCTAssertEqual(vigenere("ATTACKATDAWN", key: "LEMON", decrypt: false), "LXFOPVEFRNHR")
        XCTAssertEqual(vigenere("LXFOPVEFRNHR", key: "LEMON", decrypt: true), "ATTACKATDAWN")
        XCTAssertNil(vigenere("hello", key: "123", decrypt: false))
        XCTAssertEqual(xorBytes([0x41, 0x42], key: [0x01]), [0x40, 0x43])
        XCTAssertEqual(allShifts("Hello").count, 25)
    }

    // MARK: - Gzip / Zlib / Deflate

    func testGzipZlibDeflateRoundTrips() throws {
        let text = "Hello, DevToys! Compress and decompress me repeatedly."
        let data = Array(text.utf8)
        for fmt in ZipFormat.allCases {
            let compressed = try compressData(data, format: fmt)
            let (detected, unpacked) = try decompressData(compressed)
            XCTAssertEqual(unpacked, data, "Round-trip failed for \(fmt)")
            XCTAssertEqual(detected, fmt)
        }
        let gz = try compressData(data, format: .gzip)
        XCTAssertEqual(detectZipFormat(gz), .gzip)
        XCTAssertEqual(try parseBinaryText("\\x1f\\x8b"), [0x1F, 0x8B])
    }

    // MARK: - HTML Entities

    func testHtmlEntityEncodeDecodeAndSearch() {
        XCTAssertEqual(HtmlEntityCodec.encode("<p>A & B</p>"), "&lt;p&gt;A &amp; B&lt;/p&gt;")
        XCTAssertEqual(HtmlEntityCodec.decode("&lt;p&gt;A &amp; B&lt;/p&gt;"), "<p>A & B</p>")
        XCTAssertEqual(HtmlEntityCodec.decode("&#65;&#x42;&#x1F600;"), "AB\u{1F600}")
        XCTAssertEqual(HtmlEntityCodec.decode("&#0;"), "\u{FFFD}")
        let found = HtmlEntityCodec.searchEntities("euro")
        XCTAssertTrue(found.contains { $0.1 == "&euro;" })
        XCTAssertTrue(htmlEntityCategories.count == 35)
    }

    // MARK: - Number Base Converter

    func testNumberBaseConversionAndTwoComplement() {
        XCTAssertEqual(parseBig("FF", radix: 16)?.description, "255")
        XCTAssertEqual(formatRadix(BigInt(255), radix: 16, uppercase: true), "FF")
        XCTAssertEqual(formatRadix(BigInt(255), radix: 16, group: true, prefix: true), "0x_FF")
        let pattern = toWidth(BigInt(-1), bits: 32)
        XCTAssertEqual(pattern?.description, "4294967295")
        XCTAssertEqual(signedOf(pattern!, bits: 32).description, "-1")
        XCTAssertNil(toWidth(BigInt(128), bits: 8))
        XCTAssertEqual(byteOrder(BigInt(0x12345678), bits: 32, littleEndian: false), "12 34 56 78")
        XCTAssertEqual(byteOrder(BigInt(0x12345678), bits: 32, littleEndian: true), "78 56 34 12")
    }

    // MARK: - Image Base64 / EXIF

    func testImageBase64AndExifTransform() {
        XCTAssertEqual(detectImageMimeType([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]), "image/png")
        XCTAssertEqual(detectImageMimeType([0xFF, 0xD8, 0xFF, 0xE0]), "image/jpeg")
        XCTAssertEqual(imageBase64Body("data:image/png;base64,AAAA"), "AAAA")
        XCTAssertEqual(encodeImageBase64([1, 2, 3], mime: "image/png", addPrefix: true), "data:image/png;base64,AQID")
        let t6 = exifTransform(6) // 90° CW
        XCTAssertEqual(t6.degrees, 90)
        XCTAssertFalse(t6.mirror)
        let t2 = exifTransform(2) // mirrored
        XCTAssertTrue(t2.mirror)
    }
}
