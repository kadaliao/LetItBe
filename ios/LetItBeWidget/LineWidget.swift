import AppIntents
import SwiftUI
import WidgetKit

// MARK: - 配置

struct LineWidgetConfiguration: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "widget_name"
    static let description = IntentDescription("widget_description")

    /// 不选就跟着 App 里上次的状态走
    @Parameter(title: "widget_mood")
    var mood: Mood?
}

/// 在桌面上戳一下泥：不打开 App，原地换一句。
struct PokeWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "widget_poke"
    static let isDiscoverable = false

    func perform() async throws -> some IntentResult {
        SharedStore.widgetOffset += 1
        return .result()
    }
}

// MARK: - 时间线

struct LineEntry: TimelineEntry {
    let date: Date
    let line: Line
}

struct LineProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> LineEntry {
        LineEntry(date: .now, line: Self.sample)
    }

    func snapshot(for configuration: LineWidgetConfiguration, in context: Context) async -> LineEntry {
        if context.isPreview { return LineEntry(date: .now, line: Self.sample) }
        return entry(at: .now, mood: configuration.mood)
    }

    func timeline(for configuration: LineWidgetConfiguration, in context: Context) async -> Timeline<LineEntry> {
        let entries = WidgetSchedule.dates(from: .now).map { entry(at: $0, mood: configuration.mood) }
        return Timeline(entries: entries, policy: .atEnd)
    }

    private func entry(at date: Date, mood: Mood?) -> LineEntry {
        let mood = mood ?? SharedStore.mood ?? .tired
        let line = WidgetSchedule.line(at: date, mood: mood, offset: SharedStore.widgetOffset, library: .bundled)
        return LineEntry(date: date, line: line ?? Self.sample)
    }

    static let sample = Line(
        id: "tired-001", mood: .tired,
        text: String(localized: "widget_sample_text"), aside: String(localized: "widget_sample_aside")
    )
}

// MARK: - 视图

struct LineWidgetView: View {
    let entry: LineEntry

    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var palette: Palette { .of(entry.line.mood, dark: scheme == .dark) }
    private var ink: Color { renderingMode == .fullColor ? palette.ink.color : .primary }
    private var inkSoft: Color { renderingMode == .fullColor ? palette.inkSoft.color : .secondary }
    /// 小尺寸放不下硬换行，让它自己排
    private var flowing: String {
        entry.line.text.replacingOccurrences(of: "\n", with: ContentLanguage.current == .chinese ? "" : " ")
    }

    var body: some View {
        content
            .widgetURL(URL(string: "letitbe://line/\(entry.line.id)"))
            .containerBackground(for: .widget) {
                LinearGradient(colors: [palette.wall.color, palette.floor.color], startPoint: .top, endPoint: .bottom)
            }
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text(flowing).font(Typeface.fixedWords(15)).lineLimit(3)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .accessoryInline:
            Text(flowing)
        case .systemMedium:
            HStack(alignment: .bottom, spacing: 6) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(entry.line.text)
                        .font(Typeface.fixedWords(20))
                        .lineSpacing(3)
                        .minimumScaleFactor(0.7)
                        .foregroundStyle(ink)
                    Spacer(minLength: 0)
                    Text(entry.line.aside)
                        .font(.system(size: 12))
                        .lineLimit(2)
                        .foregroundStyle(inkSoft)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                lump.frame(width: 144)
            }
        case .systemLarge:
            VStack(alignment: .leading, spacing: 14) {
                Text(entry.line.text)
                    .font(Typeface.fixedWords(31))
                    .lineSpacing(6)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(ink)
                Text(entry.line.aside)
                    .font(Typeface.fixedWords(16))
                    .foregroundStyle(inkSoft)
                Spacer(minLength: 0)
                lump.frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        default:
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.line.text)
                    .font(Typeface.fixedWords(17))
                    .lineSpacing(2)
                    .minimumScaleFactor(0.65)
                    .foregroundStyle(ink)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                lump.frame(height: 58).frame(maxWidth: .infinity)
            }
        }
    }

    private var lump: some View {
        Image("Lump-\(entry.line.mood.rawValue)")
            .resizable()
            .widgetAccentedRenderingMode(.desaturated)
            .scaledToFit()
            .overlay {
                // 按钮不能直接包着上面那张图：带 widgetAccentedRenderingMode 的图会让按钮收不到点击，
                // 变成打开 App（iOS 27 实测，见 WidgetTests）
                Button(intent: PokeWidgetIntent()) {
                    Color.clear.contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("widget_poke"))
            }
    }
}

struct LineWidget: Widget {
    var body: some WidgetConfiguration {
        // kind 沿用 2.x 的名字，用户已经摆在桌面上的小组件升级后还在
        AppIntentConfiguration(kind: "DailyCardWidget", intent: LineWidgetConfiguration.self, provider: LineProvider()) {
            LineWidgetView(entry: $0)
        }
        .configurationDisplayName("widget_name")
        .description("widget_description")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}
