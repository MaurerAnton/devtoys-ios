// SPDX-License-Identifier: AGPL-3.0-only
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import DevToysCore

private struct DevToysSchemeKey: EnvironmentKey {
    static let defaultValue: DevToysColorScheme = computeColorScheme(
        accentIndex: 0,
        dark: UIScreen.main.traitCollection.userInterfaceStyle == .dark,
        amoled: false,
        highContrast: false
    )
}

public extension EnvironmentValues {
    var devtoysScheme: DevToysColorScheme {
        get { self[DevToysSchemeKey.self] }
        set { self[DevToysSchemeKey.self] = newValue }
    }
}

public extension DevToysColorScheme {
    var bgColor: Color { background.color }
    var surfaceColor: Color { surface.color }
    var slabColor: Color { slab.color }
    var inkColor: Color { onBackground.color }
    var variantColor: Color { onSurfaceVariant.color }
    var outlineColor: Color { outline.color }
    var outlineVariantColor: Color { outlineVariant.color }
    var accentColor: Color { primary.color }
    var onAccentColor: Color { onPrimary.color }
    var containerColor: Color { primaryContainer.color }
    var onContainerColor: Color { onPrimaryContainer.color }
    var errorColor: Color { error.color }
}

public let devToysCodeFont = Font.system(.subheadline, design: .monospaced)
public let devToysCaptionFont = Font.system(.caption, design: .default)
public let devToysLabelFont = Font.system(.footnote, weight: .medium)

public struct SlabBox<Content: View>: View {
    @Environment(\.devtoysScheme) private var scheme
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(scheme.slabColor)
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(scheme.outlineVariantColor, lineWidth: scheme.highContrast ? 1.5 : 0.5)
            )
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

public struct SectionHeaderRow: View {
    @Environment(\.devtoysScheme) private var scheme
    let title: String
    let subtitle: String?
    let collapsible: Bool
    let isExpanded: Bool
    let onToggle: (() -> Void)?

    public init(title: String, subtitle: String? = nil, collapsible: Bool = false, isExpanded: Bool = true, onToggle: (() -> Void)? = nil) {
        self.title = title
        self.subtitle = subtitle
        self.collapsible = collapsible
        self.isExpanded = isExpanded
        self.onToggle = onToggle
    }

    public var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(scheme.inkColor)
                if let subtitle = subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundColor(scheme.variantColor)
                }
            }
            Spacer()
            if collapsible {
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundColor(scheme.variantColor)
            }
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
        .contentShape(Rectangle())
        .onTapGesture {
            onToggle?()
        }
    }
}

public struct ErrorBannerView: View {
    @Environment(\.devtoysScheme) private var scheme
    let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var body: some View {
        Text(message)
            .font(.footnote)
            .foregroundColor(scheme.errorColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 4)
    }
}

public struct NoticeTextView: View {
    @Environment(\.devtoysScheme) private var scheme
    let message: String

    public init(_ message: String) {
        self.message = message
    }

    public var body: some View {
        Text(message)
            .font(.footnote)
            .foregroundColor(scheme.variantColor)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 2)
    }
}

public struct CopyButton: View {
    @Environment(\.devtoysScheme) private var scheme
    let text: String
    let label: String
    let accessibilityId: String?
    var onCopy: (() -> Void)? = nil

    public init(text: String, label: String = "Copy", accessibilityId: String? = nil, onCopy: (() -> Void)? = nil) {
        self.text = text
        self.label = label
        self.accessibilityId = accessibilityId
        self.onCopy = onCopy
    }

    public var body: some View {
        Button {
            UIPasteboard.general.string = text
            onCopy?()
        } label: {
            Label(label, systemImage: "doc.on.doc")
                .font(.footnote)
        }
        .disabled(text.isEmpty)
        .accessibilityIdentifier(accessibilityId ?? "copy_button")
    }
}

public struct ShareButton: View {
    let text: String
    let fileName: String?

    public init(text: String, fileName: String? = nil) {
        self.text = text
        self.fileName = fileName
    }

