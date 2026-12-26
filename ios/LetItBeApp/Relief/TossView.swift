import SwiftUI

/// 写下来，喂给泥。字只活在内存里：不保存，不上传，不统计。
struct TossView: View {
    private enum Step: Equatable {
        case writing
        /// 写的内容可能需要真人来接
        case concerned
        case falling
        case eaten
    }

    @Environment(Stage.self) private var stage
    @Environment(LumpDirector.self) private var director
    @Environment(\.palette) private var palette
    @Environment(\.openURL) private var openURL

    @State private var step: Step = .writing
    @State private var text = ""
    @State private var sink = 0.0
    @State private var target = CGPoint.zero
    @State private var screen = CGSize(width: 400, height: 860)
    @FocusState private var isTyping: Bool

    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        VStack(spacing: 0) {
            BackBar()
                .overlay {
                    Text("relief_toss").font(.headline).dynamicTypeSize(...DynamicTypeSize.accessibility1).foregroundStyle(palette.ink.color).accessibilityAddTraits(.isHeader)
                }
                .padding(.horizontal, Metrics.margin - 6)
                .padding(.top, 6)

            Group {
                switch step {
                case .writing: editor
                case .falling:
                    SinkingText(
                        text: trimmed, font: Typeface.words(27), color: palette.ink.color,
                        appear: 1, sink: sink, target: target, identifier: "toss_falling", isSpoken: false
                    )
                case .concerned: concern
                case .eaten:
                    Ending(title: "toss_done", note: "toss_done_note")
                        .accessibilityIdentifier("toss_done")
                }
            }
            .frame(maxWidth: 520, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.horizontal, Metrics.margin)
            .padding(.top, 24)

            Spacer(minLength: 0)
            footer
                .frame(maxWidth: 520)
                .padding(.horizontal, Metrics.margin - 6)
                .padding(.bottom, 10)
        }
        .onGeometryChange(for: CGSize.self) { proxy in
            CGSize(width: proxy.size.width, height: proxy.frame(in: .global).maxY)
        } action: { size in
            // 只在没有键盘时记录屏幕高度
            if !isTyping { screen = size }
        }
        .onAppear {
            director.isInteractive = false
            isTyping = true
        }
        .onDisappear { director.isInteractive = true }
        .onChange(of: isTyping) { _, typing in
            director.setLayout(typing ? Stage.typingLayout : Stage.layout(for: stage.scene))
        }
        .animation(.smooth(duration: 0.4), value: step)
    }

    // MARK: - 写

    private var editor: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField(text: $text, axis: .vertical) {
                Text("toss_placeholder").foregroundStyle(palette.inkSoft.color)
            }
            .font(Typeface.words(27))
            .foregroundStyle(palette.ink.color)
            .tint(palette.ink.color)
            .lineLimit(1...4)
            .focused($isTyping)
            .accessibilityIdentifier("toss_field")

            Text("toss_privacy")
                .font(.footnote)
                .foregroundStyle(palette.inkSoft.color)
        }
        .transition(.identity)
    }

    // MARK: - 需要真人

    private var concern: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("concern_title")
                .font(Typeface.words(33))
                .lineSpacing(6)
                .foregroundStyle(palette.ink.color)
                .accessibilityIdentifier("concern_title")
            Text("concern_note")
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(palette.inkSoft.color)
        }
        .transition(.opacity)
    }

    // MARK: - 按钮

    @ViewBuilder
    private var footer: some View {
        switch step {
        case .writing:
            HStack {
                Spacer()
                Button("toss_action", action: submit)
                    .buttonStyle(InkButtonStyle())
                    .disabled(trimmed.isEmpty)
                    .accessibilityIdentifier("toss_action")
            }
        case .falling:
            Color.clear.frame(height: 52)
        case .concerned:
            VStack(spacing: 10) {
                Button(Helpline.local.label) { openURL(Helpline.local.url) }
                    .buttonStyle(InkButtonStyle(fillsWidth: true))
                    .accessibilityIdentifier("concern_call")
                Button("concern_toss_anyway", action: toss)
                    .buttonStyle(SoftButtonStyle(fillsWidth: true))
                    .accessibilityIdentifier("concern_toss_anyway")
            }
        case .eaten:
            HStack(spacing: 10) {
                Button("toss_more") {
                    text = ""
                    sink = 0
                    step = .writing
                    isTyping = true
                }
                .buttonStyle(SoftButtonStyle(fillsWidth: true))
                Button("common_back_home") { stage.go(.home) }
                    .buttonStyle(InkButtonStyle(fillsWidth: true))
                    .accessibilityIdentifier("toss_home")
            }
        }
    }

    // MARK: - 动作

    private func submit() {
        guard !trimmed.isEmpty else { return }
        if SafetyNet.needsHuman(trimmed) {
            isTyping = false
            step = .concerned
        } else {
            toss()
        }
    }

    private func toss() {
        isTyping = false
        let anchor = Stage.layout(for: .toss).anchor
        target = CGPoint(x: screen.width * CGFloat(anchor.x), y: screen.height * CGFloat(anchor.y - 0.05))
        step = .falling
        Task {
            // 等键盘收下去、泥回到原位再扔
            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(.easeIn(duration: 0.8)) { sink = 1 }
            try? await Task.sleep(for: .milliseconds(680))
            director.gulp()
            Haptics.shared.gulp()
            try? await Task.sleep(for: .milliseconds(520))
            text = ""
            step = .eaten
            AccessibilityNotification.ScreenChanged().post()
        }
    }
}
