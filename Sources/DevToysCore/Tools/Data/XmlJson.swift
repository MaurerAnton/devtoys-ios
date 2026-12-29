// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public func looksLikeJson(_ text: String) -> Bool {
    let s = (text.hasPrefix("\u{FEFF}") ? String(text.dropFirst()) : text).trimmingCharacters(in: .whitespacesAndNewlines)
    return s.hasPrefix("{") || s.hasPrefix("[")
}

public struct Converted: Equatable, Sendable {
    public let text: String
    public let error: String?
    public let notice: String?

    public init(text: String, error: String? = nil, notice: String? = nil) {
        self.text = text
        self.error = error
        self.notice = notice
    }
}

public func convertXmlJson(_ input: String, toXml: Bool, rootName: String) -> Converted {
    if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        return Converted(text: "")
    }
    do {
        if !toXml {
            return Converted(text: try xmlToJson(input))
        } else {
            return Converted(text: try jsonToXml(input, rootName: rootName), notice: jsonNotice(input))
        }
    } catch let e as XmlParseError {
        return Converted(text: "", error: "Couldn't parse the input. \(e.message)")
    } catch let e as JsonParseError {
        return Converted(text: "", error: "Couldn't parse the input. \(e.message)")
    } catch let e as ToolError {
        return Converted(text: "", error: e.message)
    } catch {
        return Converted(text: "", error: error.localizedDescription)
    }
}

public func xmlToJson(_ input: String) throws -> String {
    let doc = try parseXmlDocument(input)
    guard let root = doc.children.first(where: { if case .element = $0.kind { return true }; return false }),
          let rootName = root.name else {
        throw ToolError("No root element found")
    }
    let obj = JsonValue.object([(rootName, xmlElementToJson(root))])
    return formatJson(obj, indent: .two)
}

private func xmlElementToJson(_ element: XmlNode) -> JsonValue {
    var entries: [(String, JsonValue)] = []
    for (k, v) in element.attributes {
        entries.append(("@\(k)", .string(v)))
    }
    var text = ""
    for child in element.children {
        switch child.kind {
        case .element(let name, _, _, let prefix):
            let fullName = prefix != nil ? "\(prefix!):\(name)" : name
            let val = xmlElementToJson(child)
            if let existingIdx = entries.firstIndex(where: { $0.0 == fullName }) {
                if case .array(var arr) = entries[existingIdx].1 {
                    arr.append(val)
                    entries[existingIdx] = (fullName, .array(arr))
                } else {
                    let prev = entries[existingIdx].1
                    entries[existingIdx] = (fullName, .array([prev, val]))
                }
            } else {
                entries.append((fullName, val))
            }
        case .text(let s), .cdata(let s):
            text += s
        default:
            break
        }
    }
    if entries.isEmpty {
        return .string(text)
    }
    if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
        entries.append(("#text", .string(text.trimmingCharacters(in: .whitespacesAndNewlines))))
    }
    return .object(entries)
}

private let xmlNameRegex = try! NSRegularExpression(pattern: #"^[A-Za-z_:][A-Za-z0-9._:-]*$"#)

private func isValidXmlName(_ s: String) -> Bool {
    let ns = s as NSString
    return !s.isEmpty && xmlNameRegex.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) != nil
}

public func jsonToXml(_ input: String, rootName: String) throws -> String {
    let json = try parseJson(input)
    let doc = XmlNode(kind: .document)
    let name = rootName.trimmingCharacters(in: .whitespacesAndNewlines)
    if name.isEmpty {
        guard case .object(let entries) = json, entries.count == 1, !entries[0].0.hasPrefix("@") else {
            throw ToolError("The JSON needs exactly one top-level key to name the root element. Enter a root element name to wrap it.")
        }
        let (key, value) = entries[0]
        if case .array = value {
            throw ToolError("\"\(key)\" holds an array, which would give several root elements. Enter a root element name to wrap it.")
        }
        let root = try makeXmlElement(name: key)
        try fillXml(root, value: value)
        doc.appendChild(root)
    } else {
        let root = try makeXmlElement(name: name)
        try fillXml(root, value: json)
        doc.appendChild(root)
    }
    return serializeXml(doc, indentUnit: "  ")
}

private func makeXmlElement(name: String) throws -> XmlNode {
    guard isValidXmlName(name) else {
        throw ToolError("\"\(name)\" is not a valid XML element name. Rename the key so it starts with a letter or underscore and has no spaces.")
    }
    return XmlNode(kind: .element(name: name, attributes: [], namespaceURI: nil, prefix: nil))
}

private func fillXml(_ element: XmlNode, value: JsonValue) throws {
    switch value {
    case .null:
        break
    case .bool, .number, .string:
        element.appendChild(XmlNode(kind: .text(value.scalarText())))
    case .array(let items):
        for item in items {
            let child = try makeXmlElement(name: "item")
            try fillXml(child, value: item)
            element.appendChild(child)
        }
    case .object(let entries):
        var attrs = element.attributes
        var textParts: [String] = []
        for (key, v) in entries {
            if key.hasPrefix("@") {
                let attrName = String(key.dropFirst())
                guard isValidXmlName(attrName) else {
                    throw ToolError("\"\(attrName)\" is not a valid XML attribute name. Rename the key.")
                }
                attrs.append((attrName, v.isPrimitive ? v.scalarText() : formatJson(v, indent: .minify)))
                element.kind = .element(
                    name: element.name ?? "",
                    attributes: attrs,
                    namespaceURI: element.namespaceURI,
                    prefix: element.prefix
                )
            } else if key == "#text" {
                textParts.append(v.isPrimitive ? v.scalarText() : formatJson(v, indent: .minify))
            } else if case .array(let items) = v, !items.isEmpty {
                for item in items {
                    let child = try makeXmlElement(name: key)
                    try fillXml(child, value: item)
                    element.appendChild(child)
                }
            } else {
                let child = try makeXmlElement(name: key)
                try fillXml(child, value: v)
                element.appendChild(child)
            }
        }
        for tp in textParts {
            element.appendChild(XmlNode(kind: .text(tp)))
        }
    }
}

public struct XmlJsonTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "xml-json",
        title: "XML ↔ JSON",
        description: "Convert between XML and JSON",
        sfSymbol: "arrow.left.arrow.right",
        category: .converters,
        keywords: ["xml", "json", "converter", "soap", "rss"],
        accepts: [.text]
    )
    public init() {}
}
