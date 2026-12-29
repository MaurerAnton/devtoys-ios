// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import UIKit

public func formatBinarySize(_ bytes: Int64) -> String {
    if bytes < 1024 { return "\(bytes) B" }
    var v = Double(bytes)
    var unit = 0
    let names = ["B", "KiB", "MiB", "GiB", "TiB", "PiB"]
    while v >= 1024 && unit < 5 {
        v /= 1024.0
        unit += 1
    }
    return String(format: "%.1f %@", v, names[unit])
}

public func infoMarkdown(_ sections: [(String, [(String, String)])]) -> String {
    sections.map { title, rows in
        "### \(title)\n" + rows.map { "- **\($0.0)**: \($0.1)" }.joined(separator: "\n")
    }.joined(separator: "\n\n")
}

public func densityBucket(_ dpi: Int) -> String {
    if dpi <= 120 { return "ldpi" }
    if dpi <= 160 { return "mdpi" }
    if dpi <= 213 { return "tvdpi" }
    if dpi <= 240 { return "hdpi" }
    if dpi <= 320 { return "xhdpi" }
    if dpi <= 480 { return "xxhdpi" }
    return "xxxhdpi"
}

public func collectIOSDeviceInfo(
    device: UIDevice = .current,
    screen: UIScreen = .main,
    locale: Locale = .current,
    timeZone: TimeZone = .current
) -> [(String, [(String, String)])] {
    let bundle = Bundle.main
    let info = bundle.infoDictionary ?? [:]
    let screenBounds = screen.bounds
    let scale = screen.scale
    let dpi = Int((160.0 * scale).rounded())
    let pixelWidth = Int((screenBounds.width * scale).rounded())
    let pixelHeight = Int((screenBounds.height * scale).rounded())
    let isPad = device.userInterfaceIdiom == .pad
    let idiomName: String
    switch device.userInterfaceIdiom {
    case .phone: idiomName = "Phone"
    case .pad: idiomName = "Pad"
    case .mac: idiomName = "Mac"
    case .tv: idiomName = "TV"
    case .carPlay: idiomName = "CarPlay"
    default: idiomName = "Unspecified"
    }

    let deviceRows: [(String, String)] = [
        ("Device type", idiomName),
        ("Model identifier", deviceModelIdentifier()),
        ("Name", device.name),
        ("Orientation", device.orientation.isLandscape ? "Landscape" : "Portrait")
    ]

    let osRows: [(String, String)] = [
        ("System", "\(device.systemName) \(device.systemVersion)"),
        ("App version", "\(info["CFBundleShortVersionString"] as? String ?? "Unknown") (\(info["CFBundleVersion"] as? String ?? "Unknown"))"),
        ("Bundle ID", bundle.bundleIdentifier ?? "Unknown"),
        ("Processor", archName())
    ]

    let screenRows: [(String, String)] = [
        ("Resolution", "\(String(format: "%.0f", screen.nativeBounds.width)) \u{00D7} \(String(format: "%.0f", screen.nativeBounds.height)) px"),
        ("Screen size", "\(String(format: "%.0f", screenBounds.width)) \u{00D7} \(String(format: "%.0f", screenBounds.height)) pt"),
        ("Pixels", "\(pixelWidth) \u{00D7} \(pixelHeight) px"),
        ("Density", "\(dpi) dpi (\(densityBucket(dpi))), \(String(format: "%.0fx", scale))"),
        ("Brightness", String(format: "%.0f%%", screen.brightness * 100.0))
    ]

    let memTotal = ProcessInfo.processInfo.physicalMemory
    let memFree = os_proc_available_memory()
    let memoryRows: [(String, String)] = [
        ("Physical RAM", formatBinarySize(Int64(memTotal))),
        ("Available now", formatBinarySize(max(0, Int64(memFree)))),
        ("Active processors", "\(ProcessInfo.processInfo.activeProcessorCount)"),
        ("Uptime", formatUptime(ProcessInfo.processInfo.systemUptime))
    ]

    let tzOffset = timeZone.secondsFromGMT()
    let sign = tzOffset >= 0 ? "+" : "-"
    let absOff = abs(tzOffset)
    let offStr = String(format: "UTC%@%02d:%02d", sign, absOff / 3600, (absOff % 3600) / 60)
    let localeRows: [(String, String)] = [
        ("Locale", locale.identifier.replacingOccurrences(of: "_", with: "-")),
        ("Preferred languages", locale.preferredLanguages.joined(separator: ", ")),
        ("Time zone", "\(timeZone.identifier) (\(offStr))")
    ]

    _ = isPad
    return [
        ("Device", deviceRows),
        ("iOS", osRows),
        ("Screen", screenRows),
        ("Memory", memoryRows),
        ("Locale and time", localeRows)
    ]
}

private func formatUptime(_ seconds: TimeInterval) -> String {
    let total = Int64(seconds)
    let days = total / 86400
    let hours = (total % 86400) / 3600
    let mins = (total % 3600) / 60
    let secs = total % 60
    if days > 0 { return "\(days)d \(hours)h \(mins)m" }
    if hours > 0 { return "\(hours)h \(mins)m" }
    return "\(mins)m \(secs)s"
}

private func deviceModelIdentifier() -> String {
    var sysinfo = utsname()
    uname(&sysinfo)
    let mirror = Mirror(reflecting: sysinfo.machine)
    let id = mirror.children.reduce("") { acc, elem in
        guard let v = elem.value as? Int8, v != 0 else { return acc }
        return acc + String(UnicodeScalar(UInt8(v)))
    }
    return id.isEmpty ? "iOS Device" : id
}

private func archName() -> String {
    #if arch(arm64)
    return "arm64"
    #elseif arch(x86_64)
    return "x86_64"
    #else
    return "unknown"
    #endif
}

public final class DeviceInfoTool: DevTool {
    public let descriptor = ToolDescriptor(
        id: "device-info",
        title: "Device Information",
        description: "Show OS, screen, ABI, memory and locale",
        sfSymbol: "iphone",
        category: .networkSystem,
        keywords: ["device", "phone", "ios", "screen", "dpi", "memory", "locale", "user agent", "build"]
    )
    public init() {}
}
