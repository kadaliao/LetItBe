import AppIntents

/// 不打开 App，直接把一句话交给 Siri 念出来或交给快捷指令。
struct GetLineIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_get_line_title"
    static let description = IntentDescription("intent_get_line_description")

    @Parameter(title: "intent_mood_type")
    var mood: Mood?

    static var parameterSummary: some ParameterSummary {
        Summary("intent_get_line_summary \(\.$mood)")
    }

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let mood = mood ?? SharedStore.mood ?? .tired
        let line = LineLibrary.bundled.lines(for: mood, during: Moment.active()).randomElement()
        let text = (line?.text ?? "").replacingOccurrences(of: "\n", with: ContentLanguage.current == .chinese ? "" : " ")
        return .result(value: text, dialog: "\(text)")
    }
}

struct LetItBeShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenLineIntent(),
            phrases: ["One line from \(.applicationName)", "Let me be with \(.applicationName)"],
            shortTitle: "intent_open_line_title",
            systemImageName: "text.quote"
        )
        AppShortcut(
            intent: OpenBreathingIntent(),
            phrases: ["Breathe with \(.applicationName)", "Take a breath with \(.applicationName)"],
            shortTitle: "intent_breathe_title",
            systemImageName: "wind"
        )
    }
}
