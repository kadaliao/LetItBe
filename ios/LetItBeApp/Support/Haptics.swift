import CoreHaptics
import UIKit

/// 泥的手感。所有触觉都从这里出，设置里可以整个关掉。
@MainActor
final class Haptics {
    static let shared = Haptics()
    static let enabledKey = "haptics_enabled"

    private var engine: CHHapticEngine?
    private var breathPlayer: (any CHHapticAdvancedPatternPlayer)?
    private let selectionGenerator = UISelectionFeedbackGenerator()

    private var isEnabled: Bool {
        UserDefaults.standard.object(forKey: Self.enabledKey) as? Bool ?? true
    }

    private init() {}

    // MARK: - 单次

    /// 手指陷进泥里：先软后沉
    func press() {
        play([
            .transient(at: 0, intensity: 0.45, sharpness: 0.12),
            .swell(at: 0.01, duration: 0.14, intensity: 0.40, sharpness: 0.05)
        ])
    }

    /// 摔在地上
    func thud() {
        play([
            .transient(at: 0, intensity: 1.0, sharpness: 0.08),
            .swell(at: 0.02, duration: 0.24, intensity: 0.55, sharpness: 0.02)
        ])
    }

    /// 咽下去：咕咚一下
    func gulp() {
        play([
            .transient(at: 0, intensity: 0.7, sharpness: 0.1),
            .swell(at: 0.05, duration: 0.18, intensity: 0.5, sharpness: 0.04),
            .transient(at: 0.27, intensity: 0.35, sharpness: 0.05)
        ])
    }

    func select() {
        guard isEnabled else { return }
        selectionGenerator.selectionChanged()
    }

    func confirm() {
        play([.transient(at: 0, intensity: 0.5, sharpness: 0.3)])
    }

    // MARK: - 呼吸

    /// 吸气时渐强，呼气时渐弱，闭着眼也跟得上。
    func breathe(rising: Bool, seconds: TimeInterval) {
        stopBreathing()
        guard isEnabled, let engine = runningEngine() else { return }
        do {
            let event = CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.6),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.03)
                ],
                relativeTime: 0,
                duration: seconds
            )
            let curve = CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: [
                    .init(relativeTime: 0, value: rising ? 0.05 : 0.75),
                    .init(relativeTime: seconds * 0.8, value: rising ? 0.75 : 0.12),
                    .init(relativeTime: seconds, value: 0)
                ],
                relativeTime: 0
            )
            let player = try engine.makeAdvancedPlayer(with: CHHapticPattern(events: [event], parameterCurves: [curve]))
            try player.start(atTime: CHHapticTimeImmediate)
            breathPlayer = player
        } catch {
            breathPlayer = nil
        }
    }

    func stopBreathing() {
        try? breathPlayer?.stop(atTime: CHHapticTimeImmediate)
        breathPlayer = nil
    }

    // MARK: - 引擎

    private enum Beat {
        case transient(at: TimeInterval, intensity: Float, sharpness: Float)
        case swell(at: TimeInterval, duration: TimeInterval, intensity: Float, sharpness: Float)

        var event: CHHapticEvent {
            switch self {
            case let .transient(time, intensity, sharpness):
                CHHapticEvent(eventType: .hapticTransient, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)
                ], relativeTime: time)
            case let .swell(time, duration, intensity, sharpness):
                CHHapticEvent(eventType: .hapticContinuous, parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                    CHHapticEventParameter(parameterID: .attackTime, value: 0.02),
                    CHHapticEventParameter(parameterID: .releaseTime, value: 0.12)
                ], relativeTime: time, duration: duration)
            }
        }
    }

    private func play(_ beats: [Beat]) {
        guard isEnabled, let engine = runningEngine() else { return }
        do {
            let pattern = try CHHapticPattern(events: beats.map(\.event), parameters: [])
            try engine.makePlayer(with: pattern).start(atTime: CHHapticTimeImmediate)
        } catch {
            // 触觉是锦上添花，失败就安静地没有
        }
    }

    private func runningEngine() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        do {
            if engine == nil {
                let created = try CHHapticEngine()
                created.isAutoShutdownEnabled = true
                created.resetHandler = { [weak created] in try? created?.start() }
                engine = created
            }
            try engine?.start()
            return engine
        } catch {
            engine = nil
            return nil
        }
    }
}
