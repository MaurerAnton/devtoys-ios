// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import Combine

public final class SettingsRepository: ObservableObject {
    private let defaults: UserDefaults
    private let queue = DispatchQueue(label: "com.maureranton.devtoys.settings")

    @Published public var themeMode: Int {
        didSet { defaults.set(themeMode, forKey: Keys.themeMode) }
    }
    @Published public var accentColor: Int {
        didSet { defaults.set(accentColor, forKey: Keys.accentColor) }
    }
    @Published public var amoledMode: Bool {
        didSet { defaults.set(amoledMode, forKey: Keys.amoledMode) }
    }
    @Published public var highContrast: Bool {
        didSet { defaults.set(highContrast, forKey: Keys.highContrast) }
    }
    @Published public var hideStatusBar: Bool {
        didSet { defaults.set(hideStatusBar, forKey: Keys.hideStatusBar) }
    }
    @Published public var favoriteTools: Set<String> {
        didSet { defaults.set(Array(favoriteTools), forKey: Keys.favorites) }
    }
    @Published public var recentTools: [String] {
        didSet { defaults.set(recentTools, forKey: Keys.recents) }
    }

    public static let maxRecents = 6

    private enum Keys {
        static let themeMode = "theme_mode"
        static let accentColor = "accent_color"
        static let amoledMode = "amoled_mode"
        static let highContrast = "high_contrast"
        static let hideStatusBar = "hide_status_bar"
        static let favorites = "favorites"
        static let recents = "recent_tools"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.themeMode = defaults.object(forKey: Keys.themeMode) as? Int ?? 0
        self.accentColor = defaults.object(forKey: Keys.accentColor) as? Int ?? 0
        self.amoledMode = defaults.bool(forKey: Keys.amoledMode)
        self.highContrast = defaults.bool(forKey: Keys.highContrast)
        self.hideStatusBar = defaults.bool(forKey: Keys.hideStatusBar)
        let favs = defaults.stringArray(forKey: Keys.favorites) ?? []
        self.favoriteTools = Set(favs)
        let recs = defaults.stringArray(forKey: Keys.recents) ?? []
        self.recentTools = Array(recs.prefix(SettingsRepository.maxRecents))
    }

    public func toggleFavorite(_ toolId: String) {
        if favoriteTools.contains(toolId) {
            favoriteTools.remove(toolId)
        } else {
            favoriteTools.insert(toolId)
        }
    }

    public func addRecent(_ toolId: String) {
        var list = recentTools.filter { $0 != toolId }
        list.insert(toolId, at: 0)
        recentTools = Array(list.prefix(SettingsRepository.maxRecents))
    }

    public func resetAll() {
        themeMode = 0
        accentColor = 0
        amoledMode = false
        highContrast = false
        hideStatusBar = false
        favoriteTools = []
        recentTools = []
    }
}
