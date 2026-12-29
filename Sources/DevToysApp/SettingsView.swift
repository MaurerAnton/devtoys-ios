// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct SettingsView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme

    private let themeLabels = ["System", "Light", "Dark"]

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                // Appearance
                Text("Appearance")
                    .font(.headline)
                    .foregroundColor(scheme.inkColor)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Theme")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                    SegmentedSelector([0, 1, 2], selection: $appState.settings.themeMode) { idx in
                        themeLabels[min(max(idx, 0), 2)]
                    }

                    Text("Accent color")
                        .font(.caption.weight(.semibold))
                        .foregroundColor(scheme.variantColor)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                        ForEach(accentPresets) { preset in
                            let selected = appState.settings.accentColor == preset.id
                            let swatchColor: Color
                            if let hex = preset.rgbHex {
                                swatchColor = RGBAColor(rgbHex: hex).color
                            } else {
                                swatchColor = scheme.dark ? RGBAColor(rgbHex: 0x9BC2FF).color : RGBAColor(rgbHex: 0x2F7DE1).color
                            }
                            Button {
                                appState.settings.accentColor = preset.id
                            } label: {
                                VStack(spacing: 4) {
                                    ZStack {
                                        Circle()
                                            .fill(swatchColor)
                                            .frame(width: 34, height: 34)
                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.caption.bold())
                                                .foregroundColor(.white)
                                        }
                                    }
                                    .overlay(
                                        Circle()
                                            .stroke(selected ? scheme.inkColor : Color.clear, lineWidth: 2)
                                    )
                                    Text(preset.name)
                                        .font(.caption2)
                                        .foregroundColor(scheme.variantColor)
                                        .lineLimit(1)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("accent_\(preset.id)")
                        }
                    }
                }
                .padding(14)
                .background(scheme.slabColor)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(spacing: 0) {
                    Toggle("AMOLED black", isOn: $appState.settings.amoledMode)
                        .tint(scheme.accentColor)
                        .padding(.vertical, 10)
                        .accessibilityIdentifier("toggle_amoled")
                    Divider().background(scheme.outlineVariantColor)
                    Toggle("High contrast", isOn: $appState.settings.highContrast)
                        .tint(scheme.accentColor)
                        .padding(.vertical, 10)
                        .accessibilityIdentifier("toggle_high_contrast")
                    Divider().background(scheme.outlineVariantColor)
                    Toggle("Hide status bar", isOn: $appState.settings.hideStatusBar)
                        .tint(scheme.accentColor)
                        .padding(.vertical, 10)
                        .accessibilityIdentifier("toggle_hide_statusbar")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .foregroundColor(scheme.inkColor)
                .background(scheme.slabColor)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // About
                Text("About")
                    .font(.headline)
                    .foregroundColor(scheme.inkColor)
                    .padding(.top, 4)

                VStack(spacing: 0) {
                    Link(destination: URL(string: "\(LegalTexts.iosIssuesURL)/issues/new/choose")!) {
                        SettingsRowLabel(title: "Report bug", icon: "exclamationmark.bubble")
                    }
                    Divider().background(scheme.outlineVariantColor)
                    Link(destination: URL(string: LegalTexts.iosRepoURL)!) {
                        SettingsRowLabel(title: "Source code", icon: "chevron.left.forwardslash.chevron.right")
                    }
                    Divider().background(scheme.outlineVariantColor)
                    NavigationLink {
                        LicensesView()
                    } label: {
                        SettingsRowLabel(title: "Open source licenses", icon: "doc.text")
                    }
                    Divider().background(scheme.outlineVariantColor)
                    NavigationLink {
                        LicenseTextView()
                    } label: {
                        SettingsRowLabel(title: "License", icon: "checkmark.seal")
                    }
                    Divider().background(scheme.outlineVariantColor)
                    NavigationLink {
                        PrivacyPolicyView()
                    } label: {
                        SettingsRowLabel(title: "Privacy policy", icon: "hand.raised")
                    }
                    Divider().background(scheme.outlineVariantColor)
                    HStack {
                        Text("Version")
                            .font(.subheadline)
                            .foregroundColor(scheme.inkColor)
                        Spacer()
                        Text("1.0.6")
                            .font(.subheadline)
                            .foregroundColor(scheme.variantColor)
                    }
                    .padding(.vertical, 12)
                    .accessibilityIdentifier("settings_version_row")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 4)
                .background(scheme.slabColor)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Text("A native Swift and SwiftUI port of DevToys for Android by Cir0cuit. 57 offline developer tools.")
                    .font(.caption)
                    .foregroundColor(scheme.variantColor)
                    .padding(.bottom, 20)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle("Settings")
    }
}

private struct SettingsRowLabel: View {
    @Environment(\.devtoysScheme) private var scheme
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline)
                .foregroundColor(scheme.accentColor)
                .frame(width: 22)
            Text(title)
                .font(.subheadline)
                .foregroundColor(scheme.inkColor)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.caption)
                .foregroundColor(scheme.variantColor)
        }
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
