import SwiftUI

struct SettingsView: View {
    @Environment(AppearanceModel.self) private var appearance
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var scheme
    @AppStorage(Haptics.enabledKey) private var hapticsEnabled = true

    var body: some View {
        @Bindable var appearance = appearance
        NavigationStack {
            List {
                Group {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("about_what_title").font(Typeface.words(26))
                            Text("about_what_body").font(.subheadline).lineSpacing(5).foregroundStyle(palette.inkSoft.color)
                        }
                        .padding(.vertical, 6)
                    }

                    Section {
                        Picker("settings_appearance", selection: $appearance.mode) {
                            ForEach(AppearanceMode.allCases) { Text($0.name).tag($0) }
                        }
                        .accessibilityIdentifier("settings_appearance")
                        Toggle("settings_haptics", isOn: $hapticsEnabled)
                            .tint(palette.clayDeep.color)
                    } footer: {
                        Text("settings_appearance_note")
                            .foregroundStyle(palette.inkSoft.color)
                            .accessibilityIdentifier("settings_appearance_note")
                    }

                    Section("about_help_title") {
                        Text("about_help_body").font(.subheadline).lineSpacing(5)
                        Button {
                            openURL(Helpline.local.url)
                        } label: {
                            Label(Helpline.local.label, systemImage: "phone")
                                .font(.body.weight(.medium))
                        }
                        .accessibilityIdentifier("settings_helpline")
                    }

                    Section("about_privacy_title") {
                        Text("about_privacy_body").font(.subheadline).lineSpacing(5)
                    }

                    Section {
                        LabeledContent("about_font", value: ContentLanguage.current == .chinese ? "朱雀仿宋（OFL 1.1）" : "Zhuque Fangsong (OFL 1.1)")
                        LabeledContent("about_version", value: Self.version)
                    }
                }
                .listRowBackground(palette.clay.color.opacity(scheme == .dark ? 0.16 : 0.5))
                .listRowSeparatorTint(palette.inkSoft.color.opacity(0.25))
            }
            .foregroundStyle(palette.ink.color)
            .scrollContentBackground(.hidden)
            .background(palette.wall.color)
            .environment(\.defaultMinListHeaderHeight, 24)
            .navigationTitle("menu_settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(palette.wall.color, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("common_done") { dismiss() }
                        .accessibilityIdentifier("sheet_done")
                }
            }
        }
        .tint(palette.ink.color)
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        return "\(info?["CFBundleShortVersionString"] as? String ?? "?") (\(info?["CFBundleVersion"] as? String ?? "?"))"
    }
}
