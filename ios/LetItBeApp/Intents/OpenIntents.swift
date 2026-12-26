import AppIntents

/// 打开 App 并给一句新的。Siri、快捷指令、控制中心共用。
struct OpenLineIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_open_line_title"
    static let description = IntentDescription("intent_open_line_description")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        SharedStore.post(.line)
        await RouteSignal.send()
        return .result()
    }
}

struct OpenBreathingIntent: AppIntent {
    static let title: LocalizedStringResource = "intent_breathe_title"
    static let description = IntentDescription("intent_breathe_description")
    static let openAppWhenRun = true

    func perform() async throws -> some IntentResult {
        SharedStore.post(.breathe)
        await RouteSignal.send()
        return .result()
    }
}

/// App 已经在前台时，光写存储它不会知道，再敲一下门。
enum RouteSignal {
    static let name = Notification.Name("letitbe.route")

    @MainActor
    static func send() {
        NotificationCenter.default.post(name: name, object: nil)
    }
}
