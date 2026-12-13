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
        XCTAssertEqual(model.destination, .welcome)
        XCTAssertNil(model.legacyProjectID)
    }

    func testReturnToNativeShowWelcomeAndStopEndRecordingAndPreserveTakeFiles() async throws {
        let dataRoot = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dataRoot) }

        var recorders: [FakeAudioRecorder] = []
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            dataRoot: dataRoot,
            requestAudioAccess: { true },
            makeAudioRecorder: { url, _ in
                let recorder = FakeAudioRecorder(url: url)
                recorders.append(recorder)
                return recorder
            }
        )

        model.showLegacyUI()
        let firstPath = try await model.startRecording()
        XCTAssertTrue(model.isRecording)
        XCTAssertTrue(FileManager.default.fileExists(atPath: firstPath))

        model.returnToNativeUI()
        XCTAssertFalse(model.isRecording)
        XCTAssertEqual(recorders[0].stopCount, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: firstPath), "returnToNativeUI must preserve recorded take")

        model.showLegacyUI()
        let secondPath = try await model.startRecording()
        XCTAssertTrue(model.isRecording)
        XCTAssertTrue(FileManager.default.fileExists(atPath: secondPath))

        model.showWelcome()
        XCTAssertFalse(model.isRecording)
        XCTAssertEqual(recorders[1].stopCount, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: secondPath), "showWelcome must preserve recorded take")

        model.showLegacyUI()
        let thirdPath = try await model.startRecording()
        XCTAssertTrue(model.isRecording)
        XCTAssertTrue(FileManager.default.fileExists(atPath: thirdPath))

        model.stop()
        XCTAssertFalse(model.isRecording)
        XCTAssertEqual(recorders[2].stopCount, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: thirdPath), "stop must preserve recorded take")
    }

    func testPendingPermissionResolvingAfterExitDoesNotStartRecording() async throws {
        enum ExitAction: String, CaseIterable {
            case returnToNativeUI
            case showWelcome
            case stop
        }

        for exitAction in ExitAction.allCases {
            let dataRoot = try makeTempDirectory()
            defer { try? FileManager.default.removeItem(at: dataRoot) }

            let gate = AsyncPermissionGate()
            var createdRecorders = 0
            let model = AppModel(
                configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
                dataRoot: dataRoot,
                requestAudioAccess: { await gate.waitForDecision() },
                makeAudioRecorder: { url, _ in
                    createdRecorders += 1
                    return FakeAudioRecorder(url: url)
                }
            )
            model.showLegacyUI()

            let startTask = Task { try await model.startRecording() }
            await gate.waitUntilRequested()

            switch exitAction {
            case .returnToNativeUI:
                model.returnToNativeUI()
            case .showWelcome:
                model.showWelcome()
            case .stop:
                model.stop()
            }

            gate.resolve(true)

            do {
                _ = try await startTask.value
                XCTFail("Pending permission after \(exitAction.rawValue) must not start recording")
            } catch is CancellationError {
                // Expected cancellation when leaving the legacy surface.
            }
            XCTAssertEqual(createdRecorders, 0, "No recorder should be constructed after \(exitAction.rawValue)")
            XCTAssertFalse(model.isRecording)
        }
    }

    func testOverlappingStartRecordingStopsPreviousRecorderWithoutOrphans() async throws {
        let dataRoot = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dataRoot) }

        var recorders: [FakeAudioRecorder] = []
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            dataRoot: dataRoot,
            requestAudioAccess: { true },
            makeAudioRecorder: { url, _ in
                let recorder = FakeAudioRecorder(url: url)
                recorders.append(recorder)
                return recorder
            }
        )
        model.showLegacyUI()

        let firstPath = try await model.startRecording()
        let secondPath = try await model.startRecording()

        XCTAssertNotEqual(firstPath, secondPath)
        XCTAssertEqual(recorders.count, 2)
        XCTAssertEqual(recorders[0].stopCount, 1, "Overlapping start must stop the previous recorder")
        XCTAssertEqual(recorders[1].stopCount, 0)
        XCTAssertTrue(FileManager.default.fileExists(atPath: firstPath))
        XCTAssertTrue(model.isRecording)
        _ = model.stopRecording()
        XCTAssertEqual(recorders[1].stopCount, 1)
    }

    func testOverlappingPendingPermissionCancelsEarlierStartRequest() async throws {
        let dataRoot = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dataRoot) }

        let firstGate = AsyncPermissionGate()
        let secondGate = AsyncPermissionGate()
        var requestCount = 0
        var recorders: [FakeAudioRecorder] = []

        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            dataRoot: dataRoot,
            requestAudioAccess: {
                requestCount += 1
                return requestCount == 1
                    ? await firstGate.waitForDecision()
                    : await secondGate.waitForDecision()
            },
            makeAudioRecorder: { url, _ in
                let recorder = FakeAudioRecorder(url: url)
                recorders.append(recorder)
                return recorder
            }
        )
        model.showLegacyUI()

        let firstTask = Task { try await model.startRecording() }
        await firstGate.waitUntilRequested()

        let secondTask = Task { try await model.startRecording() }
        await secondGate.waitUntilRequested()

        firstGate.resolve(true)
        do {
            _ = try await firstTask.value
            XCTFail("Superseded startRecording request must cancel")
        } catch is CancellationError {}
        XCTAssertEqual(recorders.count, 0)

        secondGate.resolve(true)
        let activePath = try await secondTask.value
        XCTAssertEqual(recorders.count, 1)
        XCTAssertTrue(FileManager.default.fileExists(atPath: activePath))
        XCTAssertTrue(model.isRecording)
        _ = model.stopRecording()
    }

    func testFailedRecorderStartAndNativeSurfaceRejectRecordingCleanly() async throws {
        let dataRoot = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dataRoot) }

        var permissionRequested = 0
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            dataRoot: dataRoot,
            requestAudioAccess: {
                permissionRequested += 1
                return true
            },
            makeAudioRecorder: { url, _ in
                FakeAudioRecorder(url: url, startSucceeds: false)
            }
        )

        do {
            _ = try await model.startRecording()
            XCTFail("startRecording must reject when native shell is visible")
        } catch is CancellationError {}
        XCTAssertEqual(permissionRequested, 0)

        model.showLegacyUI()
        do {
            _ = try await model.startRecording()
            XCTFail("startRecording must throw when recorder.record() returns false")
        } catch {
            XCTAssertFalse(model.isRecording)
        }
    }

    func testLegacyLaunchURLPreservesRouteQueryAndTokenFragment() {
        let baseURL = URL(string: "http://127.0.0.1:8832/#t=abc123token")!

        let projectURL = AppModel.legacyLaunchURL(from: baseURL, projectID: "prj_140000000001")
        let components = URLComponents(url: projectURL, resolvingAgainstBaseURL: false)
        XCTAssertEqual(components?.scheme, "http")
        XCTAssertEqual(components?.host, "127.0.0.1")
        XCTAssertEqual(components?.port, 8832)
        XCTAssertEqual(components?.path, "/")
        XCTAssertEqual(components?.queryItems, [URLQueryItem(name: "route", value: "project/prj_140000000001/check")])
        XCTAssertEqual(components?.fragment, "t=abc123token")

        XCTAssertEqual(AppModel.legacyLaunchURL(from: baseURL, projectID: nil), baseURL)
        for invalidID in ["", "../escape", "prj/bad", "prj?q=1", "prj#frag", "prj bad"] {
            XCTAssertEqual(
                AppModel.legacyLaunchURL(from: baseURL, projectID: invalidID),
                baseURL,
                "Invalid project ID '\(invalidID)' must fall back to generic Welcome URL"
            )
        }
    }

    func testShowLegacyUIContextTracksSelectedProjectAndClearsOnExit() async throws {
        let project = Project(
            id: "prj_alpha",
            name: "Project Alpha",
            sourcePath: "/scratch/alpha.mp4",
            sourceBytes: 12,
            created: 1,
            updated: 2
        )
        let model = try makeProjectModel(projects: [project])
        model.url = URL(string: "http://127.0.0.1:8832/#t=tok")!

        await model.openProject(project)
        XCTAssertEqual(model.destination, .project)

        model.showLegacyUI(projectID: project.id)
        XCTAssertEqual(model.legacyProjectID, "prj_alpha")
        XCTAssertEqual(model.legacyURL?.absoluteString, "http://127.0.0.1:8832/?route=project/prj_alpha/check#t=tok")

        model.returnToNativeUI()
        XCTAssertNil(model.legacyProjectID)
        XCTAssertEqual(model.destination, .project)
        XCTAssertEqual(model.selectedProject?.id, "prj_alpha")

        model.showLegacyUIForCurrentContext()
        XCTAssertEqual(model.legacyProjectID, "prj_alpha")

        model.returnToNativeUI()
        model.destination = .welcome
        model.showLegacyUIForCurrentContext()
        XCTAssertNil(model.legacyProjectID)
        XCTAssertEqual(model.legacyURL?.absoluteString, "http://127.0.0.1:8832/#t=tok")

        model.showLegacyUI(projectID: "../invalid")
        XCTAssertNil(model.legacyProjectID)
        XCTAssertEqual(model.legacyURL?.absoluteString, "http://127.0.0.1:8832/#t=tok")

        model.showWelcome()
        XCTAssertFalse(model.showingLegacyUI)
        XCTAssertNil(model.legacyProjectID)
        XCTAssertNil(model.selectedProject)
        XCTAssertEqual(model.destination, .welcome)
    }

    func testReopenProjectAAfterSidebarWelcomeThenSwitchToProjectB() async throws {
        let projectA = Project(
            id: "prj_alpha",
            name: "Project Alpha",
            sourcePath: "/scratch/alpha.mp4",
            sourceBytes: 12,
            created: 1,
            updated: 2
        )
        let projectB = Project(
            id: "prj_beta",
            name: "Project Beta",
            sourcePath: "/scratch/beta.mp4",
            sourceBytes: 24,
            created: 1,
            updated: 3
        )
        let model = try makeProjectModel(projects: [projectA, projectB])

        await model.openProject(projectA)
        XCTAssertEqual(model.selectedProject?.id, "prj_alpha")
        XCTAssertEqual(model.destination, .project)

        // Simulates clicking Welcome in the sidebar while A stays remembered.
        model.destination = .welcome
        XCTAssertEqual(model.selectedProject?.id, "prj_alpha")
        XCTAssertEqual(model.destination, .welcome)

        // Reopening A must return destination to .project even though selectedProject?.id did not change.
        await model.openProject(projectA)
        XCTAssertEqual(model.selectedProject?.id, "prj_alpha")
        XCTAssertEqual(model.destination, .project)

        model.destination = .welcome
        await model.openProject(projectB)
        XCTAssertEqual(model.selectedProject?.id, "prj_beta")
        XCTAssertEqual(model.destination, .project)
    }

    private func makeProjectModel(projects: [Project]) throws -> AppModel {
        let byID = Dictionary(uniqueKeysWithValues: projects.map { ($0.id, $0) })
        let transport = InvalidationTrackingTransport { request in
            let id = request.url?.lastPathComponent ?? ""
            guard let project = byID[id] else {
                return (
                    HTTPURLResponse(
                        url: request.url!,
                        statusCode: 404,
                        httpVersion: nil,
                        headerFields: ["Content-Type": "application/json"]
                    )!,
                    Data("{\"detail\":\"not found\"}".utf8)
                )
            }
            let json = "{\"project\":{\"id\":\"\(project.id)\",\"name\":\"\(project.name)\",\"source_path\":\"\(project.sourcePath)\",\"source_bytes\":\(project.sourceBytes),\"created\":\(project.created),\"updated\":\(project.updated)}}"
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
        return AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            apiClient: client
        )
    }

    private func makeTempDirectory() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ducksuite-unit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
}

