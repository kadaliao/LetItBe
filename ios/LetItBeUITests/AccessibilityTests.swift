import XCTest

/// 系统自带的无障碍审计：对比度、点按区域、动态字体、旁白描述。
@MainActor
final class AccessibilityTests: LetItBeUITestCase {
    /// 审计在液态玻璃上取不准底色，深色字配浅色玻璃也会报。
    /// 只放过这几个控件的对比度，配色本身由单元测试 testTextContrast 守着。
    private let onGlass = ["minutes_", "sound_timer_", "sheet_done"]

    private func audit(_ name: String) throws {
        snapshot(name)
        // 动态字体不在这里审：大字和按钮有意封了顶，审计一律报“部分支持”。
        // 真正要守的是最大字号还能用，见 testLargestTextStillWorks。
        try app.performAccessibilityAudit(for: .all.subtracting(.dynamicType)) { [onGlass] issue in
            let identifier = issue.element?.identifier ?? ""
            print("AUDIT[\(name)] \(issue.auditType.rawValue) \(issue.compactDescription) | \(identifier) \(issue.element?.label ?? "-")")
            // 列表脚注会被报“文字被裁”，最大字号实拍是完整的（largest-settings-2）
            if issue.auditType == .textClipped { return identifier == "settings_appearance_note" }
            return issue.auditType == .contrast && onGlass.contains { identifier.hasPrefix($0) }
        }
    }

    func testHome() throws {
        launch(state: "tired")
        find("line_text")
        sleep(1)
        try audit("home")
    }

    func testRelief() throws {
        launch(state: "hide", extra: ["-ui-testing-scene", "relief"])
        find("relief_breathe")
        try audit("relief")
    }

    func testSounds() throws {
        launch(state: "annoyed", extra: ["-ui-testing-scene", "sounds"])
        find("sound_rain")
        try audit("sounds")
    }

    func testBreathing() throws {
        launch(state: "numb", extra: ["-ui-testing-scene", "breathing"])
        find("breath_start")
        try audit("breathing")
    }

    func testSettings() throws {
        launch(state: "tired")
        find("main_menu").tap()
        find("menu_settings").tap()
        find("settings_helpline")
        try audit("settings")
    }

    /// 最大号字体下，关键内容还在、还能点。
    func testLargestTextStillWorks() {
        launch(state: "tired", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        find("line_text")
        sleep(1)
        snapshot("largest-home")
        XCTAssertTrue(find("relief_entry").isHittable)
        find("relief_entry").tap()
        XCTAssertTrue(find("relief_breathe").isHittable)
        snapshot("largest-relief")

        find("scene_back").tap()
        find("main_menu").tap()
        find("menu_settings").tap()
        find("settings_appearance")
        sleep(1)
        snapshot("largest-settings")
        app.swipeUp()
        sleep(1)
        snapshot("largest-settings-2")
    }
}
