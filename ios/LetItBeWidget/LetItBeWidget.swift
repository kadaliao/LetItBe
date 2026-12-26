import ActivityKit
import SwiftUI
import WidgetKit

@main
struct LetItBeWidgetBundle: WidgetBundle {
    var body: some Widget {
        LineWidget()
        BreathingLiveActivity()
        LineControl()
        BreathingControl()
    }
}

// MARK: - 控制中心

struct LineControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.letitbe.app.control.line") {
            ControlWidgetButton(action: OpenLineIntent()) {
                Label("intent_open_line_title", systemImage: "text.quote")
            }
        }
        .displayName("intent_open_line_title")
        .description("intent_open_line_description")
    }
}

struct BreathingControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "com.letitbe.app.control.breathe") {
            ControlWidgetButton(action: OpenBreathingIntent()) {
                Label("intent_breathe_title", systemImage: "wind")
            }
        }
        .displayName("intent_breathe_title")
        .description("intent_breathe_description")
    }
}

// MARK: - 呼吸实时活动

struct BreathingLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BreathingActivityAttributes.self) { context in
            LockScreenBreathing(attributes: context.attributes, endDate: context.state.endDate)
        } dynamicIsland: { context in
            let palette = Palette.of(context.attributes.mood, dark: true)
            let range = context.attributes.startDate...max(context.state.endDate, context.attributes.startDate)
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image("Lump-\(context.attributes.mood.rawValue)")
                        .resizable().scaledToFit().frame(width: 76)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Countdown(endDate: context.state.endDate)
                        .font(.title2)
                        .frame(maxWidth: 76)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("live_breathing").font(Typeface.fixedWords(17))
                        ProgressView(timerInterval: range, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
                            .tint(palette.clay.color)
                    }
                }
            } compactLeading: {
                Image("Lump-\(context.attributes.mood.rawValue)")
                    .resizable().scaledToFit().frame(width: 30)
            } compactTrailing: {
                Countdown(endDate: context.state.endDate).frame(maxWidth: 42)
            } minimal: {
                Image("Lump-\(context.attributes.mood.rawValue)")
                    .resizable().scaledToFit()
            }
            .widgetURL(URL(string: "letitbe://breathing"))
            .keylineTint(palette.clay.color)
        }
    }
}

private struct LockScreenBreathing: View {
    let attributes: BreathingActivityAttributes
    let endDate: Date

    var body: some View {
        let palette = Palette.of(attributes.mood, dark: true)
        HStack(spacing: 16) {
            Image("Lump-\(attributes.mood.rawValue)")
                .resizable().scaledToFit().frame(width: 84)
            VStack(alignment: .leading, spacing: 3) {
                Text("live_breathing").font(Typeface.fixedWords(19)).foregroundStyle(palette.ink.color)
                Text("live_breathing_note").font(.caption).foregroundStyle(palette.inkSoft.color)
            }
            Spacer(minLength: 0)
            Countdown(endDate: endDate)
                .font(.title2)
                .foregroundStyle(palette.ink.color)
                .frame(maxWidth: 72)
        }
        .padding(18)
        .activityBackgroundTint(palette.wall.color)
        .activitySystemActionForegroundColor(palette.ink.color)
    }
}

private struct Countdown: View {
    let endDate: Date

    var body: some View {
        Text(timerInterval: Date.now...max(endDate, .now), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
