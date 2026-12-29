// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct JsonTypesToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var input = "{\"id\":1,\"name\":\"DevToys\",\"tags\":[\"ios\",\"swift\"],\"active\":true}"
    @State private var lang: TypeLang = .swift
    @State private var options = TypeOptions()
    @State private var result = TypesResult()

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        result = convertJsonToTypes(input, lang: lang, opts: options)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            OptionPickerField("Language", options: TypeLang.allCases, selection: $lang) { $0.label }
            MonoTextEditor("JSON sample", text: $input, minHeight: 130, identifier: "jtypes_input")

            if lang == .kotlin {
                OptionPickerField("Kotlin library", options: KotlinLib.allCases, selection: Binding(
                    get: { options.kotlinLib },
                    set: { options.kotlinLib = $0; recompute() }
                )) { $0.label }
            } else if lang == .java {
                OptionPickerField("Java library", options: JavaLib.allCases, selection: Binding(
                    get: { options.javaLib },
                    set: { options.javaLib = $0; recompute() }
                )) { $0.label }
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], alignment: .leading, spacing: 8) {
                ToggleChip("All nullable", isOn: Binding(
                    get: { options.allNullable },
                    set: { options.allNullable = $0; recompute() }
                ))
                ToggleChip("Mutable", isOn: Binding(
                    get: { options.mutable },
                    set: { options.mutable = $0; recompute() }
                ))
                ToggleChip("camelCase", isOn: Binding(
                    get: { options.camelCase },
                    set: { options.camelCase = $0; recompute() }
                ))
            }

            if let err = result.error {
                ErrorBannerView(err)
            } else if !result.code.isEmpty {
                OutputPanelView(result.code, label: "\(lang.label) types", identifier: "jtypes_output")
            }
        }
        .onAppear {
            if let shared = appState.consumeShared(), case let .text(t) = shared { input = t }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: lang) { _ in recompute() }
    }
}
