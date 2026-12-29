// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UIKit
import SwiftUI
import Combine
import DevToysCore

@MainActor
public final class AppState: ObservableObject {
    public let registry: ToolRegistry
    public let settings: SettingsRepository
    public let longTextStore: LongTextStore

    @Published public var selectedTab: Int = 0
    @Published public var activeToolId: String? = nil
    @Published public var pendingShared: SharedContent? = nil
    @Published public var pendingSharedDelivery: SharedDelivery? = nil
    @Published public var searchQuery: String = ""
    @Published public var toastMessage: String? = nil

    private var toastTask: Task<Void, Never>? = nil

    public init(
        registry: ToolRegistry = DefaultToolRegistry.shared,
        settings: SettingsRepository = SettingsRepository(),
        longTextStore: LongTextStore = LongTextStore()
    ) {
        self.registry = registry
        self.settings = settings
        self.longTextStore = longTextStore

        if let args = ProcessInfo.processInfo.environment["DEVTOYS_INITIAL_TOOL"],
           !args.isEmpty {
            self.activeToolId = args
        }
        if let resetFlag = ProcessInfo.processInfo.environment["DEVTOYS_RESET_SETTINGS"],
           resetFlag == "1" {
            self.settings.resetAll()
        }
    }

    public var colorScheme: DevToysColorScheme {
        let dark: Bool
        switch settings.themeMode {
        case 1: dark = false
        case 2: dark = true
        default:
            let style = UITraitCollection.current.userInterfaceStyle
            dark = (style == .dark)
        }
        return computeColorScheme(
            accentIndex: settings.accentColor,
            dark: dark,
            amoled: settings.amoledMode,
            highContrast: settings.highContrast
        )
    }

    public func openTool(_ id: String) {
        guard registry.toolById(id) != nil else { return }
        settings.addRecent(id)
        activeToolId = id
    }

    public func closeActiveTool() {
        activeToolId = nil
    }

    public func deliverShared(_ content: SharedContent) {
        pendingShared = content
        pendingSharedDelivery = SharedDelivery(content: content)
        let candidates = shareCandidates(tools: registry.tools, shared: content)
        if candidates.count == 1, let only = candidates.first {
            openTool(only.descriptor.id)
        } else if !candidates.isEmpty {
            selectedTab = 0
        }
    }

    public func consumeShared() -> SharedContent? {
        defer {
            pendingShared = nil
            pendingSharedDelivery = nil
        }
        return pendingShared
    }

    public func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 1_800_000_000)
            if !Task.isCancelled {
                await MainActor.run {
                    if self?.toastMessage == message {
                        self?.toastMessage = nil
                    }
                }
            }
        }
    }
}
