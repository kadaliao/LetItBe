import SwiftUI
import WidgetKit

@main
struct LetItBeApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model.stage)
                .environment(model.deck)
                .environment(model.keepsakes)
                .environment(model.appearance)
                .environment(model.breathing)
                .environment(model.sound)
                .environment(model.director)
        }
    }
}

/// 各个对象在这里装配一次，之后都从环境里取。
@MainActor
struct AppModel {
    let stage: Stage
    let deck: LineDeck
    let keepsakes: KeepsakeStore
    let appearance: AppearanceModel
    let breathing: BreathingSession
    let sound: SoundPlayer
    let director: LumpDirector

    init() {
        LaunchOptions.prepare()
        SharedStore.adoptLocalData()
        let keepsakes = KeepsakeStore()
        keepsakes.migrateLegacyFavorites()
        LegacyData.removeSessionLog()

        let appearance = AppearanceModel()
        let deck = LineDeck(ownLines: { keepsakes.ownLines(for: $0) })
        deck.restore()
        let breathing = BreathingSession()
        let scene: Stage.Scene = deck.mood == nil ? .welcome : (LaunchOptions.scene ?? .home)
        let isDark = appearance.mode.colorScheme() == .dark
        let director = LumpDirector(mood: deck.mood ?? .tired, isDark: isDark)
        director.breathSource = { [weak breathing] in breathing?.level() }
        director.setLayout(Stage.layout(for: scene))
        director.settle()

        self.keepsakes = keepsakes
        self.appearance = appearance
        self.deck = deck
        self.breathing = breathing
        self.director = director
        stage = Stage(scene: scene)
        sound = SoundPlayer()
        BreathingSession.clearLeftoverActivities()
    }
}

/// 2.x 会把每次「修复」的时间和状态写进一个数据库，但从来没有任何地方用到它。
/// 隐私页说我们不记录，那就真的不记录：升级时把它删掉。
enum LegacyData {
    static func removeSessionLog(in directory: URL = .documentsDirectory) {
        for name in ["letitbe.sqlite", "letitbe.sqlite-wal", "letitbe.sqlite-shm", "letitbe.sqlite-journal"] {
            try? FileManager.default.removeItem(at: directory.appending(path: name))
        }
    }
}

/// 自动化测试与截图用的启动参数，正常启动时全部不生效。
enum LaunchOptions {
    private static let arguments = ProcessInfo.processInfo.arguments

    static var isTesting: Bool { arguments.contains("-ui-testing") }

    static func value(_ name: String) -> String? {
        guard isTesting, let index = arguments.firstIndex(of: name), arguments.indices.contains(index + 1) else { return nil }
        return arguments[index + 1]
    }

    static var scene: Stage.Scene? { value("-ui-testing-scene").flatMap(Stage.Scene.init(rawValue:)) }
    static var line: String? { value("-ui-testing-line") }

    @MainActor
    static func prepare() {
        guard isTesting else { return }
        SharedStore.mood = value("-ui-testing-state").flatMap(Mood.init(rawValue:))
        guard !arguments.contains("-ui-testing-keep-data") else { return }
        SharedStore.legacyFavoriteIDs = []
        for key in ["last_state_key", "favorite_card_ids"] { UserDefaults.standard.removeObject(forKey: key) }
        _ = SharedStore.takeRoute()
        try? FileManager.default.removeItem(at: KeepsakeStore.defaultURL)
        for key in ["appearance_mode", "poke_count", "hold_count", "seen_line_ids", "favorites_migrated_v3", "share_format", "share_code"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        if let mode = value("-ui-testing-appearance") { UserDefaults.standard.set(mode, forKey: "appearance_mode") }
        if let pokes = value("-ui-testing-pokes").flatMap(Int.init) { UserDefaults.standard.set(pokes, forKey: "poke_count") }
    }
}
