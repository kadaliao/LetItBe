import SwiftUI

/// 一次只给一件小事。做不做都行。
struct TinyView: View {
    @Environment(Stage.self) private var stage
    @Environment(LumpDirector.self) private var director

    @State private var queue: [TinyThing] = []
    @State private var isDone = false

    var body: some View {
        SceneScaffold(title: "relief_tiny") {
            if isDone {
                Ending(title: "tiny_done_title", note: "tiny_done_note")
                    .accessibilityIdentifier("tiny_done")
            } else if let thing = queue.last {
                StagedLine(
                    line: Line(id: thing.text, mood: .tired, text: thing.text, aside: String(localized: "tiny_optional")),
                    isLeaving: false, target: .zero
                )
                .id(thing.text)
                .transition(.opacity)
                .padding(.top, 14)
            }
        } footer: {
            HStack(spacing: 10) {
                if isDone {
                    Button("common_back_home") { stage.go(.home) }
                        .buttonStyle(InkButtonStyle(fillsWidth: true))
                        .accessibilityIdentifier("tiny_home")
                } else {
                    Button("tiny_other") { another() }
                        .buttonStyle(SoftButtonStyle(fillsWidth: true))
                        .accessibilityIdentifier("tiny_other")
                    Button("tiny_did_it") { finish() }
                        .buttonStyle(InkButtonStyle(fillsWidth: true))
                        .accessibilityIdentifier("tiny_did_it")
                }
            }
        }
        .animation(.smooth(duration: 0.4), value: isDone)
        .animation(.smooth(duration: 0.4), value: queue.count)
        .onAppear {
            director.isInteractive = false
            if queue.isEmpty { queue = TinyThing.all.shuffled() }
        }
        .onDisappear { director.isInteractive = true }
    }

    private func another() {
        Haptics.shared.select()
        let current = queue.popLast()
        if queue.isEmpty {
            queue = TinyThing.all.shuffled()
            if queue.last == current, queue.count > 1 { queue.swapAt(0, queue.count - 1) }
        }
        director.glanceUp()
    }

    private func finish() {
        Haptics.shared.gulp()
        director.gulp()
        isDone = true
    }
}
