// SPDX-License-Identifier: AGPL-3.0-only
import XCTest
@testable import DevToysCore

final class CoreBaseTests: XCTestCase {

    // MARK: - Registry

    func testDefaultRegistryHasAll57UniqueTools() {
        let registry = DefaultToolRegistry.shared
        XCTAssertEqual(registry.tools.count, 57)
        let ids = Set(registry.tools.map { $0.descriptor.id })
        XCTAssertEqual(ids.count, 57)
        for tool in registry.tools {
            XCTAssertFalse(tool.descriptor.id.isEmpty)
            XCTAssertFalse(tool.descriptor.title.isEmpty)
            XCTAssertFalse(tool.descriptor.description.isEmpty)
            XCTAssertFalse(tool.descriptor.sfSymbol.isEmpty)
        }
        // All 8 categories populated
        let grouped = registry.groupedByCategory()
        XCTAssertEqual(grouped.count, 8)
        XCTAssertEqual(grouped.map { $0.0 }, ToolCategory.allCases.sorted())
    }

    // MARK: - FileCandidatesTest (ported)

    private struct StubTool: DevTool {
        let descriptor: ToolDescriptor
        init(_ id: String, accepts: Set<ShareKind>, fileTypes: [String] = []) {
            self.descriptor = ToolDescriptor(id: id, title: id, description: "", sfSymbol: "build", category: .text, keywords: [], accepts: accepts, fileTypes: Set(fileTypes))
        }
    }

    private let fileTools: [DevTool] = [
        StubTool("json", accepts: [.text], fileTypes: ["json"]),
        StubTool("xml", accepts: [.text], fileTypes: ["xml", "svg"]),
        StubTool("lines", accepts: [.text], fileTypes: ["txt"]),
        StubTool("gzip", accepts: [.file], fileTypes: ["gz"]),
        StubTool("hash", accepts: [.text, .file], fileTypes: ["*"]),
        StubTool("image", accepts: [.image]),
        StubTool("qr", accepts: [.text, .image]),
        StubTool("uuid", accepts: [])
    ]

    private func candidates(_ ext: String, _ type: String?) -> [String] {
        fileCandidates(tools: fileTools, fileExtension: ext, mimeType: type).map { $0.descriptor.id }
    }

    func testKnownExtensionDecidesWhateverTheType() {
        XCTAssertEqual(candidates("json", "application/octet-stream"), ["json"])
        XCTAssertEqual(candidates("gz", nil), ["gzip"])
    }

    func testUnknownExtensionOffersEveryTextTool() {
        let textTools = ["json", "xml", "lines", "hash", "qr"]
        XCTAssertEqual(candidates("ini", "text/plain"), textTools)
        XCTAssertEqual(candidates("py", "text/x-python"), textTools)
        XCTAssertEqual(candidates("", "application/octet-stream"), textTools)
        XCTAssertEqual(candidates("env", nil), textTools)
    }

    func testNonTextTypeOffersOnlyToolsForAnyFile() {
        XCTAssertEqual(candidates("bin", "application/gzip"), ["hash"])
    }

    func testSvgGoesToMarkupAndImageToolsButNotScanner() {
        XCTAssertEqual(candidates("svg", svgMimeType), ["xml", "image"])
        XCTAssertEqual(candidates("", svgMimeType), ["xml", "image"])
    }

    // MARK: - SearchRankTest (ported)

    private func rank(_ title: String, _ desc: String = "", _ keywords: [String] = [], _ query: String) -> Int? {
        searchRank(title: title, description: desc, keywords: keywords, query: query)
    }

    private func search(_ items: [(String, String, [String])], _ query: String) -> [String] {
        items.compactMap { item in
            rank(item.0, item.1, item.2, query).map { (item.0, $0) }
        }.sorted { $0.1 < $1.1 }.map { $0.0 }
    }

