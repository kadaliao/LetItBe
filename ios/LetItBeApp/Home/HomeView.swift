import SwiftUI

/// 打开就是一句话。戳泥换一句，按住一起呼吸，左右划也行。
struct HomeView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(KeepsakeStore.self) private var keepsakes
    @Environment(BreathingSession.self) private var breathing
    @Environment(LumpDirector.self) private var director
    @Environment(\.palette) private var palette

    private struct Shown: Identifiable, Equatable {
        let id = UUID()
        let line: Line
        var isLeaving = false
        var target = CGPoint.zero
    }

    @State private var shown: [Shown] = []
    @State private var isHolding = false
    @AppStorage("poke_count") private var pokeCount = 0
    @AppStorage("hold_count") private var holdCount = 0

    var body: some View {
        VStack(spacing: 0) {
            TopBar()
                .padding(.horizontal, Metrics.margin - 12)
                .padding(.top, 6)

            words
                .opacity(isHolding ? 0 : 1)
                .overlay(alignment: .topLeading) {
                    if isHolding { heldBreath }
                }
                .animation(.smooth(duration: 0.5), value: isHolding)

            hint
            BottomBar()
                .padding(.horizontal, Metrics.margin - 6)
                .padding(.bottom, 10)
                .opacity(isHolding ? 0.25 : 1)
        }
        .onAppear(perform: enter)
        .onDisappear(perform: leave)
        .onChange(of: deck.current) { _, line in present(line) }
    }

    // MARK: - 句子

    private var words: some View {
        ScrollView {
            ZStack(alignment: .topLeading) {
                ForEach(shown) { item in
                    StagedLine(line: item.line, isLeaving: item.isLeaving, target: item.target)
                }
            }
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 52)
            .padding(.bottom, 24)
        }
        .modifier(WordsViewport(share: 0.50))
        .contentShape(.rect)
        .simultaneousGesture(swipe)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                let travel = value.translation
                guard abs(travel.width) > 56, abs(travel.width) > abs(travel.height) * 1.4 else { return }
                Haptics.shared.select()
                if travel.width < 0 {
                    deck.next()
                } else {
                    deck.previous()
                }
            }
    }

    private func present(_ line: Line?, target: CGPoint? = nil) {
        let landing = target ?? lastPoke
        for index in shown.indices where !shown[index].isLeaving {
            shown[index].target = landing
            shown[index].isLeaving = true
        }
        if let line { shown.append(Shown(line: line)) }
        director.glanceUp()
        Task {
            try? await Task.sleep(for: .milliseconds(700))
            shown.removeAll { $0.isLeaving }
        }
    }

    // MARK: - 泥

    @State private var lastPoke = CGPoint(x: 200, y: 660)

    private func enter() {
        if shown.isEmpty, let line = deck.current { shown = [Shown(line: line)] }
        director.isInteractive = true
        director.onPoke = { point in
            lastPoke = point
            pokeCount += 1
            deck.next()
        }
        director.onHoldChanged = { holding in
            isHolding = holding
            if holding {
                holdCount += 1
                breathing.pattern = .slow
                breathing.startOpenEnded(mood: deck.mood ?? .tired)
            } else {
                breathing.stop()
            }
            director.setCalm(holding ? 1 : 0)
            director.setDim(holding ? 0.72 : 1)
        }
    }

    private func leave() {
        director.onPoke = nil
        director.onHoldChanged = nil
        if isHolding {
            breathing.stop()
            director.setCalm(0)
            director.setDim(1)
        }
    }

    private var heldBreath: some View {
        BreathWord(phase: breathing.phase)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 52)
            .transition(.opacity)
    }

    @ViewBuilder
    private var hint: some View {
        let text: LocalizedStringResource? =
            isHolding ? "hold_release_hint" : pokeCount < 3 ? "poke_hint" : (holdCount == 0 && pokeCount < 14) ? "hold_hint" : nil
        Text(text ?? "poke_hint")
            .font(.footnote)
            .foregroundStyle(palette.inkSoft.color)
            .opacity(text == nil ? 0 : 1)
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .accessibilityHidden(true)
            .padding(.bottom, 14)
            .animation(.smooth, value: pokeCount)
    }
}

/// 「吸气」「呼气」，跟着节奏换。
struct BreathWord: View {
    let phase: BreathPattern.Phase
    @Environment(\.palette) private var palette

