import Foundation

/// 抽句子。规则：没看过的先来；赶上特定时间，优先给应景的；看太多了，提醒一句。
@MainActor
@Observable
final class LineDeck {
    /// 连续戳到这么多句时，递一句「差不多了」。只在内存里数，退出就忘。
    static let lingerThreshold = 16
    private static let historyLimit = 30
    private static let seenKey = "seen_line_ids"

    private(set) var mood: Mood?
    private(set) var current: Line?

    @ObservationIgnored private let library: LineLibrary
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let moments: () -> Set<Moment>
    @ObservationIgnored private let ownLines: (Mood) -> [Line]
    @ObservationIgnored private var generator: any RandomNumberGenerator
    @ObservationIgnored private var history: [Line] = []
    @ObservationIgnored private var seen: Set<String>
    @ObservationIgnored private var drawsInARow = 0

    var canGoBack: Bool { !history.isEmpty }

    init(
        library: LineLibrary = .bundled,
        defaults: UserDefaults = .standard,
        generator: any RandomNumberGenerator = SystemRandomNumberGenerator(),
        moments: @escaping () -> Set<Moment> = { Moment.active() },
        ownLines: @escaping (Mood) -> [Line] = { _ in [] }
    ) {
        self.library = library
        self.defaults = defaults
        self.generator = generator
        self.moments = moments
        self.ownLines = ownLines
        seen = Set(defaults.stringArray(forKey: Self.seenKey) ?? [])
    }

    /// 启动时恢复上次的状态。已经有句子（比如先收到深链）就不动它。
    func restore() {
        guard current == nil, let mood = SharedStore.mood else { return }
        self.mood = mood
        current = draw(for: mood)
    }

    func select(_ mood: Mood) {
        self.mood = mood
        SharedStore.mood = mood
        history.removeAll()
        current = draw(for: mood)
    }

    func next() {
        guard let mood else { return }
        if let current { remember(current) }
        drawsInARow += 1
        if drawsInARow == Self.lingerThreshold {
            current = Self.lingerLine(for: mood)
        } else {
            current = draw(for: mood)
        }
    }

    @discardableResult
    func previous() -> Bool {
        guard let last = history.popLast() else { return false }
        current = last
        return true
    }

    /// 从收藏或深链直接展示某一句。
    func show(_ line: Line) {
        if mood != line.mood {
            mood = line.mood
            SharedStore.mood = line.mood
            history.removeAll()
        } else if let current, current.id != line.id {
            remember(current)
        }
        current = line
    }

    /// 深链可能来自旧版小组件，旧卡片也要认。
    @discardableResult
    func show(id: String) -> Bool {
        guard let line = library[id] ?? LineLibrary.archive?[id] else { return false }
        show(line)
        return true
    }

    /// 离开一阵子再回来，重新数。
    func rest() {
        drawsInARow = 0
    }

    // MARK: - 抽取

    private func draw(for mood: Mood) -> Line? {
        let pool = library.lines(for: mood, during: moments()) + ownLines(mood)
        guard !pool.isEmpty else { return nil }

        var fresh = pool.filter { !seen.contains($0.id) }
        if fresh.isEmpty {
            // 这一类都看过了，从头再来，但别紧接着重复刚才那句
            seen.subtract(pool.map(\.id))
            fresh = pool.count > 1 ? pool.filter { $0.id != current?.id } : pool
        }

        let timely = fresh.filter { $0.moment != nil }
        let usesTimely = !timely.isEmpty && Double.random(in: 0..<1, using: &generator) < 0.5
        guard let line = (usesTimely ? timely : fresh).randomElement(using: &generator) else { return nil }
        seen.insert(line.id)
        defaults.set(Array(seen), forKey: Self.seenKey)
        return line
    }

    private func remember(_ line: Line) {
        guard line.id != Self.lingerID else { return }
        history.append(line)
        if history.count > Self.historyLimit { history.removeFirst() }
    }

    static let lingerID = "linger"

    private static func lingerLine(for mood: Mood) -> Line {
        Line(id: lingerID, mood: mood, text: String(localized: "linger_text"), aside: String(localized: "linger_aside"))
    }
}
