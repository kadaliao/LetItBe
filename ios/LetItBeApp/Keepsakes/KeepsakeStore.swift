import Foundation

/// 捡回来的一句，或者自己写给以后的一句。
struct Keepsake: Codable, Identifiable, Equatable, Sendable {
    let id: String
    /// 来自句库的 id；自己写的为 nil
    let lineID: String?
    let mood: Mood
    /// 存下当时的原文。句库以后怎么改，捡回来的都不会丢
    let text: String
    let aside: String
    let savedAt: Date

    var isOwn: Bool { lineID == nil }
}

@MainActor
@Observable
final class KeepsakeStore {
    private(set) var items: [Keepsake] = []

    @ObservationIgnored private let fileURL: URL
    @ObservationIgnored private let library: LineLibrary
    @ObservationIgnored private let archive: LineLibrary?

    private static let migratedKey = "favorites_migrated_v3"

    static var defaultURL: URL {
        let folder = SharedStore.containerURL ?? URL.applicationSupportDirectory
        return folder.appending(path: "keepsakes.json")
    }

    init(fileURL: URL = KeepsakeStore.defaultURL, library: LineLibrary = .bundled, archive: LineLibrary? = LineLibrary.archive) {
        self.fileURL = fileURL
        self.library = library
        self.archive = archive
        items = Self.read(from: fileURL)
    }

    // MARK: - 读

    func contains(_ line: Line) -> Bool {
        items.contains { $0.lineID == line.id || $0.id == line.id }
    }

    /// 自己写的句子会混进对应状态里一起抽。
    func ownLines(for mood: Mood) -> [Line] {
        items.filter { $0.isOwn && $0.mood == mood }.map(line(for:))
    }

    /// 句库里还有的，用当前语言的版本；没有了就用当时存下的原文。
    func line(for item: Keepsake) -> Line {
        if let lineID = item.lineID, let known = library[lineID] ?? archive?[lineID] {
            return known
        }
        let aside = item.isOwn
            ? String(localized: "keepsake_own_byline \(item.savedAt.formatted(.dateTime.month().day()))")
            : item.aside
        return Line(id: item.lineID ?? item.id, mood: item.mood, text: item.text, aside: aside)
    }

    // MARK: - 写

    func toggle(_ line: Line) {
        if contains(line) {
            items.removeAll { $0.lineID == line.id || $0.id == line.id }
        } else {
            items.insert(
                Keepsake(id: UUID().uuidString, lineID: line.id, mood: line.mood, text: line.text, aside: line.aside, savedAt: .now),
                at: 0
            )
        }
        save()
    }

    @discardableResult
    func write(_ text: String, for mood: Mood) -> Keepsake? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let item = Keepsake(id: UUID().uuidString, lineID: nil, mood: mood, text: trimmed, aside: "", savedAt: .now)
        items.insert(item, at: 0)
        save()
        return item
    }

    func remove(_ item: Keepsake) {
        items.removeAll { $0.id == item.id }
        save()
    }

    // MARK: - 迁移

    /// 2.x 只存了卡片 id。把它们连同原文一起搬过来，顺序不变；旧数据原样留着。
    func migrateLegacyFavorites(ids: [String] = SharedStore.legacyFavoriteIDs, defaults: UserDefaults = .standard) {
        guard !defaults.bool(forKey: Self.migratedKey) else { return }
        let known = Set(items.compactMap(\.lineID))
        let moved = ids.filter { !known.contains($0) }.compactMap { id -> Keepsake? in
            guard let line = archive?[id] ?? library[id] else { return nil }
            return Keepsake(id: UUID().uuidString, lineID: id, mood: line.mood, text: line.text, aside: line.aside, savedAt: .now)
        }
        if !moved.isEmpty {
            items.append(contentsOf: moved)
            guard save() else { return }
        }
        defaults.set(true, forKey: Self.migratedKey)
    }

    // MARK: - 磁盘

    @discardableResult
    private func save() -> Bool {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            try encoder.encode(items).write(to: fileURL, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            return true
        } catch {
            return false
        }
    }

    private static func read(from url: URL) -> [Keepsake] {
        guard let data = try? Data(contentsOf: url) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let items = try? decoder.decode([Keepsake].self, from: data) { return items }
        // 读不懂就先挪到一边，绝不覆盖用户写过的东西
        let backup = url.deletingPathExtension().appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: backup)
        return []
    }
}
