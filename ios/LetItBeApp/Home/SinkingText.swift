import SwiftUI

/// 会被泥吞掉的字。appear 0→1 浮上来，sink 0→1 一个个掉进泥里。
struct SinkingText: View {
    let text: String
    let font: Font
    let color: Color
    var lineSpacing: CGFloat = 0
    let appear: Double
    let sink: Double
    /// 泥在屏幕上的位置（全局坐标）
    let target: CGPoint
    let identifier: String
    /// 正在离场的字不用念。不能在外面套 accessibilityHidden(false)，那会把动画那份也放出来
    var isSpoken = true

    @State private var origin: CGPoint = .zero
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            // 看不见的这份管排版和旁白。画动画的那份画布很高，边框不能拿来用
            styled
                .foregroundStyle(.clear)
                // 全透明的字会被系统当成没画，边框变成空的，得自己给一个
                .contentShape(.accessibility, .rect)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text(text))
                .accessibilityAddTraits(.isStaticText)
                .accessibilityIdentifier(identifier)
                .accessibilityHidden(!isSpoken)
            styled
                .foregroundStyle(color)
                .textRenderer(SinkRenderer(
                    appear: appear,
                    sink: sink,
                    target: CGPoint(x: target.x - origin.x, y: target.y - origin.y),
                    fadesOnly: reduceMotion
                ))
                .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
    }

    private var styled: some View {
        Text(text)
            .font(font)
            .lineSpacing(lineSpacing)
            .fixedSize(horizontal: false, vertical: true)
            // 本来就是大字，再大就一屏放不下一句了
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }
}

private struct SinkRenderer: TextRenderer, Animatable {
    var appear: Double
    var sink: Double
    let target: CGPoint
    let fadesOnly: Bool

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(appear, sink) }
        set {
            appear = newValue.first
            sink = newValue.second
        }
    }

    /// 字会往下掉很远，画布要留够。
    /// 只能加上下：加左右会让系统按加宽后的宽度排版，长句就不折行了。
    var displayPadding: EdgeInsets {
        EdgeInsets(top: 40, leading: 0, bottom: 900, trailing: 0)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let glyphs = layout.flatMap { line in line.flatMap { run in run.map { $0 } } }
        let count = Double(max(glyphs.count, 1))
        for (index, glyph) in glyphs.enumerated() {
            let order = Double(index) / count
            let jitter = Self.noise(index)
            var copy = context

            let shown = Self.window(appear, start: order * 0.45, length: 0.55)
            if fadesOnly {
                copy.opacity = appear * (1 - sink)
                copy.draw(glyph)
                continue
            }

            var opacity = shown
            copy.translateBy(x: 0, y: (1 - shown) * 9)

            if sink > 0 {
                // 靠下的先松手，每个字的时机都差一点
                let fall = Self.window(sink, start: (1 - order) * 0.28 + jitter * 0.14, length: 0.56)
                let box = glyph.typographicBounds.rect
                let center = CGPoint(x: box.midX, y: box.midY)
                let drop = fall * fall
                copy.translateBy(
                    x: (target.x + (jitter - 0.5) * 46 - center.x) * drop,
                    y: (target.y - center.y) * drop
                )
                copy.translateBy(x: center.x, y: center.y)
                copy.rotate(by: .radians((jitter - 0.5) * 2.6 * fall))
                copy.scaleBy(x: 1 - 0.55 * drop, y: 1 - 0.55 * drop)
                copy.translateBy(x: -center.x, y: -center.y)
                opacity *= 1 - Self.window(fall, start: 0.86, length: 0.14)
            }

            copy.opacity = opacity
            copy.draw(glyph)
        }
    }

    private static func window(_ value: Double, start: Double, length: Double) -> Double {
        min(1, max(0, (value - start) / length))
    }

    private static func noise(_ index: Int) -> Double {
        let value = sin(Double(index) * 12.9898 + 4.1414) * 43758.5453
        return value - value.rounded(.down)
    }
}

/// 一句话加它的小声补充，自己管理进场和离场。
struct StagedLine: View {
    let line: Line
    let isLeaving: Bool
    let target: CGPoint

    @Environment(\.palette) private var palette
    @State private var appear = 0.0
    @State private var sink = 0.0

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            SinkingText(
                text: line.text, font: Typeface.words(size), color: palette.ink.color, lineSpacing: size * 0.20,
                appear: appear, sink: sink, target: target, identifier: "line_text", isSpoken: !isLeaving
            )

            if !line.aside.isEmpty {
                SinkingText(
                    text: line.aside, font: Typeface.words(19, relativeTo: .body), color: palette.inkSoft.color, lineSpacing: 5,
                    appear: appear, sink: sink, target: target, identifier: "line_aside", isSpoken: !isLeaving
                )
            }
        }
        .frame(maxWidth: 520, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear {
            withAnimation(.easeOut(duration: 0.75).delay(0.42)) { appear = 1 }
        }
        .onChange(of: isLeaving) {
            withAnimation(.easeIn(duration: 0.62)) { sink = 1 }
        }
    }

    private var size: CGFloat { HeroSize.fitting(line.text) }
}

/// 句子的字号：让最长的一段正好放进一行，手写的断句才不会被系统再折一次。
enum HeroSize {
    private static let column: CGFloat = 336

    static func fitting(_ text: String, language: ContentLanguage = .current) -> CGFloat {
        guard language == .chinese else { return text.count > 70 ? 32 : 36 }
        let longest = text.split(separator: "\n").map(\.count).max() ?? 1
        return min(42, max(28, (column / CGFloat(max(longest, 1))).rounded(.down)))
    }
}
