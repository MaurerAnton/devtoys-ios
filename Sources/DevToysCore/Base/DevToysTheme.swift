// SPDX-License-Identifier: AGPL-3.0-only
import Foundation
import SwiftUI

public struct AccentPreset: Identifiable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let rgbHex: UInt32?

    public init(id: Int, name: String, rgbHex: UInt32?) {
        self.id = id
        self.name = name
        self.rgbHex = rgbHex
    }
}

public let accentPresets: [AccentPreset] = [
    AccentPreset(id: 0, name: "Dynamic", rgbHex: nil),
    AccentPreset(id: 1, name: "Blue", rgbHex: 0x2F7DE1),
    AccentPreset(id: 2, name: "Violet", rgbHex: 0x7C5CD6),
    AccentPreset(id: 3, name: "Green", rgbHex: 0x2E9E5B),
    AccentPreset(id: 4, name: "Orange", rgbHex: 0xE08A1E),
    AccentPreset(id: 5, name: "Red", rgbHex: 0xDB4437),
    AccentPreset(id: 6, name: "Yellow", rgbHex: 0xD7B21C),
    AccentPreset(id: 7, name: "Teal", rgbHex: 0x13968A),
    AccentPreset(id: 8, name: "Pink", rgbHex: 0xD9467F),
    AccentPreset(id: 9, name: "Cyan", rgbHex: 0x119FB8),
    AccentPreset(id: 10, name: "Indigo", rgbHex: 0x4A5BC4)
]

public struct RGBAColor: Equatable, Hashable, Sendable {
    public var alpha: UInt8
    public var red: UInt8
    public var green: UInt8
    public var blue: UInt8

