import Foundation
import WebKit
import XCTest
@testable import DuckSuite

@MainActor
final class WebViewLifecycleTests: XCTestCase {
    func testRepeatedCreateAndDismantleDeallocatesWebViewAndCoordinator() {
        for cycle in 1...4 {
            weak var weakView: DropWebView?
            weak var weakCoordinator: DuckSuite.WebView.Coordinator?

            autoreleasepool {
                let coordinator = makeCoordinator()
                let view = DuckSuite.WebView.makeWebView(coordinator: coordinator)
                weakView = view
                weakCoordinator = coordinator

                XCTAssertTrue(coordinator.hasMouseMonitor, "Cycle \(cycle): monitor should be installed")
                XCTAssertNotNil(view.navigationDelegate)
                XCTAssertNotNil(view.uiDelegate)
                XCTAssertNotNil(view.onFiles)

                DuckSuite.WebView.dismantleNSView(view, coordinator: coordinator)

                XCTAssertTrue(coordinator.isDismantled)
                XCTAssertFalse(coordinator.hasMouseMonitor, "Cycle \(cycle): monitor must be removed on dismantle")
                XCTAssertNil(coordinator.webView)
                XCTAssertNil(view.navigationDelegate)
                XCTAssertNil(view.uiDelegate)
                XCTAssertNil(view.onFiles)

                // Re-adding "duck" only succeeds if dismantle removed the prior handler (otherwise WebKit raises).
                let probe = NoopScriptMessageHandler()
                view.configuration.userContentController.add(probe, name: "duck")
                view.configuration.userContentController.removeScriptMessageHandler(forName: "duck")
            }

            RunLoop.main.run(until: Date().addingTimeInterval(0.05))
            XCTAssertNil(weakCoordinator, "Cycle \(cycle): Coordinator must deallocate after dismantle")
            XCTAssertNil(weakView, "Cycle \(cycle): DropWebView must deallocate after dismantle")
        }
    }

    func testDismantledCoordinatorIgnoresStaleRecordMessages() async throws {
        let dataRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("ducksuite-webview-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dataRoot) }

        var permissionCalls = 0
        var recorderCalls = 0
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite", "--native-ui"], environment: [:]),
            dataRoot: dataRoot,
            requestAudioAccess: {
                permissionCalls += 1
                return true
            },
            makeAudioRecorder: { _, _ in
                recorderCalls += 1
                return DummyRecorder()
            }
        )
        model.showLegacyUI()

        var stopCallbackCount = 0
        let coordinator = makeCoordinator(
            onRecordStart: { try await model.startRecording() },
            onRecordStop: {
                stopCallbackCount += 1
                return model.stopRecording()
            }
        )
        let spy = makeSpyWebView(coordinator: coordinator)

        DuckSuite.WebView.dismantleNSView(spy, coordinator: coordinator)

        coordinator.handleScriptMessage(["type": "recordStart"])
        coordinator.handleScriptMessage(["type": "recordStop"])
        await Task.yield()

        XCTAssertEqual(permissionCalls, 0, "Stale recordStart after dismantle must not request permission")
        XCTAssertEqual(recorderCalls, 0, "Stale recordStart after dismantle must not create a recorder")
        XCTAssertEqual(stopCallbackCount, 0, "Stale recordStop after dismantle must be ignored")
        XCTAssertFalse(model.isRecording)
        XCTAssertTrue(spy.evaluatedScripts.isEmpty)
        XCTAssertEqual(coordinator.activeTaskCount, 0)
    }

    func testInFlightAsyncCallbacksSuppressedAfterDismantle() async {
        let recordGate = AsyncGate<String>()
        let importGate = AsyncGate<Bool>()
        let dropGate = AsyncGate<Bool>()
        let folderGate = AsyncGate<(path: String?, error: String?)>()

        let coordinator = makeCoordinator(
            onImport: { _, _ in await importGate.wait() },
            onImportNotice: { "Import failed" },
            onDropFiles: { _, _ in await dropGate.wait() },
            onRecordStart: { await recordGate.wait() },
            onChooseModelFolder: { _ in await folderGate.wait() }
        )
        let spy = makeSpyWebView(coordinator: coordinator)

        coordinator.handleScriptMessage(["type": "recordStart"])
        coordinator.handleScriptMessage(["type": "import", "mode": "new"])
        coordinator.handleScriptMessage(["type": "chooseModelFolder", "target": "translation"])
        spy.onFiles?([URL(fileURLWithPath: "/tmp/clip.mp4")])

        await recordGate.waitUntilEntered()
        await importGate.waitUntilEntered()
        await folderGate.waitUntilEntered()
        await dropGate.waitUntilEntered()

        XCTAssertEqual(coordinator.activeTaskCount, 4)

        DuckSuite.WebView.dismantleNSView(spy, coordinator: coordinator)
        XCTAssertEqual(coordinator.activeTaskCount, 0)

        recordGate.resume("/tmp/take.wav")
        importGate.resume(true)
        dropGate.resume(true)
        folderGate.resume(("/tmp/model", nil))

        try? await Task.sleep(nanoseconds: 50_000_000)

        XCTAssertEqual(spy.reloadCount, 0, "Stale async completions must not reload dismantled WebView")
        XCTAssertTrue(
            spy.evaluatedScripts.allSatisfy { $0.contains("window.duckProjectId") },
            "Stale async completions must not invoke callJS after dismantle: \(spy.evaluatedScripts)"
        )
    }

