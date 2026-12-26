import CoreImage.CIFilterBuiltins
import SwiftUI

enum ShareFormat: String, CaseIterable, Identifiable {
    case portrait
    case square

    var id: String { rawValue }

    var size: CGSize {
        switch self {
        case .portrait: CGSize(width: 1080, height: 1440)
        case .square: CGSize(width: 1080, height: 1080)
        }
    }

    var name: LocalizedStringResource {
        switch self {
        case .portrait: "share_portrait"
        case .square: "share_square"
        }
    }

    var lumpLayout: LumpSimulation.Layout {
        switch self {
        case .portrait: .init(anchor: SIMD2(0.5, 0.83), span: 4.5)
        case .square: .init(anchor: SIMD2(0.5, 0.86), span: 5.4)
        }
    }
}

/// 分享图：同一坨泥、同一间屋子，按出图尺寸重新渲染，不是截屏。
struct ShareCard: View {
    let line: Line
    let palette: Palette
    let format: ShareFormat
    let backdrop: CGImage
    let code: CGImage?

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(decorative: backdrop, scale: 1)
                .resizable()

            VStack(alignment: .leading, spacing: 44) {
                Text(line.text)
                    .font(Typeface.fixedWords(textSize))
                    .lineSpacing(textSize * 0.24)
                    .foregroundStyle(palette.ink.color)
                if !line.aside.isEmpty {
                    Text(line.aside)
                        .font(Typeface.fixedWords(42))
                        .lineSpacing(10)
                        .foregroundStyle(palette.inkSoft.color)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 92)
            .padding(.top, format == .portrait ? 128 : 88)

            HStack(alignment: .bottom) {
                Text("app_name")
                    .font(Typeface.fixedWords(34))
                    .foregroundStyle(palette.inkSoft.color)
                Spacer()
                if let code {
                    Image(decorative: code, scale: 1)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 112, height: 112)
                }
            }
            .padding(.horizontal, 92)
            .padding(.bottom, format == .portrait ? 64 : 40)
            .frame(maxHeight: .infinity, alignment: .bottom)
        }
        .frame(width: format.size.width, height: format.size.height)
    }

    private var textSize: CGFloat {
        let count = line.text.count
        let isEnglish = ContentLanguage.current == .english
        let base: CGFloat = isEnglish ? (count > 70 ? 74 : 86) : (count > 24 ? 82 : count > 14 ? 92 : 104)
        return format == .square ? base * 0.86 : base
    }
}

@MainActor
enum ShareImage {
    static let link = "https://letitbe.liaoxingyi.com/app"

    static func render(line: Line, isDark: Bool, format: ShareFormat, includesCode: Bool, renderer: LumpRenderer) async -> UIImage? {
        let size = format.size
        guard let backdrop = await renderer.image(
            mood: line.mood, isDark: isDark, width: Int(size.width), height: Int(size.height), layout: format.lumpLayout
        ) else { return nil }
        let palette = Palette.of(line.mood, dark: isDark)
        let card = ShareCard(
            line: line, palette: palette, format: format, backdrop: backdrop,
            code: includesCode ? code(for: palette, isDark: isDark) : nil
        )
        let image = ImageRenderer(content: card)
        image.scale = 1
        image.isOpaque = true
        return image.uiImage
    }

    /// 二维码跟着屋子的颜色走。暗色时深浅对调会有扫码器认不出，所以永远是浅底深码。
    static func code(for palette: Palette, isDark: Bool) -> CGImage? {
        let generator = CIFilter.qrCodeGenerator()
        generator.message = Data(link.utf8)
        generator.correctionLevel = "M"
        guard let raw = generator.outputImage else { return nil }
        let tint = CIFilter.falseColor()
        tint.inputImage = raw
        tint.color0 = CIColor(isDark ? palette.wall : palette.ink)
        tint.color1 = CIColor(isDark ? palette.ink : palette.clay)
        guard let output = tint.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        return CIContext().createCGImage(output, from: output.extent)
    }
}

private extension CIColor {
    convenience init(_ color: RGB) {
        self.init(red: color.red, green: color.green, blue: color.blue)
    }
}
