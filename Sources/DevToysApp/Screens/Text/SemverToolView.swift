// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct SemverToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Compare, 1 Range, 2 Sort
    @State private var a = "1.2.3"
    @State private var b = "1.10.0"
    @State private var compareHeadline = ""
    @State private var compareWhy = ""
    @State private var errorA: String?

    // Range tab
    @State private var rangeText = "^1.2.0 || >=2.0.0-rc.1"
    @State private var cargoMode = false
    @State private var versionList = "1.0.0\n1.2.3\n1.10.0\n2.0.0-rc.1\n2.0.0\n2.1.0-beta.1"
    @State private var rangeError: String?
    @State private var rangeCheck: RangeCheck?

    // Sort tab
    @State private var descending = false
    @State private var sortOutput = ""
    @State private var invalidCount = 0

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func compare() {
        errorA = nil
        guard let va = parseSemver(a) else {
            errorA = "\"\(a)\" is not valid SemVer (expected MAJOR.MINOR.PATCH)."
            compareHeadline = ""
            compareWhy = ""
            return
        }
        guard let vb = parseSemver(b) else {
            errorA = "\"\(b)\" is not valid SemVer (expected MAJOR.MINOR.PATCH)."
            compareHeadline = ""
            compareWhy = ""
            return
        }
        let res = explainCompare(va, vb)
        compareHeadline = res.headline
        compareWhy = res.why
    }

    private func checkRange() {
        rangeError = nil
        rangeCheck = nil
        do {
            let r = try parseRange(rangeText, cargo: cargoMode)
            rangeCheck = checkRange(versionList, range: r, maxRows: 100)
        } catch {
            rangeError = error.localizedDescription
        }
    }

    private func sortNow() {
        let res = sortVersions(versionList.components(separatedBy: .newlines), descending: descending)
        invalidCount = res.invalid.count
        var parts = res.valid.map { $0.description }
        if !res.invalid.isEmpty {
            parts.append("\nInvalid (" + "\(res.invalid.count)" + "):")
            parts.append(contentsOf: res.invalid)
        }
        sortOutput = parts.joined(separator: "\n")
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Compare" : ($0 == 1 ? "Range" : "Sort") })
            if tab == 0 {
                SingleLineField("Version A", text: $a, placeholder: "1.2.3", isError: errorA != nil, identifier: "semver_a")
                SingleLineField("Version B", text: $b, placeholder: "1.10.0", isError: errorA != nil, identifier: "semver_b")
                if let err = errorA {
                    ErrorBannerView(err)
                } else if !compareHeadline.isEmpty {
                    Text(compareHeadline)
                        .font(.title3.weight(.semibold))
                        .foregroundColor(scheme.accentColor)
                        .accessibilityIdentifier("semver_headline")
                    NoticeTextView(compareWhy)
                }
            } else if tab == 1 {
                SingleLineField("Version range", text: $rangeText, placeholder: "^1.2.0 || >=2.0.0", isError: rangeError != nil, identifier: "semver_range")
                ToggleChip("Cargo / Cargo.toml syntax", isOn: $cargoMode)
                MonoTextEditor("Candidate versions (one per line)", text: $versionList, minHeight: 120, identifier: "semver_versions")
                if let err = rangeError {
                    ErrorBannerView(err)
                } else if let check = rangeCheck {
                    if let best = check.best {
                        NoticeTextView("Best match: \(best) (\(check.total) versions checked)")
                    } else {
                        NoticeTextView("No candidate version matches this range.")
                    }
                    LabeledValueSlab(check.rows, identifierPrefix: "semver_range_row")
                }
            } else {
                ToggleChip("Descending (newest first)", isOn: $descending)
                MonoTextEditor("Versions (one per line)", text: $versionList, minHeight: 160, identifier: "semver_sort_in")
                OutputPanelView(sortOutput, label: invalidCount == 0 ? "Sorted versions" : "Sorted (\(invalidCount) invalid)", identifier: "semver_sort_out")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { versionList = t }
            compare()
            checkRange()
            sortNow()
        }
        .onChange(of: a) { _ in compare() }
        .onChange(of: b) { _ in compare() }
        .onChange(of: rangeText) { _ in checkRange() }
        .onChange(of: cargoMode) { _ in checkRange() }
        .onChange(of: versionList) { _ in
            checkRange()
            sortNow()
        }
        .onChange(of: descending) { _ in sortNow() }
    }
}
