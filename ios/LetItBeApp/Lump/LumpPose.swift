import Foundation
import simd

/// 烂泥的躺法。每种状态一套目标值，切换时逐项插值，所以换状态就是一次形变。
struct LumpPose: Equatable, Sendable {
    /// 0 = 圆鼓鼓一团，1 = 彻底摊平
    var flatten: Float
    /// 表面躁动的幅度
    var restless: Float
    /// 被子盖了多少，0 = 悬在画面外，1 = 盖严
    var blanket: Float
    /// 0 = 闭眼，1 = 睁眼
    var eyeOpen: Float
    /// 眼睛的倾斜，正值像皱着眉
    var eyeTilt: Float
    /// 闭眼时的弧度
    var eyeCurve: Float
    /// 往一侧塌下去的程度
    var slump: Float

    static func of(_ mood: Mood) -> LumpPose {
        switch mood {
        case .tired:
            return LumpPose(flatten: 0.86, restless: 0, blanket: 0, eyeOpen: 0, eyeTilt: -0.10, eyeCurve: 1, slump: 0.55)
        case .numb:
            return LumpPose(flatten: 0.34, restless: 0, blanket: 0, eyeOpen: 0.95, eyeTilt: 0, eyeCurve: 0, slump: 0)
        case .hide:
            return LumpPose(flatten: 0.40, restless: 0, blanket: 1, eyeOpen: 0.85, eyeTilt: -0.12, eyeCurve: 0, slump: 0.1)
        case .annoyed:
            return LumpPose(flatten: 0.22, restless: 1, blanket: 0, eyeOpen: 0.10, eyeTilt: 0.44, eyeCurve: 0, slump: 0.05)
        }
    }

    func mixed(with other: LumpPose, by amount: Float) -> LumpPose {
        func mix(_ from: Float, _ to: Float) -> Float { from + (to - from) * amount }
        return LumpPose(
            flatten: mix(flatten, other.flatten),
            restless: mix(restless, other.restless),
            blanket: mix(blanket, other.blanket),
            eyeOpen: mix(eyeOpen, other.eyeOpen),
            eyeTilt: mix(eyeTilt, other.eyeTilt),
            eyeCurve: mix(eyeCurve, other.eyeCurve),
            slump: mix(slump, other.slump)
        )
    }
}

/// 与 `LumpShader.metal` 里的同名结构逐字段对应，改一边必须改另一边。
struct LumpUniforms {
    var wall = SIMD4<Float>(repeating: 0)
    var floor = SIMD4<Float>(repeating: 0)
    var clay = SIMD4<Float>(repeating: 0)
    var clayDeep = SIMD4<Float>(repeating: 0)
    var blanketColor = SIMD4<Float>(repeating: 0)
    var ink = SIMD4<Float>(repeating: 0)
    /// 手指按出来的坑：xyz 是挖去的球心，w 是半径，0 表示没有
    var dent0 = SIMD4<Float>(repeating: 0)
    var dent1 = SIMD4<Float>(repeating: 0)
    var dent2 = SIMD4<Float>(repeating: 0)
    var resolution = SIMD2<Float>(repeating: 1)
    /// 泥底部中心在画面里的位置，0…1，原点在左上
    var anchor = SIMD2<Float>(0.5, 0.8)
    var gaze = SIMD2<Float>(repeating: 0)
    /// 画面宽度对应多少世界单位，越大泥越小
    var span: Float = 4.4
    var time: Float = 0
    var flatten: Float = 0
    var restless: Float = 0
    var blanket: Float = 0
    var eyeOpen: Float = 0
    var eyeTilt: Float = 0
    var eyeCurve: Float = 0
    var slump: Float = 0
    var lean: Float = 0
    var squash: Float = 0
    var breath: Float = 0
    /// 1 = 只输出泥和影子，背景透明（出图用）
    var cutout: Float = 0
    /// 整体亮度，呼吸练习时把屋子调暗
    var dim: Float = 1
    /// 离地多高，首次登场时从天上掉下来
    var lift: Float = 0

    mutating func apply(_ pose: LumpPose) {
        flatten = pose.flatten
        restless = pose.restless
        blanket = pose.blanket
        eyeOpen = pose.eyeOpen
        eyeTilt = pose.eyeTilt
        eyeCurve = pose.eyeCurve
        slump = pose.slump
    }

    mutating func apply(_ palette: Palette) {
        wall = palette.wall.linear
        floor = palette.floor.linear
        clay = palette.clay.linear
        clayDeep = palette.clayDeep.linear
        blanketColor = palette.blanket.linear
        ink = palette.ink.linear
    }
}
