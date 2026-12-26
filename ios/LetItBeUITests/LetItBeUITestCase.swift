import XCTest

@MainActor
class LetItBeUITestCase: XCTestCase {
    let app = XCUIApplication()

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        app.terminate()
    }

    /// 不传 state 就是第一次打开。
    func launch(state: String? = nil, extra: [String] = []) {
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        if let state { app.launchArguments += ["-ui-testing-state", state] }
        app.launchArguments += extra
        app.launch()
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @discardableResult
    func find(_ identifier: String, timeout: TimeInterval = 5, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let found = element(identifier)
        XCTAssertTrue(found.waitForExistence(timeout: timeout), "没有找到 \(identifier)", file: file, line: line)
        return found
    }

    /// 直接按屏幕坐标戳泥，走的是真实触摸，不是无障碍动作。
    func poke() {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.76)).tap()
    }

    func waitForLine(toDifferFrom old: String, file: StaticString = #filePath, line: UInt = #line) {
        let predicate = NSPredicate { [app] _, _ in
            MainActor.assumeIsolated {
                let texts = app.staticTexts.matching(identifier: "line_text").allElementsBoundByIndex.map(\.label)
                return texts.count == 1 && texts[0] != old
            }
        }
        let result = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 5)
        XCTAssertEqual(result, .completed, "句子没有换", file: file, line: line)
    }

    var currentLine: String { find("line_text").label }

    func snapshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
