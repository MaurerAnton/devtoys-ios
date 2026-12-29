// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class TextToolsTests: XCTestCase {

    // MARK: - Case Converter

    func testCaseConversionsAndDetection() {
        let conv = Dictionary(uniqueKeysWithValues: caseConversions().map { ($0.0, $0.1) })
        let input = "helloWorldTest"
        XCTAssertEqual(conv["camelCase"]?("hello world_test"), "helloWorldTest")
        XCTAssertEqual(conv["PascalCase"]?("hello world_test"), "HelloWorldTest")
        XCTAssertEqual(conv["snake_case"]?("helloWorldTest"), "hello_world_test")
        XCTAssertEqual(conv["kebab-case"]?("helloWorldTest"), "hello-world-test")
        XCTAssertEqual(conv["CONSTANT_CASE"]?("helloWorldTest"), "HELLO_WORLD_TEST")
        XCTAssertEqual(conv["Train-Case"]?("helloWorldTest"), "Hello-World-Test")
        XCTAssertEqual(conv["COBOL-CASE"]?("helloWorldTest"), "HELLO-WORLD-TEST")
        XCTAssertEqual(conv["dot.case"]?("helloWorldTest"), "hello.world.test")
        XCTAssertEqual(conv["path/case"]?("helloWorldTest"), "hello/world/test")
        XCTAssertEqual(conv["flatcase"]?("helloWorldTest"), "helloworldtest")
        XCTAssertEqual(conv["UPPERFLATCASE"]?("helloWorldTest"), "HELLOWORLDTEST")
        XCTAssertEqual(conv["Slug"]?("Caf\u{00E9} & Cr\u{00E8}me!"), "cafe-creme")
        XCTAssertEqual(asciiFold("Stra\u{00DF}e \u{00C6}sir \u{0152}uvre"), "Strasse AEsir oeuvre")
        XCTAssertEqual(conv["Swap case"]?("HeLLo!"), "hEllO!")
        XCTAssertEqual(conv["Alternating case"]?("abcde"), "aBcDe")

        XCTAssertEqual(detectCase("helloWorld"), "camelCase")
        XCTAssertEqual(detectCase("HelloWorld"), "PascalCase")
        XCTAssertEqual(detectCase("hello_world"), "snake_case")
        XCTAssertEqual(detectCase("HELLO_WORLD"), "CONSTANT_CASE")
        XCTAssertEqual(detectCase("hello-world"), "kebab-case")
        XCTAssertEqual(detectCase("HELLO!"), "Uppercase")
        XCTAssertEqual(detectCase("hello!"), "Lowercase")
        XCTAssertNil(detectCase("   \n  "))
    }

    // MARK: - Line Tools

    func testLineOperations() throws {
        XCTAssertEqual(try applyLineOperation(input: "banana\napple\ncherry\napple", operation: "Sort"), "apple\napple\nbanana\ncherry")
        XCTAssertEqual(try applyLineOperation(input: "banana\napple\ncherry", operation: "Sort Desc"), "cherry\nbanana\napple")
        XCTAssertEqual(try applyLineOperation(input: "file10\nfile2\nfile1", operation: "Natural"), "file1\nfile2\nfile10")
        XCTAssertEqual(try applyLineOperation(input: "b\nA\nc", operation: "Sort Ci"), "A\nb\nc")
        XCTAssertEqual(try applyLineOperation(input: "bbb\na\ncc", operation: "Sort Length"), "a\ncc\nbbb")
        XCTAssertEqual(try applyLineOperation(input: "a\nb\nc", operation: "Reverse"), "c\nb\na")
        XCTAssertEqual(try applyLineOperation(input: "a\nb\na\nc\nb\na", operation: "Dedupe"), "a\nb\nc")
        XCTAssertEqual(try applyLineOperation(input: "A\na\nb", operation: "Dedupe Ci"), "A\nb")
        XCTAssertEqual(try applyLineOperation(input: "a\nb\na\nc\nb\na", operation: "Duplicates"), "a\nb")
        XCTAssertEqual(try applyLineOperation(input: "a\nb\na\na\nb", operation: "Count Each"), "3 a\n2 b")
        XCTAssertEqual(try applyLineOperation(input: "foo\nbar\nbaz", operation: "Filter", options: LineOptions(pattern: "ba")), "bar\nbaz")
        XCTAssertEqual(try applyLineOperation(input: "foo\nbar\nbaz", operation: "Filter", options: LineOptions(pattern: "^ba", regex: true)), "bar\nbaz")
        XCTAssertEqual(try applyLineOperation(input: "foo\nbar\nbaz", operation: "Filter", options: LineOptions(pattern: "ba", invert: true)), "foo")
        XCTAssertEqual(try applyLineOperation(input: "a\nb\nc", operation: "Join", options: LineOptions(separator: ", ", quote: "\"")), "\"a\", \"b\", \"c\"")
        XCTAssertEqual(try applyLineOperation(input: "a, b; c", operation: "Split", options: LineOptions(delimiter: "[,;]\\s*", regex: true)), "a\nb\nc")
        XCTAssertEqual(try applyLineOperation(input: "a\n\n  \nb", operation: "Remove Blank"), "a\nb")
        XCTAssertEqual(try applyLineOperation(input: "  a  \n  b  ", operation: "Trim"), "a\nb")
        XCTAssertEqual(try applyLineOperation(input: "a  \nb\t ", operation: "Trim End"), "a\nb")
        XCTAssertEqual(try applyLineOperation(input: "x\ny\nz", operation: "Number"), "1. x\n2. y\n3. z")
        XCTAssertEqual(try applyLineOperation(input: "1. x\n2) y\n3| z", operation: "Unnumber"), "x\ny\nz")
        XCTAssertEqual(try applyLineOperation(input: "a\tb", operation: "Tabs To Spaces", options: LineOptions(tabWidth: 4)), "a   b")
        XCTAssertEqual(try applyLineOperation(input: "        x", operation: "Spaces To Tabs", options: LineOptions(tabWidth: 4)), "\t\tx")
        XCTAssertEqual(try applyLineOperation(input: "a\r\nb\rc", operation: "To LF"), "a\nb\nc")
        XCTAssertEqual(try applyLineOperation(input: "a\nb", operation: "To CRLF"), "a\r\nb")
        XCTAssertEqual(try applyLineOperation(input: "\u{FEFF}a\nb", operation: "Remove BOM"), "a\nb")

        XCTAssertEqual(countLines("a\nb\n"), 2)
        XCTAssertEqual(countLines("a\nb"), 2)
        XCTAssertEqual(describeLineEnding("a\r\nb"), "CRLF")
        XCTAssertEqual(describeLineEnding("a\nb\r\nc"), "Mixed line endings")
        XCTAssertEqual(outputTitle(computeLines(input: "a\nb\nc", operation: "Sort")), "Output, 3 lines")
    }

    // MARK: - Text Diff

    func testTextDiffAndUnifiedPatch() {
        let changes = diffLines(["a", "b", "c"], ["a", "x", "c"])
        XCTAssertEqual(changes, [LineChange(oldStart: 1, oldEnd: 2, newStart: 1, newEnd: 2)])

        let res = computeDiff("hello\nworld", "hello\nswift\nworld")
        XCTAssertEqual(res.summary, "+1 \u{2212}0 lines, 1 change")
        XCTAssertTrue(res.text.contains("+ swift"))

        let same = computeDiff("same", "same")
        XCTAssertEqual(same.text, "Texts are identical.")

        let (patch, patchChanges) = unifiedDiff("a\nb\nc", "a\nB\nc")
        XCTAssertEqual(patchChanges.count, 1)
        XCTAssertTrue(patch.hasPrefix("--- a/text\n+++ b/text\n@@"))
        XCTAssertTrue(patch.contains("-b\n+B\n"))

        let ignore = computeDiff("Hello\nWorld", "hello\nworld", options: DiffOptions(ignoreCase: true))
        XCTAssertEqual(ignore.text, "No differences with the current ignore options.")
    }

    // MARK: - List Compare

    func testListCompareSets() {
        let c = compareLists("Apple\nbanana\ncherry", "banana\nCHERRY\ndragonfruit", ignoreCase: true, trim: true, skipEmpty: true)
        XCTAssertEqual(c.both, ["banana", "cherry"])
        XCTAssertEqual(c.onlyA, ["Apple"])
        XCTAssertEqual(c.onlyB, ["dragonfruit"])
        XCTAssertEqual(c.union, ["Apple", "banana", "cherry", "dragonfruit"])
        XCTAssertEqual(c.eitherNotBoth, ["Apple", "dragonfruit"])
    }

    // MARK: - Find & Replace

    func testFindReplaceLiteralRegexAndErrors() {
        let lit = findAndReplace("cat dog cat", find: "cat", replace: "fox", options: ReplaceOptions())
        XCTAssertEqual(lit.text, "fox dog fox")
        XCTAssertEqual(lit.count, 2)
        XCTAssertEqual(lit.highlights.count, 2)

        let rx = findAndReplace("John Smith", find: "(\\w+) (\\w+)", replace: "$2, $1", options: ReplaceOptions(regex: true))
        XCTAssertEqual(rx.text, "Smith, John")
        XCTAssertEqual(rx.count, 1)

        let ww = findAndReplace("cat catalog cat", find: "cat", replace: "dog", options: ReplaceOptions(wholeWord: true))
        XCTAssertEqual(ww.text, "dog catalog dog")
        XCTAssertEqual(ww.count, 2)

        let bad = findAndReplace("test", find: "(unclosed", replace: "x", options: ReplaceOptions(regex: true))
        XCTAssertNotNil(bad.error)
    }

    // MARK: - String Escape

    func testStringEscapeAndUnescapeAllFormats() throws {
        let sample = "Say \"hi\"\n\tto caf\u{00E9} $x"
        XCTAssertEqual(escapeString("a'b", format: .sql), "a''b")
        XCTAssertEqual(try unescapeString("a''b", format: .sql), "a'b")
        XCTAssertEqual(escapeString("a'b", format: .shell), "'a'\\''b'")
        XCTAssertEqual(try unescapeString("'a'\\''b'", format: .shell), "a'b")
        XCTAssertEqual(escapeString("a\"b", format: .csv), "\"a\"\"b\"")
        XCTAssertEqual(try unescapeString("\"a\"\"b\"", format: .csv), "a\"b")
        XCTAssertEqual(escapeString("a.b*c", format: .regex), "a\\.b\\*c")
        XCTAssertEqual(try unescapeString("a\\.b\\*c", format: .regex), "a.b*c")
        XCTAssertEqual(escapeString("A\u{00E9}", format: .unicode), "A\\u00E9")
        XCTAssertEqual(try unescapeString("A\\u00E9", format: .unicode), "A\u{00E9}")
        XCTAssertEqual(escapeString("A\u{1F600}", format: .unicodeBraces), "A\\u{1F600}")
        XCTAssertEqual(try unescapeString("A\\u{1F600}", format: .unicodeBraces), "A\u{1F600}")
        XCTAssertEqual(escapeString("$x", format: .kotlin), "\\$x")
        XCTAssertEqual(try unescapeString("\\u0041\\t\\n", format: .json), "A\t\n")
        XCTAssertThrowsError(try unescapeString("\\", format: .json))
        XCTAssertThrowsError(try unescapeString("\\q", format: .json))
        let roundTrip = escapeString(sample, format: .java)
        XCTAssertEqual(try unescapeString(roundTrip, format: .java), sample)
    }

    // MARK: - Text Statistics

    func testTextStatsCounts() {
        let stats = computeTextStats("Hello world! This is DevToys.\nSecond line here.")
        XCTAssertEqual(stats.words, 8)
        XCTAssertEqual(stats.lines, 2)
        XCTAssertEqual(stats.nonBlankLines, 2)
        XCTAssertGreaterThan(stats.utf8Bytes, 0)
        XCTAssertEqual(stats.topWords.first?.word, "hello")
        XCTAssertEqual(stats.lineEndings, "LF")
        XCTAssertEqual(computeTextStats("caf\u{00E9}").latin1Bytes, 4)
        XCTAssertNil(computeTextStats("caf\u{00E9} \u{1F600}").latin1Bytes)
        XCTAssertTrue(statRows(stats).contains { $0.0 == "Characters (UTF-16 units)" })
    }

    // MARK: - Unicode Inspector

    func testUnicodeInspectorDetectsInvisibleMixedScriptsAndNormalizes() {
        let suspicious = "pay\u{200B}pal"
        let insp = inspectUnicode(suspicious)
        XCTAssertEqual(insp.codePoints.count, 8)
        XCTAssertEqual(insp.suspiciousCount, 1)
        XCTAssertEqual(removeInvisible(suspicious), "paypal")

        // Mixed Latin + Cyrillic a in one word
        let homoglyph = "p\u{0430}yp\u{0430}l"
        let insp2 = inspectUnicode(homoglyph)
        XCTAssertEqual(insp2.scripts.count, 2)
        XCTAssertFalse(insp2.mixedScripts.isEmpty)

        // Normalization rows NFC / NFD / NFKC / NFKD
        let norm = normalizationRows("caf\u{00E9}")
        XCTAssertEqual(norm.count, 4)
        XCTAssertEqual(norm[0].0, "NFC, 4 code points, same as input")
        XCTAssertEqual(norm[1].0, "NFD, 5 code points, differs from input")

        // ASCII table
        XCTAssertEqual(asciiName(0), "NUL")
        XCTAssertEqual(asciiName(32), "SP")
        XCTAssertEqual(asciiName(65), "A")
        XCTAssertEqual(asciiName(127), "DEL")
        XCTAssertTrue(asciiRow(65).contains("65  41   101  1000001  A"))

        let info = codePointInfo(0x1F600)
        XCTAssertEqual(info.hex, "U+1F600")
        XCTAssertEqual(info.utf8, "F0 9F 98 80")
        XCTAssertEqual(info.utf16, "D83D DE00")
    }
}
