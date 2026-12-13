import AppKit
import SwiftUI
import WebKit

struct ContentView: View {
    @EnvironmentObject private var model: AppModel

    private var usesNativeUI: Bool { model.launchConfiguration.usesNativeUI }

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            if usesNativeUI {
                if let error = model.error {
                    startupErrorView(error, nativeIdentifiers: true)
                } else if let url = model.url {
                    if model.showingLegacyUI {
                        legacyWebView(model.legacyURL ?? url)
                            .navigationTitle("Legacy Interface")
                            .toolbar {
                                ToolbarItem(placement: .primaryAction) {
                                    Button {
                                        model.returnToNativeUI()
                                    } label: {
                                        // HStack prevents NSToolbarItem from collapsing a top-level Label to icon-only.
                                        HStack(spacing: 0) {
                                            Label("Return to Native", systemImage: "macwindow")
                                                .labelStyle(.titleAndIcon)
                                                .lineLimit(1)
                                        }
                                    }
                                    .accessibilityIdentifier("native.return-native")
                                    .help("Return to the native DuckSuite shell")
                                }
                            }
                    } else {
                        NativeShellView()
                    }
                } else {
                    startingView
                }
            } else {
                if let url = model.url {
                    legacyWebView(url)
                } else if let error = model.error {
                    startupErrorView(error, nativeIdentifiers: false)
                } else {
                    startingView
                }
            }
        }
        .ignoresSafeArea(.container, edges: usesNativeUI ? [] : [.top])
        .task { await model.start() }
        .onDisappear { model.stop() }
    }

    private var startingView: some View {
        VStack(spacing: 12) {
            ProgressView()
            Text("Starting DuckSuite…")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
    }

    private func legacyWebView(_ url: URL) -> some View {
        WebView(
            url: url,
            onImport: { mode, projectID in
                await model.importVideo(mode: mode, projectID: projectID)
            },
            onImportNotice: { model.notice },
            onDropFiles: { url, projectID in
                await model.importVideo(
                    at: url,
                    mode: projectID.isEmpty ? "new" : "scenes",
                    projectID: projectID.isEmpty ? nil : projectID
                )
            },
            onRecordStart: { try await model.startRecording() },
            onRecordStop: { model.stopRecording() },
            onChooseModelFolder: { task in await model.chooseModelFolder(task) },
            onChooseFillModelFolder: { await model.chooseFillModelFolder() }
        )
        .optionalAccessibilityIdentifier(usesNativeUI ? "native.legacy" : nil)
    }

    private func startupErrorView(_ error: String, nativeIdentifiers: Bool) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.secondary)
            Text("DuckSuite could not start")
                .font(.title3.weight(.semibold))
            Text(error)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
                .optionalAccessibilityIdentifier(nativeIdentifiers ? "native.startup-error" : nil)
            Button("Try again") {
                model.error = nil
                Task { await model.start() }
            }
            .buttonStyle(.borderedProminent)
            .optionalAccessibilityIdentifier(nativeIdentifiers ? "native.startup-retry" : nil)
        }
        .padding(32)
    }
}

private extension View {
    @ViewBuilder
    func optionalAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier {
            accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}

struct WebView: NSViewRepresentable {
    let url: URL
    let onImport: @MainActor (String, String?) async -> Bool
    let onImportNotice: @MainActor () -> String?
    let onDropFiles: @MainActor (URL, String) async -> Bool
    let onRecordStart: @MainActor () async throws -> String
    let onRecordStop: @MainActor () -> String?
    let onChooseModelFolder: @MainActor (String) async -> (path: String?, error: String?)
    let onChooseFillModelFolder: @MainActor () async -> (path: String?, error: String?)

    func makeNSView(context: Context) -> WKWebView {
        Self.makeWebView(coordinator: context.coordinator)
    }

    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.loadIfNeeded(url, in: view)
    }

    static func dismantleNSView(_ nsView: WKWebView, coordinator: Coordinator) {
        coordinator.dismantle(webView: nsView)
    }

    @MainActor
    static func makeWebView(coordinator: Coordinator) -> DropWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true
        configuration.websiteDataStore = .nonPersistent()

