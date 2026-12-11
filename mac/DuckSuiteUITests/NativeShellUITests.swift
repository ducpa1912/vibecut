import XCTest

@MainActor
final class NativeShellUITests: XCTestCase {
    private let app = XCUIApplication()

    func testNativeWelcomeUsesIsolatedLaunchAndKeepsLegacyRouteReachable() throws {
        let dataRoot = try isolatedDataRoot()
        app.launchArguments = ["--native-ui", "--data-root", dataRoot.path]
        app.launchEnvironment["DUCK_N1_TEST_INSTANCE"] = "1"
        app.launchEnvironment["DUCK_N1_TEST_DATA_ROOT"] = dataRoot.path
        addTeardownBlock { if self.app.state != .notRunning { self.app.terminate() } }
        app.launch()

        let window = app.windows["native.window"]
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["native.projects"].exists)
        XCTAssertTrue(app.staticTexts["native.mode-marker"].exists)
        XCTAssertEqual(app.webViews.count, 0, "Native launch must not construct a WKWebView")
        XCTAssertTrue(app.buttons["native.settings"].exists)
        XCTAssertTrue(app.buttons["native.legacy"].exists)

        let settings = app.buttons["native.settings"]
        settings.click()
        XCTAssertTrue(app.staticTexts["Local core"].waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])

        app.buttons["native.legacy"].click()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 10))
    }

    func testNativeWindowFitsRequiredCaptureSizes() throws {
        addTeardownBlock { if self.app.state != .notRunning { self.app.terminate() } }
        for size in ["1024x700", "1280x800", "1440x900"] {
            let dataRoot = try isolatedDataRoot()
            app.launchArguments = ["--native-ui", "--data-root", dataRoot.path, "--window-size", size]
            app.launchEnvironment["DUCK_N1_TEST_INSTANCE"] = "1"
            app.launchEnvironment["DUCK_N1_TEST_DATA_ROOT"] = dataRoot.path
            app.launchEnvironment["DUCK_N1_WINDOW_SIZE"] = size
            app.launch()

            let window = app.windows["native.window"]
            XCTAssertTrue(window.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["native.mode-marker"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.webViews.count, 0, "Native launch must not construct a WKWebView")
            let frame = window.frame
            attachScreenshot(named: "native-requested-\(size)-actual-\(Int(frame.width))x\(Int(frame.height))")
            app.terminate()
        }
    }

    func testNativeStartupFailureOffersRetryBeforeShowingShell() throws {
        let root = try isolatedDataRoot()
        let dataRoot = root.appendingPathComponent("blocked-root")
        try Data("startup failure fixture".utf8).write(to: dataRoot)
        app.launchArguments = ["--native-ui", "--data-root", dataRoot.path]
        app.launchEnvironment["DUCK_N1_TEST_INSTANCE"] = "1"
        app.launchEnvironment["DUCK_N1_TEST_DATA_ROOT"] = dataRoot.path
        addTeardownBlock { if self.app.state != .notRunning { self.app.terminate() } }
        app.launch()

        XCTAssertTrue(app.staticTexts["native.startup-error"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["native.welcome"].exists)
        XCTAssertEqual(app.webViews.count, 0)
        let retry = app.buttons["native.startup-retry"]
        XCTAssertTrue(retry.exists)

        try FileManager.default.removeItem(at: dataRoot)
        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)
        retry.click()

        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.staticTexts["native.startup-error"].exists)
        XCTAssertEqual(app.webViews.count, 0)
    }

    private func isolatedDataRoot() throws -> URL {
        let root = URL(fileURLWithPath: "/Users/happynghia/Public/Project/Code/drop_eval/ducksuite/build/two-po/B/N1-native/tester/ui-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: root)
        }
        return root
    }

    private func attachScreenshot(named name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
