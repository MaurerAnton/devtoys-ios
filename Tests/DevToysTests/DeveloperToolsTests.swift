// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class DeveloperToolsTests: XCTestCase {

    // MARK: - Timestamp / DateMath

    func testTimestampParseAndFormats() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let pSec = parseTimestamp("1700000000", timeZone: tz)
        XCTAssertNotNil(pSec)
        XCTAssertEqual(pSec?.instant.timeIntervalSince1970 ?? 0, 1_700_000_000.0, accuracy: 0.001)
        let pMs = parseTimestamp("1700000000000", timeZone: tz)
        XCTAssertEqual(pMs?.instant.timeIntervalSince1970 ?? 0, 1_700_000_000.0, accuracy: 0.001)
        let pIso = parseTimestamp("2023-11-14T22:13:20Z", timeZone: tz)
        XCTAssertEqual(pIso?.instant.timeIntervalSince1970 ?? 0, 1_700_000_000.0, accuracy: 0.001)

        let rows = timestampRows(Date(timeIntervalSince1970: 1_700_000_000), timeZone: tz, allEpochs: false)
        XCTAssertTrue(rows.contains { $0.1 == "1700000000" })

        let dur = parseIsoDurationCalendar("P1DT2H30M")
        XCTAssertEqual(dur?.days, 1)
        XCTAssertEqual(dur?.hours, 2)
        XCTAssertEqual(dur?.minutes, 30)
        let added = addIsoDuration(Date(timeIntervalSince1970: 0), timeZone: tz, duration: (0, 0, 1, 0, 0, 0))
        XCTAssertEqual(added.timeIntervalSince1970, 86400, accuracy: 0.1)

        // Business days Mon 2026-01-05 to Mon 2026-01-12 = 5 weekdays
        let mon1 = parseTimestamp("2026-01-05T00:00:00Z", timeZone: tz)!.instant
        let mon2 = parseTimestamp("2026-01-12T00:00:00Z", timeZone: tz)!.instant
        XCTAssertEqual(businessDays(from: mon1, to: mon2, timeZone: tz), 5)
    }

    // MARK: - Cron

    func testCronParsingNextRunsSnippetsAndDescription() throws {
        let tz = TimeZone(secondsFromGMT: 0)!
        let now = parseTimestamp("2026-01-05T10:00:00Z", timeZone: tz)!.instant // Monday 10:00
        let runs = try cronRuns(dialect: .unix, expr: "*/15 9-17 * * 1-5", now: now, timeZone: tz, count: 5)
        XCTAssertEqual(runs.next.count, 5)
        XCTAssertEqual(runs.previous.count, 5)

        // 06:00 next day from 10:00 Mon -> 06:00 Tue
        let runs2 = try cronRuns(dialect: .unix, expr: "0 6 * * *", now: now, timeZone: tz, count: 1)
        XCTAssertEqual(runs2.next.first.map { parseTimestamp("2026-01-06T06:00:00Z", timeZone: tz)!.instant.timeIntervalSince1970 }, parseTimestamp("2026-01-06T06:00:00Z", timeZone: tz)!.instant.timeIntervalSince1970)

        XCTAssertNil(cronRangeError(.unix, expr: "*/15 9-17 * * 1-5"))
        XCTAssertNotNil(cronRangeError(.unix, expr: "99 * * * *"))

        let snippet = try cronSnippet(target: .crontab, dialect: .unix, expr: "0 6 * * *", zoneId: "UTC")
        XCTAssertTrue(snippet.contains("0 6 * * *"))
        let desc = describeCronEnglish(dialect: .unix, expr: "0 6 * * *")
        XCTAssertFalse(desc.isEmpty)
        XCTAssertNotNil(cronBuilderFields(dialect: .unix, expr: "*/15 * * * *"))
    }

    // MARK: - IP / CIDR

    func testIpParsingFormattingAndCidrCalculations() throws {
        let ip = parseIp("192.168.1.10")!
        XCTAssertEqual(formatIpv4(ip.value.toInt()), "192.168.1.10")
        XCTAssertEqual(classifyIp(ip), "Private (RFC 1918)")
        XCTAssertEqual(ptrName(ip), "10.1.168.192.in-addr.arpa")

        let v6 = parseIp("2001:0db8:0000:0000:0000:0000:0000:0001")!
        XCTAssertTrue(v6.v6)
        XCTAssertEqual(formatIp(v6), "2001:db8::1")
        XCTAssertEqual(expandIpv6(v6.value), "2001:0db8:0000:0000:0000:0000:0000:0001")

        let cidr = try parseCidr("192.168.1.0/24")
        XCTAssertEqual(firstHost(cidr).description, "192.168.1.1")
        XCTAssertEqual(lastHost(cidr).description, "192.168.1.254")
        XCTAssertEqual(usableHosts(cidr).description, "254")
        XCTAssertEqual(reverseZone(cidr), "1.168.192.in-addr.arpa")

        let split = try splitByPrefix(cidr, newPrefix: 26, limit: 16)
        XCTAssertEqual(split.total.description, "4")
        XCTAssertEqual(split.subnets.count, 4)

        let merged = try mergeCidrs([try parseCidr("192.168.0.0/25"), try parseCidr("192.168.0.128/25")])
        XCTAssertEqual(merged.map { $0.description }, ["192.168.0.0/24"])
    }

    // MARK: - Semver

    func testSemverCompareRangeAndSort() throws {
        let a = parseSemver("1.2.3-alpha.1+build")!
        XCTAssertEqual(a.major, 1)
        XCTAssertEqual(a.minor, 2)
        XCTAssertEqual(a.patch, 3)
        XCTAssertEqual(a.pre, ["alpha", "1"])

        let v1 = parseSemver("1.2.3")!
        let v2 = parseSemver("2.0.0")!
        let exp = explainCompare(v1, v2)
        XCTAssertFalse(exp.headline.isEmpty)
        XCTAssertLessThan(v1, v2)

        let range = try parseRange("^1.2.0 || >=2.0.0")
        XCTAssertEqual(try parseRange("^1.2.0").count, 1)
        let check = checkRange("1.0.0\n1.2.3\n1.9.9\n2.0.0\n0.1.0", range: range, maxRows: 20)
        XCTAssertEqual(check.best?.description, "1.9.9")

        let sorted = sortVersions(["1.10.0", "1.2.0", "bad", "2.0.0"], descending: false)
        XCTAssertEqual(sorted.valid.map { $0.description }, ["1.2.0", "1.10.0", "2.0.0"])
        XCTAssertEqual(sorted.invalid, ["bad"])
    }

    // MARK: - Chmod

    func testChmodOctalSymbolicAndExpressions() {
        XCTAssertEqual(octalMode(0o755), "755")
        XCTAssertEqual(chmodSymbolic(0o755), "-rwxr-xr-x")
        XCTAssertEqual(parseSymbolic("rwxr-xr-x"), 0o755)
        XCTAssertEqual(parseChmodLiteral("755")?.mode, 0o755)
        XCTAssertEqual(parseChmodLiteral("-rwxr-xr-x")?.mode, 0o755)
        XCTAssertEqual(applyChmodExpression("u+x,g-w,o=r", start: 0o644), 0o744)
        XCTAssertEqual(octalMode(0o4755), "4755")
        XCTAssertTrue(chmodSymbolic(0o4755).contains("s"))
    }

    // MARK: - MAC Address

    func testMacAddressParsingVendorAndEui64() {
        let input = macsFromInput("00:1A:2B:3C:4D:5E and 021A:2BFF:FE3C:4D5E")
        XCTAssertEqual(input.macs.count, 2)
        XCTAssertEqual(macKind(input.macs[0]), "Unicast, globally unique (OUI)")
        XCTAssertEqual(macKind(input.macs[1]), "Unicast, locally administered")

        let vendors = ["001A2B": "Test Corp", "021A2B": "Local Vendor"]
        XCTAssertTrue(isOuiListing(Dictionary(uniqueKeysWithValues: (0..<1200).map { (String(format: "%06X", $0), "V\($0)") })))
        XCTAssertEqual(vendorName(input.macs[0], vendors: vendors), "Test Corp")
        XCTAssertEqual(formatMac(input.macs[0], separator: "-"), "00-1A-2B-3C-4D-5E")
        let eui = macToEui64(input.macs[0])
        XCTAssertEqual(eui.count, 8)
        XCTAssertEqual(eui[0], 0x02)
        XCTAssertEqual(eui[3], 0xFF)
        XCTAssertEqual(eui[4], 0xFE)
    }

    // MARK: - Color Math

    func testColorParsingFormatsContrastAndPalette() {
        let c = parseColor("#2F7DE1")!
        XCTAssertEqual(redOf(c), 0x2F)
        XCTAssertEqual(greenOf(c), 0x7D)
        XCTAssertEqual(blueOf(c), 0xE1)
        XCTAssertEqual(alphaOf(c), 255)
        XCTAssertNotNil(parseColor("rgb(47, 125, 225)"))
        XCTAssertNotNil(parseColor("hsl(215, 75%, 53%)"))
        XCTAssertNotNil(parseColor("rebeccapurple"))

        let formats = colorFormats(c)
        XCTAssertTrue(formats.contains { $0.0 == "Hex" && $0.1 == "#2F7DE1" })
        XCTAssertTrue(formats.contains { $0.0 == "OKLCH" })
        XCTAssertTrue(formats.contains { $0.0 == "SwiftUI" })

        XCTAssertEqual(contrastRatio(0xFF000000, 0xFFFFFFFF), 21.0, accuracy: 0.001)
        XCTAssertEqual(ratioText(4.54), "4.54:1")
        let readable = suggestReadable(0xFF777777, 0xFFFFFFFF, target: 4.5)
        XCTAssertNotNil(readable)
        XCTAssertGreaterThanOrEqual(contrastRatio(readable!, 0xFFFFFFFF), 4.5)

        let scale = tintScale(c)
        XCTAssertEqual(scale.count, 11)
        XCTAssertEqual(scale.map { $0.0 }, scaleSteps)
        for fmt in ScaleFormat.allCases {
            let exported = exportScale(scale, format: fmt, name: "primary")
            XCTAssertFalse(exported.isEmpty)
            XCTAssertTrue(exported.contains("500"))
        }
        let vision = ColorVision.deuteranopia.simulate(c)
        XCTAssertNotEqual(vision, c)
        let named = nearestNamedColor(0xFFFF0000)
        XCTAssertEqual(named, "red")
    }

    // MARK: - JSON to Types

    func testJsonToTypesMultipleLanguages() {
        let json = "{\"id\":1,\"name\":\"DevToys\",\"tags\":[\"ios\",\"swift\"],\"active\":true,\"note\":null}"
        let swift = convertJsonToTypes(json, lang: .swift, opts: TypeOptions())
        XCTAssertNil(swift.error)
        XCTAssertTrue(swift.code.contains("struct Root"))
        XCTAssertTrue(swift.code.contains("let tags: [String]"))

        let ts = convertJsonToTypes(json, lang: .typescript, opts: TypeOptions())
        XCTAssertNil(ts.error)
        XCTAssertTrue(ts.code.contains("interface Root"))
        XCTAssertTrue(ts.code.contains("id: number"))

        let go = convertJsonToTypes(json, lang: .go, opts: TypeOptions())
        XCTAssertNil(go.error)
        XCTAssertTrue(go.code.contains("package"))

        let py = convertJsonToTypes(json, lang: .python, opts: TypeOptions())
        XCTAssertNil(py.error)
        XCTAssertTrue(py.code.contains("class Root"))

        let invalid = convertJsonToTypes("{bad}", lang: .swift, opts: TypeOptions())
        XCTAssertNotNil(invalid.error)
    }

    // MARK: - Regex Engine

    func testRegexMatchReplaceSplitAndCode() throws {
        let run = runRegex(mode: .match, pattern: "\\b\\w+@\\w+\\.\\w+\\b", input: "a@b.com and c@d.org", flags: [])
        XCTAssertFalse(run.isError)
        XCTAssertEqual(run.hits.count, 2)
        XCTAssertEqual(run.hits[0].value, "a@b.com")

        let repl = runRegex(mode: .replace, pattern: "(\\w+)@(\\w+)\\.com", input: "alice@example.com", flags: [], replacement: "$2 at $1")
        XCTAssertEqual(repl.text, "example at alice")

        let split = runRegex(mode: .split, pattern: "[,;]+", input: "a, b; c", flags: [])
        XCTAssertEqual(split.hits.count, 3)

        let bad = runRegex(mode: .match, pattern: "(unclosed", input: "test", flags: [])
        XCTAssertTrue(bad.isError)

        for lang in regexCodeLanguages {
            let snippet = regexAsCode("\\d+", flags: [.ignoreCase], language: lang)
            XCTAssertFalse(snippet.isEmpty)
        }
    }

    // MARK: - Markdown

    func testMarkdownToHTMLAndFormatting() {
        let md = "# Title\n\n**Bold** and *italic* and ~~strike~~ and `code`\n\n- one\n- two\n\n| A | B |\n|---|---|\n| 1 | 2 |\n\n[link](https://example.com)\n\n> quote\n"
        let html = markdownToHtml(md, standalone: false)
        XCTAssertTrue(html.contains("<h1>Title</h1>"))
        XCTAssertTrue(html.contains("<strong>Bold</strong>"))
        XCTAssertTrue(html.contains("<em>italic</em>"))
        XCTAssertTrue(html.contains("<del>strike</del>"))
        XCTAssertTrue(html.contains("<code>code</code>"))
        XCTAssertTrue(html.contains("<li>one</li>"))
        XCTAssertTrue(html.contains("<table>"))
        XCTAssertTrue(html.contains("<a href=\"https://example.com\">link</a>"))
        XCTAssertTrue(html.contains("<blockquote>"))

        let standalone = markdownToHtml("# Hi", standalone: true)
        XCTAssertTrue(standalone.contains("<!DOCTYPE html>"))

        let edit = TextEdit(text: "hello", start: 0, end: 5)
        let bold = wrapSelection(edit, before: "**", after: "**", placeholder: "bold")
        XCTAssertEqual(bold.text, "**hello**")
    }
}
