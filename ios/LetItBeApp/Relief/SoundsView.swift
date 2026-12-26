import SwiftUI

struct SoundsView: View {
    @Environment(Stage.self) private var stage
    @Environment(SoundPlayer.self) private var player
    @Environment(\.palette) private var palette

    var body: some View {
        SceneScaffold(title: "relief_sounds") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(AmbientSound.allCases) { sound in
                    ChoiceRow(title: sound.name, summary: sound.summary, isSelected: player.playing == sound) {
                        Haptics.shared.select()
                        player.toggle(sound)
                    }
                    .accessibilityIdentifier("sound_\(sound.rawValue)")
                }
                if player.failed {
                    Text("sound_error")
                        .font(.footnote)
                        .foregroundStyle(palette.inkSoft.color)
                        .padding(.top, 12)
                }
            }
            .animation(.snappy, value: player.playing)
        } footer: {
            VStack(alignment: .leading, spacing: 10) {
                Text(caption)
                    .font(.footnote)
                    .foregroundStyle(palette.inkSoft.color)
                    .padding(.leading, 6)
                    .accessibilityHidden(true)
                timer
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel(Text(caption))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var caption: String {
        if let stopsAt = player.stopsAt {
            return String(localized: "sound_stops_at \(stopsAt.formatted(date: .omitted, time: .shortened))")
        }
        return String(localized: player.playing == nil ? "sound_timer" : "sound_never_stops")
    }

    private var timer: some View {
        @Bindable var player = player
        return PillPicker(options: [15, 30, 60, nil], selection: $player.timerMinutes, fillsWidth: true) { minutes in
            if let minutes { Text("minutes_short \(minutes)") } else { Text("sound_timer_off") }
        } identifier: { minutes in
            "sound_timer_\(minutes ?? 0)"
        }
    }
}
