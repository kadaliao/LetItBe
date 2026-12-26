import XCTest

@MainActor
final class HomeFlowTests: LetItBeUITestCase {
    func testFirstRunToFirstLine() {
        launch()
        find("welcome_text")
        let tired = find("welcome_tired")
        XCTAssertTrue(tired.wait(for: \.isHittable, toEqual: true, timeout: 5))
        tired.tap()
        find("line_text")
        XCTAssertTrue(find("mood_tired").isSelected)
    }

    func testPokingTheLumpChangesTheLine() {
        launch(state: "tired")
        let first = currentLine
        poke()
        waitForLine(toDifferFrom: first)
    }

    func testSwipingGoesForwardAndBack() {
        launch(state: "numb")
        let first = currentLine
        element("line_text").swipeLeft()
        waitForLine(toDifferFrom: first)
        let second = currentLine
        element("line_text").swipeRight()
        waitForLine(toDifferFrom: second)
        XCTAssertEqual(currentLine, first)
    }

    func testHoldingBreathesAndLettingGoReturns() {
        launch(state: "annoyed")
        let line = currentLine
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76)).press(forDuration: 2.5)
        XCTAssertFalse(element("breath_phase").waitForExistence(timeout: 1))
        XCTAssertEqual(currentLine, line, "按住是呼吸，不是换句")
    }

    func testSwitchingMood() {
        launch(state: "tired")
        let first = currentLine
        find("mood_hide").tap()
        waitForLine(toDifferFrom: first)
        XCTAssertTrue(element("mood_hide").isSelected)
    }

    func testKeepThenFindInKeepsakes() {
        launch(state: "tired")
        let line = currentLine
        find("line_keep").tap()
        poke()
        waitForLine(toDifferFrom: line)
        find("main_menu").tap()
        find("menu_keepsakes").tap()
        find("keepsakes_list")
        let row = app.buttons.containing(NSPredicate(format: "label CONTAINS %@", String(line.prefix(6)))).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 3))
        row.tap()
        waitForLine(toDifferFrom: "")
        XCTAssertEqual(currentLine, line)
    }

    func testWriteOneForLater() {
        launch(state: "numb")
        find("main_menu").tap()
        find("menu_compose").tap()
        let field = find("compose_field")
        field.tap()
        field.typeText("sleep first")
        find("compose_save").tap()
        XCTAssertTrue(element("compose_field").waitForNonExistence(timeout: 4))
        find("main_menu").tap()
        find("menu_keepsakes").tap()
        XCTAssertTrue(app.buttons.containing(NSPredicate(format: "label CONTAINS 'sleep first'")).firstMatch.waitForExistence(timeout: 3))
    }

    func testShareRendersAPicture() {
        launch(state: "hide")
        find("line_share").tap()
        find("share_preview", timeout: 8)
        XCTAssertTrue(find("share_send").isEnabled)
        find("sheet_done").tap()
        find("line_text")
    }
}
