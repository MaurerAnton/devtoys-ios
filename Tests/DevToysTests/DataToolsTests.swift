// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class DataToolsTests: XCTestCase {

    // MARK: - JSON Formatter / Logic

    func testJsonFormatMinifySortAndLenient() throws {
        let input = "{ \"b\": 1, \"a\": [true, null, \"hi\"] }"
        let pretty = try runJsonTool(input: input, mode: .format, indent: .two, sort: true, lenient: false)
        XCTAssertTrue(pretty.text.hasPrefix("{\n  \"a\": ["))
        XCTAssertTrue(pretty.text.contains("\"b\": 1"))
        let four = try runJsonTool(input: input, mode: .format, indent: .four, sort: false, lenient: false)
        XCTAssertTrue(four.text.contains("    \"b\""))
        let minified = try runJsonTool(input: input, mode: .format, indent: .minify, sort: false, lenient: false)
        XCTAssertFalse(minified.text.contains("\n"))
        let tabbed = try runJsonTool(input: input, mode: .format, indent: .tab, sort: false, lenient: false)
        XCTAssertTrue(tabbed.text.contains("\t"))

        // Escape / Unescape
        let escaped = try runJsonTool(input: "a\"b\nc", mode: .escape, indent: .two, sort: false, lenient: false)
        XCTAssertEqual(escaped.text, "a\\\"b\\nc")
        let unescaped = try runJsonTool(input: escaped.text, mode: .unescape, indent: .two, sort: false, lenient: false)
        XCTAssertEqual(unescaped.text, "a\"b\nc")

        // Lenient allows comments and trailing commas
        let lenient = jsonResult(input: "{\"x\": 1, /* comment */ }", mode: .format, indent: .two, sort: false, lenient: true)
        XCTAssertNil(lenient.error)
        XCTAssertTrue(lenient.text.contains("\"x\": 1"))

        // Strict rejects trailing comma
        let strict = jsonResult(input: "{\"x\": 1,}", mode: .format, indent: .two, sort: false, lenient: false)
        XCTAssertNotNil(strict.error)

        // Duplicate key notice
        let dup = jsonNotice(input: "{\"a\": 1, \"a\": 2}", lenient: false)
        XCTAssertNotNil(dup)
    }

    func testJsonDiffDetectsChangesAndArrayOrder() throws {
        let orig = "{\"a\":1,\"b\":[1,2],\"c\":\"hi\"}"
        let mod = "{\"a\":2,\"b\":[2,1],\"d\":true}"
        let res = try compareJson(original: orig, changed: mod, ignoreArrayOrder: false)
        XCTAssertFalse(res.lines.isEmpty)
        let resIgnore = try compareJson(original: orig, changed: mod, ignoreArrayOrder: true)
        XCTAssertFalse(resIgnore.lines.isEmpty)
        let same = try compareJson(original: orig, changed: "{\"c\":\"hi\",\"b\":[1,2],\"a\":1}", ignoreArrayOrder: false)
        XCTAssertTrue(same.lines.contains("No differences") || same.summary.contains("No differences") || same.lines.isEmpty)
    }

    // MARK: - SQL Formatter

    func testSqlFormatAndMinify() {
        let input = "select id, name from users u where u.active = 1 and u.age >= 18 order by name limit 10"
        let formatted = formatSql(input, indentWidth: 2, keywordCase: .upper)
        XCTAssertTrue(formatted.contains("SELECT"))
        XCTAssertTrue(formatted.contains("FROM"))
        XCTAssertTrue(formatted.contains("WHERE"))
        XCTAssertTrue(formatted.contains("ORDER BY"))
        XCTAssertTrue(formatted.contains("LIMIT"))
        let minified = minifySql(formatted, keywordCase: .lower)
        XCTAssertFalse(minified.contains("\n"))
        XCTAssertTrue(minified.hasPrefix("select"))
        XCTAssertTrue(hasUnterminatedSql("SELECT 'unclosed"))
        XCTAssertFalse(hasUnterminatedSql("SELECT 'ok' FROM t"))
    }

    // MARK: - XML Formatter & XPath

    func testXmlFormatMinifyAndXPath() {
        let xml = "<root><item id=\"1\">Alpha</item><item id=\"2\">Beta</item></root>"
        let formatted = formatXml(xml, indentUnit: "  ")
        XCTAssertTrue(formatted.contains("\n  <item id=\"1\">Alpha</item>"))
        let minified = formatXml(xml, indentUnit: nil)
        XCTAssertEqual(minified, xml)
        let xpath = evaluateXPath(xml, expression: "//item/@id")
        XCTAssertNotNil(xpath)
        XCTAssertNil(xpath?.error)
        XCTAssertTrue(xpath?.text.contains("1") == true)
        XCTAssertTrue(xpath?.text.contains("2") == true)
        let countRes = evaluateXPath(xml, expression: "count(//item)")
        XCTAssertEqual(countRes?.text, "2")
    }

    // MARK: - XML <-> JSON

    func testXmlJsonRoundTrip() {
        let xml = "<catalog><book id=\"1\"><title>DevToys</title></book></catalog>"
        let json = convertXmlJson(xml, toXml: false, rootName: "root")
        XCTAssertNil(json.error)
        XCTAssertTrue(json.text.contains("\"title\" : \"DevToys\"") || json.text.contains("\"title\":\"DevToys\""))
        let back = convertXmlJson(json.text, toXml: true, rootName: "root")
        XCTAssertNil(back.error)
        XCTAssertTrue(back.text.contains("<title>DevToys</title>"))
    }

    // MARK: - YAML <-> JSON

    func testYamlJsonConversion() {
        let yaml = "name: DevToys\ntools: 57\nlist:\n  - one\n  - two\n"
        let res = convertYamlToJson(yaml, indent: .two, sort: false)
        XCTAssertNil(res.error)
        XCTAssertTrue(res.text.contains("\"name\": \"DevToys\"") || res.text.contains("\"name\":\"DevToys\""))
        let back = convertJsonToYaml(res.text, indent: 2, sort: false, split: false)
        XCTAssertNil(back.error)
        XCTAssertTrue(back.text.contains("name: DevToys"))
    }

    // MARK: - CSV Viewer

    func testCsvParsingDetectionAndExports() throws {
        XCTAssertEqual(detectCsvDelimiter("a;b;c\n1;2;3\n"), ";")
        let rows = parseCsv("name,role\nAlice,\"Engineer, Sr\"\nBob,Designer\n")
        XCTAssertEqual(rows.count, 3)
        XCTAssertEqual(rows[1][1], "Engineer, Sr")
        let table = readCsvTable("a,b\n1,true\n2,false\n", delimiter: nil, hasHeader: true)
        XCTAssertEqual(table.rows.count, 3)
        XCTAssertNil(table.error)
        let json = csvToJson(table.rows, inferTypes: true)
        XCTAssertTrue(json.contains("\"a\": 1"))
        XCTAssertTrue(json.contains("true"))
        let md = toMarkdown(table.rows)
        XCTAssertTrue(md.contains("| a | b |"))
        let html = toHtmlTable(table.rows)
        XCTAssertTrue(html.contains("<table>"))
        let sql = toSqlInsert(table.rows, table: "items", emptyAsNull: true)
        XCTAssertTrue(sql.contains("INSERT INTO items"))
        let csvOut = toCsv(table.rows, delimiter: ",")
        XCTAssertTrue(csvOut.hasPrefix("a,b\n"))
    }
}
