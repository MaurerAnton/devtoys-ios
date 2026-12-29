// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum SharedContent: Hashable, Sendable {
    case text(String)
    case imageData(Data, String)
    case file(name: String, mimeType: String?, data: Data)

    public var kind: ShareKind {
        switch self {
        case .text: return .text
        case .imageData: return .image
        case .file: return .file
        }
    }

    public var fileExtensionLowercased: String {
        guard case let .file(name, _, _) = self else { return "" }
        guard let dot = name.lastIndex(of: "."), dot != name.startIndex else { return "" }
        return String(name[name.index(after: dot)...]).lowercased()
    }

    public var displayName: String? {
        if case let .file(name, _, _) = self { return name }
        return nil
    }
}

public final class SharedDelivery {
    public let content: SharedContent
    private var takenBy = Set<Int>()

    public init(content: SharedContent) {
        self.content = content
    }

    public func take(handler: Int) -> Bool {
        takenBy.insert(handler).inserted
    }
}

public let svgMimeType = "image/svg+xml"

private let textLikeTypes: Set<String> = [
    "application/json", "application/xml", "application/x-yaml", "application/yaml",
    "application/sql", "application/octet-stream"
]

public func shareCandidates(tools: [DevTool], shared: SharedContent) -> [DevTool] {
    switch shared {
    case .file:
        let mime: String? = {
            if case let .file(_, type, _) = shared { return type }
            return nil
        }()
        return fileCandidates(tools: tools, fileExtension: shared.fileExtensionLowercased, mimeType: mime)
    default:
        return tools.filter { $0.descriptor.accepts.contains(shared.kind) }
    }
}

public func fileCandidates(tools: [DevTool], fileExtension: String, mimeType: String?) -> [DevTool] {
    if mimeType == svgMimeType {
        return tools.filter { tool in
            let d = tool.descriptor
            return d.fileTypes.contains("svg") || d.accepts == [.image]
        }
    }
    let maybeText = mimeType == nil || (mimeType?.hasPrefix("text/") == true) || textLikeTypes.contains(mimeType ?? "")
    let exact = tools.filter { $0.descriptor.fileTypes.contains(fileExtension) }
    if !exact.isEmpty {
        return exact
    }
    return tools.filter { tool in
        let d = tool.descriptor
        return d.fileTypes.contains("*") || (maybeText && d.accepts.contains(.text))
    }
}
