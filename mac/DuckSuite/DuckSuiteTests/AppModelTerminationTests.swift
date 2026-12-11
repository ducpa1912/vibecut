import AppKit
import XCTest
@testable import DuckSuite

@MainActor
final class AppModelTerminationTests: XCTestCase {
    func testLaunchFlagDefaultsToLegacyUI() {
        let plain = AppLaunchConfiguration(arguments: ["DuckSuite"], environment: [:])
        XCTAssertFalse(plain.usesNativeUI, "No native flag must mean the legacy editor")

        for value in ["0", "false", "no", ""] {
            let config = AppLaunchConfiguration(
                arguments: ["DuckSuite"],
                environment: ["DUCK_N1_TEST_INSTANCE": value]
            )
            XCTAssertFalse(config.usesNativeUI, "DUCK_N1_TEST_INSTANCE=\(value) must stay legacy")
        }
    }

    func testStopRunsSynchronouslyOnWillTerminateNotification() {
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite"], environment: [:])
        )
        model.url = URL(string: "http://127.0.0.1:1234/#t=test-token")!

        NotificationCenter.default.post(name: NSApplication.willTerminateNotification, object: nil)

        // No await, no runloop turn: a Task-deferred handler would leave
        // url set here and the sidecar running past process exit.
        XCTAssertNil(model.url, "willTerminate must run stop() before post() returns")
    }
}
