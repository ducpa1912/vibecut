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

    func testStopInvalidatesTransportAndResetsUIState() throws {
        let transport = InvalidationTrackingTransport()
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            apiClient: client
        )
        model.projects = [
            Project(id: "prj_1", name: "Clip", sourcePath: "/scratch/a.mp4", sourceBytes: 10, created: 1, updated: 2)
        ]
        model.notice = "Notice"
        model.showLegacyUI()

        model.stop()

        XCTAssertEqual(transport.invalidatedCount, 1)
        XCTAssertFalse(model.showingLegacyUI)
        XCTAssertTrue(model.projects.isEmpty)
        XCTAssertNil(model.notice)
        XCTAssertNil(model.selectedProject)
        XCTAssertFalse(model.isLoadingProjects)
        XCTAssertFalse(model.isOpeningProject)
    }

    func testShowWelcomeClearsLegacyModeAndSelectedProject() async throws {
        let project = Project(
            id: "prj_test",
            name: "Local fixture",
            sourcePath: "/scratch/source.mp4",
            sourceBytes: 12,
            created: 1,
            updated: 2
        )
        let transport = InvalidationTrackingTransport { request in
            let json = "{\"project\":{\"id\":\"prj_test\",\"name\":\"Local fixture\",\"source_path\":\"/scratch/source.mp4\",\"source_bytes\":12,\"created\":1,\"updated\":2}}"
            return (
                HTTPURLResponse(
                    url: request.url!,
                    statusCode: 200,
                    httpVersion: nil,
                    headerFields: ["Content-Type": "application/json"]
                )!,
                Data(json.utf8)
            )
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            apiClient: client
        )

        await model.openProject(project)
        XCTAssertEqual(model.selectedProject?.id, "prj_test")

        model.showLegacyUI()
        XCTAssertTrue(model.showingLegacyUI)

        model.returnToNativeUI()
        XCTAssertFalse(model.showingLegacyUI)
        XCTAssertEqual(model.selectedProject?.id, "prj_test")

        model.showLegacyUI()
        model.showWelcome()
        XCTAssertFalse(model.showingLegacyUI)
        XCTAssertNil(model.selectedProject)
    }
}

private final class InvalidationTrackingTransport: NativeAPITransport, @unchecked Sendable {
    private let lock = NSLock()
    private var _invalidatedCount = 0
    private let handler: (@MainActor (URLRequest) -> (HTTPURLResponse, Data))?

    init(handler: (@MainActor (URLRequest) -> (HTTPURLResponse, Data))? = nil) {
        self.handler = handler
    }

    var invalidatedCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _invalidatedCount
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        guard let handler else {
            throw NativeAPIError.invalidResponse
        }
        let (response, data) = await handler(request)
        return (data, response)
    }

    func invalidate() {
        lock.lock()
        _invalidatedCount += 1
        lock.unlock()
    }
}
