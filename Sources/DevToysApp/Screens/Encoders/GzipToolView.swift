// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import DevToysCore

public struct GzipToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 compress, 1 decompress
    @State private var format: ZipFormat = .gzip
    @State private var input = "Hello, DevToys!"
    @State private var output = ""
    @State private var error: String?
    @State private var statsLine = ""

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func recompute() {
        error = nil
        statsLine = ""
        if input.isEmpty {
            output = ""
            return
        }
        if mode == 0 {
            let raw = Array(input.utf8)
            do {
                let compressed = try compressData(raw, format: format)
                output = hexEncodeBytes(compressed)
                let pct = raw.isEmpty ? 0.0 : (1.0 - Double(compressed.count) / Double(raw.count)) * 100.0
                statsLine = "\(formatSize(raw.count)) \u{2192} \(formatSize(compressed.count)) (\(String(format: "%.1f%%", pct)) saved)"
            } catch {
                self.error = error.localizedDescription
                output = ""
            }
        } else {
            do {
                let bytes = try parseBinaryText(input)
                let (detected, unpacked) = try decompressData(bytes)
                let pct = bytes.isEmpty ? 0.0 : (1.0 - Double(unpacked.count) / Double(bytes.count)) * 100.0
                statsLine = "\(detected.label): \(formatSize(bytes.count)) \u{2192} \(formatSize(unpacked.count)) (\(String(format: "%.1f%%", pct)) unpacked)"
                if let text = utf8OrNull(unpacked), isMeaningful(unpacked) {
                    output = text
                } else {
                    output = hexDump(unpacked)
                }
            } catch {
                self.error = error.localizedDescription
                output = ""
            }
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Compress" : "Decompress" })
            if mode == 0 {
                SegmentedSelector(ZipFormat.allCases, selection: $format, label: "Format") { $0.label }
            }
            MonoTextEditor(mode == 0 ? "Text to compress" : "Hex-encoded compressed data", text: $input, minHeight: 130, identifier: "gzip_input")
            if !statsLine.isEmpty {
                NoticeTextView(statsLine)
            }
            if let error = error {
                ErrorBannerView(error)
            } else {
                OutputPanelView(
                    output,
                    label: mode == 0 ? "Compressed (\(format.label))" : "Decompressed",
                    fileName: mode == 0 ? "data.\(format.ext)" : nil,
                    identifier: "gzip_output"
                )
            }
        }
        .onAppear {
            if let shared = appState.consumeShared() {
                switch shared {
                case .text(let t):
                    mode = 0
                    input = t
                case .file(_, _, let data):
                    mode = 1
                    input = hexEncodeBytes(Array(data))
                default:
                    break
                }
            }
            recompute()
        }
        .onChange(of: input) { _ in recompute() }
        .onChange(of: mode) { _ in recompute() }
        .onChange(of: format) { _ in recompute() }
    }
}

public func hexEncodeBytes(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02X", $0) }.joined()
}
