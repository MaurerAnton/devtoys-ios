// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct HttpStatusToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Status, 1 Methods, 2 Headers
    @State private var query = ""
    @State private var selectedStatus: HttpStatusInfo?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var placeholder: String {
        switch tab {
        case 0: return "Search by code or name"
        case 1: return "Search methods"
        default: return "Search headers"
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor, scrollable: false) {
            SegmentedSelector([0, 1, 2], selection: $tab, label: nil) { ["Status", "Methods", "Headers"][$0] }
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(scheme.variantColor)
                TextField(placeholder, text: $query)
                    .foregroundColor(scheme.inkColor)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("http_search")
                if !query.isEmpty {
                    Button {
                        query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(scheme.variantColor)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(scheme.surfaceHigh.color)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if tab == 0 {
                        let groups = filterStatuses(query)
                        if groups.isEmpty {
                            NoticeTextView("No status code matches \"\(query)\". Try a number like 404 or a word like redirect.")
                        }
                        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                            Text(group.0)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(scheme.variantColor)
                                .padding(.top, 6)
                            ForEach(group.1, id: \.code) { status in
                                Button {
                                    selectedStatus = status
                                } label: {
                                    HStack(alignment: .top, spacing: 10) {
                                        Text("\(status.code)")
                                            .font(.subheadline.monospaced().weight(.semibold))
                                            .foregroundColor(scheme.accentColor)
                                            .frame(width: 40, alignment: .leading)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(status.name)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundColor(scheme.inkColor)
                                            Text(status.meaning)
                                                .font(.caption)
                                                .foregroundColor(scheme.variantColor)
                                                .multilineTextAlignment(.leading)
                                        }
                                        Spacer()
                                    }
                                    .padding(10)
                                    .background(scheme.slabColor)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("http_status_\(status.code)")
                            }
                        }
                    } else if tab == 1 {
                        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                        let methods = httpMethods.filter { q.isEmpty || $0.name.lowercased().contains(q) || $0.description.lowercased().contains(q) }
                        if methods.isEmpty {
                            NoticeTextView("No method matches \"\(query)\".")
                        }
                        ForEach(methods, id: \.name) { m in
                            Button {
                                UIPasteboard.general.string = m.name
                                appState.showToast("Copied \(m.name)")
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(m.name)
                                        .font(devToysCodeFont.weight(.semibold))
                                        .foregroundColor(scheme.accentColor)
                                    Text(m.description)
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                        .multilineTextAlignment(.leading)
                                    Text("Safe: \(m.safe ? "Yes" : "No") \u{00B7} Idempotent: \(m.idempotent ? "Yes" : "No") \u{00B7} Cacheable: \(m.cacheable) \u{00B7} Body: \(m.requestBody)")
                                        .font(.caption2)
                                        .foregroundColor(scheme.variantColor)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(scheme.slabColor)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    } else {
                        let groups = filterHeaders(query)
                        if groups.isEmpty {
                            NoticeTextView("No header matches \"\(query)\". Try a name like Cache-Control or a word like cookie.")
                        }
                        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                            Text(group.0)
                                .font(.caption.weight(.semibold))
                                .foregroundColor(scheme.variantColor)
                                .padding(.top, 6)
                            ForEach(group.1, id: \.name) { header in
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(header.name)
                                        .font(devToysCodeFont.weight(.semibold))
                                        .foregroundColor(scheme.accentColor)
                                    Text("\(header.kind). \(header.description)")
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                    Button {
                                        UIPasteboard.general.string = "\(header.name): \(header.example)"
                                        appState.showToast("Copied \(header.name)")
                                    } label: {
                                        Text("\(header.name): \(header.example)")
                                            .font(.caption.monospaced())
                                            .foregroundColor(scheme.inkColor)
                                            .padding(8)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .background(scheme.surfaceHigh.color)
                                            .clipShape(RoundedRectangle(cornerRadius: 6))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(10)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(scheme.slabColor)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .sheet(item: $selectedStatus) { status in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("\(status.code) \(status.name)")
                            .font(.title2.weight(.bold))
                            .foregroundColor(scheme.inkColor)
                        Text(status.meaning)
                            .font(.body)
                            .foregroundColor(scheme.inkColor)
                        if let tip = httpStatusTips[status.code] {
                            SlabBox {
                                Text(tip)
                                    .font(.subheadline)
                                    .foregroundColor(scheme.inkColor)
                            }
                        }
                        var rows: [(String, String)] = [
                            ("Defined in", httpSpec(status.code)),
                            ("Has a body", httpHasBody(status.code) ? "Yes" : "No"),
                            ("Cacheable by default", cacheableByDefaultStatuses.contains(status.code) ? "Yes" : "No"),
                            ("Worth retrying", worthRetryingStatuses.contains(status.code) ? "Yes, after a delay" : "No")
                        ]
                        if let h = httpStatusHeaders[status.code] {
                            rows.insert(("Related headers", h), at: 1)
                        }
                        LabeledValueSlab(rows, identifierPrefix: "http_detail")
                        CopyButton(text: "\(status.code) \(status.name)", label: "Copy status line", accessibilityId: "http_copy_line")
                    }
                    .padding(16)
                }
                .background(scheme.bgColor.ignoresSafeArea())
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done") { selectedStatus = nil }
                    }
                }
            }
        }
    }
}

extension HttpStatusInfo: Identifiable {
    public var id: Int { code }
}
