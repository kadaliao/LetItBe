import Foundation
import simd

/// 一种 sRGB 颜色。不依赖 SwiftUI，着色器、小组件和命令行出图工具共用同一份色值。
struct RGB: Equatable, Sendable {
    let red: Double
    let green: Double
    let blue: Double

    init(_ hex: UInt32) {
        red = Double((hex >> 16) & 0xFF) / 255
        green = Double((hex >> 8) & 0xFF) / 255
        blue = Double(hex & 0xFF) / 255
    }

    init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    /// 着色器在线性空间里算光照。
    var linear: SIMD4<Float> {
        SIMD4(Self.linearize(red), Self.linearize(green), Self.linearize(blue), 1)
    }

    /// WCAG 相对亮度，用来在测试里守住文字对比度。
    var luminance: Double {
        let value = linear
        return 0.2126 * Double(value.x) + 0.7152 * Double(value.y) + 0.0722 * Double(value.z)
    }

    func contrast(with other: RGB) -> Double {
        let lighter = max(luminance, other.luminance)
        let darker = min(luminance, other.luminance)
        return (lighter + 0.05) / (darker + 0.05)
    }

    private static func linearize(_ channel: Double) -> Float {
        Float(channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4))
    }
}

/// 每种状态是一间单色的屋子：墙、地、泥、字都是同一个色相的深浅。
struct Palette: Equatable, Sendable {
    /// 墙（画面上方）
    let wall: RGB
    /// 地（画面下方）
    let floor: RGB
    /// 泥的本色
    let clay: RGB
    /// 泥的暗部与透光，比本色更浓
    let clayDeep: RGB
    /// 被子（只有「躲」用到）
    let blanket: RGB
    /// 主文字
    let ink: RGB
    /// 次要文字
    let inkSoft: RGB

    static func of(_ mood: Mood, dark: Bool) -> Palette {
        switch (mood, dark) {
        case (.tired, false):
            return Palette(
                wall: RGB(0xA9B4DB), floor: RGB(0x9AA6D3), clay: RGB(0xDCE1F5), clayDeep: RGB(0x6A78B4),
                blanket: RGB(0x7F8CC2), ink: RGB(0x141938), inkSoft: RGB(0x2C335E)
            )
        case (.tired, true):
            return Palette(
                wall: RGB(0x141934), floor: RGB(0x1B2144), clay: RGB(0x7F8CC4), clayDeep: RGB(0x3A458A),
                blanket: RGB(0x3B4680), ink: RGB(0xDDE2F7), inkSoft: RGB(0x9CA6D2)
            )
        case (.numb, false):
            return Palette(
                wall: RGB(0xC6CBC4), floor: RGB(0xB4BBB2), clay: RGB(0xE6E9E2), clayDeep: RGB(0x7F8B80),
                blanket: RGB(0x9AA59A), ink: RGB(0x232823), inkSoft: RGB(0x414941)
            )
        case (.numb, true):
            return Palette(
                wall: RGB(0x181B19), floor: RGB(0x212523), clay: RGB(0x8E978F), clayDeep: RGB(0x4A544C),
                blanket: RGB(0x48514A), ink: RGB(0xE3E7E2), inkSoft: RGB(0xA2ABA3)
            )
        case (.hide, false):
            return Palette(
                wall: RGB(0xA3BBA9), floor: RGB(0x94AF9B), clay: RGB(0xE4E6CF), clayDeep: RGB(0x5C7A63),
                blanket: RGB(0x4C7560), ink: RGB(0x0E2017), inkSoft: RGB(0x1E382B)
            )
        case (.hide, true):
            return Palette(
                wall: RGB(0x0F1914), floor: RGB(0x15231B), clay: RGB(0xA3AF95), clayDeep: RGB(0x3F5A48),
                blanket: RGB(0x35584A), ink: RGB(0xDCE8DD), inkSoft: RGB(0x92A898)
            )
        case (.annoyed, false):
            return Palette(
                wall: RGB(0xE2B955), floor: RGB(0xD6AA44), clay: RGB(0xF7E1A2), clayDeep: RGB(0xB87A1C),
                blanket: RGB(0xA87420), ink: RGB(0x2E1F08), inkSoft: RGB(0x4A340D)
            )
        case (.annoyed, true):
            return Palette(
                wall: RGB(0x231909), floor: RGB(0x2E210C), clay: RGB(0xC2943F), clayDeep: RGB(0x7A4F12),
                blanket: RGB(0x6B4A17), ink: RGB(0xF6E7C4), inkSoft: RGB(0xC4A970)
            )
        }
    }
}