    public init(alpha: UInt8, red: UInt8, green: UInt8, blue: UInt8) {
        self.alpha = alpha
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(argb: UInt32) {
        self.alpha = UInt8((argb >> 24) & 0xFF)
        self.red = UInt8((argb >> 16) & 0xFF)
        self.green = UInt8((argb >> 8) & 0xFF)
        self.blue = UInt8(argb & 0xFF)
    }

    public init(rgbHex: UInt32, alpha: UInt8 = 255) {
        self.alpha = alpha
        self.red = UInt8((rgbHex >> 16) & 0xFF)
        self.green = UInt8((rgbHex >> 8) & 0xFF)
        self.blue = UInt8(rgbHex & 0xFF)
    }

    public var argb: UInt32 {
        (UInt32(alpha) << 24) | (UInt32(red) << 16) | (UInt32(green) << 8) | UInt32(blue)
    }

    public var color: Color {
        Color(.sRGB, red: Double(red) / 255.0, green: Double(green) / 255.0, blue: Double(blue) / 255.0, opacity: Double(alpha) / 255.0)
    }

    public var luminance: Double {
        func lin(_ c: UInt8) -> Double {
            let v = Double(c) / 255.0
            return v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * lin(red) + 0.7152 * lin(green) + 0.0722 * lin(blue)
    }

    public func withAlpha(_ a: UInt8) -> RGBAColor {
        RGBAColor(alpha: a, red: red, green: green, blue: blue)
    }

    public func compositedOver(_ bg: RGBAColor) -> RGBAColor {
        let a = Double(alpha) / 255.0
        func mix(_ f: UInt8, _ b: UInt8) -> UInt8 {
            UInt8(max(0, min(255, Int((Double(f) * a + Double(b) * (1.0 - a)).rounded()))))
        }
        return RGBAColor(
            alpha: bg.alpha,
            red: mix(red, bg.red),
            green: mix(green, bg.green),
            blue: mix(blue, bg.blue)
        )
    }

    public func lerp(to other: RGBAColor, t: Double) -> RGBAColor {
        let clamped = max(0, min(1, t))
        func mix(_ a: UInt8, _ b: UInt8) -> UInt8 {
            UInt8(max(0, min(255, Int((Double(a) + (Double(b) - Double(a)) * clamped).rounded()))))
        }
        return RGBAColor(
            alpha: mix(alpha, other.alpha),
            red: mix(red, other.red),
            green: mix(green, other.green),
            blue: mix(blue, other.blue)
        )
    }
}

public func contrastRatio(_ a: RGBAColor, _ b: RGBAColor) -> Double {
    let x = a.luminance + 0.05
    let y = b.luminance + 0.05
    return max(x, y) / min(x, y)
}

public struct DevToysColorScheme: Equatable, Sendable {
    public let dark: Bool
    public let amoled: Bool
    public let highContrast: Bool
    public let background: RGBAColor
    public let surface: RGBAColor
    public let surfaceLowest: RGBAColor
    public let surfaceHigh: RGBAColor
    public let onBackground: RGBAColor
    public let onSurfaceVariant: RGBAColor
    public let outline: RGBAColor
    public let outlineVariant: RGBAColor
    public let primary: RGBAColor
    public let onPrimary: RGBAColor
    public let primaryContainer: RGBAColor
    public let onPrimaryContainer: RGBAColor
    public let slab: RGBAColor
    public let error: RGBAColor
}

public func computeColorScheme(accentIndex: Int, dark: Bool, amoled: Bool, highContrast: Bool) -> DevToysColorScheme {
    var bg = dark ? RGBAColor(rgbHex: 0x15171A) : RGBAColor(rgbHex: 0xF4F5F7)
    var surface = dark ? RGBAColor(rgbHex: 0x15171A) : RGBAColor(rgbHex: 0xF4F5F7)
    var surfaceLowest = dark ? RGBAColor(rgbHex: 0x0F1113) : RGBAColor(rgbHex: 0xFFFFFF)
    var surfaceLow = dark ? RGBAColor(rgbHex: 0x1C1F23) : RGBAColor(rgbHex: 0xFFFFFF)
    var surfaceHigh = dark ? RGBAColor(rgbHex: 0x24282D) : RGBAColor(rgbHex: 0xE9ECEF)
    var onBg = dark ? RGBAColor(rgbHex: 0xE6E8EB) : RGBAColor(rgbHex: 0x1A1D21)
    var onSurface = onBg
    var onVariant = dark ? RGBAColor(rgbHex: 0x9AA1A9) : RGBAColor(rgbHex: 0x5F6670)
    var outline = dark ? RGBAColor(rgbHex: 0x3A3F45) : RGBAColor(rgbHex: 0xC9CED4)
    var outlineVariant = dark ? RGBAColor(rgbHex: 0x2C3136) : RGBAColor(rgbHex: 0xDDE1E5)
    let error = dark ? RGBAColor(rgbHex: 0xFF6B6B) : RGBAColor(rgbHex: 0xBA1A1A)

    if dark && amoled {
        bg = RGBAColor(rgbHex: 0x000000)
        surface = RGBAColor(rgbHex: 0x000000)
        surfaceLow = RGBAColor(rgbHex: 0x0B0C0E)
        surfaceLowest = RGBAColor(rgbHex: 0x070809)
    }
    if highContrast {
        let ink = dark ? RGBAColor(rgbHex: 0xFFFFFF) : RGBAColor(rgbHex: 0x000000)
        onBg = ink
        onSurface = ink
        onVariant = ink
        outline = ink
        outlineVariant = dark ? RGBAColor(rgbHex: 0xD3D3D3) : RGBAColor(rgbHex: 0xA9A9A9)
    }

    let baseAccent: RGBAColor
    if let hex = accentPresets.first(where: { $0.id == accentIndex })?.rgbHex {
        baseAccent = RGBAColor(rgbHex: hex)
    } else {
        baseAccent = dark ? RGBAColor(rgbHex: 0x9BC2FF) : RGBAColor(rgbHex: 0x2F7DE1)
    }
    let onAccentBase = dark ? RGBAColor(rgbHex: 0x0F1113) : RGBAColor(rgbHex: 0xFFFFFF)
    let container = baseAccent.withAlpha(dark ? 61 : 41).compositedOver(bg)
    let onContainer = dark ? RGBAColor(rgbHex: 0xFFFFFF) : RGBAColor(rgbHex: 0x101215)

    let targetRatio = highContrast ? 7.0 : 4.5
    let end = dark ? RGBAColor(rgbHex: 0xFFFFFF) : RGBAColor(rgbHex: 0x000000)
    var primary = baseAccent
    if contrastRatio(primary, surfaceHigh) < targetRatio {
        primary = end
        for step in 0...50 {
            let cand = baseAccent.lerp(to: end, t: Double(step) / 50.0)
            if contrastRatio(cand, surfaceHigh) >= targetRatio {
                primary = cand
                break
            }
        }
    }
    let onPrimary: RGBAColor
    if contrastRatio(primary, onAccentBase) >= targetRatio {
        onPrimary = onAccentBase
    } else {
        onPrimary = contrastRatio(primary, RGBAColor(rgbHex: 0x000000)) >= contrastRatio(primary, RGBAColor(rgbHex: 0xFFFFFF))
            ? RGBAColor(rgbHex: 0x000000)
            : RGBAColor(rgbHex: 0xFFFFFF)
    }

    let slab = dark ? surfaceLowest : surfaceHigh
    return DevToysColorScheme(
        dark: dark,
        amoled: amoled,
        highContrast: highContrast,
        background: bg,
        surface: surface,
        surfaceLowest: surfaceLowest,
        surfaceHigh: surfaceHigh,
        onBackground: onBg,
        onSurfaceVariant: onVariant,
        outline: outline,
        outlineVariant: outlineVariant,
        primary: primary,
        onPrimary: onPrimary,
        primaryContainer: container,
        onPrimaryContainer: onContainer,
        slab: slab,
        error: error
    )
}
