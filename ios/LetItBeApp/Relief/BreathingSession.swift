import ActivityKit
import SwiftUI

/// 一次呼吸。时间到了自己结束；中途走开随时可以，不记录、不评价。
@MainActor
@Observable
final class BreathingSession {
    enum Stage: Equatable {
        case ready
        case breathing(startedAt: Date, endsAt: Date)
        case finished
    }

    private(set) var stage: Stage = .ready
    private(set) var phase: BreathPattern.Phase = .inhale
    var pattern: BreathPattern = .slow
    var minutes = 1

    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var activityID: String?

    var isBreathing: Bool {
        if case .breathing = stage { return true }
        return false
    }

    /// 供泥每帧读取的起伏。
    func level(at date: Date = .now) -> Float? {
        guard case let .breathing(startedAt, _) = stage else { return nil }
        return Float(pattern.position(at: date.timeIntervalSince(startedAt)).level)
    }

    func start(mood: Mood) {
        begin(mood: mood, duration: pattern.duration(minutes: minutes), showsActivity: true)
    }

    /// 按住泥时的呼吸：没有时长，松手就停。
    func startOpenEnded(mood: Mood) {
        begin(mood: mood, duration: pattern.cycle * 60, showsActivity: false)
    }

    func stop() {
        end()
        stage = .ready
    }

    private func begin(mood: Mood, duration: TimeInterval, showsActivity: Bool) {
        end()
        let start = Date.now
        let finish = start.addingTimeInterval(duration)
        stage = .breathing(startedAt: start, endsAt: finish)
        phase = pattern.steps[0].phase
        UIApplication.shared.isIdleTimerDisabled = true
        if showsActivity { startActivity(from: start, to: finish, mood: mood) }
        let pattern = pattern
        task = Task { [weak self] in
            await self?.run(pattern, from: start, to: finish)
        }
    }

    private func run(_ pattern: BreathPattern, from start: Date, to finish: Date) async {
        while !Task.isCancelled {
            let elapsed = Date.now.timeIntervalSince(start)
            if Date.now >= finish.addingTimeInterval(-0.05) { break }
            let position = pattern.position(at: elapsed + 0.01)
            let step = pattern.steps[position.stepIndex]
            phase = step.phase
            let nextStart = pattern.start(ofStep: position.ordinal + 1)
            let remaining = max(0.05, nextStart - elapsed)
            switch step.phase {
            case .inhale, .topUp: Haptics.shared.breathe(rising: true, seconds: remaining)
            case .exhale: Haptics.shared.breathe(rising: false, seconds: remaining)
            case .hold: Haptics.shared.stopBreathing()
            }
            try? await Task.sleep(for: .seconds(remaining))
        }
        guard !Task.isCancelled else { return }
        end()
        stage = .finished
        Haptics.shared.confirm()
    }

    private func end() {
        task?.cancel()
        task = nil
        Haptics.shared.stopBreathing()
        UIApplication.shared.isIdleTimerDisabled = false
        guard let activityID else { return }
        self.activityID = nil
        Self.endActivities { $0 == activityID }
    }

    // MARK: - 实时活动

    private func startActivity(from start: Date, to finish: Date, mood: Mood) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let activity = try? Activity.request(
            attributes: BreathingActivityAttributes(startDate: start, mood: mood),
            content: ActivityContent(state: .init(endDate: finish), staleDate: finish)
        )
        activityID = activity?.id
    }

    /// 上次没收尾的实时活动（比如 App 被系统杀掉），启动时清掉。
    static func clearLeftoverActivities() {
        endActivities { _ in true }
    }

    private nonisolated static func endActivities(where matches: @escaping @Sendable (String) -> Bool) {
        Task {
            for activity in Activity<BreathingActivityAttributes>.activities where matches(activity.id) {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
