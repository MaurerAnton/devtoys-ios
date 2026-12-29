// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct QrGeneratorToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 Generate, 1 Scan
    @State private var kind: BarcodeKind = .qr
    @State private var payloadType: PayloadType = .text
    @State private var text = "https://devtoys.app"
    @State private var fields: [String: String] = ["security": "WPA"]
    @State private var ec: EcLevel = .m
    @State private var inverted = false
    @State private var transparent = false
    @State private var showText = true
    @State private var gs1 = false
    @State private var pdfCompact = false
    @State private var quiet = 4
    @State private var colorIndex = 0
    @State private var sizeIndex = 1

    @State private var previewImage: UIImage?
    @State private var layoutInfo = ""
    @State private var encodedText = ""
    @State private var error: String?

    // Scan state
    @State private var scanHits: [ScanHit] = []
    @State private var scanMessage: String?
    @State private var showPhotoPicker = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private let exportSizes = [512, 1024, 2048]
    private let colors: [(String, UIColor)] = [
        ("Black", UIColor(red: 0, green: 0, blue: 0, alpha: 1)),
        ("Navy", UIColor(red: 0x1A/255.0, green: 0x23/255.0, blue: 0x7E/255.0, alpha: 1)),
        ("Green", UIColor(red: 0x1B/255.0, green: 0x5E/255.0, blue: 0x20/255.0, alpha: 1)),
        ("Maroon", UIColor(red: 0x7F/255.0, green: 0x1D/255.0, blue: 0x1D/255.0, alpha: 1))
    ]

    private var usesTemplate: Bool {
        kind.is2D && payloadType != .text
    }

    private func generate() {
        error = nil
        previewImage = nil
        layoutInfo = ""
        encodedText = ""

        let content: String
        if usesTemplate {
            do {
                content = try buildPayload(type: payloadType, fields: fields)
                encodedText = content
            } catch {
                self.error = error.localizedDescription
                return
            }
        } else {
            content = text
        }
        guard !content.isEmpty else { return }

        do {
            let opts = BarcodeOptions(ec: ec, dmShape: .auto, pdfCompact: pdfCompact, gs1: gs1 && kind.supportsGs1)
            let matrix = try encodeBarcode(input: content, kind: kind, options: opts)
            let layout = barcodeLayout(matrix: matrix, quiet: quiet, withText: showText && !kind.is2D)
            let human = (showText && !kind.is2D) ? withCheckDigit(content, kind: kind) : nil
            let ink = colors[min(colorIndex, colors.count - 1)].1
            let fg = inverted ? UIColor.white : ink
            let bg: UIColor? = transparent ? nil : (inverted ? ink : UIColor.white)
            let previewScale = max(1, 720 / max(1, layout.cols))
            let export = ExportSize(scale: previewScale, padX: 0, padY: 0, width: layout.cols * previewScale, height: layout.rows * previewScale)
            previewImage = renderBarcodeUIImage(matrix: matrix, layout: layout, export: export, foreground: fg, background: bg, text: human)
            let targetExport = exportSize(layout: layout, target: exportSizes[min(sizeIndex, 2)])
            let modules = matrix.height == 1 ? "\(matrix.width) modules wide" : "\(matrix.width) \u{00D7} \(matrix.height) modules"
            let version = kind == .qr ? " \u{00B7} version \((matrix.width - 17) / 4)" : ""
            layoutInfo = "\(modules)\(version) \u{00B7} PNG \(targetExport.width) \u{00D7} \(targetExport.height) px"
        } catch {
            self.error = error.localizedDescription
        }
    }

    private func exportPNG() -> UIImage? {
        let content = usesTemplate ? encodedText : text
        guard !content.isEmpty else { return nil }
        do {
            let opts = BarcodeOptions(ec: ec, dmShape: .auto, pdfCompact: pdfCompact, gs1: gs1 && kind.supportsGs1)
            let matrix = try encodeBarcode(input: content, kind: kind, options: opts)
            let withText = showText && !kind.is2D
            let layout = barcodeLayout(matrix: matrix, quiet: quiet, withText: withText)
            let human = withText ? withCheckDigit(content, kind: kind) : nil
            let export = exportSize(layout: layout, target: exportSizes[min(sizeIndex, 2)])
            let ink = colors[min(colorIndex, colors.count - 1)].1
            let fg = inverted ? UIColor.white : ink
            let bg: UIColor? = transparent ? nil : (inverted ? ink : UIColor.white)
            return renderBarcodeUIImage(matrix: matrix, layout: layout, export: export, foreground: fg, background: bg, text: human)
        } catch {
            return nil
        }
    }

    private func exportSVGString() -> String? {
        let content = usesTemplate ? encodedText : text
        guard !content.isEmpty else { return nil }
        do {
            let opts = BarcodeOptions(ec: ec, dmShape: .auto, pdfCompact: pdfCompact, gs1: gs1 && kind.supportsGs1)
            let matrix = try encodeBarcode(input: content, kind: kind, options: opts)
            let withText = showText && !kind.is2D
            let layout = barcodeLayout(matrix: matrix, quiet: quiet, withText: withText)
            let human = withText ? withCheckDigit(content, kind: kind) : nil
            let fgHex = inverted ? "#FFFFFF" : "#000000"
            let bgHex: String? = transparent ? nil : "#FFFFFF"
            return barcodeSvg(matrix: matrix, layout: layout, fg: fgHex, bg: bgHex, text: human)
        } catch {
            return nil
        }
    }

    private func scanImage(_ image: UIImage) {
        scanMessage = nil
        scanHits = []
        let hits = detectBarcodes(in: image)
        scanHits = hits
        if hits.isEmpty {
            scanMessage = "No code found. Use a sharp, well-lit photo where the code fills more of the frame, or crop the image to the code."
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Generate" : "Scan" })
            if mode == 0 {
                HStack(spacing: 10) {
                    OptionPickerField("Format", options: BarcodeKind.allCases, selection: Binding(
                        get: { kind },
                        set: { newKind in kind = newKind; quiet = newKind.quiet }
                    )) { $0.label }
                    if kind.is2D {
                        OptionPickerField("Content", options: PayloadType.allCases, selection: $payloadType) { $0.label }
                    }
                }

                if usesTemplate {
                    if payloadType == .wifi {
                        SegmentedSelector(wifiSecurityOptions, selection: Binding(
                            get: { fields["security"] ?? "WPA" },
                            set: { fields["security"] = $0 }
                        ), label: "Security") { key in
                            wifiSecurityOptions.first { $0.0 == key }?.1 ?? key
                        }
                        ToggleChip("Hidden network", isOn: Binding(
                            get: { fields["hidden"] == "true" },
                            set: { fields["hidden"] = $0 ? "true" : "false" }
                        ))
                    }
                    ForEach(payloadType.fields, id: \.key) { field in
                        if payloadType == .wifi && field.key == "password" && (fields["security"] ?? "WPA") == "nopass" {
                            EmptyView()
                        } else {
                            SingleLineField(
                                field.label,
                                text: Binding(
                                    get: { fields[field.key] ?? "" },
                                    set: { fields[field.key] = String($0.prefix(7100)) }
                                ),
                                placeholder: field.placeholder ?? "",
                                isSecure: field.kind == .password,
                                showToggle: field.kind == .password,
                                identifier: "qr_field_\(field.key)"
                            )
                        }
                    }
                } else {
                    MonoTextEditor(kind.is2D ? "Text or link" : "Content", text: $text, minHeight: 90, identifier: "qr_text")
                    if kind.is2D {
                        OptionPickerField("Content", options: PayloadType.allCases, selection: $payloadType) { $0.label }
                    } else {
                        let validated = validateBarcodeInput(text, kind: kind)
                        if let err = validated {
                            ErrorBannerView(err)
                        } else {
                            let full = withCheckDigit(text, kind: kind)
                            if full != text && !text.isEmpty {
                                NoticeTextView("Check digit \(full.last!) is added: \(full)")
                            }
                        }
                    }
                }

                if let err = error {
                    ErrorBannerView(err)
                } else if let img = previewImage {
                    VStack(spacing: 8) {
                        Image(uiImage: img)
                            .resizable()
                            .interpolation(.none)
                            .aspectRatio(contentMode: .fit)
                            .frame(maxHeight: 240)
                            .padding(8)
                            .background(inverted ? Color.black : Color.white)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .accessibilityIdentifier("qr_preview_image")
                        if !layoutInfo.isEmpty {
                            NoticeTextView(layoutInfo)
                        }
                        HStack(spacing: 8) {
                            Button {
                                if let png = exportPNG()?.pngData() {
                                    UIPasteboard.general.image = UIImage(data: png)
                                    appState.showToast("Copied PNG image")
                                }
                            } label: {
                                Label("Copy PNG", systemImage: "doc.on.doc")
                            }
                            .buttonStyle(.bordered)
                            if let png = exportPNG() {
                                ShareSheetButton(items: [png])
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                } else if !usesTemplate && text.isEmpty {
                    NoticeTextView("Enter the content to encode.")
                }

                if usesTemplate && !encodedText.isEmpty {
                    OutputPanelView(encodedText, label: "Encoded text", sensitive: payloadType == .wifi, identifier: "qr_encoded_payload")
                }

                Text("Options")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(scheme.inkColor)
                    .padding(.top, 4)
                if kind.hasErrorCorrection {
                    SegmentedSelector(EcLevel.allCases, selection: $ec, label: "Error correction") { $0.rawValue }
                    NoticeTextView(ec.describe(kind))
                }
                SegmentedSelector(Array(0..<colors.count), selection: $colorIndex, label: "Color") { colors[$0].0 }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], alignment: .leading, spacing: 8) {
                    ToggleChip("Inverted", isOn: $inverted)
                    ToggleChip("Transparent", isOn: $transparent)
                    if !kind.is2D { ToggleChip("Show text", isOn: $showText) }
                    if kind.supportsGs1 { ToggleChip("GS1", isOn: $gs1) }
                    if kind == .pdf417 { ToggleChip("Compact", isOn: $pdfCompact) }
                }
                Stepper("Quiet zone: \(quiet) modules", value: $quiet, in: 0...12)
                    .foregroundColor(scheme.inkColor)
                SegmentedSelector(Array(0..<exportSizes.count), selection: $sizeIndex, label: "PNG size") { "\(exportSizes[$0]) px" }
            } else {
                HStack(spacing: 8) {
                    Button {
                        showPhotoPicker = true
                    } label: {
                        Label("Pick image", systemImage: "photo.on.rectangle")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    if let svg = exportSVGString() {
                        ShareSheetButton(items: [svg])
                    }
                }
                NoticeTextView("Reads QR, Data Matrix, Aztec, PDF417 and 1D barcodes on device using Apple Vision.")
                if let msg = scanMessage {
                    ErrorBannerView(msg)
                }
                if !scanHits.isEmpty {
                    Text(scanHits.count == 1 ? "1 code found" : "\(scanHits.count) codes found")
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(scheme.inkColor)
                    ForEach(Array(scanHits.enumerated()), id: \.offset) { _, hit in
                        let info = describeScan(format: hit.format, text: hit.text)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("\(formatLabel(hit.format)) \u{00B7} \(info.typeLabel)")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(scheme.accentColor)
                            OutputPanelView(hit.text, label: "Scanned text", sensitive: hit.isSecret, identifier: "qr_scan_text")
                            if !info.rows.isEmpty {
                                LabeledValueSlab(info.rows, sensitive: hit.isSecret, identifierPrefix: "qr_scan_row")
                            }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showPhotoPicker) {
            PickImageView { image in
                scanImage(image)
            }
        }
        .onAppear {
            if let shared = appState.consumeShared() {
                switch shared {
                case .text(let t):
                    mode = 0
                    text = String(t.prefix(7100))
                    payloadType = .text
                case .imageData(let data, _):
                    mode = 1
                    if let img = UIImage(data: data) { scanImage(img) }
                default:
                    break
                }
            }
            generate()
        }
        .onChange(of: kind) { _ in generate() }
        .onChange(of: payloadType) { _ in generate() }
        .onChange(of: text) { _ in generate() }
        .onChange(of: fields) { _ in generate() }
        .onChange(of: ec) { _ in generate() }
        .onChange(of: inverted) { _ in generate() }
        .onChange(of: transparent) { _ in generate() }
        .onChange(of: showText) { _ in generate() }
        .onChange(of: gs1) { _ in generate() }
        .onChange(of: pdfCompact) { _ in generate() }
        .onChange(of: quiet) { _ in generate() }
        .onChange(of: colorIndex) { _ in generate() }
        .onChange(of: sizeIndex) { _ in generate() }
    }
}
