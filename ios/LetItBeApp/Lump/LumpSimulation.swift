import Foundation
import simd

struct Spring: Sendable {
    var value: Float
    var velocity: Float = 0

    /// 半隐式欧拉。步长过大时拆小步，掉帧也不会炸开。
    mutating func step(toward target: Float, stiffness: Float, damping: Float, dt: Float) {
        let count = max(1, Int((dt / 0.008).rounded(.up)))
        let slice = dt / Float(count)
        for _ in 0..<count {
            velocity += ((target - value) * stiffness - velocity * damping) * slice
            value += velocity * slice
        }
    }
}

/// 泥的物理：形变、手指印、眼神、眨眼。不碰 UIKit 和 Metal，可以单独测试。
struct LumpSimulation: Sendable {
    struct Layout: Equatable, Sendable {
        /// 泥底部中心在画面里的位置
        var anchor: SIMD2<Float>
        /// 画面宽度对应的世界单位，越大泥越小
        var span: Float

        /// 泥的身体在屏幕上大概占哪一块
        func body(in size: CGSize) -> CGRect {
            let unit = size.width / CGFloat(span)
            let width = min(size.width, unit * 3.9)
            let bottom = size.height * CGFloat(anchor.y) + unit * 0.2
            return CGRect(x: size.width * CGFloat(anchor.x) - width / 2, y: bottom - unit * 1.6, width: width, height: unit * 1.6)
        }
    }

    private struct Dent: Sendable {
        var point: SIMD3<Float>
        var normal: SIMD3<Float>
        var depth: Float
        var isPressed: Bool
    }

    static let fingerRadius: Float = 0.36
    private static let restingDepth: Float = -0.14

    // MARK: 外部给的目标

    var mood: Mood
    var isDark: Bool
    var layout = Layout(anchor: SIMD2(0.5, 0.80), span: 4.4)
    /// 呼吸练习驱动的起伏，-1…1；nil 表示自己随便喘
    var guidedBreath: Float?
    /// 0…1，越大越安静，「烦」会慢慢平下来
    var calm: Float = 0
    var dim: Float = 1
    /// 手机重力方向，-1…1
    var gravity: Float = 0
    /// 手指在哪，它就看哪；nil 表示随便看
    var lookTarget: SIMD2<Float>?
    var reduceMotion = false

    // MARK: 当前状态

    private(set) var pose: LumpPose
    private(set) var time: Float = 0
    private(set) var lift: Float = 0
    private var liftVelocity: Float = 0
    private var colors: ColorSet
    private var squash = Spring(value: 0)
    private var lean = Spring(value: 0)
    private var breath = Spring(value: 0)
    private var gazeX = Spring(value: 0)
    private var gazeY = Spring(value: 0)
    private var calmLevel: Float = 0
    private var dimLevel: Float = 1
    private var shownLayout: Layout
    private var dents: [Dent] = []
    private var wander = SIMD2<Float>(repeating: 0)
    private var nextWander: Float = 1.5
    private var nextBlink: Float = 2.5
    private var blinkStart: Float = -1
    private var startledUntil: Float = -1
    private var random = SystemRandomNumberGenerator()

    /// 落地的一瞬间为 true，读取后清零，用来触发一次触觉。
    private var landed = false

    init(mood: Mood, isDark: Bool) {
        self.mood = mood
        self.isDark = isDark
        pose = .of(mood)
        colors = ColorSet(.of(mood, dark: isDark))
        shownLayout = layout
    }

    // MARK: - 动作

    /// 从上方掉下来。
    mutating func drop() {
        lift = 5.2
        liftVelocity = 0
    }

    mutating func takeLanding() -> Bool {
        defer { landed = false }
        return landed
    }

    /// 戳一下。point 是世界坐标里的命中点。
    mutating func press(at point: SIMD3<Float>, normal: SIMD3<Float>) {
        if dents.count >= 3 { dents.removeFirst() }
        dents.append(Dent(point: point, normal: normal, depth: Self.restingDepth, isPressed: true))
        startledUntil = time + 0.55
        if !reduceMotion { squash.velocity -= 1.1 }
    }

    mutating func movePress(to point: SIMD3<Float>, normal: SIMD3<Float>) {
        guard let last = dents.indices.last, dents[last].isPressed else { return }
        dents[last].point += (point - dents[last].point) * 0.35
        dents[last].normal = simd_normalize(dents[last].normal + (normal - dents[last].normal) * 0.35)
    }

    mutating func release() {
        for index in dents.indices { dents[index].isPressed = false }
        if !reduceMotion { squash.velocity += 0.9 }
    }

