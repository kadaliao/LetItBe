import SwiftUI

/// 最重要的那个动作，一屏最多一个。
struct InkButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(palette.wall.color)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 26)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 52)
            .background(palette.ink.color, in: .capsule)
            .contentShape(.capsule)
            .opacity(isEnabled ? 1 : 0.35)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// 次要动作。
struct SoftButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body)
            .foregroundStyle(palette.ink.color)
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .padding(.horizontal, 22)
            .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 52)
            .controlSurface(.capsule, palette: palette)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

struct IconButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 18, weight: .regular))
            .foregroundStyle(palette.ink.color)
            .frame(width: 52, height: 52)
            .controlSurface(.circle, palette: palette)
            .contentShape(.circle)
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

extension View {
    /// iOS 26 起用系统的液态玻璃，之前的系统用一层淡淡的泥色。
    @ViewBuilder
    func controlSurface(_ shape: some Shape, palette: Palette) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(palette.clay.color.opacity(0.28), in: shape)
        }
    }
}

/// 一行大字加一句说明，状态、缓一缓、声音的选择都用它。
struct ChoiceRow: View {
    let title: LocalizedStringResource
    let summary: LocalizedStringResource
    var isSelected = false
    let action: () -> Void

    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: action) {
            let layout = typeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 14))
            layout {
                Text(title)
                    .font(Typeface.words(28))
                    .foregroundStyle(palette.ink.color)
                Text(summary)
                    .font(.subheadline)
                    .foregroundStyle(palette.inkSoft.color)
                    .multilineTextAlignment(.leading)
            }
            .padding(.vertical, 11)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(ChoiceButtonStyle(isSelected: isSelected))
        .dynamicTypeSize(...DynamicTypeSize.accessibility3)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct ChoiceButtonStyle: ButtonStyle {
    let isSelected: Bool
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 18)
            .background {
                if isSelected || configuration.isPressed {
                    RoundedRectangle(cornerRadius: 26, style: .continuous)
                        .fill(palette.clay.color.opacity(isSelected ? 0.42 : 0.24))
                }
            }
            .padding(.horizontal, -18)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}

/// 各场景左上角的「回去」。
struct BackBar: View {
    @Environment(Stage.self) private var stage
    var action: (() -> Void)?

    var body: some View {
        HStack {
            Button {
                if let action { action() } else { stage.back() }
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(IconButtonStyle())
            .accessibilityLabel(Text("common_back"))
            .accessibilityIdentifier("scene_back")
            Spacer()
        }
    }
}

enum Metrics {
    static let margin: CGFloat = 30
}

/// 放字的那半屏。平时不裁切，字才能掉出去；字号放到很大时改成裁切加淡出，免得压在泥上。
struct WordsViewport: ViewModifier {
    let share: CGFloat
    @Environment(\.dynamicTypeSize) private var typeSize

    func body(content: Content) -> some View {
        let clips = typeSize.isAccessibilitySize
        content
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(clips ? .visible : .hidden)
            .scrollClipDisabled(!clips)
            .containerRelativeFrame(.vertical) { height, _ in height * (clips ? min(share, 0.49) : share) }
            .mask {
                if clips {
                    VStack(spacing: 0) {
                        Rectangle()
                        LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 40)
                    }
                } else {
                    Rectangle().padding(-2000)
                }
            }
    }
}

/// 胶囊里的一排短选项：几分钟、多久以后停。
struct PillPicker<Value: Hashable>: View {
    let options: [Value]
    @Binding var selection: Value
    var fillsWidth = false
    let label: (Value) -> Text
    let identifier: (Value) -> String

    @Environment(\.palette) private var palette
    @Namespace private var selected

    var body: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { value in
                let isSelected = value == selection
                Button {
                    Haptics.shared.select()
                    selection = value
                } label: {
                    label(value)
                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(palette.ink.color)
                        .lineLimit(1)
                        .padding(.horizontal, fillsWidth ? 4 : 12)
                        .frame(maxWidth: fillsWidth ? .infinity : nil, minHeight: 44)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(palette.clay.color.opacity(0.5))
                                    .matchedGeometryEffect(id: "selected", in: selected)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityShowsLargeContentViewer { label(value) }
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityIdentifier(identifier(value))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .padding(4)
        .controlSurface(.capsule, palette: palette)
        .animation(.snappy(duration: 0.25), value: selection)
    }
}