    func testLoadIfNeededSkipsDuplicateLoadForSameURL() {
        let coordinator = makeCoordinator()
        let spy = makeSpyWebView(coordinator: coordinator)
        let firstURL = URL(string: "http://127.0.0.1:8832/?route=project/prj_a/check#t=tok")!
        let secondURL = URL(string: "http://127.0.0.1:8832/#t=tok")!

        coordinator.loadIfNeeded(firstURL, in: spy)
        coordinator.loadIfNeeded(firstURL, in: spy)
        XCTAssertEqual(spy.loadedURLs, [firstURL], "Repeated SwiftUI updates must not reload the same launch URL")

        coordinator.loadIfNeeded(secondURL, in: spy)
        XCTAssertEqual(spy.loadedURLs, [firstURL, secondURL])

        DuckSuite.WebView.dismantleNSView(spy, coordinator: coordinator)
        coordinator.loadIfNeeded(firstURL, in: spy)
        XCTAssertEqual(spy.loadedURLs, [firstURL, secondURL], "Dismantled coordinator must not load URLs")
    }

    private func makeCoordinator(
        onImport: @escaping @MainActor (String, String?) async -> Bool = { _, _ in false },
        onImportNotice: @escaping @MainActor () -> String? = { nil },
        onDropFiles: @escaping @MainActor (URL, String) async -> Bool = { _, _ in false },
        onRecordStart: @escaping @MainActor () async throws -> String = { "" },
        onRecordStop: @escaping @MainActor () -> String? = { nil },
        onChooseModelFolder: @escaping @MainActor (String) async -> (path: String?, error: String?) = { _ in (nil, nil) },
        onChooseFillModelFolder: @escaping @MainActor () async -> (path: String?, error: String?) = { (nil, nil) }
    ) -> DuckSuite.WebView.Coordinator {
        DuckSuite.WebView.Coordinator(
            onImport: onImport,
            onImportNotice: onImportNotice,
            onDropFiles: onDropFiles,
            onRecordStart: onRecordStart,
            onRecordStop: onRecordStop,
            onChooseModelFolder: onChooseModelFolder,
            onChooseFillModelFolder: onChooseFillModelFolder
        )
    }

    private func makeSpyWebView(coordinator: DuckSuite.WebView.Coordinator) -> SpyDropWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        let spy = SpyDropWebView(frame: .zero, configuration: configuration)
        DuckSuite.WebView.configure(webView: spy, coordinator: coordinator)
        return spy
    }
}

private final class SpyDropWebView: DropWebView {
    var evaluatedScripts: [String] = []
    var reloadCount = 0
    var loadedURLs: [URL] = []

    override func evaluateJavaScript(
        _ javaScriptString: String,
        completionHandler: (@MainActor @Sendable (Any?, (any Error)?) -> Void)? = nil
    ) {
        evaluatedScripts.append(javaScriptString)
        completionHandler?("prj_test", nil)
    }

    override func reload() -> WKNavigation? {
        reloadCount += 1
        return nil
    }

    override func load(_ request: URLRequest) -> WKNavigation? {
        if let url = request.url {
            loadedURLs.append(url)
        }
        return nil
    }
}

private final class NoopScriptMessageHandler: NSObject, WKScriptMessageHandler {
    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {}
}

private final class DummyRecorder: AudioRecording {
    func record() -> Bool { true }
    func stop() {}
}

@MainActor
private final class AsyncGate<Value: Sendable> {
    private var entered = false
    private var enteredContinuation: CheckedContinuation<Void, Never>?
    private var resultContinuation: CheckedContinuation<Value, Never>?

    func waitUntilEntered() async {
        if entered { return }
        await withCheckedContinuation { enteredContinuation = $0 }
    }

    func wait() async -> Value {
        entered = true
        enteredContinuation?.resume()
        enteredContinuation = nil
        return await withCheckedContinuation { resultContinuation = $0 }
    }

    func resume(_ value: Value) {
        let continuation = resultContinuation
        resultContinuation = nil
        continuation?.resume(returning: value)
    }
}
