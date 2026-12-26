import XCTest
@testable import LetItBeApp

private struct SeededGenerator: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

@MainActor
final class LineDeckTests: XCTestCase {
    private var defaults: UserDefaults!
    private var savedMood: Mood?
    private let suite = "LineDeckTests"

    override func setUp() async throws {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
        savedMood = SharedStore.mood
        SharedStore.mood = nil
    }

    override func tearDown() async throws {
        defaults.removePersistentDomain(forName: suite)
        SharedStore.mood = savedMood
    }

    private func library(_ count: Int, timely: Int = 0) -> LineLibrary {
        LineLibrary(lines: (0..<count).map {
            Line(id: "tired-\($0)", mood: .tired, text: "\($0)", aside: "", moment: $0 < timely ? .lateNight : nil)
        } + [Line(id: "numb-0", mood: .numb, text: "n", aside: "")])
    }

    private func deck(_ library: LineLibrary, moments: Set<Moment> = [], own: [Line] = [], seed: UInt64 = 7) -> LineDeck {
        LineDeck(library: library, defaults: defaults, generator: SeededGenerator(state: seed), moments: { moments }, ownLines: { _ in own })
    }

    func testEveryLineAppearsBeforeAnyRepeats() {
        let deck = deck(library(10))
        deck.select(.tired)
        var ids = [deck.current!.id]
        for _ in 0..<9 {
            deck.next()
            ids.append(deck.current!.id)
        }
        XCTAssertEqual(Set(ids).count, 10)
        deck.next()
        XCTAssertNotEqual(deck.current?.id, ids.last, "重新洗过之后也不能紧接着重复")
    }

    func testSeenLinesSurviveRelaunch() {
        let first = deck(library(6))
        first.select(.tired)
        var ids = [first.current!.id]
        for _ in 0..<2 { first.next(); ids.append(first.current!.id) }

        let second = deck(library(6), seed: 99)
        second.select(.tired)
        ids.append(second.current!.id)
        for _ in 0..<2 { second.next(); ids.append(second.current!.id) }
        XCTAssertEqual(Set(ids).count, 6)
    }

    func testTimelyLinesOnlyAppearAtTheirMoment() {
        let daytime = deck(library(8, timely: 4))
        daytime.select(.tired)
        for _ in 0..<12 {
            XCTAssertNil(daytime.current?.moment)
            daytime.next()
        }
    }

    func testTimelyLinesArePreferredWhenActive() {
        var firsts = 0
        for seed in 0..<200 {
            defaults.removePersistentDomain(forName: suite)
            let deck = deck(library(40, timely: 4), moments: [.lateNight], seed: UInt64(seed) &* 7919)
            deck.select(.tired)
            if deck.current?.moment != nil { firsts += 1 }
        }
        // 4/40 的占比，靠优先级应当抬到一半左右
        XCTAssertGreaterThan(firsts, 80)
        XCTAssertLessThan(firsts, 140)
    }

    func testGoingBack() {
        let deck = deck(library(10))
        deck.select(.tired)
        let first = deck.current
        XCTAssertFalse(deck.canGoBack)
        deck.next()
        XCTAssertTrue(deck.previous())
        XCTAssertEqual(deck.current, first)
        XCTAssertFalse(deck.previous())
    }

    func testLingerLineShowsOnceThenGetsOutOfTheWay() {
        let deck = deck(library(60))
        deck.select(.tired)
        for _ in 0..<LineDeck.lingerThreshold { deck.next() }
        XCTAssertEqual(deck.current?.id, LineDeck.lingerID)
        deck.next()
        XCTAssertNotEqual(deck.current?.id, LineDeck.lingerID)
        deck.previous()
        XCTAssertNotEqual(deck.current?.id, LineDeck.lingerID, "提醒不进历史")

        deck.rest()
        for _ in 0..<LineDeck.lingerThreshold { deck.next() }
        XCTAssertEqual(deck.current?.id, LineDeck.lingerID)
    }

    func testOwnLinesAreMixedIn() {
        let own = Line(id: "mine", mood: .tired, text: "我写的", aside: "")
        let deck = deck(library(3), own: [own])
        deck.select(.tired)
        var ids = [deck.current!.id]
        for _ in 0..<3 { deck.next(); ids.append(deck.current!.id) }
        XCTAssertTrue(ids.contains("mine"))
    }

    func testDeepLinkSurvivesRestore() {
        SharedStore.mood = .tired
        let deck = deck(library(5))
        XCTAssertTrue(deck.show(id: "numb-0"))
        deck.restore()
        XCTAssertEqual(deck.current?.id, "numb-0")
        XCTAssertEqual(deck.mood, .numb)
    }

    func testOldWidgetLinksStillOpen() {
        let deck = deck(library(5))
        XCTAssertTrue(deck.show(id: "card_hide_007"))
        XCTAssertEqual(deck.mood, .hide)
        XCTAssertFalse(deck.show(id: "nope"))
    }
}
