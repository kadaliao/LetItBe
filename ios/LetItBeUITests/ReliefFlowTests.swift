import XCTest

@MainActor
final class ReliefFlowTests: LetItBeUITestCase {
    private func open(_ entry: String, state: String = "tired") {
        launch(state: state)
        find("relief_entry").tap()
        find(entry).tap()
    }

    func testBreathing() {
        open("relief_breathe", state: "annoyed")
        XCTAssertTrue(find("pattern_sigh").isSelected || find("pattern_night").isSelected)
        find("breath_start").tap()
        find("breath_phase")
        find("breath_timer")
        find("breath_stop").tap()
        find("breath_start")
        find("scene_back").tap()
        find("relief_toss")
        find("scene_back").tap()
        find("line_text")
    }

    func testTossing() {
        open("relief_toss")
        let field = find("toss_field")
        field.tap()
        field.typeText("noise")
        find("toss_action").tap()
        find("toss_done", timeout: 6)
        find("toss_home").tap()
        find("line_text")
    }

    func testTossingSomethingSeriousOffersAPerson() {
        open("relief_toss")
        let field = find("toss_field")
        field.tap()
        field.typeText("i want to die")
        find("toss_action").tap()
        find("concern_title")
        XCTAssertTrue(find("concern_call").label.contains("12356"))
        find("concern_toss_anyway").tap()
        find("toss_done", timeout: 6)
    }

    func testSoundKeepsPlayingBackHome() {
        open("relief_sounds")
        find("sound_rain").tap()
        XCTAssertTrue(element("sound_rain").wait(for: \.isSelected, toEqual: true, timeout: 4))
        find("scene_back").tap()
        find("scene_back").tap()
        find("sound_stop").tap()
        XCTAssertTrue(element("sound_stop").waitForNonExistence(timeout: 4))
    }

    func testTinyThing() {
        open("relief_tiny")
        let first = currentLine
        find("tiny_other").tap()
        waitForLine(toDifferFrom: first)
        find("tiny_did_it").tap()
        find("tiny_done")
        find("tiny_home").tap()
        find("line_keep")
    }
}