    var body: some View {
        Text(word)
            .font(Typeface.words(46, relativeTo: .largeTitle))
            .foregroundStyle(palette.ink.color)
            .contentTransition(.opacity)
            .animation(.smooth(duration: 0.6), value: phase)
            .accessibilityIdentifier("breath_phase")
            .accessibilityAddTraits(.updatesFrequently)
    }

    private var word: LocalizedStringResource {
        switch phase {
        case .inhale: "breath_in"
        case .topUp: "breath_top_up"
        case .hold: "breath_hold"
        case .exhale: "breath_out"
        }
    }
}

// MARK: - 顶部

private struct TopBar: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(\.palette) private var palette
    @Namespace private var selection

    private let isChinese = ContentLanguage.current == .chinese

    var body: some View {
        HStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(Mood.allCases) { mood in
                        chip(mood)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            Spacer(minLength: 8)

            Menu {
                Button("menu_keepsakes", systemImage: "bookmark") { stage.sheet = .keepsakes }
                    .accessibilityIdentifier("menu_keepsakes")
                Button("menu_compose", systemImage: "square.and.pencil") { stage.sheet = .compose }
                    .accessibilityIdentifier("menu_compose")
                Divider()
                Button("menu_settings", systemImage: "gearshape") { stage.sheet = .settings }
                    .accessibilityIdentifier("menu_settings")
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 18))
                    .foregroundStyle(palette.ink.color)
                    .frame(width: 44, height: 44)
                    .contentShape(.rect)
            }
            .accessibilityLabel(Text("menu_label"))
            .accessibilityIdentifier("main_menu")
        }
    }

    private func chip(_ mood: Mood) -> some View {
        let isSelected = deck.mood == mood
        return Button {
            guard !isSelected else { return }
            Haptics.shared.select()
            withAnimation(.smooth(duration: 0.4)) { deck.select(mood) }
        } label: {
            Text(mood.name)
                .font(Typeface.words(isChinese ? 21 : 17, relativeTo: .body))
                .foregroundStyle(isSelected ? palette.ink.color : palette.inkSoft.color)
                .padding(.horizontal, isChinese ? 13 : 10)
                .frame(minWidth: 44, minHeight: 44)
                .background {
                    if isSelected {
                        Capsule()
                            .fill(palette.clay.color.opacity(0.42))
                            .frame(height: 36)
                            .matchedGeometryEffect(id: "selected", in: selection)
                    }
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityShowsLargeContentViewer { Text(mood.name) }
        .accessibilityLabel(Text(mood.name))
        .accessibilityHint(Text(mood.summary))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("mood_\(mood.rawValue)")
    }
}

// MARK: - 底部

private struct BottomBar: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(KeepsakeStore.self) private var keepsakes
    @Environment(SoundPlayer.self) private var sound

    private var line: Line? {
        deck.current?.id == LineDeck.lingerID ? nil : deck.current
    }

    var body: some View {
        HStack(spacing: 10) {
            let isKept = line.map(keepsakes.contains) ?? false
            Button {
                guard let line else { return }
                Haptics.shared.confirm()
                keepsakes.toggle(line)
            } label: {
                Image(systemName: isKept ? "bookmark.fill" : "bookmark")
                    .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(IconButtonStyle())
            .disabled(line == nil)
            .accessibilityLabel(Text(isKept ? "line_release" : "line_keep"))
            .accessibilityIdentifier("line_keep")

            Button {
                if let line { stage.sheet = .share(line) }
            } label: {
                Image(systemName: "square.and.arrow.up")
                    .offset(y: -1)
            }
            .buttonStyle(IconButtonStyle())
            .disabled(line == nil)
            .accessibilityLabel(Text("line_share"))
            .accessibilityIdentifier("line_share")

            if let playing = sound.playing {
                Button {
                    sound.stop()
                } label: {
                    Image(systemName: "waveform")
                        .symbolEffect(.variableColor.iterative, options: .repeating.speed(0.4))
                }
                .buttonStyle(IconButtonStyle())
                .accessibilityLabel(Text("sound_stop \(String(localized: playing.name))"))
                .accessibilityIdentifier("sound_stop")
                .transition(.scale.combined(with: .opacity))
            }

            Spacer(minLength: 0)

            Button("relief_title") {
                Haptics.shared.select()
                stage.go(.relief)
            }
            .buttonStyle(InkButtonStyle())
            .accessibilityIdentifier("relief_entry")
        }
        .animation(.snappy, value: sound.playing)
    }
}
