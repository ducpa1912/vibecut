import XCTest

@MainActor
final class NativeShellUITests: XCTestCase {
    // Keep the valueless flag last. A following option can leave AppKit
    // treating its value as a document and suppress the initial window.
    private let app = XCUIApplication()

    func testNativeWelcomeUsesIsolatedLaunchAndKeepsLegacyRouteReachable() throws {
        let dataRoot = try isolatedDataRoot()
        addTeardownBlock { self.quitIfRunning() }
        launchNativeApp(dataRoot: dataRoot)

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
        let localCoreHeading = app.staticTexts["Local core"]
        XCTAssertTrue(localCoreHeading.waitForExistence(timeout: 5))
        app.typeKey("w", modifierFlags: .command)
        let settingsClosed = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == false"),
            object: localCoreHeading
        )
        XCTAssertEqual(XCTWaiter.wait(for: [settingsClosed], timeout: 5), .completed)

        let legacyButton = app.buttons["native.legacy"]
        XCTAssertTrue(legacyButton.waitForExistence(timeout: 5))
        legacyButton.click()
        XCTAssertTrue(app.webViews.firstMatch.waitForExistence(timeout: 10))

        let returnButton = app.buttons["native.return-native"]
        XCTAssertTrue(returnButton.waitForExistence(timeout: 5))
        returnButton.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.webViews.count, 0, "Returning to native shell must tear down WKWebView")
    }

    func testNativeWindowFitsRequiredCaptureSizes() throws {
        addTeardownBlock { self.quitIfRunning() }
        for size in ["1024x700", "1280x800", "1440x900"] {
            let dataRoot = try isolatedDataRoot()
            launchNativeApp(dataRoot: dataRoot, windowSize: size)

            let window = app.windows["native.window"]
            XCTAssertTrue(window.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["native.mode-marker"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.webViews.count, 0, "Native launch must not construct a WKWebView")
            let frame = window.frame
            let requested = size.split(separator: "x").compactMap { Int($0) }
            XCTAssertEqual(Int(frame.width.rounded()), requested[0], accuracy: 1)
            XCTAssertEqual(Int(frame.height.rounded()), requested[1], accuracy: 1)
            attachScreenshot(named: "native-requested-\(size)-actual-\(Int(frame.width))x\(Int(frame.height))")
            quitIfRunning()
        }
    }

    func testNativeStartupFailureOffersRetryBeforeShowingShell() throws {
        let root = try isolatedDataRoot()
        let dataRoot = root.appendingPathComponent("blocked-root")
        try Data("startup failure fixture".utf8).write(to: dataRoot)
        addTeardownBlock { self.quitIfRunning() }
        launchNativeApp(dataRoot: dataRoot)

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

    private func launchNativeApp(dataRoot: URL, windowSize: String? = nil) {
        var arguments = ["--data-root", dataRoot.path]
        if let windowSize {
            arguments += ["--window-size", windowSize]
        }
        arguments.append("--native-ui")
        app.launchArguments = arguments
        app.launchEnvironment["DUCK_N1_TEST_INSTANCE"] = "1"
        app.launchEnvironment["DUCK_N1_TEST_DATA_ROOT"] = dataRoot.path
        app.launchEnvironment["DUCK_N1_WINDOW_SIZE"] = windowSize
        app.launch()
        app.activate()
    }

    private func quitIfRunning() {
        guard app.state != .notRunning else { return }
        // A forced termination skips the app's sidecar shutdown observer.
        app.activate()
        app.typeKey("q", modifierFlags: .command)
        if !app.wait(for: .notRunning, timeout: 8) {
            XCTFail("Quit did not close the isolated DuckSuite instance")
            app.terminate()
        }
    }

    private func isolatedDataRoot() throws -> URL {
        let configuredBase = ProcessInfo.processInfo.environment["DUCK_N1_UI_TEST_ROOT"]?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let baseRoot: URL
        if let configuredBase, !configuredBase.isEmpty {
            baseRoot = URL(fileURLWithPath: configuredBase, isDirectory: true)
        } else {
            baseRoot = FileManager.default.temporaryDirectory
                .appendingPathComponent("ducksuite-n1-ui-tests", isDirectory: true)
        }
        let root = baseRoot.appendingPathComponent("ui-\(UUID().uuidString)", isDirectory: true)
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
