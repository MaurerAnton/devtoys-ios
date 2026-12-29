// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public indirect enum JType: Equatable {
    case unknown
    case null
    case bool
    case int
    case long
    case double
    case str
    case mixed
    case nullable(JType)
    case arr(JType)
    case obj([String: JField])

    public static func == (lhs: JType, rhs: JType) -> Bool {
        switch (lhs, rhs) {
        case (.unknown, .unknown), (.null, .null), (.bool, .bool), (.int, .int), (.long, .long), (.double, .double), (.str, .str), (.mixed, .mixed):
            return true
        case let (.nullable(a), .nullable(b)): return a == b
        case let (.arr(a), .arr(b)): return a == b
        case let (.obj(a), .obj(b)): return a == b
        default: return false
        }
    }
}

public struct JField: Equatable {
    public let type: JType
    public let optional: Bool

    public init(type: JType, optional: Bool) {
        self.type = type
        self.optional = optional
    }
}

private let maxMergedElements = 500

public func inferType(_ v: JsonValue) -> JType {
    switch v {
    case .null: return .null
    case .bool: return .bool
    case .number(let lexeme):
        if !lexeme.contains(".") && !lexeme.contains("e") && !lexeme.contains("E") {
            if let i = Int32(lexeme) { _ = i; return .int }
            if let l = Int64(lexeme) { _ = l; return .long }
            return .double
        }
        return .double
    case .string: return .str
    case .object(let entries):
        var fields: [String: JField] = [:]
        for (k, val) in entries {
            fields[k] = JField(type: inferType(val), optional: false)
        }
        return .obj(fields)
    case .array(let items):
        var acc: JType = .unknown
        for item in items.prefix(maxMergedElements) {
            acc = mergeTypes(acc, inferType(item))
        }
        return .arr(acc)
    }
}

private func toNullable(_ t: JType) -> JType {
    if case .nullable = t { return t }
    if case .null = t { return t }
    return .nullable(t)
}

public func mergeTypes(_ a: JType, _ b: JType) -> JType {
    if a == b { return a }
    if case .unknown = a { return b }
    if case .unknown = b { return a }
    if case .null = a { return toNullable(b) }
    if case .null = b { return toNullable(a) }
    if case .nullable(let inner) = a { return toNullable(mergeTypes(inner, b)) }
    if case .nullable(let inner) = b { return toNullable(mergeTypes(a, inner)) }
    if case .arr(let ia) = a, case .arr(let ib) = b { return .arr(mergeTypes(ia, ib)) }
    if case .obj(let fa) = a, case .obj(let fb) = b {
        var merged: [String: JField] = [:]
        var keys: [String] = []
        for k in fa.keys where !keys.contains(k) { keys.append(k) }
        for k in fb.keys where !keys.contains(k) { keys.append(k) }
        keys.sort()
        for k in keys {
            if let x = fa[k], let y = fb[k] {
                merged[k] = JField(type: mergeTypes(x.type, y.type), optional: x.optional || y.optional)
            } else {
                merged[k] = JField(type: (fa[k] ?? fb[k])!.type, optional: true)
            }
        }
        return .obj(merged)
    }
    let nums: Set<Int> = [2, 3, 4] // int, long, double
    if isNumberType(a) && isNumberType(b) {
        if a == .double || b == .double { return .double }
        return .long
    }
    _ = nums
    return .mixed
}

private func isNumberType(_ t: JType) -> Bool {
    switch t {
    case .int, .long, .double: return true
    default: return false
    }
}

private func splitWords(_ key: String) -> [String] {
    key.split(whereSeparator: { !($0.isLetter && $0.isASCII) && !($0.isNumber && $0.isASCII) }).map(String.init)
}

public func toPropertyName(_ key: String) -> String {
    let words = splitWords(key)
    var name: String
    if words.isEmpty {
        name = "field"
    } else {
        let first = words[0].prefix(1).lowercased() + words[0].dropFirst()
        let rest = words.dropFirst().map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
        name = first + rest
    }
    if let f = name.first, f.isNumber { name = "_\(name)" }
    return name
}

