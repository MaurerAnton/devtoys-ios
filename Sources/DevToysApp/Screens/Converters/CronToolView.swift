// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct CronToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var dialect: CronDialect = .unix
    @State private var expr = "*/15 9-17 * * 1-5"
    @State private var descriptionText = ""
    @State private var nextRuns: [Date] = []
    @State private var prevRuns: [Date] = []
    @State private var error: String?
    @State private var target: CronTarget = .crontab
    @State private var snippet = ""

    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE yyyy-MM-dd HH:mm:ss zzz"
        return f
    }()

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        nextRuns = []
        prevRuns = []
        snippet = ""
        descriptionText = describeCronEnglish(dialect: dialect, expr: expr)
        if let fieldErr = cronRangeError(dialect: dialect, expr: expr) {
            error = "\(fieldErr.field): \(fieldErr.message)"
            return
        }
        do {
            let runs = try cronRuns(dialect: dialect, expr: expr, now: Date(), timeZone: .current, count: 5)
            nextRuns = runs.next
            prevRuns = runs.previous
            snippet = try cronSnippet(target: target, dialect: dialect, expr: expr, zoneId: TimeZone.current.identifier)
        } catch {
            self.error = error.localizedDescription
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Dialect", options: CronDialect.allCases, selection: $dialect) { $0.label }
            SingleLineField("Cron expression", text: $expr, placeholder: "*/15 9-17 * * 1-5", identifier: "cron_expr")
            if let err = error {
                ErrorBannerView(err)
            } else {
                NoticeTextView(descriptionText)
                if !nextRuns.isEmpty {
                    Text("Next runs")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.inkColor)
                    LabeledValueSlab(
                        nextRuns.enumerated().map { (idx, d) in ("#\(idx + 1)", formatter.string(from: d)) },
                        identifierPrefix: "cron_next"
                    )
                }
                if !prevRuns.isEmpty {
                    Text("Previous runs")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.inkColor)
                    LabeledValueSlab(
                        prevRuns.enumerated().map { (idx, d) in ("-\(idx + 1)", formatter.string(from: d)) },
                        identifierPrefix: "cron_prev"
                    )
                }
                if !snippet.isEmpty {
                    OptionPickerField("Export snippet", options: [CronTarget.crontab, .kubernetes, .github, .spring, .systemd], selection: $target) { $0.label }
                    OutputPanelView(snippet, label: target.label, showShare: false, identifier: "cron_snippet")
                }
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { expr = t }
            recompute()
        }
        .onChange(of: dialect) { _ in recompute() }
        .onChange(of: expr) { _ in recompute() }
        .onChange(of: target) { _ in recompute() }
    }
}
