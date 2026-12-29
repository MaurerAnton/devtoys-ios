// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum ToolCategory: String, CaseIterable, Comparable, Sendable {
    case converters = "CONVERTERS"
    case encodersDecoders = "ENCODERS_DECODERS"
    case formatters = "FORMATTERS"
    case generators = "GENERATORS"
    case cryptography = "CRYPTOGRAPHY"
    case text = "TEXT"
    case networkSystem = "NETWORK_SYSTEM"
    case graphics = "GRAPHICS"

    public var label: String {
        switch self {
        case .converters: return "Converters"
        case .encodersDecoders: return "Encoders & decoders"
        case .formatters: return "Formatters"
        case .generators: return "Generators"
        case .cryptography: return "Cryptography"
        case .text: return "Text"
        case .networkSystem: return "Network & system"
        case .graphics: return "Graphics"
        }
    }

    public var sortOrder: Int {
        switch self {
        case .converters: return 0
        case .encodersDecoders: return 1
        case .formatters: return 2
        case .generators: return 3
        case .cryptography: return 4
        case .text: return 5
        case .networkSystem: return 6
        case .graphics: return 7
        }
    }

    public static func < (lhs: ToolCategory, rhs: ToolCategory) -> Bool {
        lhs.sortOrder < rhs.sortOrder
    }
}

public enum ShareKind: String, Hashable, Sendable {
    case text = "TEXT"
    case image = "IMAGE"
    case file = "FILE"
}

public struct ToolDescriptor: Hashable, Sendable {
    public let id: String
    public let title: String
    public let description: String
    public let sfSymbol: String
    public let category: ToolCategory
    public let keywords: [String]
    public let accepts: Set<ShareKind>
    public let fileTypes: Set<String>

    public init(
        id: String,
        title: String,
        description: String,
        sfSymbol: String,
        category: ToolCategory,
        keywords: [String],
        accepts: Set<ShareKind> = [],
        fileTypes: Set<String> = []
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.sfSymbol = sfSymbol
        self.category = category
        self.keywords = keywords
        self.accepts = accepts
        self.fileTypes = fileTypes
    }
}

public protocol DevTool {
    var descriptor: ToolDescriptor { get }
}

public final class ToolRegistry {
    public let tools: [DevTool]

    public init(tools: [DevTool]) {
        self.tools = tools
    }

    public func toolById(_ id: String) -> DevTool? {
        tools.first { $0.descriptor.id == id }
    }

    public func toolsInCategory(_ category: ToolCategory) -> [DevTool] {
        tools.filter { $0.descriptor.category == category }
    }

    public func groupedByCategory() -> [(ToolCategory, [DevTool])] {
        let grouped = Dictionary(grouping: tools) { $0.descriptor.category }
        return grouped.keys.sorted().map { ($0, grouped[$0] ?? []) }
    }
}