        let view = DropWebView(frame: .zero, configuration: configuration)
        configure(webView: view, coordinator: coordinator)
        return view
    }

    @MainActor
    static func configure(webView view: DropWebView, coordinator: Coordinator) {
        view.configuration.userContentController.add(coordinator, name: "duck")
        view.navigationDelegate = coordinator
        view.uiDelegate = coordinator
        view.underPageBackgroundColor = .clear
        view.onFiles = { [weak view, weak coordinator] urls in
            guard let view, let coordinator else { return }
            coordinator.handleDroppedFiles(urls, in: view)
        }
        coordinator.webView = view
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(
            onImport: onImport,
            onImportNotice: onImportNotice,
            onDropFiles: onDropFiles,
            onRecordStart: onRecordStart,
            onRecordStop: onRecordStop,
            onChooseModelFolder: onChooseModelFolder,
            onChooseFillModelFolder: onChooseFillModelFolder
        )
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler {
        weak var webView: WKWebView?
        private(set) var isDismantled = false
        var loadedURL: URL?
        private let onImport: @MainActor (String, String?) async -> Bool
        private let onImportNotice: @MainActor () -> String?
        private let onDropFiles: @MainActor (URL, String) async -> Bool
        private let onRecordStart: @MainActor () async throws -> String
        private let onRecordStop: @MainActor () -> String?
        private let onChooseModelFolder: @MainActor (String) async -> (path: String?, error: String?)
        private let onChooseFillModelFolder: @MainActor () async -> (path: String?, error: String?)
        private var activeTasks: [UUID: Task<Void, Never>] = [:]
        nonisolated(unsafe) private var mouseDownEvent: NSEvent?
        nonisolated(unsafe) private var mouseMonitor: Any?

        var hasMouseMonitor: Bool { mouseMonitor != nil }
        var activeTaskCount: Int { activeTasks.count }

        init(
            onImport: @escaping @MainActor (String, String?) async -> Bool,
            onImportNotice: @escaping @MainActor () -> String?,
            onDropFiles: @escaping @MainActor (URL, String) async -> Bool,
            onRecordStart: @escaping @MainActor () async throws -> String,
            onRecordStop: @escaping @MainActor () -> String?,
            onChooseModelFolder: @escaping @MainActor (String) async -> (path: String?, error: String?),
            onChooseFillModelFolder: @escaping @MainActor () async -> (path: String?, error: String?)
        ) {
            self.onImport = onImport
            self.onImportNotice = onImportNotice
            self.onDropFiles = onDropFiles
            self.onRecordStart = onRecordStart
            self.onRecordStop = onRecordStop
            self.onChooseModelFolder = onChooseModelFolder
            self.onChooseFillModelFolder = onChooseFillModelFolder
            super.init()
            mouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
                self?.mouseDownEvent = event
                return event
            }
        }

        deinit {
            if let mouseMonitor {
                NSEvent.removeMonitor(mouseMonitor)
            }
        }

        func loadIfNeeded(_ url: URL, in view: WKWebView) {
            guard !isDismantled, loadedURL != url else { return }
            loadedURL = url
            view.load(URLRequest(url: url))
        }

        func dismantle(webView: WKWebView) {
            guard !isDismantled else { return }
            isDismantled = true
            let tasks = activeTasks.values
            activeTasks.removeAll()
            for task in tasks {
                task.cancel()
            }
            if let monitor = mouseMonitor {
                NSEvent.removeMonitor(monitor)
                mouseMonitor = nil
            }
            mouseDownEvent = nil
            webView.configuration.userContentController.removeScriptMessageHandler(forName: "duck")
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            (webView as? DropWebView)?.onFiles = nil
            webView.stopLoading()
            self.webView = nil
            loadedURL = nil
        }

        func handleDroppedFiles(_ urls: [URL], in view: WKWebView) {
            guard !isDismantled, let first = urls.first else { return }
            view.evaluateJavaScript("window.duckProjectId ? window.duckProjectId() : ''") { [weak self] value, _ in
                let projectID = (value as? String) ?? ""
                Task { @MainActor [weak self] in
                    guard let self, !self.isDismantled else { return }
                    self.trackTask { [weak self] in
                        guard let self, !self.isDismantled else { return }
                        let imported = await self.onDropFiles(first, projectID)
                        guard !self.isDismantled, !Task.isCancelled else { return }
                        if imported {
                            self.webView?.reload()
                        } else if let message = self.onImportNotice(), !message.isEmpty {
                            self.callJS("window.duckImportError", message)
                        }
                    }
                }
            }
        }

        func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                     initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void) {
            guard !isDismantled else {
                completionHandler(nil)
                return
            }
            let panel = NSOpenPanel()
            panel.canChooseDirectories = parameters.allowsDirectories
            panel.allowsMultipleSelection = parameters.allowsMultipleSelection
            panel.begin { [weak self] result in
                guard let self, !self.isDismantled else {
                    completionHandler(nil)
                    return
                }
                completionHandler(result == .OK ? panel.urls : nil)
            }
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard
                !isDismantled,
                message.name == "duck",
                let body = message.body as? [String: Any]
            else { return }
            handleScriptMessage(body)
        }

        func handleScriptMessage(_ body: [String: Any]) {
            guard !isDismantled, let type = body["type"] as? String else { return }

            if type == "import" {
                let mode = (body["mode"] as? String) ?? "new"
                let projectID = (body["projectId"] as? String).flatMap {
                    $0.isEmpty ? nil : $0
                }
                trackTask { [weak self] in
                    guard let self, !self.isDismantled else { return }
                    let imported = await self.onImport(mode, projectID)
                    guard !self.isDismantled, !Task.isCancelled else { return }
                    if imported {
                        self.webView?.reload()
                    } else if let message = self.onImportNotice(), !message.isEmpty {
                        self.callJS("window.duckImportError", message)
                    }
                }
                return
            }

            if type == "windowDrag" {
                if let event = mouseDownEvent {
                    webView?.window?.performDrag(with: event)
                }
                return
            }

            if type == "recordStart" {
                trackTask { [weak self] in
                    guard let self, !self.isDismantled else { return }
                    do {
                        let path = try await self.onRecordStart()
                        guard !self.isDismantled, !Task.isCancelled else { return }
                        self.callJS("window.duckRecordingStarted", path)
                    } catch is CancellationError {
                        return
                    } catch {
                        guard !self.isDismantled, !Task.isCancelled else { return }
                        self.callJS("window.duckRecordingError", error.localizedDescription)
                    }
                }
                return
            }

            if type == "recordStop" {
                let path = onRecordStop() ?? ""
                callJS("window.duckRecordingStopped", path)
                return
            }

            if type == "chooseModelFolder" {
                let target = (body["target"] as? String) ?? "translation"
                trackTask { [weak self] in
                    guard let self, !self.isDismantled else { return }
                    let result = target == "fill"
                        ? await self.onChooseFillModelFolder()
                        : await self.onChooseModelFolder(target)
                    guard !self.isDismantled, !Task.isCancelled else { return }
                    if let path = result.path {
                        self.callJS("window.duckModelFolder", [path, target])
                    } else if let error = result.error {
                        self.callJS("window.duckModelFolderError", error)
                    }
                }
                return
            }
        }

        private func trackTask(_ operation: @escaping @MainActor () async -> Void) {
            let id = UUID()
            activeTasks[id] = Task { @MainActor [weak self] in
                defer { self?.activeTasks.removeValue(forKey: id) }
                await operation()
            }
        }

        func callJS(_ function: String, _ value: String) {
            guard !isDismantled,
                  let data = try? JSONSerialization.data(withJSONObject: [value]),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("\(function)(\(json)[0])")
        }

        func callJS(_ function: String, _ values: [String]) {
            guard !isDismantled,
                  let data = try? JSONSerialization.data(withJSONObject: values),
                  let json = String(data: data, encoding: .utf8) else { return }
            webView?.evaluateJavaScript("\(function)(\(json))")
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction
        ) async -> WKNavigationActionPolicy {
            guard !isDismantled, let url = navigationAction.request.url else {
                return .cancel
            }
            if url.scheme == "http", url.host == "127.0.0.1" {
                return .allow
            }
            if url.scheme == "https" || url.scheme == "x-apple.systempreferences" {
                NSWorkspace.shared.open(url)
            }
            return .cancel
        }
    }
}


class DropWebView: WKWebView {
    var onFiles: (([URL]) -> Void)?

    override init(frame: CGRect, configuration: WKWebViewConfiguration) {
        super.init(frame: frame, configuration: configuration)
        registerForDraggedTypes([.fileURL])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        registerForDraggedTypes([.fileURL])
    }

    private func videoURLs(_ info: NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true,
        ]
        let urls = info.draggingPasteboard.readObjects(
            forClasses: [NSURL.self], options: options
        ) as? [URL] ?? []
        return urls.filter {
            ["mp4", "mov", "m4v"].contains($0.pathExtension.lowercased())
        }
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        videoURLs(sender).isEmpty ? [] : .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        videoURLs(sender).isEmpty ? [] : .copy
    }

    override func prepareForDragOperation(_ sender: NSDraggingInfo) -> Bool {
        !videoURLs(sender).isEmpty
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let urls = videoURLs(sender)
        guard !urls.isEmpty else { return false }
        onFiles?(urls)
        return true
    }
}