    func testTitleMatchesRankAboveDescriptionAndKeywords() {
        let tools = [
            ("MAC Address Lookup", "Find the vendor of a MAC address", []),
            ("Find & Replace", "", [])
        ]
        XCTAssertEqual(search(tools, "Find"), ["Find & Replace", "MAC Address Lookup"])

        let escape = [
            ("JSON Formatter", "", ["escape"]),
            ("HTML Entity Encoder", "Escape HTML", []),
            ("String Escape", "", [])
        ]
        XCTAssertEqual(search(escape, "escape").first, "String Escape")
    }

    func testPrefixBeatsWordStartBeatsSubstring() {
        let tools = [
            ("Rot13 Cipher", "", []),
            ("Base Converter", "", []),
            ("Number Base Converter", "", []),
            ("Database", "", [])
        ]
        XCTAssertEqual(search(tools, "base"), ["Base Converter", "Number Base Converter", "Database"])
    }

    func testEveryWordMustMatchSomewhere() {
        XCTAssertEqual(rank("IP Address Converter", "Convert IPv4 addresses", [], "ip conv"), 1)
        XCTAssertEqual(rank("IP Address Converter", "Convert IPv4 addresses", [], "  IP   conv "), 1)
        XCTAssertEqual(rank("IP Address Converter", "Convert IPv4 addresses", [], "ipv4"), 3)
        XCTAssertNil(rank("IP Address Converter", "Convert IPv4 addresses", [], "ip zzz"))
        XCTAssertNil(rank("IP Address Converter", "Convert IPv4 addresses", [], "   "))
    }

    func testWordStartIgnoresPunctuationAndRegexCharacters() {
        XCTAssertEqual(rank("ROT13 / Classic Ciphers", "", [], "classic"), 1)
        XCTAssertEqual(rank("XML \u{2194} JSON", "", [], "json"), 1)
        XCTAssertEqual(rank("Find & Replace", "", [], "& r"), 2)
        XCTAssertNil(rank("Regex Tester", "", [], "("))
    }

    // MARK: - AccentContrastTest (ported)

    private func hueDegrees(_ c: RGBAColor) -> Double {
        let r = Double(c.red) / 255.0
        let g = Double(c.green) / 255.0
        let b = Double(c.blue) / 255.0
        let mx = max(r, g, b)
        let mn = min(r, g, b)
        let d = mx - mn
        if d == 0 { return 0 }
        let sector: Double
        if mx == r { sector = (g - b) / d }
        else if mx == g { sector = 2.0 + (b - r) / d }
        else { sector = 4.0 + (r - g) / d }
        let h = sector * 60.0
        return h < 0 ? h + 360.0 : h
    }

    func testContrastFormulaMatchesPublishedValues() {
        XCTAssertEqual(contrastRatio(RGBAColor(rgbHex: 0x000000), RGBAColor(rgbHex: 0xFFFFFF)), 21.0, accuracy: 0.001)
        XCTAssertEqual(contrastRatio(RGBAColor(rgbHex: 0x767676), RGBAColor(rgbHex: 0xFFFFFF)), 4.54, accuracy: 0.02)
    }

    func testEveryAccentPresetIsReadableAndKeepsHue() {
        for dark in [false, true] {
            for amoled in [false, true] {
                for hc in [false, true] {
                    for preset in accentPresets {
                        let s = computeColorScheme(accentIndex: preset.id, dark: dark, amoled: amoled, highContrast: hc)
                        let needed = hc ? 7.0 : 4.5
                        XCTAssertGreaterThanOrEqual(contrastRatio(s.primary, s.background), needed - 0.05, "Preset \(preset.name) on background")
                        XCTAssertGreaterThanOrEqual(contrastRatio(s.primary, s.surfaceHigh), needed - 0.05, "Preset \(preset.name) on raised surface")
                        XCTAssertGreaterThanOrEqual(contrastRatio(s.primary, s.slab), needed - 0.05, "Preset \(preset.name) on slab")
                        XCTAssertGreaterThanOrEqual(contrastRatio(s.onPrimary, s.primary), needed - 0.05, "Preset \(preset.name) onPrimary")
                        XCTAssertGreaterThanOrEqual(contrastRatio(s.onPrimaryContainer, s.primaryContainer), needed - 0.05, "Preset \(preset.name) container")
                        if let hex = preset.rgbHex {
                            let base = RGBAColor(rgbHex: hex)
                            let dh = abs(hueDegrees(base) - hueDegrees(s.primary))
                            let minDh = min(dh, 360.0 - dh)
                            XCTAssertLessThanOrEqual(minDh, 15.0, "Preset \(preset.name) hue drifted")
                        }
                    }
                }
            }
        }
    }

