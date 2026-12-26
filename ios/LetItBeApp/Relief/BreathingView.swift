import SwiftUI

/// 泥鼓起来就吸，塌下去就呼。
struct BreathingView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(BreathingSession.self) private var session
    @Environment(LumpDirector.self) private var director
    @Environment(\.palette) private var palette

    var body: some View {
        @Bindable var session = session
        SceneScaffold(title: session.stage == .ready ? "relief_breathe" : nil) {
            switch session.stage {
            case .ready:
                patterns
            case let .breathing(_, endsAt):
                VStack(alignment: .leading, spacing: 16) {
                    BreathWord(phase: session.phase)
                    Text(timerInterval: Date.now...max(endsAt, .now), countsDown: true)
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(palette.inkSoft.color)
                        .accessibilityIdentifier("breath_timer")
                }
                .transition(.opacity)
            case .finished:
                Ending(title: "breath_done", note: "breath_done_note")
                    .accessibilityIdentifier("breath_done")
            }
        } footer: {
            switch session.stage {
            case .ready:
                HStack(spacing: 10) {
                    PillPicker(options: [1, 2, 5], selection: $session.minutes) { Text("minutes_short \($0)") } identifier: { "minutes_\($0)" }
                    Spacer(minLength: 0)
                    Button("breath_start") { start() }
                        .buttonStyle(InkButtonStyle())
                        .accessibilityIdentifier("breath_start")
                }
            case .breathing:
                Button("breath_stop") { session.stop() }
                    .buttonStyle(SoftButtonStyle())
                    .accessibilityIdentifier("breath_stop")
            case .finished:
                HStack(spacing: 10) {
                    Button("breath_again") { start() }
                        .buttonStyle(SoftButtonStyle(fillsWidth: true))
                    Button("common_back_home") { stage.go(.home) }
                        .buttonStyle(InkButtonStyle(fillsWidth: true))
                        .accessibilityIdentifier("breath_home")
                }
            }
        }
        .animation(.smooth(duration: 0.5), value: session.stage)
        .onAppear {
            director.isInteractive = false
            session.pattern = .suggested(for: deck.mood ?? .tired, moments: Moment.active())
            if stage.startsBreathingImmediately {
                stage.startsBreathingImmediately = false
                start()
            }
        }
        .onChange(of: session.isBreathing) { _, isBreathing in setMood(isBreathing) }
        .onChange(of: stage.startsBreathingImmediately) { _, starts in
            guard starts else { return }
            stage.startsBreathingImmediately = false
            start()
        }
        .onDisappear {
            session.stop()
            setMood(false)
            director.isInteractive = true
        }
    }

    private var patterns: some View {
        VStack(spacing: 0) {
            ForEach(BreathPattern.all) { pattern in
                ChoiceRow(title: pattern.name, summary: pattern.summary, isSelected: session.pattern == pattern) {
                    Haptics.shared.select()
                    session.pattern = pattern
                }
                .accessibilityIdentifier("pattern_\(pattern.id)")
            }
        }
    }

    private func start() {
        Haptics.shared.confirm()
        session.start(mood: deck.mood ?? .tired)
        setMood(true)
    }

    private func setMood(_ isBreathing: Bool) {
        director.setCalm(isBreathing ? 1 : 0)
        director.setDim(isBreathing ? 0.72 : 1)
        director.setLayout(isBreathing ? Stage.breathingLayout : Stage.layout(for: stage.scene))
    }
}

extension BreathPattern {
    var name: LocalizedStringResource {
        switch id {
        case "sigh": "pattern_sigh"
        case "night": "pattern_night"
        default: "pattern_slow"
        }
    }

    var summary: LocalizedStringResource {
        switch id {
        case "sigh": "pattern_sigh_summary"
        case "night": "pattern_night_summary"
        default: "pattern_slow_summary"
        }
    }
}

/// 一件事做完后的收尾：一句大字，一句小字。
struct Ending: View {
    let title: LocalizedStringResource
    let note: LocalizedStringResource
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(title)
                .font(Typeface.words(39, relativeTo: .largeTitle))
                .foregroundStyle(palette.ink.color)
            Text(note)
                .font(Typeface.words(19, relativeTo: .body))
                .lineSpacing(5)
                .foregroundStyle(palette.inkSoft.color)
        }
        .padding(.top, 14)
        .accessibilityElement(children: .combine)
        .transition(.opacity)
    }
}
