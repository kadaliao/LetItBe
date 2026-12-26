import Foundation

/// 四种状态。rawValue 是持久化与深链里的稳定标识，不能改。
enum Mood: String, Codable, CaseIterable, Identifiable, Sendable {
    case tired
    case numb
    case hide
    case annoyed

    var id: String { rawValue }
}
