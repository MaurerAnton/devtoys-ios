// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public final class XmlNode {
    public enum Kind {
        case document
        case element(name: String, attributes: [(String, String)], namespaceURI: String?, prefix: String?)
        case text(String)
        case cdata(String)
        case comment(String)
        case doctype(name: String, publicId: String?, systemId: String?)
        case processingInstruction(target: String, data: String)
    }

    public var kind: Kind
    public var children: [XmlNode] = []
    public weak var parent: XmlNode?

    public init(kind: Kind) {
        self.kind = kind
    }

    public var name: String? {
        if case .element(let name, _, _, _) = kind { return name }
        return nil
    }

    public var nodeName: String? {
        switch kind {
        case .element(let name, _, _, _): return name
        case .text: return "#text"
        case .cdata: return "#cdata-section"
        case .comment: return "#comment"
        case .doctype(let name, _, _): return name
        case .document: return "#document"
        case .processingInstruction(let target, _): return target
        }
    }

    public var nodeValue: String? {
        switch kind {
        case .text(let s), .cdata(let s), .comment(let s): return s
        case .element(_, let attrs, _, _):
            return attrs.first(where: { $0.0 == "xml:space" })?.1
        default: return nil
        }
    }

    public var textContent: String? {
        switch kind {
        case .text(let s), .cdata(let s): return s
        case .element, .document:
            return children.compactMap { $0.textContent }.joined()
        case .comment, .doctype, .processingInstruction: return nil
        }
    }

    public var attributes: [(String, String)] {
        if case .element(_, let attrs, _, _) = kind { return attrs }
        return []
    }

    public var namespaceURI: String? {
        switch kind {
        case .element(_, _, let uri, _): return uri
        case .element(_, _, _, let prefix):
            if prefix == nil { return nil }
            return nil
        default: return nil
        }
    }

    public var prefix: String? {
        if case .element(_, _, _, let prefix) = kind { return prefix }
        return nil
    }

    public var firstChild: XmlNode? { children.first }
    public var lastChild: XmlNode? { children.last }

    public func appendChild(_ child: XmlNode) {
        child.parent = self
        children.append(child)
    }

    public func insertBefore(_ child: XmlNode, before sibling: XmlNode) {
        child.parent = self
        if let idx = children.firstIndex(where: { $0 === sibling }) {
            children.insert(child, at: idx)
        } else {
            children.append(child)
        }
    }

    public func removeChild(_ child: XmlNode) {
        children.removeAll { $0 === child }
        child.parent = nil
    }

    public func getAttribute(_ name: String) -> String? {
        attributes.first(where: { $0.0 == name })?.1
    }

    public func elementsByTagName(_ tag: String) -> [XmlNode] {
        var out: [XmlNode] = []
        func walk(_ n: XmlNode) {
            if case .element(let name, _, _, _) = n.kind {
                if tag == "*" || name == tag {
                    out.append(n)
                }
            }
            for c in n.children { walk(c) }
        }
        walk(self)
        return out
    }
}

private let xmlSelfClosingTags: Set<String> = ["area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr"]

public func hasInternalDtdSubset(_ input: String) -> Bool {
    let chars = Array(input)
    var i = (chars.first == "\u{FEFF}") ? 1 : 0
    while i < chars.count {
        while i < chars.count && chars[i].isWhitespace { i += 1 }
        if i + 1 < chars.count && chars[i] == "<" && chars[i + 1] == "?" {
            var j = i + 2
            while j + 1 < chars.count && !(chars[j] == "?" && chars[j + 1] == ">") { j += 1 }
            if j + 1 >= chars.count { return false }
            i = j + 2
        } else if i + 3 < chars.count && String(chars[i..<(i + 4)]) == "<!--" {
            var j = i + 4
            while j + 2 < chars.count && !(chars[j] == "-" && chars[j + 1] == "-" && chars[j + 2] == ">") { j += 1 }
            if j + 2 >= chars.count { return false }
            i = j + 3
        } else if i + 8 < chars.count && String(chars[i..<(i + 9)]) == "<!DOCTYPE" {
            var quote: Character? = nil
            var j = i + 9
            while j < chars.count {
                let c = chars[j]
                if let q = quote {
                    if c == q { quote = nil }
                } else if c == "\"" || c == "'" {
                    quote = c
                } else if c == "[" {
                    return true
                } else if c == ">" {
                    return false
                }
                j += 1
            }
            return false
        } else {
            return false
        }
    }
    return false
}

public struct XmlParseError: Error, LocalizedError, Equatable {
    public let line: Int
    public let column: Int
    public let reason: String
    public var message: String {
        if line > 0 { return "Line \(line), column \(column): \(reason)" }
        return reason
    }
    public var errorDescription: String? { message }
}

private func decodeXmlEntities(_ s: String) -> String {
    var out = ""
    var i = s.startIndex
    while i < s.endIndex {
        if s[i] == "&" {
            if let semi = s[i...].firstIndex(of: ";") {
                let body = String(s[s.index(after: i)..<semi])
                if body.hasPrefix("#x") || body.hasPrefix("#X") {
                    if let cp = UInt32(body.dropFirst(2), radix: 16), let sc = UnicodeScalar(cp) {
                        out.unicodeScalars.append(sc)
                        i = s.index(after: semi)
                        continue
                    }
                } else if body.hasPrefix("#") {
                    if let cp = UInt32(body.dropFirst(), radix: 10), let sc = UnicodeScalar(cp) {
                        out.unicodeScalars.append(sc)
                        i = s.index(after: semi)
                        continue
                    }
                } else {
                    switch body {
                    case "lt": out.append("<"); i = s.index(after: semi); continue
                    case "gt": out.append(">"); i = s.index(after: semi); continue
                    case "amp": out.append("&"); i = s.index(after: semi); continue
                    case "quot": out.append("\""); i = s.index(after: semi); continue
                    case "apos": out.append("'"); i = s.index(after: semi); continue
                    default: break
                    }
                }
            }
        }
        out.append(s[i])
        i = s.index(after: i)
    }
    return out
}

