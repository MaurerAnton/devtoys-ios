// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct ListCompareToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 List A, 1 List B, 2 Result
    @State private var listA = "apple\nbanana\ncherry"
    @State private var listB = "banana\ncherry\ndragonfruit"
    @State private var ignoreCase = false
    @State private var trim = true
    @State private var skipEmpty = true
    @State private var selectedSet: ListCompareSet = .onlyA
    @State private var comparison = ListComparison.empty

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        comparison = compareLists(listA, listB, ignoreCase: ignoreCase, trim: trim, skipEmpty: skipEmpty)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "List A" : ($0 == 1 ? "List B" : "Result") })
            if tab == 0 {
                NumberedTextEditor("List A, one item per line", text: $listA, minHeight: 200, identifier: "lc_list_a")
            } else if tab == 1 {
                NumberedTextEditor("List B, one item per line", text: $listB, minHeight: 200, identifier: "lc_list_b")
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 105), spacing: 6)], alignment: .leading, spacing: 6) {
                    ToggleChip("Ignore case", isOn: $ignoreCase)
                    ToggleChip("Trim spaces", isOn: $trim)
                    ToggleChip("Skip empty", isOn: $skipEmpty)
                }
                OptionPickerField("Show", options: ListCompareSet.allCases, selection: $selectedSet) { set in
                    "\(set.label) (\(set.pick(comparison).count))"
                }
                let items = selectedSet.pick(comparison)
                let text = items.joined(separator: "\n")
                OutputPanelView(text, label: items.count == 1 ? "1 item" : "\(items.count) items", identifier: "lc_output")
            }
        }
        .onAppear { recompute() }
        .onChange(of: listA) { _ in recompute() }
        .onChange(of: listB) { _ in recompute() }
        .onChange(of: ignoreCase) { _ in recompute() }
        .onChange(of: trim) { _ in recompute() }
        .onChange(of: skipEmpty) { _ in recompute() }
    }
}
