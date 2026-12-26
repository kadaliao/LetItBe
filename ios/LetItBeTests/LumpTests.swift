import Metal
import simd
import XCTest
@testable import LetItBeApp

final class LumpTests: XCTestCase {
    private let aspect: Float = 874 / 402

    /// Swift 和着色器各写了一份结构体，任何一边错位，画面就会悄悄坏掉。
    func testUniformLayoutMatchesShader() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let library = try XCTUnwrap(device.makeDefaultLibrary())
        let descriptor = MTLRenderPipelineDescriptor()
        descriptor.vertexFunction = library.makeFunction(name: "lumpVertex")
        descriptor.fragmentFunction = library.makeFunction(name: "lumpFragment")
        descriptor.colorAttachments[0].pixelFormat = .bgra8Unorm_srgb
        var reflection: MTLRenderPipelineReflection?
        _ = try device.makeRenderPipelineState(descriptor: descriptor, options: [.bindingInfo, .bufferTypeInfo], reflection: &reflection)
        let binding = try XCTUnwrap(reflection?.fragmentBindings.first as? any MTLBufferBinding)
        XCTAssertEqual(binding.bufferDataSize, MemoryLayout<LumpUniforms>.stride)

        let members = try XCTUnwrap(binding.bufferStructType?.members)
        let offsets = Dictionary(uniqueKeysWithValues: members.map { ($0.name, $0.offset) })
        let expected: [(String, Int?)] = [
            ("wall", MemoryLayout<LumpUniforms>.offset(of: \.wall)),
            ("ink", MemoryLayout<LumpUniforms>.offset(of: \.ink)),
            ("dent2", MemoryLayout<LumpUniforms>.offset(of: \.dent2)),
            ("resolution", MemoryLayout<LumpUniforms>.offset(of: \.resolution)),
            ("gaze", MemoryLayout<LumpUniforms>.offset(of: \.gaze)),
            ("span", MemoryLayout<LumpUniforms>.offset(of: \.span)),
            ("blanket", MemoryLayout<LumpUniforms>.offset(of: \.blanket)),
            ("breath", MemoryLayout<LumpUniforms>.offset(of: \.breath)),
            ("cutout", MemoryLayout<LumpUniforms>.offset(of: \.cutout)),
            ("lift", MemoryLayout<LumpUniforms>.offset(of: \.lift))
        ]
        for (name, offset) in expected { XCTAssertEqual(offsets[name], offset, name) }
    }

    func testHitTesting() {
        for mood in Mood.allCases {
            var lump = LumpSimulation(mood: mood, isDark: false)
            lump.settle()
            XCTAssertNotNil(lump.hit(at: SIMD2(0.5, 0.76), aspect: aspect), "\(mood) 中间应当戳得到")
            XCTAssertNil(lump.hit(at: SIMD2(0.5, 0.3), aspect: aspect), "\(mood) 上面是字，不是泥")
            XCTAssertNil(lump.hit(at: SIMD2(0.5, 0.95), aspect: aspect), "\(mood) 下面是按钮")
        }
    }

    func testStaysFiniteWhenFramesDrop() {
        var lump = LumpSimulation(mood: .annoyed, isDark: true)
        for frame in 0..<400 {
            if frame % 7 == 0, let hit = lump.hit(at: SIMD2(0.5, 0.76), aspect: aspect) {
                lump.press(at: hit.point, normal: hit.normal)
            }
            if frame % 7 == 3 { lump.release() }
            if frame % 50 == 0 { lump.gulp() }
            lump.step(frame % 5 == 0 ? 3 : 0.016)
            let uniforms = lump.uniforms(resolution: SIMD2(100, 200))
            XCTAssertTrue(uniforms.squash.isFinite && abs(uniforms.squash) <= 0.42)
            XCTAssertTrue(uniforms.breath.isFinite && abs(uniforms.breath) < 2)
        }
    }

    func testFingerprintsFadeSlowly() throws {
        var lump = LumpSimulation(mood: .numb, isDark: false)
        let hit = try XCTUnwrap(lump.hit(at: SIMD2(0.5, 0.76), aspect: aspect))
        lump.press(at: hit.point, normal: hit.normal)
        for _ in 0..<30 { lump.step(0.016) }
        lump.release()
        for _ in 0..<30 { lump.step(0.016) }
        XCTAssertGreaterThan(lump.uniforms(resolution: .one).dent0.w, 0, "松手半秒，指印还在")
        for _ in 0..<400 { lump.step(0.016) }
        XCTAssertEqual(lump.uniforms(resolution: .one).dent0.w, 0, "过几秒就平了")
    }

    func testDropLandsOnce() {
        var lump = LumpSimulation(mood: .tired, isDark: false)
        lump.drop()
        var landings = 0
        for _ in 0..<240 {
            lump.step(0.016)
            if lump.takeLanding() { landings += 1 }
        }
        XCTAssertEqual(landings, 1)
        XCTAssertEqual(lump.lift, 0)
    }

    func testAnnoyedCalmsDownWhileBreathing() {
        var lump = LumpSimulation(mood: .annoyed, isDark: false)
        let before = lump.uniforms(resolution: .one).restless
        lump.calm = 1
        for _ in 0..<500 { lump.step(0.016) }
        XCTAssertLessThan(lump.uniforms(resolution: .one).restless, before * 0.1)
    }

    func testReduceMotionIsStill() {
        var lump = LumpSimulation(mood: .numb, isDark: false)
        lump.reduceMotion = true
        for _ in 0..<120 { lump.step(0.016) }
        let first = lump.uniforms(resolution: .one)
        for _ in 0..<120 { lump.step(0.016) }
        let second = lump.uniforms(resolution: .one)
        XCTAssertEqual(first.breath, second.breath, accuracy: 0.001)
        XCTAssertEqual(first.gaze.x, second.gaze.x, accuracy: 0.001)
        XCTAssertEqual(first.eyeOpen, second.eyeOpen, accuracy: 0.001)
    }

    func testTextContrast() {
        for mood in Mood.allCases {
            for dark in [false, true] {
                let palette = Palette.of(mood, dark: dark)
                for (name, surface) in [("墙", palette.wall), ("地", palette.floor)] {
                    XCTAssertGreaterThanOrEqual(palette.ink.contrast(with: surface), 7, "\(mood) dark=\(dark) \(name) 主文字")
                    XCTAssertGreaterThanOrEqual(palette.inkSoft.contrast(with: surface), 4.5, "\(mood) dark=\(dark) \(name) 次要文字")
                }
            }
        }
    }
}
