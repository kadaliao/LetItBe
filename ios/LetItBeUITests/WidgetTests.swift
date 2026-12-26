import XCTest

/// 真的把小组件摆到桌面上，戳一下，看它是不是原地换句。
@MainActor
final class WidgetTests: LetItBeUITestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    private func button(_ predicate: String) -> XCUIElement {
        springboard.buttons.matching(NSPredicate(format: predicate)).firstMatch
    }

    private var lump: XCUIElement { button("label IN {'换一句', 'Another line'}") }

    /// 桌面一直在变，逐个查询会扑空，一次拍下来再找。
    private func longTexts(in element: any XCUIElementSnapshot) -> [String] {
        let own = element.elementType == .staticText && element.label.count > 8 ? [element.label] : []
        return own + element.children.flatMap(longTexts)
    }

    private func placeWidget() {
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.72)).press(forDuration: 2.5)
        let edit = button("label IN {'Edit', '编辑'}")
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        edit.tap()
        let add = button("label IN {'Add Widget', '添加小组件'}")
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        add.tap()
        let search = springboard.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        search.tap()
        search.typeText("Let It")
        let result = springboard.staticTexts.matching(NSPredicate(format: "label IN {'Let It Be', '摆烂心法'}")).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        result.tap()
        sleep(2)
        snapshot("widget-gallery")
        springboard.swipeLeft()
        sleep(1)
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget' OR label CONTAINS '添加小组件'"))
            .allElementsBoundByIndex.last?.tap()
        sleep(2)
        XCUIDevice.shared.press(.home)
    }

    func testPokingTheWidgetSwapsTheLineInPlace() throws {
        launch(state: "annoyed")
        find("line_text")
        XCUIDevice.shared.press(.home)
        sleep(2)
        if !lump.waitForExistence(timeout: 2) { placeWidget() }
        try XCTSkipUnless(lump.waitForExistence(timeout: 6), "这台设备的桌面没能摆上小组件")

        let before = try longTexts(in: springboard.snapshot())
        snapshot("widget-before")
        // 刚回桌面时系统先用静态截图顶着，那时点哪里都会打开 App
        sleep(4)
        lump.tap()
        sleep(3)
        snapshot("widget-after")
        XCTAssertNotEqual(app.state, .runningForeground, "戳小组件不该打开 App")
        XCTAssertNotEqual(try longTexts(in: springboard.snapshot()), before, "句子没有换")
    }
}
