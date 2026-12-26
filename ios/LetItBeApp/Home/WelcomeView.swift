import SwiftUI

/// 第一次见面：泥从上面掉下来，摔成一摊，然后问你现在是哪一种。
struct WelcomeView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(LumpDirector.self) private var director
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var appear = 0.0
    @State private var showsChoices = false

    var body: some View {
        GeometryReader { proxy in
            VStack(alignment: .leading, spacing: 0) {
                SinkingText(
                    text: String(localized: "welcome_text"), font: Typeface.words(33), color: palette.ink.color, lineSpacing: 7,
                    appear: appear, sink: 0, target: .zero, identifier: "welcome_text"
                )
                .minimumScaleFactor(0.7)
                .padding(.top, proxy.size.height * 0.055)

                Spacer(minLength: 0)

                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("welcome_question")
                            .font(.subheadline)
                            .foregroundStyle(palette.inkSoft.color)
                            .padding(.bottom, 6)
                        ForEach(Mood.allCases) { mood in
                            ChoiceRow(title: mood.name, summary: mood.summary) { choose(mood) }
                                .accessibilityIdentifier("welcome_\(mood.rawValue)")
                        }
                    }
                    .padding(.horizontal, 18)
                }
                .padding(.horizontal, -18)
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .frame(height: proxy.size.height * 0.40)
                .opacity(showsChoices ? 1 : 0)
                .offset(y: showsChoices ? 0 : 12)
            }
            .padding(.horizontal, Metrics.margin)
        }
        .task {
            if !reduceMotion { director.drop() }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 100 : 850))
            withAnimation(.easeOut(duration: 1.1)) { appear = 1 }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 100 : 900))
            withAnimation(.smooth(duration: 0.6)) { showsChoices = true }
        }
    }

    private func choose(_ mood: Mood) {
        Haptics.shared.confirm()
        withAnimation(.smooth(duration: 0.5)) { deck.select(mood) }
        stage.go(.home)
    }
}
