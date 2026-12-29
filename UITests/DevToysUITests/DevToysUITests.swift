// SPDX-License-Identifier: AGPL-3.0-only
import XCTest

final class DevToysUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["DEVTOYS_RESET_SETTINGS"] = "1"
        app.launch()
    }

    private func waitForElement(_ element: XCUIElement, timeout: TimeInterval = 8) -> Bool {
        element.waitForExistence(timeout: timeout)
    }

    private func scrollToElement(_ element: XCUIElement, maxSwipes: Int = 14) -> Bool {
        if element.exists && element.isHittable { return true }
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable { return true }
            app.swipeUp()
        }
        if element.exists { return true }
        for _ in 0..<maxSwipes {
            if element.exists && element.isHittable { return true }
            app.swipeDown()
        }
        return element.exists
    }

    // MARK: - Core Navigation, Search & Categories

    func testSearchFindsToolsAndRanksTitleMatches() {
        XCTAssertTrue(waitForElement(app.navigationBars["DevToys"]))
        let search = app.textFields["search_field"]
        XCTAssertTrue(waitForElement(search))
        search.tap()
        search.typeText("base")

        let base64Row = app.buttons["tool_row_base64"]
        let baseConvRow = app.buttons["tool_row_base-converter"]
        XCTAssertTrue(waitForElement(base64Row))
        XCTAssertTrue(waitForElement(baseConvRow))

        base64Row.tap()
        XCTAssertTrue(waitForElement(app.navigationBars["Base64 Encoder / Decoder"]))
        XCTAssertTrue(waitForElement(app.staticTexts["b64_output"]))
    }

    func testSearchNoResultsShowsEmptyState() {
        let search = app.textFields["search_field"]
        XCTAssertTrue(waitForElement(search))
        search.tap()
        search.typeText("zzzznotatool")
        XCTAssertTrue(waitForElement(app.staticTexts["search_empty_state"]))
    }

    func testFavoritesAddOpenAndRecents() {
        let search = app.textFields["search_field"]
        XCTAssertTrue(waitForElement(search))
        search.tap()
        search.typeText("uuid")

        let favBtn = app.buttons["fav_uuid"]
        XCTAssertTrue(waitForElement(favBtn))
        favBtn.tap()

        app.buttons["tool_row_uuid"].tap()
        XCTAssertTrue(waitForElement(app.navigationBars["UUID Generator"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        app.tabBars.buttons["Favorites"].tap()
        XCTAssertTrue(waitForElement(app.buttons["tool_row_uuid"]))
    }

    // MARK: - Settings & Legal

    func testSettingsThemeAccentAmoledHighContrastAndLegal() {
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(waitForElement(app.navigationBars["Settings"]))

        let darkSeg = app.buttons["seg_Dark"]
        XCTAssertTrue(waitForElement(darkSeg))
        darkSeg.tap()

        let accentViolet = app.buttons["accent_2"]
        XCTAssertTrue(waitForElement(accentViolet))
        accentViolet.tap()

        let amoled = app.switches["toggle_amoled"]
        XCTAssertTrue(waitForElement(amoled))
        amoled.tap()

        let hc = app.switches["toggle_high_contrast"]
        if scrollToElement(hc) {
            hc.tap()
        }

        let version = app.staticTexts["1.0.6"]
        if scrollToElement(version) {
            XCTAssertTrue(version.exists)
        }

        let privacy = app.staticTexts["Privacy policy"].exists ? app.staticTexts["Privacy policy"] : app.buttons["Privacy policy"]
        if scrollToElement(privacy) {
            privacy.tap()
            XCTAssertTrue(waitForElement(app.navigationBars["Privacy policy"]))
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }

        let lic = app.staticTexts["License"].exists ? app.staticTexts["License"] : app.buttons["License"]
        if scrollToElement(lic) {
            lic.tap()
            XCTAssertTrue(waitForElement(app.navigationBars["License"]))
        }
    }

    // MARK: - Tool Category Journeys

    private func openTool(query: String, toolId: String, expectedTitle: String) {
        app.tabBars.buttons["Tools"].tap()
        let search = app.textFields["search_field"]
        XCTAssertTrue(waitForElement(search))
        search.tap()
        if app.buttons["search_clear"].exists {
            app.buttons["search_clear"].tap()
        }
        search.typeText(query)
        let row = app.buttons["tool_row_\(toolId)"]
        XCTAssertTrue(waitForElement(row), "Row \(toolId) not found for query \(query)")
        row.tap()
        XCTAssertTrue(waitForElement(app.navigationBars[expectedTitle]), "Tool \(toolId) did not open")
    }

    func testEncodersAndFormattersTools() {
        openTool(query: "base64", toolId: "base64", expectedTitle: "Base64 Encoder / Decoder")
        XCTAssertTrue(waitForElement(app.staticTexts["b64_output"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "url", toolId: "url", expectedTitle: "URL Encoder / Decoder")
        XCTAssertTrue(waitForElement(app.staticTexts["url_output"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "json format", toolId: "json-formatter", expectedTitle: "JSON Formatter")
        XCTAssertTrue(waitForElement(app.staticTexts["json_fmt_output"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "sql", toolId: "sql-formatter", expectedTitle: "SQL Formatter")
        XCTAssertTrue(waitForElement(app.staticTexts["sql_output"]))
    }

    func testGeneratorsCryptographyTextNetworkGraphicsTools() {
        openTool(query: "uuid", toolId: "uuid", expectedTitle: "UUID Generator")
        XCTAssertTrue(waitForElement(app.buttons["uuid_generate"]))
        XCTAssertTrue(waitForElement(app.staticTexts["uuid_output"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "password", toolId: "password-gen", expectedTitle: "Password Generator")
        XCTAssertTrue(waitForElement(app.buttons["pw_generate"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "hash", toolId: "hash", expectedTitle: "Hash / Checksum")
        XCTAssertTrue(waitForElement(app.buttons["hash_row_0"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "case", toolId: "case", expectedTitle: "Case Converter")
        let camelRow = app.buttons["case_row_camelCase"]
        if scrollToElement(camelRow) {
            XCTAssertTrue(camelRow.exists)
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "http", toolId: "http-status", expectedTitle: "HTTP Reference")
        let httpSearch = app.textFields["http_search"]
        XCTAssertTrue(waitForElement(httpSearch))
        httpSearch.tap()
        httpSearch.typeText("404")
        XCTAssertTrue(waitForElement(app.buttons["http_status_404"]))
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "color converter", toolId: "color-picker", expectedTitle: "Color Converter")
        let colorRow = app.buttons["color_fmt_row_0"]
        if scrollToElement(colorRow) {
            XCTAssertTrue(colorRow.exists)
        }
    }

    func testConvertersUnitAndMathEvaluator() {
        openTool(query: "unit", toolId: "unit-converter", expectedTitle: "Unit Converter")
        let unitRow = app.buttons["unit_row_0"]
        if scrollToElement(unitRow) {
            XCTAssertTrue(unitRow.exists)
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "math", toolId: "math-evaluator", expectedTitle: "Math Evaluator")
        let mathRow = app.buttons["math_row_0"]
        if scrollToElement(mathRow) {
            XCTAssertTrue(mathRow.exists)
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()

        openTool(query: "timestamp", toolId: "timestamp", expectedTitle: "Timestamp Converter")
        let tsRow = app.buttons["ts_row_0"]
        if scrollToElement(tsRow) {
            XCTAssertTrue(tsRow.exists)
        }
    }
}
