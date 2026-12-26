import SwiftUI

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    /// 深夜就该是暗的：「跟随系统」在 22:00–04:59 强制暗色，白天才真正跟随系统；
    /// 用户明确选了亮色或暗色，永远照办。
    func colorScheme(at date: Date = .now, calendar: Calendar = .current) -> ColorScheme? {
        switch self {
        case .system: NightWindow.contains(date, calendar: calendar) ? .dark : nil
        case .light: .light
        case .dark: .dark
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .system: "appearance_system"
        case .light: "appearance_light"
        case .dark: "appearance_dark"
        }
    }
}

enum NightWindow {
    static func contains(_ date: Date = .now, calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 22 || hour < 5
    }
}

@MainActor
@Observable
final class AppearanceModel {
    private static let modeKey = "appearance_mode"
    private static let legacyDarkKey = "letitbe_dark_mode"

    @ObservationIgnored private let defaults: UserDefaults

    var mode: AppearanceMode {
        didSet { defaults.set(mode.rawValue, forKey: Self.modeKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let stored = defaults.string(forKey: Self.modeKey).flatMap(AppearanceMode.init(rawValue:)) {
            mode = stored
        } else if defaults.object(forKey: Self.legacyDarkKey) != nil {
            // 1.x 的暗色开关：开着 → 暗色，关着 → 跟随系统
            mode = defaults.bool(forKey: Self.legacyDarkKey) ? .dark : .system
            defaults.removeObject(forKey: Self.legacyDarkKey)
        } else {
            mode = .system
        }
    }
}