private func escapeXmlText(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
}

private func escapeXmlAttr(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
}

public func parseXmlDocument(_ input: String) throws -> XmlNode {
    if hasInternalDtdSubset(input) {
        throw XmlParseError(line: 0, column: 0, reason: "DTD internal subsets are not supported")
    }
    let chars = Array(input.hasPrefix("\u{FEFF}") ? String(input.dropFirst()) : input)
    let doc = XmlNode(kind: .document)
    var stack: [XmlNode] = [doc]
    var i = 0
    var line = 1
    var col = 1
    let n = chars.count

    func advance(_ count: Int = 1) {
        for _ in 0..<count where i < n {
            if chars[i] == "\n" {
                line += 1; col = 1
            } else {
                col += 1
            }
            i += 1
        }
    }

    func readTag() throws -> String {
        var out = ""
        while i < n && chars[i] != ">" {
            out.append(chars[i])
            advance()
        }
        guard i < n && chars[i] == ">" else {
            throw XmlParseError(line: line, column: col, reason: "Unclosed tag")
        }
        advance()
        return out
    }

    while i < n {
        if chars[i] == "<" {
            // Comment
            if i + 3 < n && chars[i + 1] == "!" && chars[i + 2] == "-" && chars[i + 3] == "-" {
                let startLine = line, startCol = col
                advance(4)
                var text = ""
                var closed = false
                while i + 2 < n {
                    if chars[i] == "-" && chars[i + 1] == "-" && chars[i + 2] == ">" {
                        advance(3)
                        closed = true
                        break
                    }
                    text.append(chars[i])
                    advance()
                }
                if !closed {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Unterminated comment")
                }
                stack.last!.appendChild(XmlNode(kind: .comment(text)))
                continue
            }
            // CDATA
            if i + 8 < n && String(chars[i..<(i + 9)]) == "<![CDATA[" {
                let startLine = line, startCol = col
                advance(9)
                var text = ""
                var closed = false
                while i + 2 < n {
                    if chars[i] == "]" && chars[i + 1] == "]" && chars[i + 2] == ">" {
                        advance(3)
                        closed = true
                        break
                    }
                    text.append(chars[i])
                    advance()
                }
                if !closed {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Unterminated CDATA")
                }
                stack.last!.appendChild(XmlNode(kind: .cdata(text)))
                continue
            }
            // Processing instruction
            if i + 1 < n && chars[i + 1] == "?" {
                let startLine = line, startCol = col
                advance(2)
                var body = ""
                var closed = false
                while i + 1 < n {
                    if chars[i] == "?" && chars[i + 1] == ">" {
                        advance(2)
                        closed = true
                        break
                    }
                    body.append(chars[i])
                    advance()
                }
                if !closed {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Unterminated processing instruction")
                }
                let parts = body.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
                let target = parts.first.map(String.init) ?? ""
                let data = parts.count > 1 ? String(parts[1]) : ""
                stack.last!.appendChild(XmlNode(kind: .processingInstruction(target: target, data: data)))
                continue
            }
            // DOCTYPE
            if i + 8 < n && String(chars[i..<(i + 9)]).uppercased() == "<!DOCTYPE" {
                advance(9)
                var body = ""
                var quote: Character? = nil
                while i < n {
                    let c = chars[i]
                    if let q = quote {
                        if c == q { quote = nil }
                        body.append(c)
                        advance()
                    } else if c == "\"" || c == "'" {
                        quote = c
                        body.append(c)
                        advance()
                    } else if c == ">" {
                        advance()
                        break
                    } else {
                        body.append(c)
                        advance()
                    }
                }
                let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = trimmed.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? ""
                var pubId: String? = nil
                var sysId: String? = nil
                if let pubRange = trimmed.range(of: "PUBLIC") {
                    let rest = trimmed[pubRange.upperBound...].trimmingCharacters(in: .whitespaces)
                    let quotes = rest.split(separator: "\"").count - 1
                    if quotes >= 2 {
                        let ids = rest.components(separatedBy: "\"")
                        if ids.count >= 3 { pubId = ids[1] }
                        if ids.count >= 4 { sysId = ids[3].trimmingCharacters(in: .whitespaces) }
                    }
                } else if let sysRange = trimmed.range(of: "SYSTEM") {
                    let rest = trimmed[sysRange.upperBound...].trimmingCharacters(in: .whitespaces)
                    let ids = rest.components(separatedBy: "\"")
                    if ids.count >= 3 { sysId = ids[1] }
                }
                doc.appendChild(XmlNode(kind: .doctype(name: name, publicId: pubId, systemId: sysId)))
                continue
            }
            // Close tag
            if i + 1 < n && chars[i + 1] == "/" {
                let startLine = line, startCol = col
                advance(2)
                let raw = try readTag()
                let closeName = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard stack.count > 1 else {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Unexpected closing tag </\(closeName)>")
                }
                let top = stack.removeLast()
                if top.name != closeName {
                    throw XmlParseError(line: startLine, column: startCol, reason: "expected </\(top.name ?? "")> but found </\(closeName)>")
                }
                continue
            }
            // Open tag
            let startLine = line, startCol = col
            advance()
            let raw = try readTag()
            var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            var selfClosing = false
            if trimmed.hasSuffix("/") {
                selfClosing = true
                trimmed.removeLast()
                trimmed = trimmed.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            // Parse name and attributes
            let nameChars = trimmed.prefix { !$0.isWhitespace }
            let tagName = String(nameChars)
            guard !tagName.isEmpty else {
                throw XmlParseError(line: startLine, column: startCol, reason: "Empty element name")
            }
            var rest = String(trimmed.dropFirst(tagName.count)).trimmingCharacters(in: .whitespaces)
            var attrs: [(String, String)] = []
            while !rest.isEmpty {
                let attrNameChars = rest.prefix { !$0.isWhitespace && $0 != "=" }
                let attrName = String(attrNameChars)
                guard !attrName.isEmpty else {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Malformed attribute")
                }
                rest = String(rest.dropFirst(attrName.count)).trimmingCharacters(in: .whitespaces)
                guard rest.hasPrefix("=") else {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Expected '=' after attribute \(attrName)")
                }
                rest = String(rest.dropFirst()).trimmingCharacters(in: .whitespaces)
                guard let quote = rest.first, quote == "\"" || quote == "'" else {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Expected quoted value for \(attrName)")
                }
                rest = String(rest.dropFirst())
                guard let closeIdx = rest.firstIndex(of: quote) else {
                    throw XmlParseError(line: startLine, column: startCol, reason: "Unterminated attribute value")
                }
                let rawVal = String(rest[..<closeIdx])
                attrs.append((attrName, decodeXmlEntities(rawVal)))
                rest = String(rest[rest.index(after: closeIdx)...]).trimmingCharacters(in: .whitespaces)
            }
            let parts = tagName.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            let prefix: String? = parts.count == 2 ? String(parts[0]) : nil
            let localName = parts.count == 2 ? String(parts[1]) : tagName
            let node = XmlNode(kind: .element(name: localName, attributes: attrs, namespaceURI: nil, prefix: prefix))
            // Resolve namespace URI from in-scope xmlns declarations
            let xmlnsKey = prefix == nil ? "xmlns" : "xmlns:\(prefix!)"
            var nsURI: String? = attrs.first(where: { $0.0 == xmlnsKey })?.1
            var cursor: XmlNode? = stack.last
            while nsURI == nil, let cur = cursor, let attrsCur = Optional(cur.attributes) {
                nsURI = attrsCur.first(where: { $0.0 == xmlnsKey })?.1
                if nsURI == nil && prefix == nil {
                    nsURI = attrsCur.first(where: { $0.0 == "xmlns" })?.1
                }
                cursor = cur.parent
            }
            node.kind = .element(name: localName, attributes: attrs, namespaceURI: nsURI, prefix: prefix)
            stack.last!.appendChild(node)
            if !selfClosing {
                stack.append(node)
            }
            continue
        } else {
            let start = i
            while i < n && chars[i] != "<" {
                advance()
            }
            let raw = String(chars[start..<i])
            let text = decodeXmlEntities(raw)
            stack.last!.appendChild(XmlNode(kind: .text(text)))
        }
    }
    if stack.count > 1 {
        let unclosed = stack.last?.name ?? "element"
        throw XmlParseError(line: line, column: col, reason: "Unclosed tag <\(unclosed)>")
    }
    if doc.elementsByTagName("*").isEmpty {
        throw XmlParseError(line: line, column: col, reason: "No root element found")
    }
    return doc
}

private func hasTextContent(_ children: [XmlNode]) -> Bool {
    children.contains { node in
        switch node.kind {
        case .cdata: return true
        case .text(let s): return !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        default: return false
        }
    }
}

private func preservesSpace(_ node: XmlNode, inherited: Bool) -> Bool {
    switch node.getAttribute("xml:space") {
    case "preserve": return true
    case "default": return false
    default: return inherited
    }
}

private func isOnlyText(_ children: [XmlNode]) -> Bool {
    !children.isEmpty && children.allSatisfy {
        if case .text = $0.kind { return true }
        return false
    }
}

private func indentElement(_ element: XmlNode, depth: Int, unit: String, preserve: Bool) {
    let children = element.children
    let keep = preservesSpace(element, inherited: preserve)
    if keep {
        for c in children {
            if case .element = c.kind {
                indentElement(c, depth: depth + 1, unit: unit, preserve: keep)
            }
        }
        return
    }
    if hasTextContent(children) || isOnlyText(children) { return }
    element.children.removeAll {
        if case .text = $0.kind { return true }
        return false
    }
    let nonText = element.children
    element.children.removeAll()
    for child in nonText {
        element.appendChild(XmlNode(kind: .text("\n" + String(repeating: unit, count: depth + 1))))
        if case .element = child.kind {
            indentElement(child, depth: depth + 1, unit: unit, preserve: keep)
        }
        element.appendChild(child)
    }
    element.appendChild(XmlNode(kind: .text("\n" + String(repeating: unit, count: depth))))
}

private func minifyNode(_ node: XmlNode, preserve: Bool) {
    let children = node.children
    let keep = preservesSpace(node, inherited: preserve)
    let dropText = !keep && !hasTextContent(children) && !isOnlyText(children)
    var kept: [XmlNode] = []
    for child in children {
        switch child.kind {
        case .comment:
            continue
        case .text where dropText:
            continue
        case .element:
            minifyNode(child, preserve: keep)
            kept.append(child)
        default:
            kept.append(child)
        }
    }
    node.children = kept
}

public func serializeXmlNode(_ node: XmlNode) -> String {
    switch node.kind {
    case .document:
        return node.children.map(serializeXmlNode).joined()
    case .text(let s):
        return escapeXmlText(s)
    case .cdata(let s):
        return "<![CDATA[\(s)]]>"
    case .comment(let s):
        return "<!--\(s)-->"
    case .processingInstruction(let target, let data):
        let full = "<?\(target)"
        return data.isEmpty ? full + "?>" : full + " " + data + "?>"
    case .doctype(let name, let pubId, let sysId):
        func quoteId(_ s: String) -> String { s.contains("\"") ? "'\(s)'" : "\"\(s)\"" }
        if let pub = pubId {
            return "<!DOCTYPE \(name) PUBLIC \(quoteId(pub))" + (sysId.map { " " + quoteId($0) } ?? "") + ">"
        } else if let sys = sysId {
            return "<!DOCTYPE \(name) SYSTEM \(quoteId(sys))>"
        }
        return "<!DOCTYPE \(name)>"
    case .element(let name, let attributes, _, let prefix):
        let fullName = prefix != nil ? "\(prefix!):\(name)" : name
        var out = "<\(fullName)"
        for (k, v) in attributes {
            out += " \(k)=\"\(escapeXmlAttr(v))\""
        }
        if node.children.isEmpty {
            out += "></\(fullName)>"
        } else {
            out += ">"
            for c in node.children { out += serializeXmlNode(c) }
            out += "</\(fullName)>"
        }
        return out
    }
}

public func serializeXml(_ doc: XmlNode, indentUnit: String?) -> String {
    if let unit = indentUnit {
        if let root = doc.children.first(where: { if case .element = $0.kind { return true }; return false }) {
            indentElement(root, depth: 0, unit: unit, preserve: false)
        }
    } else {
        for c in doc.children { minifyNode(c, preserve: false) }
    }
    var parts: [String] = ["<?xml version=\"1.0\" encoding=\"UTF-8\"?>"]
    for child in doc.children {
        parts.append(serializeXmlNode(child))
    }
    return parts.joined(separator: indentUnit == nil ? "" : "\n")
}

public func formatXml(_ input: String, indentUnit: String? = "  ") -> String {
    do {
        let doc = try parseXmlDocument(input)
        return serializeXml(doc, indentUnit: indentUnit)
    } catch let e as XmlParseError {
        return "Error: \(e.message)"
    } catch {
        return "Error: \(error.localizedDescription)"
    }
}

// MARK: - XPath 1.0 Evaluator

public struct XPathResult: Equatable, Sendable {
    public let label: String
    public let text: String
    public let error: String?

    public init(label: String, text: String, error: String? = nil) {
        self.label = label
        self.text = text
        self.error = error
    }
}

private let maxXPathNodes = 200

private enum XPathValue {
    case nodes([XPathNode])
    case string(String)
    case number(Double)
    case bool(Bool)
}

private struct XPathNode {
    let node: XmlNode
    let attrName: String?
    let attrValue: String?
    let isAttribute: Bool
    let isText: Bool
    let isComment: Bool
    let isDocument: Bool

    var stringValue: String {
        if isAttribute { return attrValue ?? "" }
        if isText || isComment { return node.nodeValue ?? "" }
        if isDocument { return node.textContent ?? "" }
        return node.textContent ?? ""
    }
}

private struct XPathParser {
    let expr: String
    var pos = 0
    let root: XmlNode
    let doc: XmlNode

    init(expr: String, doc: XmlNode) {
        self.expr = expr
        self.doc = doc
        self.root = doc.children.first(where: { if case .element = $0.kind { return true }; return false }) ?? doc
    }

    mutating func skipWs() {
        while pos < expr.count {
            let idx = expr.index(expr.startIndex, offsetBy: pos)
            if expr[idx].isWhitespace { pos += 1 } else { break }
        }
    }

    var peekChar: Character? {
        guard pos < expr.count else { return nil }
        return expr[expr.index(expr.startIndex, offsetBy: pos)]
    }

    mutating func consume(_ s: String) -> Bool {
        skipWs()
        guard expr.count - pos >= s.count else { return false }
        let start = expr.index(expr.startIndex, offsetBy: pos)
        let end = expr.index(start, offsetBy: s.count)
        if String(expr[start..<end]) == s {
            pos += s.count
            return true
        }
        return false
    }

    mutating func parseExpr() throws -> XPathValue {
        return try parseOr()
    }

    mutating func parseOr() throws -> XPathValue {
        var left = try parseAnd()
        while consume("or") {
            let right = try parseAnd()
            left = .bool(truthy(left) || truthy(right))
        }
        return left
    }

    mutating func parseAnd() throws -> XPathValue {
        var left = try parseEquality()
        while consume("and") {
            let right = try parseEquality()
            left = .bool(truthy(left) && truthy(right))
        }
        return left
    }

    mutating func parseEquality() throws -> XPathValue {
        var left = try parseRelational()
        while true {
            if consume("=") {
                let right = try parseRelational()
                left = .bool(equalValues(left, right))
            } else if consume("!=") {
                let right = try parseRelational()
                left = .bool(!equalValues(left, right))
            } else {
                break
            }
        }
        return left
    }

    mutating func parseRelational() throws -> XPathValue {
        var left = try parseAdditive()
        while true {
            if consume("<=") {
                let right = try parseAdditive()
                left = .bool(toNumber(left) <= toNumber(right))
            } else if consume(">=") {
                let right = try parseAdditive()
                left = .bool(toNumber(left) >= toNumber(right))
            } else if consume("<") {
                let right = try parseAdditive()
                left = .bool(toNumber(left) < toNumber(right))
            } else if consume(">") {
                let right = try parseAdditive()
                left = .bool(toNumber(left) > toNumber(right))
            } else {
                break
            }
        }
        return left
    }

    mutating func parseAdditive() throws -> XPathValue {
        var left = try parseMultiplicative()
        while true {
            if consume("+") {
                let right = try parseMultiplicative()
                left = .number(toNumber(left) + toNumber(right))
            } else if consume("-") {
                let right = try parseMultiplicative()
                left = .number(toNumber(left) - toNumber(right))
            } else {
                break
            }
        }
        return left
    }

    mutating func parseMultiplicative() throws -> XPathValue {
        var left = try parseUnary()
        while true {
            if consume("*") {
                let right = try parseUnary()
                left = .number(toNumber(left) * toNumber(right))
            } else if consume("div") {
                let right = try parseUnary()
                let d = toNumber(right)
                left = .number(d == 0 ? .nan : toNumber(left) / d)
            } else if consume("mod") {
                let right = try parseUnary()
                let d = toNumber(right)
                left = .number(d == 0 ? .nan : toNumber(left).truncatingRemainder(dividingBy: d))
            } else {
                break
            }
        }
        return left
    }

    mutating func parseUnary() throws -> XPathValue {
        if consume("-") {
            return .number(-toNumber(try parseUnary()))
        }
        return try parseUnion()
    }

    mutating func parseUnion() throws -> XPathValue {
        var left = try parsePath()
        while consume("|") {
            let right = try parsePath()
            if case .nodes(let a) = left, case .nodes(let b) = right {
                left = .nodes(a + b)
            }
        }
        return left
    }

    mutating func parsePath() throws -> XPathValue {
        skipWs()
        if let ch = peekChar, ch == "(" {
            _ = consume("(")
            let v = try parseExpr()
            guard consume(")") else { throw ToolError("Unclosed parenthesis in XPath.") }
            return v
        }
        // Check for function call like count(...), string(...), boolean(...)
        let save = pos
        if let fn = readIdentifier(), peekChar == "(" {
            _ = consume("(")
            var args: [XPathValue] = []
            if !consume(")") {
                while true {
                    args.append(try parseExpr())
                    if consume(",") { continue }
                    guard consume(")") else { throw ToolError("Unclosed function call \(fn)( in XPath.") }
                    break
                }
            }
            return try evalFunction(fn, args)
        }
        pos = save
        return try parseLocationPath()
    }

    func evalFunction(_ name: String, _ args: [XPathValue]) throws -> XPathValue {
        switch name {
        case "count":
            if args.count == 1, case .nodes(let n) = args[0] { return .number(Double(n.count)) }
            return .number(0)
        case "string":
            if args.count == 1 { return .string(toStringValue(args[0])) }
            return .string(root.textContent ?? "")
        case "boolean":
            if args.count == 1 { return .bool(truthy(args[0])) }
            return .bool(false)
        case "number":
            if args.count == 1 { return .number(toNumber(args[0])) }
            return .number(.nan)
        case "not":
            if args.count == 1 { return .bool(!truthy(args[0])) }
            return .bool(false)
        case "name", "local-name":
            if args.count == 1, case .nodes(let n) = args[0], let first = n.first {
                return .string(first.node.name ?? first.node.nodeName ?? "")
            }
            return .string(root.name ?? "")
        case "text":
            if args.count == 1, case .nodes(let n) = args[0] {
                return .string(n.map { $0.stringValue }.joined())
            }
            return .string("")
        default:
            throw ToolError("Unknown XPath function \(name).")
        }
    }

    mutating func parseLocationPath() throws -> XPathValue {
        skipWs()
        var nodes: [XPathNode] = []
        if consume("//") {
            let rootNode = XPathNode(node: doc, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: true)
            nodes = descendantsOrSelf([rootNode])
        } else if consume("/") {
            let rootNode = XPathNode(node: doc, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: true)
            nodes = [rootNode]
        } else if consume(".") {
            let rootNode = XPathNode(node: doc, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: true)
            nodes = [rootNode]
        } else {
            let rootNode = XPathNode(node: doc, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: true)
            nodes = [rootNode]
        }
        while true {
            skipWs()
            if consume("//") {
                nodes = descendantsOrSelf(nodes)
                if let step = try parseStep() {
                    nodes = applyStep(step, to: nodes)
                }
            } else if consume("/") {
                if let step = try parseStep() {
                    nodes = applyStep(step, to: nodes)
                }
            } else if pos == 0 || expr[expr.index(expr.startIndex, offsetBy: pos - 1)] != "/" {
                // First step (no leading slash)
                if pos == 0, let step = try parseStep() {
                    let docNode = XPathNode(node: doc, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: true)
                    nodes = applyStep(step, to: [docNode])
                } else {
                    break
                }
            } else {
                break
            }
        }
        return .nodes(nodes)
    }

    mutating func parseStep() throws -> XPathStep? {
        skipWs()
        if let ch = peekChar, ch == "@" {
            _ = consume("@")
            guard let name = readName() else { throw ToolError("Expected attribute name after @.") }
            var predicate: XPathPredicate? = nil
            if let pred = try parsePredicate() { predicate = pred }
            return XPathStep(axis: .attribute, name: name, predicate: predicate)
        }
        if let ch = peekChar, ch == "*" {
            _ = consume("*")
            var predicate: XPathPredicate? = nil
            if let pred = try parsePredicate() { predicate = pred }
            return XPathStep(axis: .child, name: "*", predicate: predicate)
        }
        if let name = readName() {
            var axis: XPathAxis = .child
            if consume("::") {
                switch name {
                case "child": axis = .child
                case "descendant": axis = .descendant
                case "descendant-or-self": axis = .descendantOrSelf
                case "self": axis = .selfAxis
                case "parent": axis = .parent
                case "attribute": axis = .attribute
                case "text": axis = .text
                default: axis = .child
                }
                if axis == .text {
                    return XPathStep(axis: .text, name: "text()", predicate: nil)
                }
                guard let realName = readName() ?? (peekChar == "*" ? (consume("*") ? "*" : nil) : nil) else {
                    throw ToolError("Expected node name after \(name)::")
                }
                var predicate: XPathPredicate? = nil
                if let pred = try parsePredicate() { predicate = pred }
                return XPathStep(axis: axis, name: realName, predicate: predicate)
            }
            var predicate: XPathPredicate? = nil
            if let pred = try parsePredicate() { predicate = pred }
            return XPathStep(axis: .child, name: name, predicate: predicate)
        }
        return nil
    }

    mutating func parsePredicate() throws -> XPathPredicate? {
        skipWs()
        guard peekChar == "[" else { return nil }
        _ = consume("[")
        let startPos = pos
        // Find matching ']'
        var depth = 1
        while pos < expr.count && depth > 0 {
            let idx = expr.index(expr.startIndex, offsetBy: pos)
            if expr[idx] == "[" { depth += 1 }
            else if expr[idx] == "]" { depth -= 1; if depth == 0 { break } }
            pos += 1
        }
        let endIdx = expr.index(expr.startIndex, offsetBy: pos)
        let startIdx = expr.index(expr.startIndex, offsetBy: startPos)
        let inner = String(expr[startIdx..<endIdx]).trimmingCharacters(in: .whitespaces)
        guard consume("]") else { throw ToolError("Unclosed '[' in XPath predicate.") }
        if let n = Int(inner) {
            return .position(n)
        }
        return .expression(inner)
    }

    mutating func readIdentifier() -> String? {
        skipWs()
        var out = ""
        while pos < expr.count {
            let idx = expr.index(expr.startIndex, offsetBy: pos)
            let c = expr[idx]
            if c.isLetter || c == "_" || c == "-" || (!out.isEmpty && c.isNumber) {
                out.append(c)
                pos += 1
            } else {
                break
            }
        }
        return out.isEmpty ? nil : out
    }

    mutating func readName() -> String? {
        skipWs()
        var out = ""
        while pos < expr.count {
            let idx = expr.index(expr.startIndex, offsetBy: pos)
            let c = expr[idx]
            if c.isLetter || c.isNumber || c == "_" || c == "-" || c == "." || c == ":" {
                out.append(c)
                pos += 1
            } else {
                break
            }
        }
        return out.isEmpty ? nil : out
    }
}

private enum XPathAxis {
    case child, descendant, descendantOrSelf, selfAxis, parent, attribute, text
}

private enum XPathPredicate {
    case position(Int)
    case expression(String)
}

private struct XPathStep {
    let axis: XPathAxis
    let name: String
    let predicate: XPathPredicate?
}

private func descendantsOrSelf(_ nodes: [XPathNode]) -> [XPathNode] {
    var out: [XPathNode] = []
    func walk(_ n: XPathNode) {
        out.append(n)
        for c in n.node.children {
            walk(XPathNode(node: c, attrName: nil, attrValue: nil, isAttribute: false, isText: isTextNode(c), isComment: isCommentNode(c), isDocument: false))
        }
    }
    for n in nodes { walk(n) }
    return out
}

private func isTextNode(_ n: XmlNode) -> Bool {
    switch n.kind {
    case .text, .cdata: return true
    default: return false
    }
}

private func isCommentNode(_ n: XmlNode) -> Bool {
    if case .comment = n.kind { return true }
    return false
}

private func localPartMatch(_ name: String, localName: String, prefix: String?, uri: String?) -> Bool {
    if name == "*" { return true }
    if name.contains(":") {
        let parts = name.split(separator: ":", maxSplits: 1).map(String.init)
        return parts[0] == prefix && parts[1] == localName
    }
    return name == localName
}

private func applyStep(_ step: XPathStep, to nodes: [XPathNode]) -> [XPathNode] {
    var rawResults: [XPathNode] = []
    for n in nodes {
        switch step.axis {
        case .child:
            if step.name == "text()" {
                for c in n.node.children where isTextNode(c) {
                    rawResults.append(XPathNode(node: c, attrName: nil, attrValue: nil, isAttribute: false, isText: true, isComment: false, isDocument: false))
                }
            } else {
                let children = n.isDocument ? n.node.children : n.node.children
                for c in children {
                    if case .element(let localName, _, _, let prefix) = c.kind {
                        if localPartMatch(step.name, localName: localName, prefix: prefix, uri: nil) {
                            rawResults.append(XPathNode(node: c, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: false))
                        }
                    }
                }
            }
        case .descendant, .descendantOrSelf:
            let pool = step.axis == .descendantOrSelf ? descendantsOrSelf([n]) : n.node.children.map {
                XPathNode(node: $0, attrName: nil, attrValue: nil, isAttribute: false, isText: isTextNode($0), isComment: isCommentNode($0), isDocument: false)
            }
            let expanded = step.axis == .descendant ? descendantsOrSelf(pool) : pool
            for c in expanded {
                if step.axis == .descendantOrSelf && c.node === n.node { continue }
                if step.name == "text()" {
                    if c.isText {
                        rawResults.append(c)
                    }
                } else if case .element(let localName, _, _, let prefix) = c.node.kind {
                    if localPartMatch(step.name, localName: localName, prefix: prefix, uri: nil) {
                        rawResults.append(XPathNode(node: c.node, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: false))
                    }
                }
            }
        case .selfAxis:
            if case .element(let localName, _, _, let prefix) = n.node.kind, localPartMatch(step.name, localName: localName, prefix: prefix, uri: nil) {
                rawResults.append(n)
            }
        case .parent:
            if let p = n.node.parent {
                if case .element(let localName, _, _, let prefix) = p.kind, localPartMatch(step.name, localName: localName, prefix: prefix, uri: nil) {
                    rawResults.append(XPathNode(node: p, attrName: nil, attrValue: nil, isAttribute: false, isText: false, isComment: false, isDocument: false))
                }
            }
        case .attribute:
            for (k, v) in n.node.attributes where step.name == "*" || k == step.name {
                rawResults.append(XPathNode(node: n.node, attrName: k, attrValue: v, isAttribute: true, isText: false, isComment: false, isDocument: false))
            }
        case .text:
            for c in n.node.children where isTextNode(c) {
                rawResults.append(XPathNode(node: c, attrName: nil, attrValue: nil, isAttribute: false, isText: true, isComment: false, isDocument: false))
            }
        }
    }
    guard let pred = step.predicate else { return rawResults }
    switch pred {
    case .position(let p):
        return p >= 1 && p <= rawResults.count ? [rawResults[p - 1]] : []
    case .expression(let exprText):
        var filtered: [XPathNode] = []
        for (idx, cand) in rawResults.enumerated() {
            let matches = evalXPathPredicate(exprText, candidate: cand, position: idx + 1, doc: cand.node)
            if matches { filtered.append(cand) }
        }
        return filtered
    }
}

private func evalXPathPredicate(_ expr: String, candidate: XPathNode, position: Int, doc: XmlNode) -> Bool {
    // Handle simple @attr='val' or @attr comparisons and child text() = 'val'
    let trimmed = expr.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed == "last()" { return false }
    // Try attribute comparison: @name = 'val' or @name != 'val'
    if let eqRange = trimmed.range(of: "=") {
        let lhs = trimmed[..<eqRange.lowerBound].trimmingCharacters(in: .whitespaces)
        var rhs = trimmed[eqRange.upperBound...].trimmingCharacters(in: .whitespaces)
        let isNeq = lhs.hasSuffix("!")
        let cleanLhs = isNeq ? String(lhs.dropLast()).trimmingCharacters(in: .whitespaces) : String(lhs)
        if (rhs.hasPrefix("'") && rhs.hasSuffix("'")) || (rhs.hasPrefix("\"") && rhs.hasSuffix("\"")) {
            rhs = String(rhs.dropFirst().dropLast())
        }
        let lhsVal = resolvePredicateValue(cleanLhs, candidate: candidate)
        let boolRes = lhsVal == rhs
        if cleanLhs.hasPrefix("@") || cleanLhs.hasPrefix("name(") || cleanLhs.hasPrefix("text(") || cleanLhs.hasPrefix("local-name(") || cleanLhs.hasPrefix(".") {
            return isNeq ? !boolRes : boolRes
        }
        // boolean literal 1 = 1
        if Double(cleanLhs) != nil && Double(rhs) != nil {
            let r = isNeq ? !boolRes : boolRes
            return r
        }
    }
    // Try numeric comparison like position() > 1 or @id > 5
    for op in [">=", "<=", ">", "<"] {
        if let r = trimmed.range(of: op) {
            let lhs = resolvePredicateValue(trimmed[..<r.lowerBound].trimmingCharacters(in: .whitespaces), candidate: candidate)
            let rhs = resolvePredicateValue(trimmed[r.upperBound...].trimmingCharacters(in: .whitespaces), candidate: candidate)
            guard let a = Double(lhs), let b = Double(rhs) else { return false }
            switch op {
            case ">": return a > b
            case "<": return a < b
            case ">=": return a >= b
            case "<=": return a <= b
            default: break
            }
        }
    }
    // Substring contains()
    if trimmed.hasPrefix("contains(") && trimmed.hasSuffix(")") {
        let inner = String(trimmed.dropFirst(9).dropLast(1))
        if let comma = inner.firstIndex(of: ",") {
            let lhs = resolvePredicateValue(inner[..<comma].trimmingCharacters(in: .whitespaces), candidate: candidate)
            var rhs = inner[inner.index(after: comma)...].trimmingCharacters(in: .whitespaces)
            if (rhs.hasPrefix("'") && rhs.hasSuffix("'")) || (rhs.hasPrefix("\"") && rhs.hasSuffix("\"")) {
                rhs = String(rhs.dropFirst().dropLast())
            }
            return lhs.contains(rhs)
        }
    }
    if trimmed.hasPrefix("position()") {
        if let r = trimmed.range(of: ">") {
            return position > (Int(trimmed[r.upperBound...].trimmingCharacters(in: .whitespaces)) ?? Int.max)
        }
        if let r = trimmed.range(of: "<") {
            return position < (Int(trimmed[r.upperBound...].trimmingCharacters(in: .whitespaces)) ?? Int.min)
        }
    }
    let val = resolvePredicateValue(trimmed, candidate: candidate)
    return !val.isEmpty && val != "0" && val != "false"
}

private func resolvePredicateValue(_ expr: String, candidate: XPathNode) -> String {
    if expr.hasPrefix("@") {
        let attr = String(expr.dropFirst())
        return candidate.node.getAttribute(attr) ?? ""
    }
    if expr == "." { return candidate.stringValue }
    if expr.hasPrefix("text()") {
        if candidate.isText { return candidate.stringValue }
        return candidate.node.children.compactMap { n -> String? in
            if case .text(let s) = n.kind { return s }
            if case .cdata(let s) = n.kind { return s }
            return nil
        }.joined()
    }
    if expr.hasPrefix("name(") {
        return candidate.node.nodeName ?? ""
    }
    if expr.hasPrefix("local-name(") {
        return candidate.node.name ?? candidate.node.nodeName ?? ""
    }
    // Child element text
    let target = candidate.isDocument ? (candidate.node.children.first(where: { if case .element = $0.kind { return true }; return false }) ?? candidate.node) : candidate.node
    for c in target.children {
        if case .element(let n, _, _, _) = c.kind, n == expr {
            return c.textContent ?? ""
        }
    }
    return expr
}

private func truthy(_ v: XPathValue) -> Bool {
    switch v {
    case .bool(let b): return b
    case .number(let d): return d != 0 && !d.isNaN
    case .string(let s): return !s.isEmpty
    case .nodes(let n): return !n.isEmpty
    }
}

private func toStringValue(_ v: XPathValue) -> String {
    switch v {
    case .string(let s): return s
    case .bool(let b): return b ? "true" : "false"
    case .number(let d):
        if d.isNaN { return "NaN" }
        if d == d.rounded() && abs(d) < 1e15 { return String(Int64(d)) }
        return String(d)
    case .nodes(let n): return n.first?.stringValue ?? ""
    }
}

private func toNumber(_ v: XPathValue) -> Double {
    switch v {
    case .number(let d): return d
    case .bool(let b): return b ? 1 : 0
    case .string(let s): return Double(s.trimmingCharacters(in: .whitespacesAndNewlines)) ?? .nan
    case .nodes(let n): return Double((n.first?.stringValue ?? "").trimmingCharacters(in: .whitespacesAndNewlines)) ?? .nan
    }
}

private func equalValues(_ a: XPathValue, _ b: XPathValue) -> Bool {
    switch (a, b) {
    case (.nodes(let na), .nodes(let nb)):
        for x in na { for y in nb where x.stringValue == y.stringValue { return true } }
        return false
    case (.nodes(let na), _):
        return na.contains { $0.stringValue == toStringValue(b) }
    case (_, .nodes(let nb)):
        return nb.contains { $0.stringValue == toStringValue(a) }
    case (.number, _), (_, .number):
        return toNumber(a) == toNumber(b)
    case (.bool, _), (_, .bool):
        return truthy(a) == truthy(b)
    default:
        return toStringValue(a) == toStringValue(b)
    }
}

public func evaluateXPath(_ input: String, expression: String) -> XPathResult? {
    let doc: XmlNode
    do {
        doc = try parseXmlDocument(input)
    } catch {
        return nil
    }
    do {
        var parser = XPathParser(expr: expression, doc: doc)
        let result = try parser.parseExpr()
        switch result {
        case .nodes(let nodes):
            let total = nodes.count
            let shown = nodes.prefix(maxXPathNodes).map { n -> String in
                if n.isAttribute {
                    return "\(n.attrName ?? "")=\"\(n.attrValue ?? "")\""
                } else if n.isText || n.isComment {
                    return n.stringValue
                } else if n.isDocument {
                    if let root = doc.children.first(where: { if case .element = $0.kind { return true }; return false }) {
                        return serializeXmlNode(root)
                    }
                    return ""
                } else {
                    return serializeXmlNode(n.node)
                }
            }.joined(separator: "\n")
            let label: String
            if total == 0 {
                label = "No matches"
            } else if total == 1 {
                label = "1 match"
            } else {
                label = "\(total) matches" + (total > maxXPathNodes ? ", first \(maxXPathNodes) shown" : "")
            }
            return XPathResult(label: label, text: shown)
        case .string(let s):
            return XPathResult(label: "Result", text: s)
        case .number(let d):
            return XPathResult(label: "Result", text: toStringValue(.number(d)))
        case .bool(let b):
            return XPathResult(label: "Result", text: b ? "true" : "false")
        }
    } catch {
        return XPathResult(label: "", text: "", error: "Invalid XPath expression. \((error as? ToolError)?.message ?? error.localizedDescription) Check the syntax, for example //item[@id='1']/name.")
    }
}

public struct XmlFormatterTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "xml-formatter",
        title: "XML Formatter",
        description: "Format, minify and query XML with XPath",
        sfSymbol: "chevron.left.forwardslash.chevron.right",
        category: .formatters,
        keywords: ["xml", "format", "minify", "xpath"],
        accepts: [.text],
        fileTypes: ["xml", "xsd", "xsl", "xslt", "svg", "plist"]
    )
    public init() {}
}
