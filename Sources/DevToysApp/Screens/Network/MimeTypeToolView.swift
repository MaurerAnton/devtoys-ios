// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import DevToysCore

public struct MimeTypeToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var query = ""
    @State private var fileInfo: [(String, String)] = []
    @State private var showPicker = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private var results: [MimeTypeEntry] {
        lookupMime(query)
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor, scrollable: false) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(scheme.variantColor)
                TextField("Extension, file name or MIME type", text: $query)
                    .foregroundColor(scheme.inkColor)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .accessibilityIdentifier("mime_search")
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

            Button {
                showPicker = true
            } label: {
                Label("Inspect a file", systemImage: "doc.badge.gearshape")
            }
            .buttonStyle(.bordered)

            if !fileInfo.isEmpty {
                LabeledValueSlab(fileInfo, identifierPrefix: "mime_file")
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if results.isEmpty {
                        NoticeTextView("No common type matches \"\(query.trimmingCharacters(in: .whitespacesAndNewlines))\". Try an extension like png or a type like image/.")
                    }
                    ForEach(Array(results.prefix(300).enumerated()), id: \.offset) { _, entry in
                        Button {
                            UIPasteboard.general.string = entry.type
                            appState.showToast("Copied \(entry.type)")
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.type)
                                        .font(devToysCodeFont)
                                        .foregroundColor(scheme.accentColor)
                                    Text(entry.extensions.isEmpty ? "No file extension" : entry.extensions.map { ".\($0)" }.joined(separator: "  "))
                                        .font(.caption)
                                        .foregroundColor(scheme.variantColor)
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
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: $showPicker) {
            DocumentFilePicker(contentTypes: [.data]) { url in
                let data = (try? Data(contentsOf: url)) ?? Data()
                let type = url.pathExtension.isEmpty ? nil : UTType(filenameExtension: url.pathExtension)?.preferredMIMEType
                fileInfo = inspectFileHeader(name: url.lastPathComponent, reportedType: type, data: data)
            }
        }
    }
}
