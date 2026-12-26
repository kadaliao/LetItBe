import SwiftUI

/// 捡回来的句子，和自己写给以后的句子。
struct KeepsakesView: View {
    @Environment(Stage.self) private var stage
    @Environment(LineDeck.self) private var deck
    @Environment(KeepsakeStore.self) private var store
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if store.items.isEmpty { empty } else { list }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.wall.color)
            .navigationTitle("menu_keepsakes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.wall.color, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("menu_compose_short", systemImage: "square.and.pencil") { stage.sheet = .compose }
                        .accessibilityIdentifier("keepsakes_compose")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("common_done") { dismiss() }
                        .accessibilityIdentifier("sheet_done")
                }
            }
        }
        .tint(palette.ink.color)
    }

    private var list: some View {
        List {
            ForEach(store.items) { item in
                row(item)
                    .listRowBackground(Color.clear)
                    .listRowSeparatorTint(palette.inkSoft.color.opacity(0.25))
                    .listRowSeparator(item.id == store.items.first?.id ? .hidden : .automatic, edges: .top)
                    .listRowSeparator(item.id == store.items.last?.id ? .hidden : .automatic, edges: .bottom)
                    .listRowInsets(EdgeInsets(top: 18, leading: Metrics.margin, bottom: 18, trailing: Metrics.margin))
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .accessibilityIdentifier("keepsakes_list")
    }

    private func row(_ item: Keepsake) -> some View {
        let line = store.line(for: item)
        return Button {
            deck.show(line)
            stage.go(.home)
            dismiss()
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Text(line.text)
                    .font(Typeface.words(23, relativeTo: .title3))
                    .lineSpacing(5)
                    .foregroundStyle(palette.ink.color)
                Text(line.aside)
                    .font(.footnote)
                    .foregroundStyle(palette.inkSoft.color)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .swipeActions {
            Button("line_release", systemImage: "bookmark.slash") { remove(item) }
                .tint(palette.clayDeep.color)
        }
        .contextMenu {
            Button("line_share", systemImage: "square.and.arrow.up") { stage.sheet = .share(line) }
            Button("line_release", systemImage: "bookmark.slash") { remove(item) }
        }
    }

    private func remove(_ item: Keepsake) {
        withAnimation { store.remove(item) }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("keepsakes_empty_title")
                .font(Typeface.words(33))
                .foregroundStyle(palette.ink.color)
            Text("keepsakes_empty_note")
                .font(.body)
                .lineSpacing(5)
                .foregroundStyle(palette.inkSoft.color)
            Button("menu_compose") { stage.sheet = .compose }
                .buttonStyle(SoftButtonStyle())
                .padding(.top, 12)
        }
        .frame(maxWidth: 520, alignment: .leading)
        .padding(Metrics.margin)
        .accessibilityIdentifier("keepsakes_empty")
    }
}

/// 状态还行的时候，写一句给撑不住的自己。
struct ComposeView: View {
    @Environment(KeepsakeStore.self) private var store
    @Environment(LineDeck.self) private var deck
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    private static let limit = 80

    @State private var text = ""
    @State private var mood: Mood = .tired
    @FocusState private var isFocused: Bool

    private var isEmpty: Bool { text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 26) {
                    Text("compose_prompt")
                        .font(.subheadline)
                        .lineSpacing(4)
                        .foregroundStyle(palette.inkSoft.color)

                    TextField(text: $text, axis: .vertical) {
                        Text("compose_placeholder").foregroundStyle(palette.inkSoft.color)
                    }
                    .font(Typeface.words(28))
                    .lineSpacing(6)
                    .foregroundStyle(palette.ink.color)
                    .lineLimit(2...6)
                    .focused($isFocused)
                    .onChange(of: text) { _, value in
                        if value.count > Self.limit { text = String(value.prefix(Self.limit)) }
                    }
                    .accessibilityIdentifier("compose_field")

                    VStack(alignment: .leading, spacing: 10) {
                        Text("compose_when")
                            .font(.subheadline)
                            .foregroundStyle(palette.inkSoft.color)
                        moods
                    }
                }
                .frame(maxWidth: 520, alignment: .leading)
                .padding(Metrics.margin)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(palette.wall.color)
            .navigationTitle("compose_title")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.wall.color, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("compose_cancel") { dismiss() }
                        .accessibilityIdentifier("compose_cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("compose_save", action: save)
                        .disabled(isEmpty)
                        .accessibilityIdentifier("compose_save")
                }
            }
        }
        .tint(palette.ink.color)
        .onAppear {
            mood = deck.mood ?? .tired
            isFocused = true
        }
    }

    private var moods: some View {
        HStack(spacing: 6) {
            ForEach(Mood.allCases) { option in
                let isSelected = mood == option
                Button {
                    Haptics.shared.select()
                    mood = option
                } label: {
                    Text(option.name)
                        .font(.body.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(palette.ink.color)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .padding(.horizontal, 12)
                        .frame(maxWidth: ContentLanguage.current == .chinese ? .infinity : nil, minHeight: 46)
                        .background(palette.clay.color.opacity(isSelected ? 0.6 : 0.18), in: .capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private func save() {
        guard store.write(text, for: mood) != nil else { return }
        Haptics.shared.confirm()
        dismiss()
    }
}
