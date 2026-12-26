import Foundation

/// 从 Siri、控制中心、小组件进来时要去的地方。
enum Route: String, Sendable {
    case line
    case breathe
    case sounds
}

/// App 与小组件共享的一点点偏好。这里不存任何情绪记录。
enum SharedStore {
    static let appGroupID = "group.com.letitbe.app"

    private enum Key {
        static let mood = "last_state_key"
        static let widgetOffset = "widget_card_offset"
        static let route = "pending_route"
        static let legacyFavorites = "favorite_card_ids"
    }

    static let containerURL: URL? = FileManager.default
        .containerURL(forSecurityApplicationGroupIdentifier: appGroupID)

    /// 没有 App Group 权限（比如个人签名）时退回本地存储。
    nonisolated(unsafe) static let defaults: UserDefaults = {
        guard containerURL != nil, let suite = UserDefaults(suiteName: appGroupID) else { return .standard }
        return suite
    }()

    static var mood: Mood? {
        get { defaults.string(forKey: Key.mood).flatMap(Mood.init(rawValue:)) }
        set { defaults.set(newValue?.rawValue, forKey: Key.mood) }
    }

    /// 小组件上每戳一下加一。
    static var widgetOffset: Int {
        get { defaults.integer(forKey: Key.widgetOffset) }
        set { defaults.set(newValue, forKey: Key.widgetOffset) }
    }

    /// 2.x 收藏的卡片 id，新的在前。只用于迁移。
    static var legacyFavoriteIDs: [String] {
        get { defaults.stringArray(forKey: Key.legacyFavorites) ?? [] }
        set { defaults.set(newValue, forKey: Key.legacyFavorites) }
    }

    /// 2.x 的正式包签名里漏了 App Group，状态和收藏其实都写在 App 自己的本地存储里。
    /// 3.0 起共享存储真正生效，第一次启动把它们搬过来；共享里已有的不覆盖，旧的也不删。
    static func adoptLocalData(from local: UserDefaults = .standard, into shared: UserDefaults = defaults) {
        guard local !== shared else { return }
        for key in [Key.mood, Key.legacyFavorites] where shared.object(forKey: key) == nil {
            if let value = local.object(forKey: key) { shared.set(value, forKey: key) }
        }
    }

    static func post(_ route: Route) {
        defaults.set(route.rawValue, forKey: Key.route)
    }

    static func takeRoute() -> Route? {
        defer { defaults.removeObject(forKey: Key.route) }
        return defaults.string(forKey: Key.route).flatMap(Route.init(rawValue:))
    }
}