    public var body: some View {
        ShareSheetButton(items: [text])
    }
}

public struct ShareSheetButton: View {
    let items: [Any]
    @State private var showing = false

    public init(items: [Any]) {
        self.items = items
    }

    public var body: some View {
        Button {
            showing = true
        } label: {
            Label("Share", systemImage: "square.and.arrow.up")
                .font(.footnote)
        }
        .disabled(items.isEmpty)
        .sheet(isPresented: $showing) {
            ActivityView(activityItems: items)
        }
    }
}

public struct ActivityView: UIViewControllerRepresentable {
    let activityItems: [Any]

    public func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    public func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

public struct ToastOverlayModifier: ViewModifier {
    @Environment(\.devtoysScheme) private var scheme
    @EnvironmentObject private var appState: AppState

    public func body(content: Content) -> some View {
        ZStack(alignment: .bottom) {
            content
            if let msg = appState.toastMessage {
                Text(msg)
                    .font(.subheadline.weight(.medium))
                    .foregroundColor(scheme.onAccentColor)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(scheme.accentColor)
                    .clipShape(Capsule())
                    .shadow(radius: 4)
                    .padding(.bottom, 28)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                    .accessibilityIdentifier("toast_message")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: appState.toastMessage)
    }
}

public extension View {
    func withToastOverlay() -> some View {
        modifier(ToastOverlayModifier())
    }
}

public struct ToolScaffoldView<Content: View>: View {
    @Environment(\.devtoysScheme) private var scheme
    @EnvironmentObject private var appState: AppState
    let descriptor: ToolDescriptor
    let scrollable: Bool
    let content: Content

    public init(descriptor: ToolDescriptor, scrollable: Bool = true, @ViewBuilder content: () -> Content) {
        self.descriptor = descriptor
        self.scrollable = scrollable
        self.content = content()
    }

    private var isFavorite: Bool {
        appState.settings.favoriteTools.contains(descriptor.id)
    }

    public var body: some View {
        Group {
            if scrollable {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        content
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    content
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
            }
        }
        .background(scheme.bgColor.ignoresSafeArea())
        .navigationTitle(descriptor.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    appState.settings.toggleFavorite(descriptor.id)
                } label: {
                    Image(systemName: isFavorite ? "star.fill" : "star")
                        .foregroundColor(isFavorite ? scheme.accentColor : scheme.variantColor)
                }
                .accessibilityLabel(isFavorite ? "Remove from favorites" : "Add to favorites")
                .accessibilityIdentifier("favorite_toggle_\(descriptor.id)")
            }
        }
    }
}

public struct ToolInfoBanner: View {
    @Environment(\.devtoysScheme) private var scheme
    let text: String

    public init(_ text: String) {
        self.text = text
    }

    public var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundColor(scheme.variantColor)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

public struct DocumentFilePicker: UIViewControllerRepresentable {
    let contentTypes: [UTType]
    let onPick: (URL) -> Void

    public init(contentTypes: [UTType], onPick: @escaping (URL) -> Void) {
        self.contentTypes = contentTypes
        self.onPick = onPick
    }

    public func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    public func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: contentTypes, asCopy: true)
        picker.delegate = context.coordinator
        picker.allowsMultipleSelection = false
        return picker
    }

    public func updateUIViewController(_ uiViewController: UIDocumentPickerViewController, context: Context) {}

    public final class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        public func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            if let url = urls.first {
                onPick(url)
            }
        }
    }
}

public struct PickImageView: UIViewControllerRepresentable {
    let onPickImage: (UIImage) -> Void

    public init(onPickImage: @escaping (UIImage) -> Void) {
        self.onPickImage = onPickImage
    }

    public func makeCoordinator() -> Coordinator { Coordinator(onPickImage: onPickImage) }

    public func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary
        picker.delegate = context.coordinator
        return picker
    }

    public func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    public final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onPickImage: (UIImage) -> Void
        init(onPickImage: @escaping (UIImage) -> Void) { self.onPickImage = onPickImage }
        public func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onPickImage(image)
            }
            picker.dismiss(animated: true)
        }
    }
}
