// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct TimestampToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var tab = 0 // 0 Inspect, 1 Calculate, 2 Diff
    @State private var input = ""
    @State private var epochPreset: Epoch? = nil
    @State private var showAllEpochs = false
    @State private var rows: [(String, String)] = []
    @State private var error: String?
    @State private var relative = ""

    // Calculate tab
    @State private var baseDate = Date()
    @State private var duration = "P1D"
    @State private var calcResult = ""

    // Diff tab
    @State private var diffA = ""
    @State private var diffB = ""
    @State private var diffRows: [(String, String)] = []

    private let tz = TimeZone.current

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func inspect() {
        error = nil
        rows = []
        relative = ""
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            let now = Date()
            rows = timestampRows(now, timeZone: tz, allEpochs: showAllEpochs)
            return
        }
        if let parsed = parseTimestamp(trimmed, timeZone: tz) ?? parseAs(trimmed, epoch: epochPreset, timeZone: tz) {
            rows = timestampRows(parsed.instant, timeZone: tz, allEpochs: showAllEpochs)
            relative = relativeTime(then: parsed.instant)
        } else {
            error = "Could not parse \"\(trimmed)\" as a date, time or epoch timestamp."
        }
    }

    private func calculate() {
        calcResult = ""
        if let dur = parseIsoDurationCalendar(duration) {
            let out = addIsoDuration(baseDate, timeZone: tz, duration: dur)
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime]
            f.timeZone = tz
            calcResult = f.string(from: out)
        } else {
            calcResult = "Could not parse ISO 8601 duration \"\(duration)\"."
        }
    }

    private func computeDiff() {
        diffRows = []
        if let a = parseTimestamp(diffA, timeZone: tz)?.instant ?? parseAs(diffA, epoch: nil, timeZone: tz)?.instant,
           let b = parseTimestamp(diffB, timeZone: tz)?.instant ?? parseAs(diffB, epoch: nil, timeZone: tz)?.instant {
            diffRows = dateDiffRows(a, b, timeZone: tz)
            diffRows.append(("Calendar diff", calendarDiff(start: a, end: b, timeZone: tz)))
            diffRows.append(("Business days", "\(businessDays(from: a, to: b, timeZone: tz))"))
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1, 2], selection: $tab, title: { $0 == 0 ? "Inspect" : ($0 == 1 ? "Calculate" : "Diff") })
            if tab == 0 {
                SingleLineField("Timestamp, ISO 8601, or date", text: $input, placeholder: "1700000000 or 2026-10-17 18:00", identifier: "ts_input")
                OptionPickerField("Treat bare numbers as", options: [nil] as [Epoch?] + Epoch.allCases.map { Optional($0) }, selection: $epochPreset) { opt in
                    opt?.label ?? "Auto"
                }
                ToggleChip("Show all epochs", isOn: $showAllEpochs)
                if let err = error {
                    ErrorBannerView(err)
                } else if !rows.isEmpty {
                    if !relative.isEmpty {
                        NoticeTextView(relative)
                    }
                    LabeledValueSlab(rows, identifierPrefix: "ts_row")
                }
            } else if tab == 1 {
                DatePicker("Start time", selection: $baseDate)
                    .foregroundColor(scheme.inkColor)
                SingleLineField("ISO 8601 duration to add", text: $duration, placeholder: "PT1H30M or P7D", identifier: "ts_duration")
                Button("Calculate") { calculate() }
                    .buttonStyle(.borderedProminent)
                if !calcResult.isEmpty {
                    OutputPanelView(calcResult, label: "Resulting time", identifier: "ts_calc_output")
                }
                NoticeTextView("Examples: P1D, PT2H30M, -PT15M, P2W.")
            } else {
                SingleLineField("First date or timestamp", text: $diffA, placeholder: "2026-01-01", identifier: "ts_diff_a")
                SingleLineField("Second date or timestamp", text: $diffB, placeholder: "2026-12-31", identifier: "ts_diff_b")
                Button("Compare dates") { computeDiff() }
                    .buttonStyle(.borderedProminent)
                if !diffRows.isEmpty {
                    LabeledValueSlab(diffRows, identifierPrefix: "ts_diff_row")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            inspect()
        }
        .onChange(of: input) { _ in inspect() }
        .onChange(of: epochPreset) { _ in inspect() }
        .onChange(of: showAllEpochs) { _ in inspect() }
    }
}
