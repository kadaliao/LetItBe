import SwiftUI

/// 现在台上在演哪一出。泥一直在，变的只是它上面的字。
@MainActor
@Observable
final class Stage {
    enum Scene: String, Hashable {
        case welcome
        case home
        case relief
        case breathing
        case toss
        case sounds
        case tiny
    }

    enum Sheet: Identifiable, Hashable {
        case keepsakes
        case compose
        case settings
        case share(Line)

        var id: String {
            switch self {
            case .keepsakes: "keepsakes"
            case .compose: "compose"
            case .settings: "settings"
            case let .share(line): "share-\(line.id)"
            }
        }
    }

    private(set) var scene: Scene
    var sheet: Sheet?
    /// 从 Siri 或控制中心直接进来时，呼吸不用再点一次开始
    var startsBreathingImmediately = false

    init(scene: Scene) {
        self.scene = scene
    }

    func go(_ scene: Scene) {
        guard self.scene != scene else { return }
        withAnimation(.smooth(duration: 0.45)) { self.scene = scene }
    }

    func back() {
        go(scene == .relief ? .home : .relief)
    }

    static func layout(for scene: Scene) -> LumpSimulation.Layout {
        switch scene {
        case .welcome: .init(anchor: SIMD2(0.5, 0.52), span: 4.9)
        default: .init(anchor: SIMD2(0.5, 0.80), span: 4.4)
        }
    }

    /// 正在呼吸：泥挪到中间，靠近一点。
    static let breathingLayout = LumpSimulation.Layout(anchor: SIMD2(0.5, 0.63), span: 4.15)
    /// 键盘升起来时，泥让到上面。
    static let typingLayout = LumpSimulation.Layout(anchor: SIMD2(0.5, 0.49), span: 5.6)
}

extension EnvironmentValues {
    @Entry var palette = Palette.of(.tired, dark: false)
}