private final class FakeAudioRecorder: AudioRecording {
    private let url: URL
    private let startSucceeds: Bool
    private(set) var recordCount = 0
    private(set) var stopCount = 0

    init(url: URL, startSucceeds: Bool = true) {
        self.url = url
        self.startSucceeds = startSucceeds
    }

    func record() -> Bool {
        recordCount += 1
        guard startSucceeds else { return false }
        try? Data("RIFF-fake-take".utf8).write(to: url)
        return true
    }

    func stop() {
        stopCount += 1
    }
}

@MainActor
private final class AsyncPermissionGate {
    private var requestedContinuation: CheckedContinuation<Void, Never>?
    private var decisionContinuation: CheckedContinuation<Bool, Never>?
    private var requested = false
    private var pendingDecision: Bool?

    func waitUntilRequested() async {
        if requested { return }
        await withCheckedContinuation { continuation in
            requestedContinuation = continuation
        }
    }

    func waitForDecision() async -> Bool {
        requested = true
        requestedContinuation?.resume()
        requestedContinuation = nil
        if let pendingDecision {
            self.pendingDecision = nil
            return pendingDecision
        }
        return await withCheckedContinuation { continuation in
            decisionContinuation = continuation
        }
    }

    func resolve(_ granted: Bool) {
        if let decisionContinuation {
            self.decisionContinuation = nil
            decisionContinuation.resume(returning: granted)
        } else {
            pendingDecision = granted
        }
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
