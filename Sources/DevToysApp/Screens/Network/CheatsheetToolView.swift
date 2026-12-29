// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct CheatsheetToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var selectedSheet = cheatsheets[0].title
    @State private var query = ""
    @State private var editingCommand: String? = nil
    @State private var placeholderValues: [String: String] = [:]

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var categories: [CheatCategory] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty {
            let sheet = cheatsheets.first { $0.title == selectedSheet } ?? cheatsheets[0]
            return sheet.categories.map { CheatCategory(name: "\(sheet.title) \u{00B7} \($0.name)", commands: $0.commands) }
        }
        return searchCheatsheets(cheatsheets, query: q)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor, scrollable: false) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(scheme.variantColor)
                TextField("Search all cheatsheets", text: $query)
                    .foregroundColor(scheme.inkColor)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("cheat_search")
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

            if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                OptionPickerField("Cheatsheet", options: cheatsheets.map { $0.title }, selection: $selectedSheet) { $0 }
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 10) {
                    let cats = categories
                    if cats.isEmpty {
                        NoticeTextView("No command matches \"\(query)\" in any cheatsheet. Try a shorter word, such as a tool name.")
                    }
                    ForEach(Array(cats.enumerated()), id: \.offset) { _, cat in
                        Text(cat.name)
                            .font(.caption.weight(.semibold))
                            .foregroundColor(scheme.variantColor)
                            .padding(.top, 6)
                        ForEach(Array(cat.commands.enumerated()), id: \.offset) { _, cmd in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(cmd.title)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(scheme.accentColor)
                                Text(cmd.description)
                                    .font(.caption)
                                    .foregroundColor(scheme.variantColor)
                                HStack {
                                    Button {
                                        UIPasteboard.general.string = cmd.command
                                        appState.showToast("Copied command")
                                    } label: {
                                        Text(cmd.command)
                                            .font(devToysCodeFont)
                                            .foregroundColor(scheme.inkColor)
                                            .frame(maxWidth: .infinity, alignment: .leading)
                                            .multilineTextAlignment(.leading)
                                    }
                                    .buttonStyle(.plain)
                                    if !placeholdersIn(cmd.command).isEmpty {
                                        Button {
                                            editingCommand = cmd.command
                                        } label: {
                                            Image(systemName: "pencil")
                                                .foregroundColor(scheme.accentColor)
                                        }
                                        .accessibilityLabel("Fill in placeholders")
                                    }
                                    Image(systemName: "doc.on.doc")
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
                                }
                                .padding(10)
                                .background(scheme.surfaceHigh.color)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            .padding(10)
                            .background(scheme.slabColor)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                }
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: Binding(
            get: { editingCommand != nil },
            set: { if !$0 { editingCommand = nil } }
        )) {
            if let cmd = editingCommand {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 10) {
                            ForEach(placeholdersIn(cmd), id: \.self) { name in
                                SingleLineField(
                                    name,
                                    text: Binding(
                                        get: { placeholderValues[name] ?? "" },
                                        set: { placeholderValues[name] = String($0.prefix(2000)) }
                                    ),
                                    identifier: "cheat_ph_\(name)"
                                )
                            }
                            SlabBox {
                                Text(fillPlaceholders(cmd, values: placeholderValues))
                                    .font(devToysCodeFont)
                                    .foregroundColor(scheme.inkColor)
                                    .textSelection(.enabled)
                            }
                        }
                        .padding(16)
                    }
                    .navigationTitle("Fill in placeholders")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { editingCommand = nil }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Copy") {
                                UIPasteboard.general.string = fillPlaceholders(cmd, values: placeholderValues)
                                appState.showToast("Copied filled command")
                                editingCommand = nil
                            }
                        }
                    }
                }
            }
        }
    }
}
