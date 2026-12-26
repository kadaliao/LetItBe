import SwiftUI
import WidgetKit

struct RootView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(LumpDirector.self) private var director
    @Environment(AppearanceModel.self) private var appearance
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var now = Date.now

    var body: some View {
        StageView()
            .preferredColorScheme(appearance.mode.colorScheme(at: now))
            .onOpenURL(perform: open)
            .onReceive(NotificationCenter.default.publisher(for: RouteSignal.name)) { _ in follow(SharedStore.takeRoute()) }
            .onChange(of: scenePhase, initial: true) { _, phase in
                switch phase {
                case .active:
                    now = .now
                    director.startMotion()
                    follow(SharedStore.takeRoute())
                case .background:
                    director.stopMotion()
                    deck.rest()
                    WidgetCenter.shared.reloadAllTimelines()
                default:
                    break
                }
            }
            .onChange(of: reduceMotion, initial: true) { _, reduce in director.setReduceMotion(reduce) }
            .onAppear {
                if let id = LaunchOptions.line { deck.show(id: id) }
            }
            .task {
                // 跨过 22:00 / 05:00 时自动换昼夜
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(60))
                    now = .now
                }
            }
    }

    private func follow(_ route: Route?) {
        guard let route, deck.mood != nil else { return }
        stage.sheet = nil
        switch route {
        case .line:
            stage.go(.home)
            deck.next()
        case .breathe:
            stage.startsBreathingImmediately = true
            stage.go(.breathing)
        case .sounds:
            stage.go(.sounds)
        }
    }

    /// letitbe://line/<id>、letitbe://breathe，以及 2.x 小组件的 letitbe://card/<id>
    private func open(_ url: URL) {
        guard url.scheme == "letitbe" else { return }
        switch url.host() {
        case "line", "card":
            stage.sheet = nil
            if deck.show(id: url.lastPathComponent) { stage.go(.home) }
        case "breathe":
            follow(.breathe)
        default:
            break
        }
    }
}

/// 泥在最底下，场景的字盖在上面。
private struct StageView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(LumpDirector.self) private var director
    @Environment(\.colorScheme) private var scheme

    private var palette: Palette { .of(deck.mood ?? .tired, dark: scheme == .dark) }

    var body: some View {
        @Bindable var stage = stage
        ZStack {
            LumpView(director: director)
                .ignoresSafeArea()
                .accessibilityHidden(true)

            lumpAccessibility

            scene
                .transition(.opacity)
        }
        .environment(\.palette, palette)
        .animation(.smooth(duration: 0.6), value: deck.mood)
        .animation(.smooth(duration: 0.6), value: scheme)
        .onChange(of: deck.mood, initial: true) { _, mood in director.show(mood ?? .tired) }
        .onChange(of: scheme, initial: true) { _, scheme in director.setDark(scheme == .dark) }
        .onChange(of: stage.scene) { _, scene in director.setLayout(Stage.layout(for: scene)) }
        .sheet(item: $stage.sheet) { sheet in
            Group {
                switch sheet {
                case .keepsakes: KeepsakesView()
                case .compose: ComposeView()
                case .settings: SettingsView()
                case let .share(line): ShareView(line: line)
                }
            }
            .environment(\.palette, sheetPalette(sheet))
            .presentationDragIndicator(.hidden)
            .presentationBackground(sheetPalette(sheet).wall.color)
        }
        .accessibilityAction(.escape) {
            if stage.scene != .home, stage.scene != .welcome { stage.back() }
        }
    }

    /// 旁白眼里的泥：只有身体那么大，不挡住别的东西。
    private var lumpAccessibility: some View {
        GeometryReader { proxy in
            let body = Stage.layout(for: stage.scene).body(in: proxy.size)
            Color.clear
                .frame(width: body.width, height: body.height)
                .accessibilityElement()
                .accessibilityLabel(Text("lump_label"))
                .accessibilityValue(Text((deck.mood ?? .tired).summary))
                .accessibilityHint(stage.scene == .home ? Text("lump_hint") : Text(""))
                .accessibilityAddTraits(stage.scene == .home ? .isButton : .isImage)
                .accessibilityAction { director.pokeFromAccessibility(in: proxy.size) }
                .accessibilityIdentifier("lump")
                .position(x: body.midX, y: body.midY)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilitySortPriority(-1)
    }

    private func sheetPalette(_ sheet: Stage.Sheet) -> Palette {
        if case let .share(line) = sheet { return .of(line.mood, dark: scheme == .dark) }
        return palette
    }

    @ViewBuilder
    private var scene: some View {
        switch stage.scene {
        case .welcome: WelcomeView()
        case .home: HomeView()
        case .relief: ReliefMenuView()
        case .breathing: BreathingView()
        case .toss: TossView()
        case .sounds: SoundsView()
        case .tiny: TinyView()
        }
    }
}
