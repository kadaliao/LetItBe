import XCTest
@testable import LetItBeApp

@MainActor
final class KeepsakeStoreTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private let suite = "KeepsakeStoreTests"
    private let line = Line(id: "tired-001", mood: .tired, text: "句子", aside: "补充")

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appending(path: "keepsakes-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
        defaults.removePersistentDomain(forName: suite)
    }

    private var file: URL { folder.appending(path: "keepsakes.json") }

    func testToggleAndPersist() {
        let store = KeepsakeStore(fileURL: file)
        store.toggle(line)
        XCTAssertTrue(store.contains(line))
        XCTAssertTrue(KeepsakeStore(fileURL: file).contains(line), "重启后还在")
        store.toggle(line)
        XCTAssertFalse(KeepsakeStore(fileURL: file).contains(line))
    }

    func testOwnLines() throws {
        let store = KeepsakeStore(fileURL: file)
        XCTAssertNil(store.write("  \n ", for: .numb))
        let item = try XCTUnwrap(store.write("  先睡。 ", for: .numb))
        XCTAssertEqual(item.text, "先睡。")
        XCTAssertEqual(store.ownLines(for: .numb).map(\.text), ["先睡。"])
        XCTAssertTrue(store.ownLines(for: .tired).isEmpty)

        // 抽到自己写的那句再点书签，应当是放回去，而不是又存一份
        let shown = try XCTUnwrap(store.ownLines(for: .numb).first)
        XCTAssertTrue(store.contains(shown))
        store.toggle(shown)
        XCTAssertTrue(store.items.isEmpty)
    }

    func testKeptTextSurvivesLibraryChanges() {
        let store = KeepsakeStore(fileURL: file)
        store.toggle(Line(id: "gone-001", mood: .hide, text: "以后会被删掉的句子", aside: "小字"))
        let later = KeepsakeStore(fileURL: file, library: LineLibrary(lines: []), archive: nil)
        XCTAssertEqual(later.line(for: later.items[0]).text, "以后会被删掉的句子")
    }

    func testMigratesLegacyFavoritesInOrder() throws {
        let store = KeepsakeStore(fileURL: file)
        store.migrateLegacyFavorites(ids: ["card_hide_007", "card_tired_001", "unknown"], defaults: defaults)
        XCTAssertEqual(store.items.map(\.lineID), ["card_hide_007", "card_tired_001"])
        XCTAssertFalse(store.items[0].text.isEmpty)

        store.remove(store.items[0])
        store.migrateLegacyFavorites(ids: ["card_hide_007"], defaults: defaults)
        XCTAssertEqual(store.items.count, 1, "只迁移一次，删掉的不会复活")
    }

    /// 2.x 正式包没有 App Group 权限，数据在本地存储里。
    func testAdoptsDataWrittenOutsideTheAppGroup() throws {
        let localSuite = "KeepsakeStoreTests.local"
        let local = try XCTUnwrap(UserDefaults(suiteName: localSuite))
        local.removePersistentDomain(forName: localSuite)
        defer { local.removePersistentDomain(forName: localSuite) }
        local.set("hide", forKey: "last_state_key")
        local.set(["card_tired_001"], forKey: "favorite_card_ids")

        SharedStore.adoptLocalData(from: local, into: defaults)
        XCTAssertEqual(defaults.string(forKey: "last_state_key"), "hide")
        XCTAssertEqual(defaults.stringArray(forKey: "favorite_card_ids"), ["card_tired_001"])

        defaults.set("numb", forKey: "last_state_key")
        SharedStore.adoptLocalData(from: local, into: defaults)
        XCTAssertEqual(defaults.string(forKey: "last_state_key"), "numb", "已有的不覆盖")
    }

    func testUnreadableFileIsSetAsideNotOverwritten() throws {
        try Data("不是 JSON".utf8).write(to: file)
        let store = KeepsakeStore(fileURL: file)
        XCTAssertTrue(store.items.isEmpty)
        store.toggle(line)
        let names = try FileManager.default.contentsOfDirectory(atPath: folder.path())
        XCTAssertTrue(names.contains { $0.contains("unreadable") }, "\(names)")
    }

    func testOldSessionLogIsRemoved() throws {
        let database = folder.appending(path: "letitbe.sqlite")
        try Data([1]).write(to: database)
        LegacyData.removeSessionLog(in: folder)
        XCTAssertFalse(FileManager.default.fileExists(atPath: database.path()))
    }
}
