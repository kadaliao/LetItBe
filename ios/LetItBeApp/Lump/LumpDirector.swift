import CoreMotion
import MetalKit
import SwiftUI

/// 泥的导演：各个场景通过它下指令，渲染视图每帧来取画面。
@MainActor
@Observable
final class LumpDirector: NSObject {
    /// 手指按在泥上多久算「按住」，进入跟随呼吸
    private static let holdDelay: Duration = .milliseconds(420)

    @ObservationIgnored let renderer: LumpRenderer?
    @ObservationIgnored private(set) var simulation: LumpSimulation
    @ObservationIgnored private var lastFrame: CFTimeInterval?
    @ObservationIgnored private var renderScale: CGFloat = 0.72
    @ObservationIgnored private var slowFrames = 0
    @ObservationIgnored private let motion = CMMotionManager()
    @ObservationIgnored private var holdTask: Task<Void, Never>?
    @ObservationIgnored private var isTouchingLump = false
    /// 由呼吸练习提供，每帧求值
    @ObservationIgnored var breathSource: (() -> Float?)?

    /// 轻点泥。参数是手指在屏幕上的位置，文字会往那里掉。
    @ObservationIgnored var onPoke: ((CGPoint) -> Void)?
    @ObservationIgnored var onHoldChanged: ((Bool) -> Void)?
    /// 有的场景里泥不接受戳
    @ObservationIgnored var isInteractive = true

    init(mood: Mood, isDark: Bool) {
        simulation = LumpSimulation(mood: mood, isDark: isDark)
        renderer = LumpRenderer()
        super.init()
    }

    // MARK: - 指令

    func show(_ mood: Mood) { simulation.mood = mood }
    func setDark(_ isDark: Bool) { simulation.isDark = isDark }
    func setReduceMotion(_ reduce: Bool) { simulation.reduceMotion = reduce }
    func setLayout(_ layout: LumpSimulation.Layout) { simulation.layout = layout }
    func setCalm(_ calm: Float) { simulation.calm = calm }
    func setDim(_ dim: Float) { simulation.dim = dim }
    func settle() { simulation.settle() }
    func drop() { simulation.drop() }
    func gulp() { simulation.gulp() }
    func glanceUp() { simulation.glanceUp() }

    /// 没有手指（旁白、键盘）时的戳。
    func pokeFromAccessibility(in size: CGSize) {
        let anchor = simulation.layout.anchor
        let location = SIMD2(anchor.x, anchor.y - 0.07)
        if let hit = simulation.hit(at: location, aspect: Float(size.height / max(size.width, 1))) {
            simulation.press(at: hit.point, normal: hit.normal)
            simulation.release()
        }
        onPoke?(CGPoint(x: size.width * CGFloat(location.x), y: size.height * CGFloat(location.y)))
    }

    func startMotion() {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        motion.deviceMotionUpdateInterval = 1 / 20
        motion.startDeviceMotionUpdates()
    }

    func stopMotion() {
        motion.stopDeviceMotionUpdates()
        lastFrame = nil
    }

    // MARK: - 触摸

    func touchBegan(at point: CGPoint, in size: CGSize) {
        guard isInteractive, size.width > 0 else { return }
        let location = SIMD2(Float(point.x / size.width), Float(point.y / size.height))
        let aspect = Float(size.height / size.width)
        guard let hit = simulation.hit(at: location, aspect: aspect) else {
            simulation.lookTarget = simulation.gaze(toward: location, aspect: aspect)
            return
        }
        isTouchingLump = true
        simulation.press(at: hit.point, normal: hit.normal)
        Haptics.shared.press()
        holdTask?.cancel()
        holdTask = Task { [weak self] in
            try? await Task.sleep(for: Self.holdDelay)
            guard !Task.isCancelled, let self, self.isTouchingLump else { return }
            self.holdTask = nil
            self.onHoldChanged?(true)
        }
    }

    func touchMoved(to point: CGPoint, in size: CGSize) {
        guard size.width > 0 else { return }
        let location = SIMD2(Float(point.x / size.width), Float(point.y / size.height))
        let aspect = Float(size.height / size.width)
        if isTouchingLump {
            if let hit = simulation.hit(at: location, aspect: aspect) {
                simulation.movePress(to: hit.point, normal: hit.normal)
            }
        } else if isInteractive {
            simulation.lookTarget = simulation.gaze(toward: location, aspect: aspect)
        }
    }

    func touchEnded(at point: CGPoint, cancelled: Bool) {
        simulation.lookTarget = nil
        guard isTouchingLump else { return }
        isTouchingLump = false
        simulation.release()
        if holdTask != nil {
            // 还没到「按住」的时间就松手了：算戳一下
            holdTask?.cancel()
            holdTask = nil
            if !cancelled { onPoke?(point) }
        } else {
            onHoldChanged?(false)
        }
    }

    // MARK: - 每帧

    func advance() {
        let now = CACurrentMediaTime()
        let delta = lastFrame.map { now - $0 } ?? 1 / 30
        lastFrame = now
        if let gravity = motion.deviceMotion?.gravity {
            simulation.gravity = Float(min(max(gravity.x * 1.3, -1), 1))
        }
        simulation.guidedBreath = breathSource?()
        simulation.step(Float(delta))
        if simulation.takeLanding() { Haptics.shared.thud() }
    }

    /// 按 GPU 实际耗时调分辨率：老机器自动降，绝不为了好看发烫。
    func record(gpuTime: CFTimeInterval) {
        guard gpuTime > 0 else { return }
        let budget = 0.010
        if gpuTime > budget {
            slowFrames += 1
        } else {
            slowFrames = max(0, slowFrames - 1)
        }
        if slowFrames > 12, renderScale > 0.38 {
            renderScale *= 0.85
            slowFrames = 0
        }
    }

    var preferredFrameRate: Int {
        let process = ProcessInfo.processInfo
        if process.isLowPowerModeEnabled || process.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue {
            return 20
        }
        return isTouchingLump || simulation.lift > 0 ? 60 : 30
    }

    func drawableSize(for bounds: CGSize, screenScale: CGFloat) -> CGSize {
        let scale = max(1, screenScale * renderScale)
        return CGSize(width: (bounds.width * scale).rounded(), height: (bounds.height * scale).rounded())
    }
}
