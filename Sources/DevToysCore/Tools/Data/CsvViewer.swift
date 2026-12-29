// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let csvDelimiters: [Character] = [",", ";", "\t", "|"]
private let delimiterLabels = ["Auto", "Comma", "Semicolon", "Tab", "Pipe"]

public struct CsvTable: Equatable, Sendable {
    public let rows: [[String]]
    public let delimiter: Character?
    public let fromJson: Bool
    public let error: String?
    public let notice: String?
    public let autoDelimiter: Character?

    public init(
        rows: [[String]],
        delimiter: Character?,
        fromJson: Bool,
        error: String? = nil,
        notice: String? = nil,
        autoDelimiter: Character? = nil
    ) {
        self.rows = rows
        self.delimiter = delimiter
        self.fromJson = fromJson
        self.error = error
        self.notice = notice
        self.autoDelimiter = autoDelimiter
    }
}

private let sepLineRegex = try! NSRegularExpression(pattern: #"^sep=([^\r\n])(\r\n|\r|\n|$)"#)
private let bracketedHeaderRegex = try! NSRegularExpression(pattern: #"^\s*(\[\p{L}[^\]"\r\n]*]|\{[^}":\r\n]*\})[ ]*[,;\t|]"#)

public func detectCsvDelimiter(_ text: String) -> Character {
    let ns = text as NSString
    if let m = sepLineRegex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 {
        let s = ns.substring(with: m.range(at: 1))
        if let ch = s.first { return ch }
    }
    var counts = [Int](repeating: 0, count: csvDelimiters.count)
    var inQuotes = false
    for c in text {
        if c == "\"" {
            inQuotes.toggle()
        } else if !inQuotes {
            if c == "\n" || c == "\r" { break }
            if let idx = csvDelimiters.firstIndex(of: c) {
                counts[idx] += 1
            }
        }
    }
    var best = 0
    for i in 1..<counts.count {
        if counts[i] > counts[best] { best = i }
    }
    return counts[best] == 0 ? "," : csvDelimiters[best]
}

public func parseCsv(_ text: String, delimiter: Character = ",", onUnclosedQuote: (Int) -> Void = { _ in }) -> [[String]] {
    var rows: [[String]] = []
    var row: [String] = []
    var field = ""
    var inQuotes = false
    var fieldStarted = false
    var quoteAt = 0
    let chars = Array(text)
    var i = 0
    while i < chars.count {
        let c = chars[i]
        if inQuotes {
            if c == "\"" {
                if i + 1 < chars.count && chars[i + 1] == "\"" {
                    field.append("\"")
                    i += 1
                } else {
                    inQuotes = false
                }
            } else {
                field.append(c)
            }
        } else {
            if c == "\"" {
                if fieldStarted {
                    field.append(c)
                } else {
                    inQuotes = true
                    fieldStarted = true
                    quoteAt = i
                }
            } else if c == delimiter {
                row.append(field)
                field = ""
                fieldStarted = false
            } else if c == "\r" || c == "\n" {
                if c == "\n" || (i + 1 >= chars.count || chars[i + 1] != "\n") {
                    row.append(field)
                    field = ""
                    fieldStarted = false
                    rows.append(row)
                    row = []
                }
            } else {
                field.append(c)
                fieldStarted = true
            }
        }
        i += 1
    }
    if inQuotes {
        var line = 1
        var j = 0
        while j < quoteAt && j < chars.count {
            if chars[j] == "\r" && j + 1 < chars.count && chars[j + 1] == "\n" {
                line += 1; j += 2; continue
            } else if chars[j] == "\r" || chars[j] == "\n" {
                line += 1
            }
            j += 1
        }
        onUnclosedQuote(line)
    }
    if !field.isEmpty || !row.isEmpty {
        row.append(field)
        rows.append(row)
    }
    return rows.filter { !($0.count == 1 && $0[0].isEmpty) }
}

public func toCsv(_ rows: [[String]], delimiter: Character = ",") -> String {
    rows.map { row in
        row.map { f in
            if f.contains(delimiter) || f.contains("\"") || f.contains("\n") || f.contains("\r") {
                return "\"" + f.replacingOccurrences(of: "\"", with: "\"\"") + "\""
            }
            return f
        }.joined(separator: String(delimiter))
    }.joined(separator: "\n")
}

public func csvColumnNames(_ header: [String], columns: Int) -> [String] {
    let names = (0..<columns).map { i -> String in
        if i < header.count && !header[i].isEmpty { return header[i] }
        return "column\(i + 1)"
    }
    var taken = Set(names)
    var lastSuffix: [String: Int] = [:]
    var out: [String] = []
    for name in names {
        if let last = lastSuffix[name] {
            var n = last + 1
            while taken.contains("\(name)_\(n)") { n += 1 }
            let candidate = "\(name)_\(n)"
            taken.insert(candidate)
            lastSuffix[name] = n
            out.append(candidate)
        } else {
            lastSuffix[name] = 1
            out.append(name)
        }
    }
    return out
}

private let csvJsonNumberRegex = try! NSRegularExpression(pattern: #"^-?(0|[1-9]\d*)(\.\d+([eE][+-]?\d{1,3})?)?$"#)

private func csvInferJsonValue(_ v: String) -> JsonValue {
    if v.isEmpty || v == "null" { return .null }
    if v == "true" { return .bool(true) }
    if v == "false" { return .bool(false) }
    if matchesRegex(csvJsonNumberRegex, v) { return .number(v) }
    return .string(v)
}

public func csvToJson(_ rows: [[String]], inferTypes: Bool) -> String {
    guard !rows.isEmpty else { return "[]" }
    let columns = rows.map { $0.count }.max() ?? 0
    let names = csvColumnNames(rows[0], columns: columns)
    var array: [JsonValue] = []
    for row in rows.dropFirst() {
        var obj: [(String, JsonValue)] = []
        for c in 0..<columns {
            let v = c < row.count ? row[c] : ""
            obj.append((names[c], inferTypes ? csvInferJsonValue(v) : .string(v)))
        }
        array.append(.object(obj))
    }
    return formatJson(.array(array), indent: .two)
}

public func jsonToCsvRows(_ json: String) throws -> [[String]] {
    let root = try parseJson(json, lenient: true)
    let items: [JsonValue]
    if case .array(let arr) = root {
        items = arr
    } else {
        items = [root]
    }
    if items.isEmpty { return [] }
    if items.allSatisfy({ $0.isArray }) {
        return items.map { row in
            (row.arrayItems ?? []).map { csvJsonCell($0) }
        }
    }
    var flattened: [[(String, String)]] = []
    var header: [String] = []
    var headerSeen = Set<String>()
    for item in items {
        var map: [(String, String)] = []
        flattenCsvJson(item, path: "", out: &map)
        flattened.append(map)
        for (k, _) in map where !headerSeen.contains(k) {
            headerSeen.insert(k)
            header.append(k)
        }
    }
    let totalCells = flattened.count * header.count
    if totalCells > 2_000_000 {
        throw ToolError("This JSON needs a table of \(NumberFormatter.localizedString(from: NSNumber(value: flattened.count), number: .decimal)) rows and \(NumberFormatter.localizedString(from: NSNumber(value: header.count), number: .decimal)) columns, which is too large. Its objects may each use different keys.")
    }
    var result: [[String]] = [header]
    for map in flattened {
        let dict = Dictionary(map, uniquingKeysWith: { _, last in last })
        result.append(header.map { dict[$0] ?? "" })
    }
    return result
}

private func csvJsonCell(_ v: JsonValue) -> String {
    switch v {
    case .null: return ""
    case .bool, .number, .string: return v.scalarText()
    case .array, .object: return formatJson(v, indent: .minify)
    }
}

private func flattenCsvJson(_ v: JsonValue, path: String, out: inout [(String, String)]) {
    if case .object(let entries) = v, !entries.isEmpty {
        for (k, val) in entries {
            let nextPath = path.isEmpty ? k : "\(path).\(k)"
            if let existingIdx = out.firstIndex(where: { $0.0 == nextPath }) {
                flattenCsvJson(val, path: nextPath, out: &out)
                if let idx = out.firstIndex(where: { $0.0 == nextPath }) {
                    out.remove(at: idx)
                }
            } else {
                let startIdx = out.count
                flattenCsvJson(val, path: nextPath, out: &out)
                // Replace if leaf key matched
                _ = startIdx
            }
        }
    } else {
        let key = path.isEmpty ? "value" : path
        let cell = csvJsonCell(v)
        if let existingIdx = out.firstIndex(where: { $0.0 == key }) {
            out[existingIdx] = (key, cell)
        } else {
            out.append((key, cell))
        }
    }
}

public func readCsvTable(_ input: String, delimiter: Character?, hasHeader: Bool) -> CsvTable {
    let text = input.hasPrefix("\u{FEFF}") ? String(input.dropFirst()) : input
    if looksLikeJson(text) {
        do {
            let rows = try jsonToCsvRows(text)
            return CsvTable(rows: rows, delimiter: nil, fromJson: true, notice: jsonNotice(text, lenient: true))
        } catch let e as ToolError {
            return CsvTable(rows: [], delimiter: nil, fromJson: true, error: e.message)
        } catch let e as JsonParseError {
            if delimiter == nil && !matchesRegex(bracketedHeaderRegex, text) {
                return CsvTable(rows: [], delimiter: nil, fromJson: true, error: "Couldn't read the input as JSON. \(e.message) Use an array of objects, or CSV text.")
            }
        } catch {
            if delimiter == nil && !matchesRegex(bracketedHeaderRegex, text) {
                return CsvTable(rows: [], delimiter: nil, fromJson: true, error: "Couldn't read the input as JSON. \(error.localizedDescription) Use an array of objects, or CSV text.")
            }
        }
    }
    let auto = detectCsvDelimiter(text)
    let d = delimiter ?? auto
    let ns = text as NSString
    let hintMatch = sepLineRegex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length))
    let hintOffset = hintMatch.map { $0.range.location + $0.range.length } ?? 0
    var notice: String? = nil
    let csvBody = hintOffset > 0 ? ns.substring(from: hintOffset) : text
    let rows = parseCsv(csvBody, delimiter: d) { line in
        notice = "The quote opened on line \(line + (hintMatch != nil ? 1 : 0)) is never closed, so everything after it is one cell."
    }
    if hasHeader || rows.isEmpty {
        return CsvTable(rows: rows, delimiter: d, fromJson: false, notice: notice, autoDelimiter: auto)
    }
    let columns = rows.map { $0.count }.max() ?? 0
    let header = (1...columns).map { "Column \($0)" }
    return CsvTable(rows: [header] + rows, delimiter: d, fromJson: false, notice: notice, autoDelimiter: auto)
}

private let csvSimpleSqlNameRegex = try! NSRegularExpression(pattern: #"^[A-Za-z_][A-Za-z0-9_]*$"#)

private func csvSqlName(_ name: String) -> String {
    if matchesRegex(csvSimpleSqlNameRegex, name) { return name }
    return "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\""
}

public func toSqlInsert(_ rows: [[String]], table: String, emptyAsNull: Bool) -> String {
    if rows.count < 2 { return "-- No data rows to insert" }
    let columns = rows.map { $0.count }.max() ?? 0
    let rawTable = table.trimmingCharacters(in: .whitespacesAndNewlines)
    let tableClean = rawTable.isEmpty ? "my_table" : rawTable
    let tableSql = tableClean.split(separator: ".").map { csvSqlName(String($0)) }.joined(separator: ".")
    let columnSql = csvColumnNames(rows[0], columns: columns).map(csvSqlName).joined(separator: ", ")
    let values = rows.dropFirst().map { row -> String in
        let vals = (0..<columns).map { c -> String in
            let v = c < row.count ? row[c] : ""
            if emptyAsNull && v.isEmpty { return "NULL" }
            return "'" + v.replacingOccurrences(of: "'", with: "''") + "'"
        }.joined(separator: ", ")
        return "  (\(vals))"
    }.joined(separator: ",\n")
    return "INSERT INTO \(tableSql) (\(columnSql)) VALUES\n\(values);"
}

private let lineBreakRegex = try! NSRegularExpression(pattern: #"\r\n|\r|\n"#)

public func mdEscape(_ s: String) -> String {
    let ns = s as NSString
    let replaced = lineBreakRegex.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: ns.length), withTemplate: "<br>")
    return replaced.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "|", with: "\\|")
}