public func toClassName(_ key: String) -> String {
    let words = splitWords(key)
    var name = words.isEmpty ? "Field" : words.map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined()
    if let f = name.first, f.isNumber { name = "_\(name)" }
    return name
}

public func toSnakeName(_ key: String) -> String {
    let withBreak = key.replacingOccurrences(of: #"([a-z0-9])([A-Z])"#, with: "$1_$2", options: .regularExpression)
    let words = splitWords(withBreak)
    var name = words.isEmpty ? "field" : words.map { $0.lowercased() }.joined(separator: "_")
    if let f = name.first, f.isNumber { name = "_\(name)" }
    return name
}

public func uniqueName(_ base: String, used: inout Set<String>) -> String {
    var name = base
    var i = 2
    while used.contains(name) {
        name = "\(base)\(i)"
        i += 1
    }
    used.insert(name)
    return name
}

public func maxJsonDepth(_ s: String) -> Int {
    var depth = 0, maxD = 0
    var inString = false, escaped = false
    for c in s {
        if inString {
            if escaped { escaped = false }
            else if c == "\\" { escaped = true }
            else if c == "\"" { inString = false }
            continue
        }
        if c == "\"" { inString = true }
        else if c == "{" || c == "[" { depth += 1; if depth > maxD { maxD = depth } }
        else if c == "}" || c == "]" { depth -= 1 }
    }
    return maxD
}

private let reservedTypeNames: Set<String> = [
    "Any", "Unit", "Nothing", "String", "Char", "Boolean", "Bool", "Byte", "Short", "Int", "Integer", "Long",
    "Float", "Double", "Number", "Array", "List", "Map", "Set", "Pair", "Triple", "Result", "Object", "Date",
    "Error", "Type", "Self", "Optional", "Option", "Vec", "Box", "Record", "Dictionary", "Function", "Null",
    "None", "True", "False", "Value", "SerialName", "Serializable", "Json", "JsonClass", "JsonElement", "JsonObject",
    "Codable", "CodingKeys", "AnyCodable", "SerializedName", "JsonProperty"
]

public final class TypeModel {
    public let root: JType
    public let classes: [(String, [String: JField])]
    public let names: [ObjectIdentifier: String]
    private var nameMap: [(JType, String)] = []

    public func nameFor(_ t: JType) -> String? {
        for (candidate, name) in nameMap where candidate == t {
            return name
        }
        return nil
    }

    init(root: JType, classes: [(String, [String: JField])], nameMap: [(JType, String)]) {
        self.root = root
        self.classes = classes
        self.names = [:]
        self.nameMap = nameMap
    }
}

public func buildTypeModel(root: JType, rootName: String = "Root") -> TypeModel {
    var used = Set<String>([rootName])
    var classes: [(String, [String: JField])] = []
    var nameMap: [(JType, String)] = []
    func visit(_ t: JType, base: String) {
        switch t {
        case .nullable(let inner):
            visit(inner, base: base)
        case .arr(let item):
            visit(item, base: base + "Item")
        case .obj(let fields) where !fields.isEmpty:
            let candidate = reservedTypeNames.contains(base) ? base + "Type" : base
            let name = uniqueName(candidate, used: &used)
            nameMap.append((t, name))
            classes.append((name, fields))
            for (k, f) in fields.sorted(by: { $0.key < $1.key }) {
                visit(f.type, base: toClassName(k))
            }
        default:
            break
        }
    }
    if case .obj(let fields) = root, !fields.isEmpty {
        nameMap.append((root, rootName))
        classes.append((rootName, fields))
        for (k, f) in fields.sorted(by: { $0.key < $1.key }) {
            visit(f.type, base: toClassName(k))
        }
    } else {
        visit(root, base: rootName)
    }
    return TypeModel(root: root, classes: classes, nameMap: nameMap)
}

public enum TypeLang: String, CaseIterable, Sendable {
    case kotlin = "KOTLIN"
    case typescript = "TYPESCRIPT"
    case swift = "SWIFT"
    case go = "GO"
    case java = "JAVA"
    case python = "PYTHON"
    case csharp = "CSHARP"
    case dart = "DART"
    case rust = "RUST"

    public var label: String {
        switch self {
        case .kotlin: return "Kotlin"
        case .typescript: return "TypeScript"
        case .swift: return "Swift"
        case .go: return "Go"
        case .java: return "Java"
        case .python: return "Python"
        case .csharp: return "C#"
        case .dart: return "Dart"
        case .rust: return "Rust"
        }
    }
}

public enum KotlinLib: String, CaseIterable, Sendable {
    case kotlinx = "KOTLINX"
    case moshi = "MOSHI"
    case gson = "GSON"
    case none = "NONE"

    public var label: String {
        switch self {
        case .kotlinx: return "kotlinx"
        case .moshi: return "Moshi"
        case .gson: return "Gson"
        case .none: return "None"
        }
    }
}

public enum JavaLib: String, CaseIterable, Sendable {
    case jackson = "JACKSON"
    case gson = "GSON"
    case none = "NONE"

    public var label: String {
        switch self {
        case .jackson: return "Jackson"
        case .gson: return "Gson"
        case .none: return "None"
        }
    }
}

public struct TypeOptions: Equatable, Sendable {
    public var kotlinLib: KotlinLib = .kotlinx
    public var javaLib: JavaLib = .jackson
    public var allNullable: Bool = false
    public var mutable: Bool = false
    public var camelCase: Bool = false

    public init(kotlinLib: KotlinLib = .kotlinx, javaLib: JavaLib = .jackson, allNullable: Bool = false, mutable: Bool = false, camelCase: Bool = false) {
        self.kotlinLib = kotlinLib
        self.javaLib = javaLib
        self.allNullable = allNullable
        self.mutable = mutable
        self.camelCase = camelCase
    }
}

private struct TypeSyntax {
    let bool: String
    let int: String
    let long: String
    let double: String
    let str: String
    let any: String
    let map: String
    let list: (String) -> String
    let opt: (String) -> String

    func render(_ t: JType, model: TypeModel) -> String {
        switch t {
        case .bool: return bool
        case .int: return int
        case .long: return long
        case .double: return double
        case .str: return str
        case .unknown, .mixed: return any
        case .null: return opt(any)
        case .nullable(let inner): return opt(render(inner, model: model))
        case .arr(let item): return list(render(item, model: model))
        case .obj: return model.nameFor(t) ?? map
        }
    }
}

private let javaBox: [String: String] = ["boolean": "Boolean", "int": "Integer", "long": "Long", "double": "Double"]

private func syntaxFor(_ lang: TypeLang, _ opts: TypeOptions) -> TypeSyntax {
    switch lang {
    case .kotlin:
        if opts.kotlinLib == .kotlinx {
            return TypeSyntax(bool: "Boolean", int: "Int", long: "Long", double: "Double", str: "String", any: "JsonElement", map: "JsonObject", list: { "List<\($0)>" }, opt: { $0.hasSuffix("?") ? $0 : "\($0)?" })
        }
        return TypeSyntax(bool: "Boolean", int: "Int", long: "Long", double: "Double", str: "String", any: "Any", map: "Map<String, Any?>", list: { "List<\($0)>" }, opt: { $0.hasSuffix("?") ? $0 : "\($0)?" })
    case .typescript:
        return TypeSyntax(bool: "boolean", int: "number", long: "number", double: "number", str: "string", any: "unknown", map: "Record<string, unknown>", list: { $0.contains(" ") ? "(\($0))[]" : "\($0)[]" }, opt: { $0 == "unknown" || $0.hasSuffix("| null") ? $0 : "\($0) | null" })
    case .swift:
        return TypeSyntax(bool: "Bool", int: "Int", long: "Int", double: "Double", str: "String", any: "AnyCodable", map: "[String: AnyCodable]", list: { "[\($0)]" }, opt: { $0.hasSuffix("?") ? $0 : "\($0)?" })
    case .go:
        return TypeSyntax(bool: "bool", int: "int", long: "int64", double: "float64", str: "string", any: "any", map: "map[string]any", list: { "[]\($0)" }, opt: { $0 == "any" || $0.hasPrefix("*") || $0.hasPrefix("[]") || $0.hasPrefix("map[") ? $0 : "*\($0)" })
    case .java:
        return TypeSyntax(bool: "boolean", int: "int", long: "long", double: "double", str: "String", any: "Object", map: "Map<String, Object>", list: { "List<\(javaBox[$0] ?? $0)>" }, opt: { javaBox[$0] ?? $0 })
    case .python:
        return TypeSyntax(bool: "bool", int: "int", long: "int", double: "float", str: "str", any: "Any", map: "dict[str, Any]", list: { "list[\($0)]" }, opt: { $0 == "Any" || $0.hasSuffix("| None") ? $0 : "\($0) | None" })
    case .csharp:
        return TypeSyntax(bool: "bool", int: "int", long: "long", double: "double", str: "string", any: "object", map: "Dictionary<string, object>", list: { "List<\($0)>" }, opt: { $0.hasSuffix("?") ? $0 : "\($0)?" })
    case .dart:
        return TypeSyntax(bool: "bool", int: "int", long: "int", double: "double", str: "String", any: "dynamic", map: "Map<String, dynamic>", list: { "List<\($0)>" }, opt: { $0 == "dynamic" || $0.hasSuffix("?") ? $0 : "\($0)?" })
    case .rust:
        return TypeSyntax(bool: "bool", int: "i64", long: "i64", double: "f64", str: "String", any: "serde_json::Value", map: "serde_json::Map<String, serde_json::Value>", list: { "Vec<\($0)>" }, opt: { $0 == "serde_json::Value" || $0.hasPrefix("Option<") ? $0 : "Option<\($0)>" })
    }
}

public func quoteTypeLiteral(_ s: String, dollar: Bool = false) -> String {
    var out = ""
    for scalar in s.unicodeScalars {
        switch scalar.value {
        case 0x5C: out += "\\\\"
        case 0x22: out += "\\\""
        case 0x24: out += dollar ? "\\$" : "$"
        case 0x0A: out += "\\n"
        case 0x0D: out += "\\r"
        case 0x09: out += "\\t"
        default:
            if scalar.value < 32 { out += String(format: "\\u%04x", scalar.value) }
            else { out.unicodeScalars.append(scalar) }
        }
    }
    return out
}

private let kotlinKeywords: Set<String> = ["as","break","class","continue","do","else","false","for","fun","if","in","interface","is","null","object","package","return","super","this","throw","true","try","typealias","typeof","val","var","when","while"]
private let swiftKeywords: Set<String> = ["associatedtype","class","deinit","enum","extension","func","import","init","inout","let","operator","protocol","static","struct","subscript","typealias","var","break","case","continue","default","defer","do","else","fallthrough","for","guard","if","in","repeat","return","switch","where","while","as","catch","false","is","nil","super","self","throw","throws","true","try","Type","Self"]
private let javaKeywords: Set<String> = ["abstract","assert","boolean","break","byte","case","catch","char","class","const","continue","default","do","double","else","enum","extends","final","finally","float","for","goto","if","implements","import","instanceof","int","interface","long","native","new","package","private","protected","public","return","short","static","strictfp","super","switch","synchronized","this","throw","throws","transient","try","void","volatile","while","true","false","null","record","var","yield","clone","finalize","getClass","hashCode","notify","notifyAll","toString","wait"]
private let pythonKeywords: Set<String> = ["false","none","true","and","as","assert","async","await","break","class","continue","def","del","elif","else","except","finally","for","from","global","if","import","in","is","lambda","nonlocal","not","or","pass","raise","return","try","while","with","yield"]
private let dartKeywords: Set<String> = ["assert","break","case","catch","class","const","continue","default","do","else","enum","extends","false","final","finally","for","if","in","is","new","null","rethrow","return","super","switch","this","throw","true","try","var","void","while","with","required","late","dynamic"]
private let rustKeywords: Set<String> = ["as","break","const","continue","crate","else","enum","extern","false","fn","for","if","impl","in","let","loop","match","mod","move","mut","pub","ref","return","self","static","struct","super","trait","true","type","unsafe","use","where","while","async","await","dyn","abstract","become","box","do","final","macro","override","priv","typeof","unsized","virtual","yield","try"]

private struct TypeProp {
    let key: String
    let name: String
    let type: String
    let nullable: Bool
    let optional: Bool

    var renamed: Bool {
        name.trimmingCharacters(in: CharacterSet(charactersIn: "`")) != key
    }
}

private func typeProps(_ obj: [String: JField], lang: TypeLang, syntax: TypeSyntax, model: TypeModel, opts: TypeOptions, className: String) -> [TypeProp] {
    var used = Set<String>()
    return obj.keys.sorted().map { key in
        let f = obj[key]!
        var t = f.type
        let nullable = opts.allNullable || (f.optional && lang != .typescript)
        if nullable, case .nullable = t {} else if nullable, case .null = t {} else if nullable { t = .nullable(t) }

        let base: String
        switch lang {
        case .kotlin, .swift, .java:
            base = toPropertyName(key)
        case .dart:
            let pn = toPropertyName(key)
            base = pn.hasPrefix("_") ? "n" + pn.dropFirst() : pn
        case .typescript:
            base = opts.camelCase ? toPropertyName(key) : key
        case .go:
            let cn = toClassName(key)
            base = cn.hasPrefix("_") ? "N" + cn.dropFirst() : cn
        case .csharp:
            let cn = toClassName(key)
            base = cn == className ? cn + "Value" : cn
        case .python, .rust:
            base = toSnakeName(key)
        }
        let unique = (lang == .typescript && !opts.camelCase) ? base : uniqueName(base, used: &used)
        let renderedType = syntax.render(t, model: model)
        let isNullableVal: Bool
        if case .nullable = t { isNullableVal = true } else if case .null = t { isNullableVal = true } else { isNullableVal = false }
        return TypeProp(key: key, name: unique, type: renderedType, nullable: isNullableVal, optional: f.optional)
    }
}

public struct TypesResult: Equatable, Sendable {
    public let code: String
    public let error: String?

    public init(code: String = "", error: String? = nil) {
        self.code = code
        self.error = error
    }
}

public func convertJsonToTypes(_ input: String, lang: TypeLang, opts: TypeOptions) -> TypesResult {
    if input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return TypesResult() }
    if maxJsonDepth(input) > 512 {
        return TypesResult(error: "JSON is nested too deeply. Keep it under 512 levels.")
    }
    do {
        return TypesResult(code: try generateTypes(input, lang: lang, opts: opts))
    } catch let e as ToolError {
        return TypesResult(error: "Not valid JSON: \(e.message)")
    } catch {
        return TypesResult(error: "Not valid JSON: check brackets, quotes and commas")
    }
}

