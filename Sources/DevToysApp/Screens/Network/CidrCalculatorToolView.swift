// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct CidrCalculatorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Subnet, 1 Split, 2 Aggregate
    @State private var input = "192.168.1.0/24"
    @State private var rows: [(String, String)] = []
    @State private var error: String?

    // Split tab
    @State private var newPrefixText = "26"
    @State private var splitRows: [(String, String)] = []
    @State private var splitCsv = ""

    // Aggregate tab
    @State private var cidrList = "192.168.0.0/25\n192.168.0.128/25"
    @State private var mergedOutput = ""
    @State private var hasError = false

    // Membership check
    @State private var addresses = "192.168.1.5\n192.168.2.10"
    @State private var membershipOutput = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recomputeSubnet() {
        error = nil
        rows = []
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        do {
            let cidr = try parseCidr(trimmed)
            rows = subnetRows(cidr)
            membershipOutput = membership(addresses, blocks: [cidr])
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func splitSubnet() {
        error = nil
        splitRows = []
        splitCsv = ""
        do {
            let cidr = try parseCidr(input.trimmingCharacters(in: .whitespacesAndNewlines))
            guard let p = Int(newPrefixText) else {
                error = "Enter a valid prefix length."
                return
            }
            let res = try splitByPrefix(cidr, newPrefix: p, limit: 64)
            splitRows = res.subnets.enumerated().map { idx, s in ("#\(idx + 1)", "\(s.cidr) (\(s.needed.map(String.init) ?? "-"))") }
            splitCsv = subnetsCsv(res.subnets)
            if res.total > BigInt(res.subnets.count) {
                splitRows.append(("Total subnets", "\(res.total)"))
            }
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func aggregate() {
        error = nil
        hasError = false
        mergedOutput = ""
        do {
            let list = try parseCidrList(cidrList)
            let merged = try mergeCidrs(list)
            mergedOutput = merged.map { $0.description }.joined(separator: "\n")
        } catch {
            self.error = error.localizedDescription
            hasError = true
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Subnet" : ($0 == 1 ? "Split" : "Aggregate") })
            if tab == 0 {
                SingleLineField("IP address or CIDR", text: $input, placeholder: "192.168.1.0/24 or 2001:db8::/32", isError: error != nil, identifier: "cidr_input")
                if let err = error {
                    ErrorBannerView(err)
                } else if !rows.isEmpty {
                    LabeledValueSlab(rows, identifierPrefix: "cidr_row")
                    Text("Check membership")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.inkColor)
                        .padding(.top, 6)
                    MonoTextEditor("IP addresses (one per line)", text: $addresses, minHeight: 80, identifier: "cidr_members")
                    if !membershipOutput.isEmpty {
                        OutputPanelView(membershipOutput, label: "Membership", showShare: false, identifier: "cidr_membership_out")
                    }
                }
            } else if tab == 1 {
                SingleLineField("Base CIDR", text: $input, identifier: "cidr_split_base")
                SingleLineField("New prefix length", text: $newPrefixText, identifier: "cidr_split_prefix")
                Button("Split subnet") { splitSubnet() }
                    .buttonStyle(.borderedProminent)
                if let err = error {
                    ErrorBannerView(err)
                } else if !splitRows.isEmpty {
                    LabeledValueSlab(splitRows, identifierPrefix: "cidr_split_row")
                    if !splitCsv.isEmpty {
                        OutputPanelView(splitCsv, label: "Subnets CSV", identifier: "cidr_split_csv")
                    }
                }
            } else {
                MonoTextEditor("CIDRs to merge (one per line)", text: $cidrList, minHeight: 120, identifier: "cidr_agg_in")
                Button("Merge CIDRs") { aggregate() }
                    .buttonStyle(.borderedProminent)
                if let err = error {
                    ErrorBannerView(err)
                } else if !mergedOutput.isEmpty {
                    OutputPanelView(mergedOutput, label: "Merged CIDRs", identifier: "cidr_agg_out")
                }
            }
        }
        .onAppear { recomputeSubnet() }
        .onChange(of: input) { _ in
            if tab == 0 { recomputeSubnet() }
        }
        .onChange(of: addresses) { _ in recomputeSubnet() }
    }
}
