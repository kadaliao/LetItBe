import CoreImage
import SwiftUI
import XCTest
@testable import LetItBeApp

@MainActor
final class ShareImageTests: XCTestCase {
    /// 每种配色、每种版式都真的渲染一遍，再把二维码扫出来。
    func testCardsRenderAndCodesScan() async throws {
        let renderer = try XCTUnwrap(LumpRenderer())
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        for mood in Mood.allCases {
            for (isDark, format) in [(false, ShareFormat.portrait), (true, .portrait), (true, .square)] {
                let line = try XCTUnwrap(LineLibrary.bundled.lines.first { $0.mood == mood })
                let rendered = await ShareImage.render(line: line, isDark: isDark, format: format, includesCode: true, renderer: renderer)
                let image = try XCTUnwrap(rendered)
                XCTAssertEqual(image.size, format.size)
                let picture = try XCTUnwrap(CIImage(image: image))
                let codes = detector.features(in: picture).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
                XCTAssertEqual(codes, [ShareImage.link], "\(mood) dark=\(isDark) \(format)")
            }
        }
    }
}

@MainActor
final class AppearanceModeTests: XCTestCase {
    private var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return calendar
    }()

    private func date(hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 3, hour: hour, minute: 30))!
    }

    func testNightWindow() {
        for hour in [22, 23, 0, 4] { XCTAssertTrue(NightWindow.contains(date(hour: hour), calendar: calendar), "\(hour)") }
        for hour in [5, 9, 14, 21] { XCTAssertFalse(NightWindow.contains(date(hour: hour), calendar: calendar), "\(hour)") }
    }

    /// 跟随系统：夜间强制暗色，白天真正跟随系统；明确选了亮或暗就永远照办。
    func testSystemModeIsDarkAtNight() {
        XCTAssertEqual(AppearanceMode.system.colorScheme(at: date(hour: 23), calendar: calendar), .dark)
        XCTAssertNil(AppearanceMode.system.colorScheme(at: date(hour: 10), calendar: calendar))
        XCTAssertEqual(AppearanceMode.light.colorScheme(at: date(hour: 23), calendar: calendar), .light)
        XCTAssertEqual(AppearanceMode.dark.colorScheme(at: date(hour: 10), calendar: calendar), .dark)
    }

    func testMigratesFirstVersionSwitch() throws {
        let suite = "AppearanceModeTests"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: "letitbe_dark_mode")
        XCTAssertEqual(AppearanceModel(defaults: defaults).mode, .dark)
        XCTAssertNil(defaults.object(forKey: "letitbe_dark_mode"))
    }
}
