import ActivityKit
import Foundation

/// 锁屏与灵动岛上的呼吸倒计时。
struct BreathingActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var endDate: Date
    }

    var startDate: Date
    var mood: Mood
}
