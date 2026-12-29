// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public enum JsonMode: String, CaseIterable, Sendable {
    case format = "FORMAT"
    case escape = "ESCAPE"
    case unescape = "UNESCAPE"

    public var label: String {
        switch self {
        case .format: return "Format"
        case .escape: return "Escape"
        case .unescape: return "Unescape"
        }
    }
}

public struct JsonResult: Equatable, Sendable {
    public let text: String
    public let tree: JsonValue?
    public let notice: String?
    public let error: String?

    public init(text: String, tree: JsonValue? = nil, notice: String? = nil, error: String? = nil) {
        self.text = text
        self.tree = tree
        self.notice = notice
        self.error = error
    }
}

public func runJsonTool(input: String, mode: JsonMode, indent: JsonIndent, sort: Bool, lenient: Bool) throws -> JsonResult {
    switch mode {
    case .escape:
        return JsonResult(text: escapeJsonString(input))
    case .unescape:
        let text: String
        do {
            text = try unescapeJsonString(input)
        } catch let e as ToolError {
            throw ToolError("Not a valid JSON string. \(e.message)")
        }
        if let nested = try? parseJson(text, lenient: lenient),
           nested.isObject || nested.isArray {
            let tree = sort ? sortKeys(nested) : nested
            return JsonResult(text: formatJson(tree, indent: indent), tree: tree, notice: jsonNotice(text, lenient: lenient))
        }
        return JsonResult(text: text)
    case .format:
        do {
            let parsed = try parseJson(input, lenient: lenient)
            let tree = sort ? sortKeys(parsed) : parsed
            return JsonResult(
                text: formatJson(tree, indent: indent),
                tree: tree,
                notice: jsonNotice(input, lenient: lenient)
            )
        } catch let e as JsonParseError {
            let msg = e.message
            let lenientHelps = !lenient && ((try? parseJson(input, lenient: true)) != nil)
            if lenientHelps {
                throw ToolError("\(msg) Fix it there, or turn on Lenient to accept comments, single quotes, unquoted keys and trailing commas.")
            }
            throw ToolError(msg)
        }
    }
}

public func jsonResult(input: String, mode: JsonMode, indent: JsonIndent, sort: Bool, lenient: Bool) -> JsonResult {
    if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return JsonResult(text: "")
    }
    do {
        return try runJsonTool(input: input, mode: mode, indent: indent, sort: sort, lenient: lenient)
    } catch let e as ToolError {
        return JsonResult(text: "", error: "Couldn't parse the input. \(e.message)")
    } catch {
        return JsonResult(text: "", error: "Couldn't parse the input. \(error.localizedDescription)")
    }
}

public struct JsonFormatterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "json-formatter",
        title: "JSON Formatter",
        description: "Format, validate and escape JSON",
        sfSymbol: "curlybraces",
        category: .formatters,
        keywords: ["json", "format", "minify", "validate", "escape", "stringify", "tree", "sort"],
        accepts: [.text],
        fileTypes: ["json", "geojson", "har", "webmanifest"]
    )
    public init() {}
}
