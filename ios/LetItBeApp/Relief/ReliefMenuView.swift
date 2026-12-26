import SwiftUI

/// 缓一缓：四件不费力的事，挑一件，或者看看就回去。
struct ReliefMenuView: View {
    @Environment(Stage.self) private var stage

    var body: some View {
        SceneScaffold(title: "relief_title") {
            VStack(spacing: 0) {
                ChoiceRow(title: "relief_breathe", summary: "relief_breathe_summary") { open(.breathing) }
                    .accessibilityIdentifier("relief_breathe")
                ChoiceRow(title: "relief_toss", summary: "relief_toss_summary") { open(.toss) }
                    .accessibilityIdentifier("relief_toss")
                ChoiceRow(title: "relief_sounds", summary: "relief_sounds_summary") { open(.sounds) }
                    .accessibilityIdentifier("relief_sounds")
                ChoiceRow(title: "relief_tiny", summary: "relief_tiny_summary") { open(.tiny) }
                    .accessibilityIdentifier("relief_tiny")
            }
        }
    }

    private func open(_ scene: Stage.Scene) {
        Haptics.shared.select()
        stage.go(scene)
    }
}

/// 缓一缓里各场景共用的骨架：左上角回去，上半屏放字，泥在下面，按钮贴底。
struct SceneScaffold<Content: View, Footer: View>: View {
    var title: LocalizedStringResource?
    var onBack: (() -> Void)?
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    @Environment(\.palette) private var palette

    init(
        title: LocalizedStringResource? = nil,
        onBack: (() -> Void)? = nil,
        @ViewBuilder content: () -> Content,
        @ViewBuilder footer: () -> Footer = { EmptyView() }
    ) {
        self.title = title
        self.onBack = onBack
        self.content = content()
        self.footer = footer()
    }

    var body: some View {
        VStack(spacing: 0) {
            BackBar(action: onBack)
                .overlay {
                    if let title {
                        Text(title)
                            .font(.headline)
                            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                            .foregroundStyle(palette.ink.color)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
                .padding(.horizontal, Metrics.margin - 6)
                .padding(.top, 6)

            ScrollView {
                content
                    .frame(maxWidth: 520, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Metrics.margin)
                    .padding(.top, 24)
                    .padding(.bottom, 24)
            }
            .modifier(WordsViewport(share: 0.52))
            .frame(maxHeight: .infinity, alignment: .top)

            footer
                .frame(maxWidth: 520)
                .padding(.horizontal, Metrics.margin - 6)
                .padding(.bottom, 10)
        }
    }
}
