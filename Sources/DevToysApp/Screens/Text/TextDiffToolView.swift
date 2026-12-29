// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct TextDiffToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Old, 1 New, 2 Differences
    @State private var oldText = "alpha\nbeta\ngamma"
    @State private var newText = "alpha\nbeta updated\ngamma\ndelta"
    @State private var mode = 0 // 0 Words, 1 Chars, 2 Patch
    @State private var ignoreCase = false
    @State private var trim = false
    @State private var ignoreSpace = false
    @State private var ignoreBlank = false
    @State private var result = DiffResult(text: "", summary: nil)

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        let opts = DiffOptions(ignoreCase: ignoreCase, trim: trim, ignoreAllSpace: ignoreSpace, ignoreBlankLines: ignoreBlank, charLevel: mode == 1)
        if mode == 2 {
            result = unifiedDiffResult(oldText, newText, options: opts)
        } else {
            result = computeDiff(oldText, newText, options: opts)
        }
    }

    private func swapInputs() {
        let t = oldText
        oldText = newText
        newText = t
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Old text" : ($0 == 1 ? "New text" : "Differences") })
            if tab == 0 {
                HStack {
                    Button {
                        oldText = UIPasteboard.general.string ?? ""
                        recompute()
                    } label: {
                        Label("Paste", systemImage: "doc.on.clipboard")
                    }
                    Button { swapInputs() } label: {
                        Label("Swap", systemImage: "arrow.up.arrow.down")
                    }
                    Spacer()
                    Button { oldText = ""; recompute() } label: {
                        Label("Clear", systemImage: "xmark")
                    }
                    .disabled(oldText.isEmpty)
                }
                .font(.footnote)
                NumberedTextEditor("Old text", text: $oldText, minHeight: 200, identifier: "diff_old")
            } else if tab == 1 {
                HStack {
                    Button {
                        newText = UIPasteboard.general.string ?? ""
                        recompute()
                    } label: {
                        Label("Paste", systemImage: "doc.on.clipboard")
                    }
                    Button { swapInputs() } label: {
                        Label("Swap", systemImage: "arrow.up.arrow.down")
                    }
                    Spacer()
                    Button { newText = ""; recompute() } label: {
                        Label("Clear", systemImage: "xmark")
                    }
                    .disabled(newText.isEmpty)
                }
                .font(.footnote)
                NumberedTextEditor("New text", text: $newText, minHeight: 200, identifier: "diff_new")
            } else {
                SegmentedSelector([0, 1, 2], selection: $mode, title: { ["Words", "Chars", "Patch"][$0] })
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 6)], alignment: .leading, spacing: 6) {
                    ToggleChip("Ignore case", isOn: $ignoreCase)
                    ToggleChip("Trim lines", isOn: $trim)
                    ToggleChip("Ignore spaces", isOn: $ignoreSpace)
                    if mode != 2 {
                        ToggleChip("Ignore blank lines", isOn: $ignoreBlank)
                    }
                }
                if let summary = result.summary {
                    NoticeTextView(summary)
                }
                OutputPanelView(result.text, label: mode == 2 ? "Unified patch" : "Differences", fileName: mode == 2 ? "changes.patch" : nil, identifier: "diff_output")
            }
        }
        .onAppear { recompute() }
        .onChange(of: oldText) { _ in recompute() }
        .onChange(of: newText) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: ignoreCase) { _ in recompute() }
        .onChange(of: trim) { _ in recompute() }
        .onChange(of: ignoreSpace) { _ in recompute() }
        .onChange(of: ignoreBlank) { _ in recompute() }
        .onChange(of: tab) { _ in recompute() }
    }
}
