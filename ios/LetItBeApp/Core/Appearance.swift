import SwiftUI

extension RGB {
    var color: Color { Color(.sRGB, red: red, green: green, blue: blue) }
}

extension Mood {
    var name: LocalizedStringResource {
        switch self {
        case .tired: "mood_tired"
        case .numb: "mood_numb"
        case .hide: "mood_hide"
        case .annoyed: "mood_annoyed"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .tired: "mood_tired_summary"
        case .numb: "mood_numb_summary"
        case .hide: "mood_hide_summary"
        case .annoyed: "mood_annoyed_summary"
        }
    }
}

/// 句子用朱雀仿宋（英文用系统衬线体），界面用系统字体。
enum Typeface {
    static let fangsong = "LumpFangsong"

    static func words(_ size: CGFloat, relativeTo style: Font.TextStyle = .title) -> Font {
        switch ContentLanguage.current {
        case .chinese:
            return .custom(fangsong, size: size, relativeTo: style)
        case .english:
            let scaled = UIFontMetrics(forTextStyle: style.uiKit).scaledValue(for: size * 0.92)
            return .system(size: scaled, weight: .regular, design: .serif)
        }
    }

    /// 出图与小组件用，不随动态字体缩放。
    static func fixedWords(_ size: CGFloat) -> Font {
        switch ContentLanguage.current {
        case .chinese: .custom(fangsong, fixedSize: size)
        case .english: .system(size: size * 0.92, weight: .regular, design: .serif)
        }
    }
}

private extension Font.TextStyle {
    var uiKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .callout: .callout
        case .footnote: .footnote
        default: .body
        }
    }
}
