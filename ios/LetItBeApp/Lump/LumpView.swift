import MetalKit
import SwiftUI

/// 铺满屏幕的泥。它是整个 App 的背景，也是唯一的主角。
struct LumpView: UIViewRepresentable {
    let director: LumpDirector

    func makeUIView(context: Context) -> LumpMetalView {
        LumpMetalView(director: director)
    }

    func updateUIView(_ view: LumpMetalView, context: Context) {}
}

final class LumpMetalView: MTKView, MTKViewDelegate {
    private let director: LumpDirector

    init(director: LumpDirector) {
        self.director = director
        super.init(frame: .zero, device: director.renderer?.device)
        colorPixelFormat = LumpRenderer.pixelFormat
        autoResizeDrawable = false
        framebufferOnly = true
        isMultipleTouchEnabled = false
        isOpaque = true
        preferredFramesPerSecond = 30
        delegate = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) {
        fatalError("LumpMetalView 只在代码里创建")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateDrawableSize()
    }

    private func updateDrawableSize() {
        let size = director.drawableSize(for: bounds.size, screenScale: traitCollection.displayScale)
        if size.width > 0, size != drawableSize { drawableSize = size }
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        updateDrawableSize()
        let rate = director.preferredFrameRate
        if preferredFramesPerSecond != rate { preferredFramesPerSecond = rate }

        director.advance()
        guard let renderer = director.renderer,
              let pass = currentRenderPassDescriptor,
              let drawable = currentDrawable,
              let buffer = renderer.queue.makeCommandBuffer() else { return }
        let resolution = SIMD2(Float(drawableSize.width), Float(drawableSize.height))
        renderer.encode(director.simulation.uniforms(resolution: resolution), pass: pass, into: buffer)
        buffer.present(drawable)
        buffer.addCompletedHandler { [weak director] finished in
            let elapsed = finished.gpuEndTime - finished.gpuStartTime
            Task { @MainActor in director?.record(gpuTime: elapsed) }
        }
        buffer.commit()
    }

    // MARK: - 触摸

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        director.touchBegan(at: touch.location(in: self), in: bounds.size)
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        director.touchMoved(to: touch.location(in: self), in: bounds.size)
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let touch = touches.first else { return }
        director.touchEnded(at: touch.location(in: self), cancelled: false)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        director.touchEnded(at: .zero, cancelled: true)
    }
}
