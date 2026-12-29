// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct RegexTesterToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var pattern = "\\b\\w+@\\w+\\.\\w+\\b"
    @State private var input = "Contact support@devtoys.app or hello@example.com for help."
    @State private var replacement = ""
    @State private var mode: RegexMode = .match
    @State private var flags: RegexFlags = []
    @State private var codeLang = "Swift"
    @State private var run = RegexRun(text: "")
    @State private var codeSnippet = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func toggleFlag(_ id: String) {
        switch id {
        case "i": flags.symmetricDifference(.ignoreCase)
        case "m": flags.symmetricDifference(.multiline)
        case "s": flags.symmetricDifference(.dotAll)
        case "x": flags.symmetricDifference(.comments)
        case "L": flags.symmetricDifference(.literal)
        default: flags.symmetricDifference(.unixLines)
        }
        recompute()
    }

    private func recompute() {
        run = runRegex(mode: mode, pattern: pattern, input: input, flags: flags, replacement: replacement)
        codeSnippet = regexAsCode(pattern, flags: flags, language: codeLang)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector(RegexMode.allCases, selection: $mode, title: { $0.rawValue.capitalized })
            SingleLineField("Pattern", text: $pattern, isError: run.isError, identifier: "regex_pattern")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)], alignment: .leading, spacing: 6) {
                ForEach(regexFlagOptions, id: \.id) { opt in
                    let on: Bool = {
                        switch opt.id {
                        case "i": return flags.contains(.ignoreCase)
                        case "m": return flags.contains(.multiline)
                        case "s": return flags.contains(.dotAll)
                        case "x": return flags.contains(.comments)
                        case "L": return flags.contains(.literal)
                        default: return flags.contains(.unixLines)
                        }
                    }()
                    Button {
                        toggleFlag(opt.id)
                    } label: {
                        Text("\(opt.id): \(opt.label)")
                            .font(.caption.weight(on ? .semibold : .regular))
                            .foregroundColor(on ? scheme.onAccentColor : scheme.inkColor)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(on ? scheme.accentColor : scheme.surfaceHigh.color)
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            if mode == .replace {
                SingleLineField("Replacement", text: $replacement, placeholder: "$1, \\n, $&", identifier: "regex_replace")
            }
            MonoTextEditor("Test input", text: $input, minHeight: 120, identifier: "regex_input")

            if run.isError {
                ErrorBannerView(run.text)
            } else {
                NoticeTextView(mode == .match ? "\(run.hits.count) match\(run.hits.count == 1 ? "" : "es")" : "Output")
                OutputPanelView(run.text, label: mode == .match ? "Matches" : "Output", identifier: "regex_output")
                if mode == .match && run.hits.count > 1 {
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 6) {
                            ForEach(Array(run.hits.prefix(60).enumerated()), id: \.offset) { idx, hit in
                                Text("\(idx + 1): \(hit.value)")
                                    .font(.caption.monospaced())
                                    .foregroundColor(scheme.inkColor)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(scheme.slabColor)
                                    .clipShape(Capsule())
                            }
                        }
                    }
                }
                OptionPickerField("Code language", options: ["Swift", "Python", "JavaScript", "Go", "Kotlin", "Java"], selection: $codeLang) { $0 }
                OutputPanelView(codeSnippet, label: "Code snippet", showShare: false, identifier: "regex_code")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: pattern) { _ in recompute() }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: replacement) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: codeLang) { _ in recompute() }
    }
}
