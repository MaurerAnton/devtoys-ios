// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import DevToysCore

public struct ImageBase64ToolView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.devtoysScheme) private var scheme
    let descriptor: ToolDescriptor

    @State private var mode = 0 // 0 encode, 1 decode
    @State private var pickedImage: UIImage?
    @State private var mime = "image/png"
    @State private var addPrefix = true
    @State private var encoded = ""
    @State private var sizeLabel = ""
    @State private var base64Input = ""
    @State private var decodedImage: UIImage?
    @State private var decodedInfo = ""
    @State private var error: String?
    @State private var showPicker = false

    public init(descriptor: ToolDescriptor) {
        self.descriptor = descriptor
    }

    private func encodeCurrentImage() {
        error = nil
        guard let img = pickedImage else { return }
        let scaled = scaledPreviewImage(img, maxSide: 2048)
        guard let data = scaled.pngData() else {
            error = "Could not read image bytes."
            return
        }
        let bytes = Array(data)
        mime = "image/png"
        encoded = encodeImageBase64(bytes, mime: mime, addPrefix: addPrefix)
        sizeLabel = "\(formatSize(bytes.count)) PNG \u{00B7} \(Int(scaled.size.width)) \u{00D7} \(Int(scaled.size.height))"
    }

    private func decodeInput() {
        error = nil
        decodedImage = nil
        decodedInfo = ""
        let body = imageBase64Body(base64Input)
        if let data = Data(base64Encoded: body, options: .ignoreUnknownCharacters), let img = UIImage(data: data) {
            let bytes = Array(data)
            let detected = detectImageMimeType(bytes)
            let w = Int(img.size.width * img.scale)
            let h = Int(img.size.height * img.scale)
            decodedImage = img
            decodedInfo = "\(detected) \u{00B7} \(formatSize(bytes.count)) \u{00B7} \(w) \u{00D7} \(h) px"
        } else if !base64Input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            error = "Could not decode this Base64 string as an image."
        }
    }

    public var body: some View {
        ToolScaffoldView(descriptor: descriptor) {
            SegmentedSelector([0, 1], selection: $mode, title: { $0 == 0 ? "Image to Base64" : "Base64 to Image" })
            if mode == 0 {
                Button {
                    showPicker = true
                } label: {
                    Label(pickedImage == nil ? "Pick image" : "Choose another image", systemImage: "photo")
                }
                .buttonStyle(.borderedProminent)

                if let img = pickedImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 180)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    if !sizeLabel.isEmpty {
                        NoticeTextView(sizeLabel)
                    }
                    ToggleChip("Include data URI prefix", isOn: $addPrefix)
                    if let err = error {
                        ErrorBannerView(err)
                    } else {
                        OutputPanelView(encoded, label: "Base64 image", showShare: true, identifier: "img_b64_output")
                    }
                } else {
                    NoticeTextView("Pick an image from your photo library to encode it as Base64.")
                }
            } else {
                MonoTextEditor("Base64 or data URI", text: $base64Input, minHeight: 120, identifier: "b64_img_input")
                Button("Decode image") { decodeInput() }
                    .buttonStyle(.borderedProminent)
                if let err = error {
                    ErrorBannerView(err)
                }
                if let img = decodedImage {
                    Image(uiImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    NoticeTextView(decodedInfo)
                }
            }
        }
        .sheet(isPresented: $showPicker) {
            PickImageView { image in
                pickedImage = image
                encodeCurrentImage()
            }
        }
        .onAppear {
            if let shared = appState.consumeShared() {
                switch shared {
                case .imageData(let data, _):
                    pickedImage = UIImage(data: data)
                    encodeCurrentImage()
                case .text(let t):
                    mode = 1
                    base64Input = t
                    decodeInput()
                default:
                    break
                }
            }
        }
        .onChange(of: addPrefix) { _ in encodeCurrentImage() }
    }
}
