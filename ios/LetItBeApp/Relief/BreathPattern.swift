import Foundation

/// 一种呼吸节奏。所有进度都从开始时间推算，切到后台再回来也不会错拍。
struct BreathPattern: Identifiable, Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case inhale
        /// 吸满之后再吸一小口
        case topUp
        case hold
        case exhale
    }

    struct Step: Equatable, Sendable {
        let phase: Phase
        let seconds: TimeInterval
        /// 这一步结束时泥鼓到多高，-1…1
        let level: Double
    }

    struct Position: Equatable, Sendable {
        let stepIndex: Int
        let phase: Phase
        let level: Double
        /// 从开始数第几步，跨循环递增
        let ordinal: Int
    }

    let id: String
    let steps: [Step]

    var cycle: TimeInterval { steps.reduce(0) { $0 + $1.seconds } }

    /// 吸 4 呼 6：呼得比吸长，日常用
    static let slow = BreathPattern(id: "slow", steps: [
        Step(phase: .inhale, seconds: 4, level: 1),
        Step(phase: .exhale, seconds: 6, level: -1)
    ])

    /// 连吸两口，长长呼出：烦的时候用
    static let sigh = BreathPattern(id: "sigh", steps: [
        Step(phase: .inhale, seconds: 2.6, level: 0.72),
        Step(phase: .topUp, seconds: 1.2, level: 1),
        Step(phase: .exhale, seconds: 6.2, level: -1)
    ])

    /// 4-7-8：睡前用
    static let night = BreathPattern(id: "night", steps: [
        Step(phase: .inhale, seconds: 4, level: 1),
        Step(phase: .hold, seconds: 7, level: 1),
        Step(phase: .exhale, seconds: 8, level: -1)
    ])

    static let all = [slow, sigh, night]

    static func suggested(for mood: Mood, moments: Set<Moment>) -> BreathPattern {
        if moments.contains(.lateNight) { return .night }
        return mood == .annoyed ? .sigh : .slow
    }

    /// 练多久：取最接近所选分钟数的整循环，不在半口气上喊停。
    func duration(minutes: Int) -> TimeInterval {
        max(1, (Double(minutes) * 60 / cycle).rounded()) * cycle
    }

    func position(at elapsed: TimeInterval) -> Position {
        let clamped = max(0, elapsed)
        let round = Int(clamped / cycle)
        var remainder = clamped - Double(round) * cycle
        for (index, step) in steps.enumerated() {
            if remainder < step.seconds || index == steps.count - 1 {
                let start = steps[(index + steps.count - 1) % steps.count].level
                let progress = min(1, remainder / step.seconds)
                let eased = 0.5 - 0.5 * cos(progress * .pi)
                return Position(
                    stepIndex: index,
                    phase: step.phase,
                    level: start + (step.level - start) * eased,
                    ordinal: round * steps.count + index
                )
            }
            remainder -= step.seconds
        }
        return Position(stepIndex: 0, phase: steps[0].phase, level: -1, ordinal: 0)
    }

    /// 第 ordinal 步从什么时候开始。
    func start(ofStep ordinal: Int) -> TimeInterval {
        let round = ordinal / steps.count
        let index = ordinal % steps.count
        return Double(round) * cycle + steps[..<index].reduce(0) { $0 + $1.seconds }
    }
}