public func htmlEscape(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;")
        .replacingOccurrences(of: "<", with: "&lt;")
        .replacingOccurrences(of: ">", with: "&gt;")
        .replacingOccurrences(of: "\"", with: "&quot;")
        .replacingOccurrences(of: "'", with: "&#39;")
}

private func paddedRows(_ rows: [[String]]) -> [[String]] {
    let columns = rows.map { $0.count }.max() ?? 0
    return rows.map { row in
        row.count == columns ? row : (0..<columns).map { $0 < row.count ? row[$0] : "" }
    }
}

public func toMarkdown(_ rows: [[String]]) -> String {
    var out = ""
    for (index, cols) in paddedRows(rows).enumerated() {
        out += "| " + cols.map(mdEscape).joined(separator: " | ") + " |\n"
        if index == 0 {
            out += "|" + (0..<cols.count).map { _ in "---" }.joined(separator: "|") + "|\n"
        }
    }
    return out
}

public func toHtmlTable(_ rows: [[String]]) -> String {
    var out = "<table>\n"
    for (index, cols) in paddedRows(rows).enumerated() {
        let tag = index == 0 ? "th" : "td"
        out += "  <tr>"
        for c in cols { out += "<\(tag)>\(htmlEscape(c))</\(tag)>" }
        out += "</tr>\n"
    }
    out += "</table>"
    return out
}

public func toHtmlDocument(_ table: String) -> String {
    "<!DOCTYPE html>\n<html><head><meta charset=\"utf-8\"><title>table</title></head><body>\n" + table + "\n</body></html>\n"
}

public func csvDelimiterLabel(_ choice: Int, auto: Character?) -> String {
    if choice == 0, let a = auto {
        if let idx = csvDelimiters.firstIndex(of: a) {
            return "Auto: \(delimiterLabels[idx + 1].lowercased())"
        }
        return "Auto: \(a)"
    }
    return delimiterLabels[choice]
}

public struct CsvViewerTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "csv-viewer",
        title: "CSV Viewer & Converter",
        description: "View CSV or JSON as a table and convert it",
        sfSymbol: "tablecells",
        category: .converters,
        keywords: ["csv", "tsv", "table", "viewer", "html", "markdown", "json", "sql"],
        accepts: [.text],
        fileTypes: ["csv", "tsv"]
    )
    public init() {}
}
