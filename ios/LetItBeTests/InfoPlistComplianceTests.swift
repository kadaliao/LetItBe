import XCTest
@testable import LetItBeApp

final class InfoPlistComplianceTests: XCTestCase {
    func testIPadOrientationOverrideSupportsAllMultitaskingOrientations() throws {
        let infoPlistURL = Bundle.main.bundleURL.appendingPathComponent("Info.plist")
        let infoPlistData = try Data(contentsOf: infoPlistURL)
        let propertyList = try PropertyListSerialization.propertyList(from: infoPlistData, options: [], format: nil)
        let infoPlist = try XCTUnwrap(propertyList as? [String: Any])
        let orientations = try XCTUnwrap(infoPlist["UISupportedInterfaceOrientations~ipad"] as? [String])
        let requiredOrientations: Set<String> = [
            "UIInterfaceOrientationPortrait",
            "UIInterfaceOrientationPortraitUpsideDown",
            "UIInterfaceOrientationLandscapeLeft",
            "UIInterfaceOrientationLandscapeRight"
        ]

        XCTAssertEqual(Set(orientations), requiredOrientations)
        XCTAssertEqual(orientations.count, requiredOrientations.count)
    }

    /// App 与小组件的版本号必须一致，否则 App Store Connect 直接拒收。
    func testWidgetVersionMatchesApp() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let widget = try XCTUnwrap(Bundle(url: plugIns.appendingPathComponent("LetItBeWidget.appex")))
        for key in ["CFBundleShortVersionString", "CFBundleVersion"] {
            XCTAssertEqual(widget.infoDictionary?[key] as? String, Bundle.main.infoDictionary?[key] as? String, key)
        }
    }

    func testPrivacyManifestsAreBundled() throws {
        let plugIns = try XCTUnwrap(Bundle.main.builtInPlugInsURL)
        let widget = try XCTUnwrap(Bundle(url: plugIns.appendingPathComponent("LetItBeWidget.appex")))
        for bundle in [Bundle.main, widget] {
            XCTAssertNotNil(bundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"), bundle.bundlePath)
        }
    }

    /// 2.x 的签名里漏了 App Group，小组件一直读不到 App 的状态。别再漏一次。
    func testAppGroupIsAvailable() {
        XCTAssertNotNil(SharedStore.containerURL)
    }
}
