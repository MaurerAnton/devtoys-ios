// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct PortReferenceToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var query = ""
    @State private var randomPort: Int?

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var grouped: [(String, [WellKnownPort])] {
        let filtered = filterPorts(query)
        var order: [String] = []
        var map: [String: [WellKnownPort]] = [:]
        for p in filtered {
            let range = portRangeLabel(p.number)
            if map[range] == nil {
                order.append(range)
                map[range] = []
            }
            map[range]?.append(p)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor, scrollable: false) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(scheme.variantColor)
                TextField("Search by port, service or protocol", text: $query)
                    .foregroundColor(scheme.inkColor)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("port_search")
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundColor(scheme.variantColor)
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(scheme.surfaceHigh.color)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            HStack(spacing: 12) {
                Button {
                    var rng = SystemRandomNumberGenerator()
                    randomPort = randomFreePort(rng: &rng)
                } label: {
                    Label("Random free port", systemImage: "shuffle")
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("port_random")

                if let rp = randomPort {
                    Button {
                        UIPasteboard.general.string = "\(rp)"
                        appState.showToast("Copied \(rp)")
                    } label: {
                        Label("\(rp)", systemImage: "doc.on.doc")
                            .font(devToysCodeFont)
                    }
                    .accessibilityIdentifier("port_random_result")
                }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    let groups = grouped
                    if groups.isEmpty {
                        NoticeTextView("No port matches \"\(query.trimmingCharacters(in: .whitespacesAndNewlines))\". Try a number like 5432 or a name like redis.")
                    }
                    ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                        Text(group.0)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(scheme.variantColor)
                            .padding(.top, 6)
                        ForEach(group.1, id: \.number) { p in
                            Button {
                                UIPasteboard.general.string = "\(p.number)"
                                appState.showToast("Copied port \(p.number)")
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    Text("\(p.number)")
                                        .font(.subheadline.monospaced().weight(.semibold))
                                        .foregroundColor(scheme.accentColor)
                                        .frame(width: 52, alignment: .leading)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(p.service)  \u{00B7}  \(p.transport)")
                                            .font(.subheadline)
                                            .foregroundColor(scheme.inkColor)
                                        Text(p.note)
                                            .font(.caption)
                                            .foregroundColor(scheme.variantColor)
                                            .multilineTextAlignment(.leading)
                                    }
                                    Spacer()
                                    Image(systemName: "doc.on.doc")
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                }
                                .padding(10)
                                .background(scheme.slabColor)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
    }
}