    func testAmoledDarkUsesPureBlack() {
        let s = computeColorScheme(accentIndex: 1, dark: true, amoled: true, highContrast: false)
        XCTAssertEqual(s.background, RGBAColor(rgbHex: 0x000000))
        XCTAssertEqual(s.surface, RGBAColor(rgbHex: 0x000000))
    }

    // MARK: - LongTextStore (ported)

    func testLongTextStorePersistenceAndCleanup() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("devtoys-longtext-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let store = LongTextStore()
        let long = String(repeating: "abc \u{1F600} line\n", count: 3000)
        let id = store.put(long, dir: tmp)
        XCTAssertEqual(store.get(id, dir: tmp), long)
        XCTAssertTrue(store.holds(id, dir: tmp))
        // Wait for async write
        Thread.sleep(forTimeInterval: 0.2)
        let fileURL = tmp.appendingPathComponent(id)
        XCTAssertTrue(FileManager.default.fileExists(atPath: fileURL.path))

        // Survives new store (simulated process restart)
        let freshStore = LongTextStore()
        XCTAssertEqual(freshStore.get(id, dir: tmp), long)

        // Secret text with dir=nil never written to disk
        let secretStore = LongTextStore()
        let secId = secretStore.put(String(repeating: "s", count: 30_000), dir: nil)
        XCTAssertEqual(secretStore.get(secId, dir: nil)?.count, 30_000)
        XCTAssertNil(LongTextStore().get(secId, dir: nil))

        store.remove(id)
        XCTAssertNil(store.get(id, dir: nil))
    }

    func testPreviewOfTruncatesAtLimit() {
        XCTAssertEqual(previewOf("hello"), "hello")
        let big = String(repeating: "a", count: maxShownChars + 100)
        XCTAssertEqual(previewOf(big).count, maxShownChars)
    }

    // MARK: - SharedDelivery (ported)

    func testSharedDeliveryIsTakenOnlyOncePerHandler() {
        let delivery = SharedDelivery(content: .text("hello"))
        XCTAssertTrue(delivery.take(handler: 1))
        XCTAssertFalse(delivery.take(handler: 1))
        XCTAssertTrue(delivery.take(handler: 2))
    }

    // MARK: - SettingsRepository

    func testSettingsRepositoryPersistsAndCapsRecents() {
        let suite = "devtoys.settings.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let repo = SettingsRepository(defaults: defaults)
        repo.themeMode = 2
        repo.accentColor = 6
        repo.amoledMode = true
        repo.highContrast = true
        repo.toggleFavorite("base64")
        for i in 0..<10 { repo.addRecent("tool-\(i)") }
        XCTAssertEqual(repo.recentTools.count, SettingsRepository.maxRecents)
        XCTAssertEqual(repo.recentTools.first, "tool-9")
        XCTAssertTrue(repo.favoriteTools.contains("base64"))

        let reloaded = SettingsRepository(defaults: defaults)
        XCTAssertEqual(reloaded.themeMode, 2)
        XCTAssertEqual(reloaded.accentColor, 6)
        XCTAssertTrue(reloaded.amoledMode)
        XCTAssertTrue(reloaded.highContrast)
        XCTAssertEqual(reloaded.recentTools, repo.recentTools)

        reloaded.resetAll()
        XCTAssertEqual(reloaded.themeMode, 0)
        XCTAssertTrue(reloaded.favoriteTools.isEmpty)
    }
}