public func generateTypes(_ json: String, lang: TypeLang, opts: TypeOptions = TypeOptions()) throws -> String {
    let rootVal = try parseJson(json)
    guard rootVal.isObject || rootVal.isArray else {
        throw ToolError("the top level must be an object or an array.")
    }
    let inferred = inferType(rootVal)
    let model = buildTypeModel(root: inferred)
    return emitTypes(model: model, lang: lang, opts: opts)
}

public func emitTypes(model: TypeModel, lang: TypeLang, opts: TypeOptions) -> String {
    let syntax = syntaxFor(lang, opts)
    let rootIsClass: Bool
    if case .obj = model.root, model.nameFor(model.root) == "Root" { rootIsClass = true } else { rootIsClass = false }
    let rootType = syntax.render(model.root, model: model)
    var out = ""
    func header(_ lines: [String]) {
        let shown = lines.filter { !$0.isEmpty }
        if !shown.isEmpty { out += shown.joined(separator: "\n") + "\n\n" }
    }
    let blocks = model.classes.map { ($0.0, typeProps($0.1, lang: lang, syntax: syntax, model: model, opts: opts, className: $0.0)) }
    let anyRenamed = blocks.contains { $0.1.contains { $0.renamed } }
    let fieldTypes = blocks.flatMap { $0.1.map { $0.type } }
    func uses(_ type: String, _ list: [String]) -> Bool {
        let re = try! NSRegularExpression(pattern: "\\b\(type)\\b")
        return list.contains { s in
            let ns = s as NSString
            return re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) != nil
        }
    }

    switch lang {
    case .kotlin:
        let kw = opts.mutable ? "var" : "val"
        switch opts.kotlinLib {
        case .kotlinx:
            header([
                anyRenamed ? "import kotlinx.serialization.SerialName" : "",
                !blocks.isEmpty ? "import kotlinx.serialization.Serializable" : "",
                uses("JsonElement", fieldTypes + [rootType]) ? "import kotlinx.serialization.json.JsonElement" : "",
                uses("JsonObject", fieldTypes + [rootType]) ? "import kotlinx.serialization.json.JsonObject" : ""
            ])
        case .moshi:
            header([
                anyRenamed ? "import com.squareup.moshi.Json" : "",
                !blocks.isEmpty ? "import com.squareup.moshi.JsonClass" : ""
            ])
        case .gson:
            header([anyRenamed ? "import com.google.gson.annotations.SerializedName" : ""])
        case .none:
            break
        }
        for (name, ps) in blocks {
            if opts.kotlinLib == .kotlinx { out += "@Serializable\n" }
            else if opts.kotlinLib == .moshi { out += "@JsonClass(generateAdapter = true)\n" }
            out += "data class \(name)(\n"
            for p in ps {
                if p.renamed {
                    switch opts.kotlinLib {
                    case .kotlinx: out += "    @SerialName(\"\(quoteTypeLiteral(p.key, dollar: true))\")\n"
                    case .moshi: out += "    @Json(name = \"\(quoteTypeLiteral(p.key, dollar: true))\")\n"
                    case .gson: out += "    @SerializedName(\"\(quoteTypeLiteral(p.key, dollar: true))\")\n"
                    case .none: break
                    }
                }
                out += "    \(kw) \(p.name): \(p.type)\(p.nullable ? " = null" : ""),\n"
            }
            out += ")\n\n"
        }
        if !rootIsClass { out += "typealias Root = \(rootType)\n" }
    case .typescript:
        for (name, ps) in blocks {
            out += "export interface \(name) {\n"
            for p in ps { out += "  \(p.name)\(p.optional ? "?" : ""): \(p.type);\n" }
            out += "}\n\n"
        }
        if !rootIsClass { out += "export type Root = \(rootType);\n" }
    case .swift:
        let kw = opts.mutable ? "var" : "let"
        header([uses("AnyCodable", fieldTypes + [rootType]) ? "// AnyCodable is not part of Swift. Add your own type-erased Codable type with this name." : ""])
        for (name, ps) in blocks {
            out += "struct \(name): Codable {\n"
            for p in ps { out += "    \(kw) \(p.name): \(p.type)\n" }
            if ps.contains(where: { $0.renamed }) {
                out += "\n    enum CodingKeys: String, CodingKey {\n"
                for p in ps {
                    out += "        case \(p.name)\(p.renamed ? " = \"\(quoteTypeLiteral(p.key))\"" : "")\n"
                }
                out += "    }\n"
            }
            out += "}\n\n"
        }
        if !rootIsClass { out += "typealias Root = \(rootType)\n" }
    case .go:
        for (name, ps) in blocks {
            out += "type \(name) struct {\n"
            for p in ps {
                let tag = quoteTypeLiteral(p.key).replacingOccurrences(of: "`", with: "") + (p.optional ? ",omitempty" : "")
                out += "\t\(p.name) \(p.type) `json:\"\(tag)\"`\n"
            }
            out += "}\n\n"
        }
        if !rootIsClass { out += "type Root \(rootType)\n" }
    case .java:
        let libImp: String
        switch opts.javaLib {
        case .jackson: libImp = anyRenamed ? "import com.fasterxml.jackson.annotation.JsonProperty;" : ""
        case .gson: libImp = anyRenamed ? "import com.google.gson.annotations.SerializedName;" : ""
        case .none: libImp = ""
        }
        header([
            libImp,
            uses("List", fieldTypes) ? "import java.util.List;" : "",
            uses("Map", fieldTypes) ? "import java.util.Map;" : ""
        ])
        for (b, entry) in blocks.enumerated() {
            out += "\(b == 0 ? "public " : "")record \(entry.0)(\n"
            for (i, p) in entry.1.enumerated() {
                let ann: String
                if !p.renamed {
                    ann = ""
                } else {
                    switch opts.javaLib {
                    case .jackson: ann = "@JsonProperty(\"\(quoteTypeLiteral(p.key))\") "
                    case .gson: ann = "@SerializedName(\"\(quoteTypeLiteral(p.key))\") "
                    case .none: ann = ""
                    }
                }
                out += "    \(ann)\(p.type) \(p.name)\(i < entry.1.count - 1 ? "," : "")\n"
            }
            out += ") {}\n\n"
        }
        if !rootIsClass { out += "// Root: \(rootType)\n" }
    case .python:
        header(["from __future__ import annotations", "", "from dataclasses import dataclass", "from typing import Any"])
        for (name, ps) in blocks {
            out += "@dataclass(kw_only=True)\nclass \(name):\n"
            for p in ps {
                out += "    \(p.name): \(p.type)\(p.nullable ? " = None" : "")"
                out += p.renamed ? "  # JSON key: \"\(quoteTypeLiteral(p.key))\"\n" : "\n"
            }
            out += "\n\n"
        }
        if !rootIsClass { out += "Root = \(rootType)\n" }
    case .csharp:
        header(["using System.Collections.Generic;", "using System.Text.Json.Serialization;"])
        for (name, ps) in blocks {
            out += "public class \(name)\n{\n"
            for (i, p) in ps.enumerated() {
                if i > 0 { out += "\n" }
                out += "    [JsonPropertyName(\"\(quoteTypeLiteral(p.key))\")]\n"
                out += "    public \(p.type) \(p.name) { get; set; }\n"
            }
            out += "}\n\n"
        }
        if !rootIsClass { out += "// Root: \(rootType)\n" }
    case .dart:
        header(["import 'package:json_annotation/json_annotation.dart';", "", "part 'model.g.dart';"])
        let kw = opts.mutable ? "" : "final "
        for (name, ps) in blocks {
            out += "@JsonSerializable()\nclass \(name) {\n"
            for p in ps {
                if p.renamed { out += "  @JsonKey(name: \"\(quoteTypeLiteral(p.key, dollar: true))\")\n" }
                out += "  \(kw)\(p.type) \(p.name);\n"
            }
            let ctorArgs = ps.map { p -> String in
                let req = (p.nullable || p.type == "dynamic") ? "" : "required "
                return "\(req)this.\(p.name)"
            }.joined(separator: ", ")
            out += "\n  \(name)({\(ctorArgs)});\n\n"
            out += "  factory \(name).fromJson(Map<String, dynamic> json) => _$\(name)FromJson(json);\n"
            out += "  Map<String, dynamic> toJson() => _$\(name)ToJson(this);\n"
            out += "}\n\n"
        }
        if !rootIsClass { out += "typedef Root = \(rootType);\n" }
    case .rust:
        header(["use serde::{Deserialize, Serialize};"])
        for (name, ps) in blocks {
            out += "#[derive(Debug, Clone, Serialize, Deserialize)]\npub struct \(name) {\n"
            for p in ps {
                if p.optional && !p.type.hasPrefix("Option<") { out += "    #[serde(default)]\n" }
                if p.renamed { out += "    #[serde(rename = \"\(quoteTypeLiteral(p.key))\")]\n" }
                out += "    pub \(p.name): \(p.type),\n"
            }
            out += "}\n\n"
        }
        if !rootIsClass { out += "pub type Root = \(rootType);\n" }
    }
    return out.trimmingCharacters(in: CharacterSet.newlines)
}

public struct JsonToTypesTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "json-types",
        title: "JSON to Types",
        description: "Generate typed models from JSON",
        sfSymbol: "doc.text.magnifyingglass",
        category: .converters,
        keywords: ["json", "types", "model", "kotlin", "swift", "typescript", "go", "java", "python", "csharp", "dart", "rust"]
    )
    public init() {}
}
