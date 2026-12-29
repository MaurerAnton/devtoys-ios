// SPDX-License-Identifier: AGPL-3.0-only
import Foundation

public let maxInlineChars = 2_000
public let maxShownChars = 50_000
private let leftoverMillis: TimeInterval = 24 * 60 * 60

public final class LongTextStore: @unchecked Sendable {
    private let lock = NSLock()
    private let diskQueue = DispatchQueue(label: "devtoys.long-texts", qos: .utility)
    private var texts = [String: String]()
    private var files = [String: URL]()

    public init() {}

    public func put(_ text: String, dir: URL?) -> String {
        let id = UUID().uuidString
        lock.lock()
        texts[id] = text
        lock.unlock()
        if let dir = dir {
            let finalURL = dir.appendingPathComponent(id)
            lock.lock()
            files[id] = finalURL
            lock.unlock()
            let partURL = dir.appendingPathComponent("\(id).part")
            diskQueue.async {
                do {
                    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                    try text.write(to: partURL, atomically: false, encoding: .utf8)
                    if FileManager.default.fileExists(atPath: finalURL.path) {
                        try FileManager.default.removeItem(at: finalURL)
                    }
                    try FileManager.default.moveItem(at: partURL, to: finalURL)
                } catch {
                    try? FileManager.default.removeItem(at: partURL)
                }
            }
        }
        return id
    }

    public func get(_ id: String, dir: URL?) -> String? {
        lock.lock()
        if let cached = texts[id] {
            lock.unlock()
            return cached
        }
        lock.unlock()
        guard let dir = dir else { return nil }
        let url = dir.appendingPathComponent(id)
        guard let content = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        lock.lock()
        texts[id] = content
        files[id] = url
        lock.unlock()
        return content
    }

    public func holds(_ id: String, dir: URL?) -> Bool {
        lock.lock()
        let inMemory = texts[id] != nil
        lock.unlock()
        guard inMemory else { return false }
        guard let dir = dir else { return true }
        return FileManager.default.fileExists(atPath: dir.appendingPathComponent(id).path)
    }

    public func remove(_ id: String) {
        lock.lock()
        texts.removeValue(forKey: id)
        let url = files.removeValue(forKey: id)
        lock.unlock()
        if let url = url {
            diskQueue.async {
                try? FileManager.default.removeItem(at: url)
            }
        }
    }

    public func clear() {
        lock.lock()
        let keys = Array(texts.keys)
        lock.unlock()
        keys.forEach { remove($0) }
    }
}

public func deleteLeftovers(cacheDir: URL, now: TimeInterval = Date().timeIntervalSince1970) {
    let dirs = [
        cacheDir.appendingPathComponent("texts"),
        cacheDir.appendingPathComponent("saves"),
        cacheDir.appendingPathComponent("images")
    ]
    let fm = FileManager.default
    for dir in dirs {
        guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey]) else {
            continue
        }
        for item in items {
            if let values = try? item.resourceValues(forKeys: [.contentModificationDateKey]),
               let mod = values.contentModificationDate,
               now - mod.timeIntervalSince1970 > leftoverMillis {
                try? fm.removeItem(at: item)
            }
        }
    }
}

public func previewOf(_ text: String, max: Int = maxShownChars) -> String {
    guard text.count > max else { return text }
    var end = text.startIndex
    var count = 0
    while end < text.endIndex && count < max {
        let next = text.index(after: end)
        if text[end].isHighSurrogate() && count == max - 1 {
            break
        }
        end = next
        count += 1
    }
    return String(text[..<end])
}

extension Character {
    public func isHighSurrogate() -> Bool {
        unicodeScalars.count == 1 && (0xD800...0xDBFF).contains(unicodeScalars.first!.value)
    }
}
