import AppKit
import Metal
import simd

// 命令行出图：用 App 里同一份着色器渲染烂泥，产出图标、小组件和官网用的静态图。
// 用法见 Tools/render-assets.sh

struct Arguments {
    var values: [String: String] = [:]
    init() {
        var iterator = CommandLine.arguments.dropFirst().makeIterator()
        while let key = iterator.next() {
            guard key.hasPrefix("--"), let value = iterator.next() else { continue }
            values[String(key.dropFirst(2))] = value
        }
    }
    func string(_ key: String, _ fallback: String) -> String { values[key] ?? fallback }
    func float(_ key: String, _ fallback: Float) -> Float { values[key].flatMap(Float.init) ?? fallback }
    func int(_ key: String, _ fallback: Int) -> Int { values[key].flatMap(Int.init) ?? fallback }
}

let arguments = Arguments()
let mood = Mood(rawValue: arguments.string("mood", "tired"))!
let isDark = arguments.string("dark", "0") == "1"
let width = arguments.int("width", 600)
let height = arguments.int("height", 600)
let supersample = arguments.int("ss", 2)
let shaderPath = arguments.string("shader", "LetItBeApp/Lump/LumpShader.metal")
let output = arguments.string("out", "lump.png")

let device = MTLCreateSystemDefaultDevice()!
let library = try device.makeLibrary(source: String(contentsOfFile: shaderPath, encoding: .utf8), options: nil)
let descriptor = MTLRenderPipelineDescriptor()
descriptor.vertexFunction = library.makeFunction(name: "lumpVertex")
descriptor.fragmentFunction = library.makeFunction(name: "lumpFragment")
descriptor.colorAttachments[0].pixelFormat = .rgba16Float
let pipeline = try device.makeRenderPipelineState(descriptor: descriptor)

var uniforms = LumpUniforms()
uniforms.apply(LumpPose.of(mood))
uniforms.apply(Palette.of(mood, dark: isDark))
let renderWidth = width * supersample
let renderHeight = height * supersample
uniforms.resolution = SIMD2(Float(renderWidth), Float(renderHeight))
uniforms.anchor = SIMD2(arguments.float("x", 0.5), arguments.float("y", 0.78))
uniforms.span = arguments.float("span", 4.4)
uniforms.time = arguments.float("time", 0.7)
uniforms.cutout = arguments.string("cutout", "0") == "1" ? 1 : 0
uniforms.breath = arguments.float("breath", 0)
uniforms.squash = arguments.float("squash", 0)
uniforms.lean = arguments.float("lean", 0)
uniforms.flatten = arguments.float("flatten", uniforms.flatten)
uniforms.blanket = arguments.float("blanket", uniforms.blanket)
uniforms.eyeOpen = arguments.float("eye", uniforms.eyeOpen)
uniforms.restless = arguments.float("restless", uniforms.restless)

let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba16Float, width: renderWidth, height: renderHeight, mipmapped: false)
textureDescriptor.usage = [.renderTarget, .shaderRead]
textureDescriptor.storageMode = .shared
let texture = device.makeTexture(descriptor: textureDescriptor)!
let pass = MTLRenderPassDescriptor()
pass.colorAttachments[0].texture = texture
pass.colorAttachments[0].loadAction = .clear
pass.colorAttachments[0].storeAction = .store
let queue = device.makeCommandQueue()!
let commands = queue.makeCommandBuffer()!
let encoder = commands.makeRenderCommandEncoder(descriptor: pass)!
encoder.setRenderPipelineState(pipeline)
encoder.setFragmentBytes(&uniforms, length: MemoryLayout<LumpUniforms>.stride, index: 0)
encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
encoder.endEncoding()
commands.commit()
commands.waitUntilCompleted()
if let error = commands.error { fatalError("\(error)") }

// 线性空间里降采样，再转成 sRGB
var pixels = [Float16](repeating: 0, count: renderWidth * renderHeight * 4)
texture.getBytes(&pixels, bytesPerRow: renderWidth * 8, from: MTLRegionMake2D(0, 0, renderWidth, renderHeight), mipmapLevel: 0)
var bytes = [UInt8](repeating: 0, count: width * height * 4)
func encode(_ value: Float) -> Float {
    let clamped = min(max(value, 0), 1)
    return clamped <= 0.0031308 ? clamped * 12.92 : 1.055 * powf(clamped, 1 / 2.4) - 0.055
}
for y in 0..<height {
    for x in 0..<width {
        var sum = SIMD4<Float>(repeating: 0)
        for sy in 0..<supersample {
            for sx in 0..<supersample {
                let index = ((y * supersample + sy) * renderWidth + x * supersample + sx) * 4
                sum += SIMD4(Float(pixels[index]), Float(pixels[index + 1]), Float(pixels[index + 2]), Float(pixels[index + 3]))
            }
        }
        sum /= Float(supersample * supersample)
        let alpha = min(max(sum.w, 0), 1)
        let target = (y * width + x) * 4
        for channel in 0..<3 {
            let straight = alpha > 0 ? sum[channel] / alpha : 0
            bytes[target + channel] = UInt8((encode(straight) * alpha * 255).rounded())
        }
        bytes[target + 3] = UInt8((alpha * 255).rounded())
    }
}
let opaque = uniforms.cutout < 0.5
let info: CGImageAlphaInfo = opaque ? .noneSkipLast : .premultipliedLast
let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info.rawValue)!
let representation = NSBitmapImageRep(cgImage: context.makeImage()!)
try representation.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
print(output, String(format: "gpu %.1f ms", (commands.gpuEndTime - commands.gpuStartTime) * 1000))