    /// 咽下去一样东西。
    mutating func gulp() {
        startledUntil = time + 0.7
        squash.velocity -= reduceMotion ? 0.6 : 2.4
    }

    /// 抬眼看看上面的字。
    mutating func glanceUp() {
        wander = SIMD2(-0.15, 1)
        nextWander = time + 1.8
    }

    /// 直接跳到目标状态，不要过渡。
    mutating func settle() {
        pose = .of(mood)
        colors = ColorSet(.of(mood, dark: isDark))
        shownLayout = layout
        calmLevel = calm
        dimLevel = dim
    }

    // MARK: - 推进

    mutating func step(_ rawDelta: Float) {
        let dt = min(max(rawDelta, 0), 0.1)
        time += dt

        let morph = 1 - exp(-dt * 5.5)
        pose = pose.mixed(with: .of(mood), by: morph)
        colors = colors.mixed(with: ColorSet(.of(mood, dark: isDark)), by: 1 - exp(-dt * 4.5))
        calmLevel += (calm - calmLevel) * (1 - exp(-dt * 0.55))
        dimLevel += (dim - dimLevel) * (1 - exp(-dt * 2.2))
        let move = 1 - exp(-dt * 4.2)
        shownLayout.anchor += (layout.anchor - shownLayout.anchor) * move
        shownLayout.span += (layout.span - shownLayout.span) * move

        stepFall(dt)
        squash.step(toward: dents.contains(where: \.isPressed) ? -0.09 : 0, stiffness: 170, damping: 8.5, dt: dt)
        squash.value = min(max(squash.value, -0.42), 0.34)
        lean.step(toward: reduceMotion ? 0 : gravity, stiffness: 38, damping: 7, dt: dt)

        if let guidedBreath {
            breath.step(toward: guidedBreath * 1.25, stiffness: 60, damping: 15, dt: dt)
        } else {
            let idle: Float = reduceMotion ? 0 : 0.17 * sin(time * 2 * .pi / 5.2)
            breath.step(toward: idle, stiffness: 30, damping: 11, dt: dt)
        }

        stepDents(dt)
        stepEyes(dt)
    }

    private mutating func stepFall(_ dt: Float) {
        guard lift > 0 || liftVelocity != 0 else { return }
        liftVelocity -= 15 * dt
        lift += liftVelocity * dt
        if lift <= 0 {
            // 烂泥不弹跳，摔下来就是一摊
            squash.velocity += liftVelocity * 0.42
            lift = 0
            liftVelocity = 0
            landed = true
            startledUntil = time + 0.5
        }
    }

    private mutating func stepDents(_ dt: Float) {
        for index in dents.indices {
            // 按下去很快，回弹很慢：泥会记住手指一会儿
            let target: Float = dents[index].isPressed ? 0.24 : Self.restingDepth
            let rate: Float = dents[index].isPressed ? 16 : 0.95
            dents[index].depth += (target - dents[index].depth) * (1 - exp(-dt * rate))
        }
        dents.removeAll { !$0.isPressed && $0.depth < Self.restingDepth + 0.02 }
    }

    private mutating func stepEyes(_ dt: Float) {
        if time > nextBlink {
            blinkStart = time
            let pause: ClosedRange<Float> = mood == .numb ? 5...10 : 2.6...6.5
            nextBlink = time + Float.random(in: pause, using: &random)
        }
        if time > nextWander {
            // 「麻」只看着正前方
            let reach: Float = mood == .numb ? 0.1 : 0.7
            wander = SIMD2(Float.random(in: -reach...reach, using: &random), Float.random(in: -reach...reach, using: &random) * 0.6)
            nextWander = time + Float.random(in: 1.8...4.8, using: &random)
        }
        let look = lookTarget ?? (reduceMotion ? .zero : wander)
        gazeX.step(toward: look.x, stiffness: 90, damping: 17, dt: dt)
        gazeY.step(toward: look.y, stiffness: 90, damping: 17, dt: dt)
    }

    // MARK: - 输出

    /// 0 = 全闭，1 = 姿势本来的样子
    private var lid: Float {
        let elapsed = time - blinkStart
        guard blinkStart >= 0, elapsed < 0.22, !reduceMotion else { return 1 }
        return abs(elapsed / 0.11 - 1)
    }

