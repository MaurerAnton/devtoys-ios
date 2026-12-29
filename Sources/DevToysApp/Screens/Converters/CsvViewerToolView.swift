// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct CsvViewerToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Source, 1 Table, 2 Export
    @State private var input = "name,role,age\nAlice,Engineer,31\nBob,Designer,28\n"
    @State private var delimiterChoice = 0 // 0 Auto, 1 Comma, 2 Semicolon, 3 Tab, 4 Pipe
    @State private var hasHeader = true
    @State private var inferTypes = true
    @State private var exportFormat = 0 // 0 JSON, 1 CSV, 2 Markdown, 3 HTML, 4 SQL
    @State private var table = CsvTable(rows: [], delimiter: ",", fromJson: false, error: nil, notice: nil, autoDelimiter: nil)
    @State private var exportText = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        let delims: [Character?] = [nil, ",", ";", "\t", "|"]
        let chosen = delims[min(delimiterChoice, delims.count - 1)]
        let t = readCsvTable(input, delimiter: chosen, hasHeader: hasHeader)
        table = t
        if t.error != nil || t.rows.isEmpty {
            exportText = ""
            return
        }
        switch exportFormat {
        case 0: exportText = csvToJson(t.rows, inferTypes: inferTypes)
        case 1: exportText = toCsv(t.rows, delimiter: t.delimiter ?? ",")
        case 2: exportText = toMarkdown(t.rows)
        case 3: exportText = toHtmlDocument(toHtmlTable(t.rows))
        default:
            let tableName = "table1"
            exportText = toSqlInsert(t.rows, table: tableName, emptyAsNull: true)
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Source" : ($0 == 1 ? "Table (\(table.rows.count))" : "Export") })
            if tab == 0 {
                MonoTextEditor("CSV or JSON input", text: $input, minHeight: 150, identifier: "csv_input")
                SegmentedSelector([0, 1, 2, 3, 4], selection: $delimiterChoice, label: "Delimiter") { idx in
                    switch idx { case 0: return "Auto"; case 1: return ","; case 2: return ";"; case 3: return "Tab"; default: return "|" }
                }
                ToggleChip("First row is header", isOn: $hasHeader)
                if let err = table.error {
                    ErrorBannerView(err)
                } else if let notice = table.notice {
                    NoticeTextView(notice)
                }
            } else if tab == 1 {
                if table.rows.isEmpty {
                    NoticeTextView("Enter CSV or JSON in the Source tab to see the table.")
                } else {
                    let cols = table.rows[0].count
                    ScrollView(.horizontal, showsIndicators: true) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(table.rows.prefix(100).enumerated()), id: \.offset) { rowIdx, row in
                                HStack(spacing: 0) {
                                    ForEach(0..<cols, id: \.self) { colIdx in
                                        let cell = colIdx < row.count ? row[colIdx] : ""
                                        Text(cell)
                                            .font(.caption.monospaced())
                                            .foregroundColor(rowIdx == 0 && hasHeader ? scheme.accentColor : scheme.inkColor)
                                            .lineLimit(1)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 6)
                                            .frame(minWidth: 96, alignment: .leading)
                                        Divider().background(scheme.outlineVariantColor)
                                    }
                                }
                                Divider().background(scheme.outlineVariantColor)
                            }
                        }
                    }
                    .background(scheme.slabColor)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    if table.rows.count > 100 {
                        NoticeTextView("Showing first 100 of \(table.rows.count) rows.")
                    }
                    if let notice = table.notice {
                        NoticeTextView(notice)
                    }
                }
            } else {
                SegmentedSelector([0, 1, 2, 3, 4], selection: $exportFormat, label: "Export format") { idx in
                    switch idx { case 0: return "JSON"; case 1: return "CSV"; case 2: return "Markdown"; case 3: return "HTML"; default: return "SQL INSERT" }
                }
                if exportFormat == 0 {
                    ToggleChip("Infer types (numbers, booleans, null)", isOn: $inferTypes)
                }
                if let err = table.error {
                    ErrorBannerView(err)
                } else if exportText.isEmpty {
                    NoticeTextView("Enter CSV or JSON in the Source tab to export.")
                } else {
                    OutputPanelView(exportText, label: "Exported", identifier: "csv_export_output")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: delimiterChoice) { _ in recompute() }
        .onChange(of: hasHeader) { _ in recompute() }
        .onChange(of: inferTypes) { _ in recompute() }
        .onChange(of: exportFormat) { _ in recompute() }
    }
}
