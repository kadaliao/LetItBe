import XCTest

/// 把主要画面走一遍并截图，附在测试结果里。改了界面先看它，商店截图也从这里取。
@MainActor
final class ScreenTour: LetItBeUITestCase {
    private func tour(_ language: String, prefix: String, lines: [String], extra: [String] = []) {
        let locale = ["-AppleLanguages", "(\(language))"] + extra

        launch(extra: locale)
        XCTAssertTrue(find("welcome_annoyed").wait(for: \.isHittable, toEqual: true, timeout: 6))
        sleep(1)
        snapshot("\(prefix)-welcome")

        for line in lines {
            let mood = String(line.prefix { $0 != "-" })
            launch(state: mood, extra: locale + ["-ui-testing-line", line, "-ui-testing-pokes", "20"])
            find("line_text")
            sleep(2)
            snapshot("\(prefix)-\(mood)")
        }

        find("line_keep").tap()
        find("line_share").tap()
        find("share_preview", timeout: 10)
        sleep(1)
        snapshot("\(prefix)-share")
        find("sheet_done").tap()

        for (item, name) in [("menu_keepsakes", "keepsakes"), ("menu_compose", "compose"), ("menu_settings", "settings")] {
            XCTAssertTrue(find("main_menu").wait(for: \.isHittable, toEqual: true, timeout: 5))
            find("main_menu").tap()
            if name == "keepsakes" { sleep(1); snapshot("\(prefix)-menu") }
            find(item).tap()
            let landmark = name == "compose" ? "compose_field" : "sheet_done"
            find(landmark)
            sleep(1)
            snapshot("\(prefix)-\(name)")
            find(name == "compose" ? "compose_cancel" : "sheet_done").tap()
        }
    }

    func testChinese() {
        tour("zh-Hans", prefix: "zh", lines: ["tired-014", "numb-002", "annoyed-022", "hide-001"])
    }

    func testEnglish() {
        tour("en", prefix: "en", lines: ["tired-014", "numb-002", "annoyed-014", "hide-001"])
    }

    func testChineseDark() {
        tour("zh-Hans", prefix: "dark", lines: ["tired-020", "numb-004", "annoyed-022", "hide-001"], extra: ["-ui-testing-appearance", "dark"])
    }
}
