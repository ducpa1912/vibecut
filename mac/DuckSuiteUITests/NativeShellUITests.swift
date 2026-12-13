import AppKit
import SQLite3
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
            let visibleFrames = NSScreen.screens.map(\.visibleFrame)
            let maxVisibleWidth = visibleFrames.map { Int($0.width.rounded()) }.max() ?? requested[0]
            let maxVisibleHeight = visibleFrames.map { Int($0.height.rounded()) }.max() ?? requested[1]
            XCTAssertEqual(Int(frame.width.rounded()), min(requested[0], maxVisibleWidth), accuracy: 1)
            XCTAssertEqual(Int(frame.height.rounded()), min(requested[1], maxVisibleHeight), accuracy: 1)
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

    func testProjectReopenAfterWelcomeSwitchToSecondProjectAndOpenInLegacy() throws {
        let dataRoot = try isolatedDataRoot()
        let projectA = (id: "prj_ui_alpha", name: "Project Alpha")
        let projectB = (id: "prj_ui_beta", name: "Project Beta")
        try seedMetadataProjects(in: dataRoot, projects: [
            (id: projectA.id, name: projectA.name, updated: 200),
            (id: projectB.id, name: projectB.name, updated: 100),
        ])
        addTeardownBlock { self.quitIfRunning() }
        launchNativeApp(dataRoot: dataRoot)

        let window = app.windows["native.window"]
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))

        let openA = app.buttons["native.open-project.\(projectA.id)"]
        let openB = app.buttons["native.open-project.\(projectB.id)"]
        XCTAssertTrue(openA.waitForExistence(timeout: 10))
        XCTAssertTrue(openB.exists)

        // Open A -> click Welcome in sidebar -> reopen A.
        openA.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.project-detail"].waitForExistence(timeout: 10))
        XCTAssertTrue(window.staticTexts[projectA.id].waitForExistence(timeout: 5))

        let welcomeNav = window.staticTexts["native.welcome-navigation"].firstMatch
        XCTAssertTrue(welcomeNav.waitForExistence(timeout: 5))
        welcomeNav.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))

        XCTAssertTrue(openA.waitForExistence(timeout: 5))
        openA.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.project-detail"].waitForExistence(timeout: 10))
        XCTAssertTrue(window.staticTexts[projectA.id].waitForExistence(timeout: 5))

        // Open in Legacy Interface from A detail must load A's Check screen, not Welcome.
        let openLegacy = app.buttons["native.project.open-legacy"]
        XCTAssertTrue(openLegacy.waitForExistence(timeout: 5))
        openLegacy.click()

        let webView = app.webViews.firstMatch
        XCTAssertTrue(webView.waitForExistence(timeout: 12))
        XCTAssertTrue(
            webText(projectA.name, in: webView).waitForExistence(timeout: 12),
            "Open in Legacy Interface must load the selected project inside Legacy UI"
        )
        XCTAssertTrue(
            webText("Stages", in: webView).waitForExistence(timeout: 5),
            "Project legacy route must land on the Check screen"
        )
        XCTAssertFalse(
            webText("One long video in.", in: webView).exists,
            "Project legacy route must not fall back to Legacy Welcome"
        )

        let returnButton = app.buttons["native.return-native"]
        XCTAssertTrue(returnButton.waitForExistence(timeout: 5))
        returnButton.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.project-detail"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.webViews.count, 0)

        // Return to Welcome and switch to B.
        XCTAssertTrue(welcomeNav.waitForExistence(timeout: 5))
        welcomeNav.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))
        XCTAssertTrue(openB.waitForExistence(timeout: 5))
        openB.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.project-detail"].waitForExistence(timeout: 10))
        XCTAssertTrue(window.staticTexts[projectB.id].waitForExistence(timeout: 5))

        // Generic Legacy Interface from Welcome must still land on Legacy Welcome.
        XCTAssertTrue(welcomeNav.waitForExistence(timeout: 5))
        welcomeNav.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))
        let legacyToolbar = app.buttons["native.legacy"]
        XCTAssertTrue(legacyToolbar.waitForExistence(timeout: 5))
        legacyToolbar.click()
        XCTAssertTrue(webView.waitForExistence(timeout: 12))
        XCTAssertTrue(
            webText("One long video in.", in: webView).waitForExistence(timeout: 12),
            "Generic Legacy Interface from Welcome must land on Legacy Welcome"
        )
        returnButton.click()
        XCTAssertTrue(app.descendants(matching: .any)["native.welcome"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.webViews.count, 0)
    }

    private func webText(_ text: String, in webView: XCUIElement) -> XCUIElement {
        let predicate = NSPredicate(
            format: "label ==[c] %@ OR value ==[c] %@ OR title ==[c] %@",
            text, text, text
        )
        return webView.staticTexts.matching(predicate).firstMatch
    }

    private func seedMetadataProjects(
        in dataRoot: URL,
        projects: [(id: String, name: String, updated: Double)]
    ) throws {
        let dbPath = dataRoot.appendingPathComponent("state.db").path
        var db: OpaquePointer?
        guard sqlite3_open(dbPath, &db) == SQLITE_OK, let db else {
            throw NSError(
                domain: "NativeShellUITests",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "Could not open SQLite database at \(dbPath)"]
            )
        }
        defer { sqlite3_close(db) }

        let createSQL = """
        CREATE TABLE IF NOT EXISTS projects (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            source_path TEXT NOT NULL,
            source_bytes INTEGER NOT NULL DEFAULT 0,
            created REAL NOT NULL,
            updated REAL NOT NULL
        );
        """
        XCTAssertEqual(sqlite3_exec(db, createSQL, nil, nil, nil), SQLITE_OK)

        let insertSQL = "INSERT INTO projects (id, name, source_path, source_bytes, created, updated) VALUES (?, ?, ?, 0, ?, ?);"
        let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        for project in projects {
            var stmt: OpaquePointer?
            XCTAssertEqual(sqlite3_prepare_v2(db, insertSQL, -1, &stmt, nil), SQLITE_OK)
            defer { sqlite3_finalize(stmt) }
            let absentSource = dataRoot.appendingPathComponent("missing-\(project.id).mp4").path
            sqlite3_bind_text(stmt, 1, project.id, -1, transient)
            sqlite3_bind_text(stmt, 2, project.name, -1, transient)
            sqlite3_bind_text(stmt, 3, absentSource, -1, transient)
            sqlite3_bind_double(stmt, 4, project.updated - 10)
            sqlite3_bind_double(stmt, 5, project.updated)
            XCTAssertEqual(sqlite3_step(stmt), SQLITE_DONE)
        }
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
