// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct JsonDiffToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var original = "{\"name\":\"DevToys\",\"version\":\"1.0\"}"
    @State private var changed = "{\"name\":\"DevToys\",\"version\":\"1.0.6\",\"tools\":57}"
    @State private var ignoreArrayOrder = false
    @State private var summary = ""
    @State private var lines = ""
    @State private var error: String?
    @State private var notice: String?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        summary = ""
        lines = ""
        notice = diffNotice(original: original, changed: changed)
        guard !original.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
              !changed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        do {
            let res = try compareJson(original: original, changed: changed, ignoreArrayOrder: ignoreArrayOrder)
            summary = res.summary
            lines = res.lines
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            MonoTextEditor("Original JSON", text: $original, minHeight: 110, identifier: "jdiff_orig")
            MonoTextEditor("Changed JSON", text: $changed, minHeight: 110, identifier: "jdiff_changed")
            ToggleChip("Ignore array order", isOn: $ignoreArrayOrder)
            if let err = error {
                ErrorBannerView(err)
            } else {
                if let notice = notice {
                    NoticeTextView(notice)
                }
                if !summary.isEmpty {
                    NoticeTextView(summary)
                }
                OutputPanelView(lines, label: "Differences", identifier: "jdiff_output")
            }
        }
        .onAppear { recompute() }
        .onChange(of: original) { _ in recompute() }
        .onChange(of: changed) { _ in recompute() }
        .onChange(of: ignoreArrayOrder) { _ in recompute() }
    }
}