    func uniforms(resolution: SIMD2<Float>) -> LumpUniforms {
        var uniforms = LumpUniforms()
        var shown = pose
        shown.restless *= (1 - calmLevel) * (reduceMotion ? 0.7 : 1)
        shown.eyeTilt *= 1 - 0.8 * calmLevel

        if time < startledUntil {
            // 睁着的会眯起来，睡着的会掀开一点眼皮
            let isAsleep = pose.eyeCurve > 0.5
            shown.eyeOpen = isAsleep ? 0.55 : 0.06
        } else {
            shown.eyeOpen *= lid
        }

        uniforms.apply(shown)
        colors.write(to: &uniforms)
        uniforms.resolution = resolution
        uniforms.anchor = shownLayout.anchor
        uniforms.span = shownLayout.span
        uniforms.time = reduceMotion ? 0.7 : time.truncatingRemainder(dividingBy: 1000)
        uniforms.squash = squash.value
        uniforms.lean = lean.value
        uniforms.breath = breath.value
        uniforms.gaze = SIMD2(gazeX.value, gazeY.value)
        uniforms.dim = dimLevel
        uniforms.lift = lift
        uniforms.dent0 = sphere(0)
        uniforms.dent1 = sphere(1)
        uniforms.dent2 = sphere(2)
        return uniforms
    }

    private func sphere(_ index: Int) -> SIMD4<Float> {
        guard dents.indices.contains(index) else { return .zero }
        let dent = dents[index]
        let center = dent.point + dent.normal * (Self.fingerRadius - dent.depth)
        return SIMD4(center, Self.fingerRadius)
    }

    // MARK: - 命中测试

    struct Hit: Equatable, Sendable {
        let point: SIMD3<Float>
        let normal: SIMD3<Float>
    }

    /// 屏幕上的一点（0…1）有没有落在泥上。镜头参数与着色器一致，形体用一个椭球近似。
    func hit(at location: SIMD2<Float>, aspect: Float) -> Hit? {
        let distance: Float = 11
        let pitch: Float = 0.20
        let plane = SIMD2(
            (location.x - shownLayout.anchor.x) * shownLayout.span,
            (shownLayout.anchor.y - location.y) * shownLayout.span * aspect
        )
        let forward = SIMD3<Float>(0, -sin(pitch), -cos(pitch))
        let up = SIMD3<Float>(0, cos(pitch), -sin(pitch))
        let eye = -forward * distance
        let ray = simd_normalize(forward * distance + SIMD3(plane.x, 0, 0) + up * plane.y)

        let height = 1.30 + (0.62 - 1.30) * pose.flatten
        let width = 1.16 + (1.62 - 1.16) * pose.flatten
        let cover = 0.12 * pose.blanket
        let radii = SIMD3(width * 1.18 + cover, height * 0.64 + cover, width * 0.86 + cover)
        let center = SIMD3<Float>(0.03, height * 0.40 + lift, 0)

        let origin = (eye - center) / radii
        let direction = ray / radii
        let a = simd_dot(direction, direction)
        let b = simd_dot(origin, direction)
        let c = simd_dot(origin, origin) - 1
        let discriminant = b * b - a * c
        guard discriminant >= 0 else { return nil }
        let t = (-b - discriminant.squareRoot()) / a
        let point = eye + ray * t
        guard point.y > -0.05 else { return nil }
        let normal = simd_normalize((point - center) / (radii * radii))
        return Hit(point: point, normal: normal)
    }

    /// 手指位置换算成眼神方向。
    func gaze(toward location: SIMD2<Float>, aspect: Float) -> SIMD2<Float> {
        let offset = SIMD2(
            location.x - shownLayout.anchor.x,
            (shownLayout.anchor.y - 0.06 - location.y) * aspect
        )
        return simd_clamp(offset * 2.6, SIMD2(repeating: -1.2), SIMD2(repeating: 1.2))
    }
}

/// 线性空间里的一组颜色，换状态和昼夜切换时插值。
private struct ColorSet: Sendable {
    var values: [SIMD4<Float>]

    init(_ palette: Palette) {
        values = [palette.wall, palette.floor, palette.clay, palette.clayDeep, palette.blanket, palette.ink].map(\.linear)
    }

    func mixed(with other: ColorSet, by amount: Float) -> ColorSet {
        var result = self
        for index in values.indices {
            result.values[index] += (other.values[index] - values[index]) * amount
        }
        return result
    }

    func write(to uniforms: inout LumpUniforms) {
        uniforms.wall = values[0]
        uniforms.floor = values[1]
        uniforms.clay = values[2]
        uniforms.clayDeep = values[3]
        uniforms.blanketColor = values[4]
        uniforms.ink = values[5]
    }
}
