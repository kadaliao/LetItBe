import CoreText
import XCTest
@testable import LetItBeApp

final class ContentTests: XCTestCase {
    private let languages: [ContentLanguage] = [.chinese, .english]

    func testLibraryLoadsInBothLanguages() throws {
        for language in languages {
            let library = try LineLibrary(language: language)
            XCTAssertEqual(library.lines.count, 200)
            XCTAssertEqual(Set(library.lines.map(\.id)).count, library.lines.count)
            for mood in Mood.allCases {
                let evergreen = library.lines.filter { $0.mood == mood && $0.moment == nil }
                XCTAssertGreaterThanOrEqual(evergreen.count, 35, "\(mood) 平时可抽的太少")
            }
            for line in library.lines {
                XCTAssertFalse(line.text.isEmpty, line.id)
                XCTAssertFalse(line.aside.isEmpty, line.id)
                XCTAssertTrue(line.id.hasPrefix(line.mood.rawValue), line.id)
            }
        }
    }

    func testNoTwoLinesAreTheSame() throws {
        for language in languages {
            let library = try LineLibrary(language: language)
            XCTAssertEqual(Set(library.lines.map(\.text)).count, library.lines.count)
            XCTAssertEqual(Set(library.lines.map(\.aside)).count, library.lines.count, "补充的小字也不能重复套用")
        }
    }

    /// PRD 6.2 的硬约束：不下命令，不承诺会变好，不灌鸡汤。
    func testLinesKeepTheTone() throws {
        let banned: [ContentLanguage: [String]] = [
            .chinese: ["你应该", "你必须", "你要", "一定会", "会好的", "会变好", "相信自己", "更好的自己", "正能量", "别人都", "比你"],
            .english: ["you should", "you must", "you need to", "it will get better", "it gets better", "believe in yourself", "best self", "stay positive"]
        ]
        for language in languages {
            for line in try LineLibrary(language: language).lines {
                let text = (line.text + line.aside).lowercased()
                for phrase in banned[language] ?? [] {
                    XCTAssertFalse(text.contains(phrase), "\(line.id) 里出现了「\(phrase)」")
                }
            }
        }
    }

    /// 手写断句要能在一行里放下，否则系统会再折一次，节奏就没了。
    func testChineseSegmentsFitOneRow() throws {
        for line in try LineLibrary(language: .chinese).lines {
            for segment in line.text.split(separator: "\n") {
                XCTAssertLessThanOrEqual(segment.count, 12, "\(line.id)：\(segment)")
            }
        }
    }

    /// 字体是子集，新写的句子可能用到没打包的字。
    func testBundledFontCoversEveryCharacter() throws {
        let font = CTFontCreateWithName(Typeface.fangsong as CFString, 20, nil)
        XCTAssertEqual(CTFontCopyPostScriptName(font) as String, Typeface.fangsong, "字体没有注册成功")
        let library = try LineLibrary(language: .chinese)
        let archive = try LineLibrary(resource: "Archive", language: .chinese)
        var missing: Set<Character> = []
        for character in (library.lines + archive.lines).map({ $0.text + $0.aside }).joined() where !character.isNewline {
            var units = Array(String(character).utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            if !CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) { missing.insert(character) }
        }
        XCTAssertTrue(missing.isEmpty, "缺字：\(missing)")
    }

    /// 小组件里的是更小的一份子集，改了句子或界面文案要重新裁。
    func testWidgetFontCoversItsLines() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let url = plugIns.appending(path: "LetItBeWidget.appex/LumpFangsongWidget.ttf")
        let provider = try XCTUnwrap(CGDataProvider(url: url as CFURL))
        let font = CTFontCreateWithGraphicsFont(try XCTUnwrap(CGFont(provider)), 20, nil, nil)
        let strings = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: "zh-Hans"))
        let interface = try XCTUnwrap(NSDictionary(contentsOfFile: strings) as? [String: String])
            .filter { $0.key.hasPrefix("widget_") || $0.key.hasPrefix("live_") }.values.joined()
        let lines = try LineLibrary(language: .chinese).lines.map { $0.text + $0.aside }.joined()
        var missing: Set<Character> = []
        for character in lines + interface where !character.isNewline {
            var units = Array(String(character).utf16)
            var glyphs = [CGGlyph](repeating: 0, count: units.count)
            if !CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count) { missing.insert(character) }
        }
        XCTAssertTrue(missing.isEmpty, "缺字：\(missing)，重新跑 Tools/subset_fonts.py")
    }

    func testArchiveKeepsEveryLegacyCard() throws {
        let archive = try XCTUnwrap(LineLibrary.archive)
        XCTAssertEqual(archive.lines.count, 800)
        XCTAssertNotNil(archive["card_tired_001"])
        XCTAssertNotNil(archive["card_annoyed_200"])
    }

    func testTinyThingsLoad() {
        XCTAssertGreaterThanOrEqual(TinyThing.all.count, 20)
        XCTAssertEqual(Set(TinyThing.all.map(\.text)).count, TinyThing.all.count)
    }

    func testBothLocalizationsHaveTheSameKeys() throws {
        func keys(_ language: String) throws -> Set<String> {
            let path = try XCTUnwrap(Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: language))
            return Set(try XCTUnwrap(NSDictionary(contentsOfFile: path) as? [String: String]).keys)
        }
        let english = try keys("en")
        XCTAssertGreaterThan(english.count, 100)
        XCTAssertEqual(english, try keys("zh-Hans"))
    }
}

final class MomentTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private func moments(_ year: Int, _ month: Int, _ day: Int, _ hour: Int) -> Set<Moment> {
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
        return Moment.active(at: date, calendar: calendar)
    }

    func testWeek() {
        XCTAssertEqual(moments(2026, 6, 1, 8), [.morning, .monday])
        XCTAssertEqual(moments(2026, 6, 2, 14), [.workday])
        XCTAssertEqual(moments(2026, 6, 5, 16), [.workday, .friday])
        XCTAssertEqual(moments(2026, 6, 6, 9), [.morning, .weekend])
        XCTAssertEqual(moments(2026, 6, 7, 20), [.evening, .sundayNight])
        XCTAssertEqual(moments(2026, 6, 3, 3), [.lateNight])
        XCTAssertEqual(moments(2026, 6, 3, 23), [.lateNight])
    }

    func testYearEndCrossesNewYear() {
        XCTAssertTrue(moments(2026, 12, 31, 23).contains(.yearEnd))
        XCTAssertTrue(moments(2027, 1, 3, 12).contains(.yearEnd))
        XCTAssertFalse(moments(2027, 1, 6, 12).contains(.yearEnd))
        XCTAssertFalse(moments(2026, 12, 19, 12).contains(.yearEnd))
    }
}
