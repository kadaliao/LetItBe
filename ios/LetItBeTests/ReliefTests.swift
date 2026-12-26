import AVFoundation
import XCTest
@testable import LetItBeApp

final class BreathPatternTests: XCTestCase {
    func testLevelIsContinuous() {
        for pattern in BreathPattern.all {
            var previous = pattern.position(at: 0).level
            XCTAssertEqual(previous, -1, accuracy: 0.001)
            for tick in 1...Int(pattern.cycle * 3 * 50) {
                let level = pattern.position(at: Double(tick) / 50).level
                XCTAssertLessThan(abs(level - previous), 0.05, "\(pattern.id) 在 \(Double(tick) / 50)s 跳了一下")
                previous = level
            }
        }
    }

    func testSessionsEndOnAFullBreath() {
        for pattern in BreathPattern.all {
            for minutes in [1, 2, 5] {
                let duration = pattern.duration(minutes: minutes)
                XCTAssertEqual((duration / pattern.cycle).rounded(), duration / pattern.cycle, accuracy: 0.0001)
                XCTAssertEqual(duration, Double(minutes * 60), accuracy: pattern.cycle / 2 + 0.001)
            }
        }
    }

    func testStepBoundaries() {
        let pattern = BreathPattern.night
        XCTAssertEqual(pattern.start(ofStep: 0), 0)
        XCTAssertEqual(pattern.start(ofStep: 1), 4)
        XCTAssertEqual(pattern.start(ofStep: 2), 11)
        XCTAssertEqual(pattern.start(ofStep: 4), 23)
        XCTAssertEqual(pattern.position(at: 5).phase, .hold)
        XCTAssertEqual(pattern.position(at: 19.5).phase, .inhale)
    }

    func testSuggestion() {
        XCTAssertEqual(BreathPattern.suggested(for: .annoyed, moments: [.workday]), .sigh)
        XCTAssertEqual(BreathPattern.suggested(for: .annoyed, moments: [.lateNight]), .night)
        XCTAssertEqual(BreathPattern.suggested(for: .tired, moments: []), .slow)
    }
}

final class SafetyNetTests: XCTestCase {
    func testCatchesWhatMudShouldNotSwallow() {
        for text in ["我不想活了", "有时候想死", "I want to die", "I don’t want to live anymore", "想过自杀"] {
            XCTAssertTrue(SafetyNet.needsHuman(text), text)
        }
    }

    func testLeavesOrdinaryComplaintsAlone() {
        for text in ["烦死了", "累死我了", "想死你了", "老板真烦", "deadline is killing me", "这个需求活该被砍"] {
            XCTAssertFalse(SafetyNet.needsHuman(text), text)
        }
    }

    func testHelplines() {
        XCTAssertEqual(Helpline.forRegion("CN").number, "12356")
        XCTAssertEqual(Helpline.forRegion("US").url.absoluteString, "tel:988")
        XCTAssertNil(Helpline.forRegion("FR").number)
        XCTAssertEqual(Helpline.forRegion(nil).url.scheme, "https")
    }
}

final class SoundTests: XCTestCase {
    /// 循环要没有缝，解码出来的长度必须正好是整秒。
    func testLoopsDecodeToExactLength() throws {
        for sound in AmbientSound.allCases {
            let url = try XCTUnwrap(Bundle.main.url(forResource: sound.rawValue, withExtension: "m4a"), sound.rawValue)
            let file = try AVAudioFile(forReading: url)
            XCTAssertEqual(file.length % AVAudioFramePosition(file.processingFormat.sampleRate), 0, sound.rawValue)
            XCTAssertGreaterThanOrEqual(Double(file.length) / file.processingFormat.sampleRate, 30, sound.rawValue)
        }
    }
}

final class WidgetScheduleTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    func testDatesMoveForward() {
        let now = calendar.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 22, minute: 40))!
        let dates = WidgetSchedule.dates(from: now, calendar: calendar)
        XCTAssertEqual(dates.first, now)
        XCTAssertEqual(dates, dates.sorted())
        XCTAssertEqual(Set(dates).count, dates.count)
        XCTAssertEqual(calendar.component(.hour, from: dates[1]), 0)
    }

    func testPokingWalksThroughEveryLineBeforeRepeating() throws {
        let library = try LineLibrary(language: .chinese)
        let date = calendar.date(from: DateComponents(year: 2026, month: 6, day: 3, hour: 12))!
        for mood in Mood.allCases {
            let pool = library.lines(for: mood, during: Moment.active(at: date, calendar: calendar))
            let ids = (0..<pool.count).compactMap {
                WidgetSchedule.line(at: date, mood: mood, offset: $0, library: library, calendar: calendar)?.id
            }
            XCTAssertEqual(Set(ids).count, pool.count, "\(mood)")
        }
    }

    func testStableWithinABlock() throws {
        let library = try LineLibrary(language: .chinese)
        let start = calendar.date(from: DateComponents(year: 2026, month: 6, day: 3, hour: 12, minute: 1))!
        let later = start.addingTimeInterval(100 * 60)
        XCTAssertEqual(
            WidgetSchedule.line(at: start, mood: .numb, offset: 3, library: library, calendar: calendar),
            WidgetSchedule.line(at: later, mood: .numb, offset: 3, library: library, calendar: calendar)
        )
    }
}
