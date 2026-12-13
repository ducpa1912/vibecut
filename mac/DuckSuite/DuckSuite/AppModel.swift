import AppKit
import AVFoundation
import Foundation
import Security
import SwiftUI
import UniformTypeIdentifiers

enum NativeDestination: Hashable {
    case welcome
    case project
}

protocol AudioRecording: AnyObject {
    func record() -> Bool
    func stop()
}

extension AVAudioRecorder: AudioRecording {}

@MainActor
final class AppModel: ObservableObject {
    typealias AudioPermissionRequester = @MainActor () async -> Bool
    typealias AudioRecorderBuilder = @MainActor (URL, [String: Any]) throws -> any AudioRecording

    let launchConfiguration: AppLaunchConfiguration
    @Published var url: URL?
    @Published var error: String?
    @Published var projects: [Project] = []
    @Published private(set) var selectedProject: Project?
    @Published var destination: NativeDestination = .welcome
    @Published private(set) var settings: SettingsSnapshot?
    @Published var isImporting = false
    @Published var notice: String?
    @Published private(set) var isLoadingProjects = false
    @Published private(set) var isOpeningProject = false
    @Published private(set) var dataRootPath: String?
    @Published private(set) var showingLegacyUI = false
    @Published private(set) var legacyProjectID: String?

    var endpointDescription: String {
        baseURL?.absoluteString ?? "Not connected"
    }

    var isRecording: Bool {
        recorder != nil
    }

    var isLegacySurfaceActive: Bool {
        !launchConfiguration.usesNativeUI || showingLegacyUI
    }

    var legacyURL: URL? {
        url.map { Self.legacyLaunchURL(from: $0, projectID: legacyProjectID) }
    }

    private var sidecar: Sidecar?
    private var baseURL: URL?
    private var dataRoot: URL?
    private var apiClient: NativeAPIClient?
    private let requestAudioAccess: AudioPermissionRequester
    private let makeAudioRecorder: AudioRecorderBuilder
    private var isStarting = false
    private var recorder: (any AudioRecording)?
    private var recordingURL: URL?
    private var recordingGeneration: UInt64 = 0
    private var requestTask: Task<Void, Never>?
    private var terminationObserver: WillTerminateObserver?

    init(
        configuration: AppLaunchConfiguration = .current,
        apiClient: NativeAPIClient? = nil,
        dataRoot: URL? = nil,
        requestAudioAccess: @escaping AudioPermissionRequester = {
            await AVCaptureDevice.requestAccess(for: .audio)
        },
        makeAudioRecorder: @escaping AudioRecorderBuilder = { url, settings in
            try AVAudioRecorder(url: url, settings: settings)
        }
    ) {
        launchConfiguration = configuration
        self.apiClient = apiClient
        self.dataRoot = dataRoot
        self.dataRootPath = dataRoot?.path
        self.requestAudioAccess = requestAudioAccess
        self.makeAudioRecorder = makeAudioRecorder
        terminationObserver = WillTerminateObserver { [weak self] in
            MainActor.assumeIsolated { self?.stop() }
        }
    }

    func start() async {
        guard url == nil, error == nil, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        do {
            let token = Self.randomToken()
            let root = try launchConfiguration.dataRoot(default: Self.defaultDataRoot())
            let sidecar = try Sidecar(token: token, dataRoot: root)
            let session = try sidecar.start()
            let client = try NativeAPIClient(
                baseURL: session.baseURL,
                token: session.token
            )
            try Task.checkCancellation()
            self.sidecar = sidecar
            self.baseURL = session.baseURL
            self.dataRoot = root
            self.dataRootPath = root.path
            self.apiClient = client
            self.url = session.launchURL
            await loadProjects()
            await loadSettings()
        } catch {
            if error is CancellationError { return }
            self.error = error.localizedDescription
        }
    }

    func startRecording() async throws -> String {
        guard isLegacySurfaceActive else { throw CancellationError() }
        guard let dataRoot else { throw ImportError.noDataRoot }
        recordingGeneration &+= 1
        let generation = recordingGeneration
        stopActiveRecorder()

        let granted = await requestAudioAccess()
        guard !Task.isCancelled,
              recordingGeneration == generation,
              self.dataRoot != nil,
              isLegacySurfaceActive else {
            throw CancellationError()
        }
        guard granted else {
            throw SidecarError.failedToStart("Microphone access is off. Allow it in System Settings > Privacy & Security > Microphone.")
        }
        let folder = dataRoot.appendingPathComponent("recordings", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("recording-\(UUID().uuidString.lowercased()).wav")
        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatLinearPCM),
            AVSampleRateKey: 48_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsFloatKey: false,
        ]
        let newRecorder = try makeAudioRecorder(url, settings)
        guard newRecorder.record() else {
            recorder = nil
            recordingURL = nil
            throw SidecarError.failedToStart("The microphone could not start recording.")
        }
        recorder = newRecorder
        recordingURL = url
        return url.path
    }

    func stopRecording() -> String? {
        recordingGeneration &+= 1
        return stopActiveRecorder()
    }

    @discardableResult
    private func stopActiveRecorder() -> String? {
        recorder?.stop()
        recorder = nil
        defer { recordingURL = nil }
        guard let url = recordingURL, FileManager.default.fileExists(atPath: url.path) else {
            return nil
        }
        return url.path
    }

    func stop() {
        requestTask?.cancel()
        requestTask = nil
        _ = stopRecording()
        sidecar?.stop()
        sidecar = nil
        apiClient?.invalidate()
        apiClient = nil
        baseURL = nil
        dataRoot = nil
        dataRootPath = nil
        url = nil
        projects = []
        selectedProject = nil
        destination = .welcome
        settings = nil
        notice = nil
        isLoadingProjects = false
        isOpeningProject = false
        showingLegacyUI = false
        legacyProjectID = nil
        error = nil
    }

    func loadProjects() async {
        guard let apiClient else { return }
        isLoadingProjects = true
        defer { isLoadingProjects = false }
        do {
            projects = try await apiClient.listProjects()
            if let selectedProject,
               !projects.contains(where: { $0.id == selectedProject.id }) {
                self.selectedProject = nil
                destination = .welcome
            }
        } catch is CancellationError {
            return
        } catch {
            notice = "Could not load projects: \(error.localizedDescription)"
        }
    }

    func loadSettings() async {
        guard let apiClient else { return }
        do {
            settings = try await apiClient.settings()
        } catch is CancellationError {
            return
        } catch {
            notice = "Could not load local settings: \(error.localizedDescription)"
        }
    }

    func refreshProjects() {
        requestTask?.cancel()
        requestTask = Task { [weak self] in
            await self?.loadProjects()
        }
    }

    func openProject(_ project: Project) async {
        guard let apiClient else { return }
        isOpeningProject = true
        defer { isOpeningProject = false }
        do {
            selectedProject = try await apiClient.openProject(id: project.id)
            destination = .project
            notice = nil
        } catch is CancellationError {
            return
        } catch {
            notice = "Could not open \(project.name): \(error.localizedDescription)"
        }
    }

    func showLegacyUI(projectID: String? = nil) {
        if let projectID, NativeAPIClient.isValidResourceID(projectID) {
            legacyProjectID = projectID
        } else {
            legacyProjectID = nil
        }
        showingLegacyUI = true
    }

    func showLegacyUIForCurrentContext() {
        showLegacyUI(projectID: destination == .project ? selectedProject?.id : nil)
    }

    func returnToNativeUI() {
        _ = stopRecording()
        showingLegacyUI = false
        legacyProjectID = nil
    }

    func showWelcome() {
        _ = stopRecording()
        showingLegacyUI = false
        legacyProjectID = nil
        selectedProject = nil
        destination = .welcome
    }

    static func legacyLaunchURL(from baseLaunchURL: URL, projectID: String?) -> URL {
        guard let projectID,
              NativeAPIClient.isValidResourceID(projectID),
              var components = URLComponents(url: baseLaunchURL, resolvingAgainstBaseURL: false)
        else {
            return baseLaunchURL
        }
        components.queryItems = [
            URLQueryItem(name: "route", value: "project/\(projectID)/check"),
        ]
        return components.url ?? baseLaunchURL
    }

    func importVideo(mode: String = "new", projectID: String? = nil) async -> Bool {
        guard !isImporting else { return false }
        notice = nil
        let panel = NSOpenPanel()
        panel.title = projectID == nil ? "Import a video" : "Add a video to this project"
        panel.message = projectID == nil
            ? "MP4, MOV or M4V. The file is copied into DuckSuite."
            : "MP4, MOV or M4V. The project keeps its existing scenes."
        panel.prompt = "Import"
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.movie, .mpeg4Movie, .quickTimeMovie]

        guard panel.runModal() == .OK, let source = panel.url else {
            return false
        }
        return await importVideo(at: source, mode: mode, projectID: projectID)
    }

    /// Copy a user-chosen model folder into app data so the sandboxed core can read it.
    /// No model is named here: any CTranslate2 folder with the three files works.
    func chooseModelFolder(_ task: String = "translation") async -> (path: String?, error: String?) {
        let panel = NSOpenPanel()
        panel.title = "Choose a model folder"
        panel.message = "Choose your local model files. The folder is copied into DuckSuite."
        panel.prompt = "Use Folder"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let source = panel.url else {
            return (nil, nil)
        }
        guard let dataRoot else {
            return (nil, "DuckSuite has no data folder.")
        }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let required = task == "voice" ? ["kokoro-v1.0.onnx", "voices-v1.0.bin", "tokenizer.onnx"]
            : task == "transcription" ? [] : ["model.bin", "config.json", "sentencepiece.bpe.model"]
        let missing = required.filter {
            !FileManager.default.fileExists(
                atPath: source.appendingPathComponent($0).path
            )
        }
        guard missing.isEmpty else {
            return (nil, "Missing \(missing.joined(separator: ", ")).")
        }
        if task == "transcription" {
            let files = try? FileManager.default.contentsOfDirectory(
                at: source, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            let weights = files?.filter { file in
                guard file.pathExtension == "bin",
                      let info = try? file.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                else { return false }
                return info.isRegularFile == true && info.isSymbolicLink != true
            }
            guard weights?.count == 1 else {
                return (nil, "Choose a folder containing one GGML speech weights file (.bin).")
            }
        }
        let name = source.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = name.isEmpty ? "custom" : name
        let target = dataRoot
            .appendingPathComponent("models", isDirectory: true)
            .appendingPathComponent(task == "translation" ? "translation" : "slot-imports", isDirectory: true)
            .appendingPathComponent(task == "translation" ? folder : UUID().uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: target.path) {
                try FileManager.default.removeItem(at: target)
            }
            try FileManager.default.copyItem(at: source, to: target)
            return (target.path, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    /// Copy a user's fill model folder into app data so the sandboxed core can read it.
    /// No model is named: any folder with model.onnx or model.pt works.
    func chooseFillModelFolder() async -> (path: String?, error: String?) {
        let panel = NSOpenPanel()
        panel.title = "Choose a fill model folder"
        panel.message = "A folder with model.onnx (image, mask) or model.pt (TorchScript). It is copied into DuckSuite."
        panel.prompt = "Use Folder"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let source = panel.url else {
            return (nil, nil)
        }
        guard let dataRoot else {
            return (nil, "DuckSuite has no data folder.")
        }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        let found = ["model.onnx", "model.pt"].filter {
            FileManager.default.fileExists(
                atPath: source.appendingPathComponent($0).path
            )
        }
        guard !found.isEmpty else {
            return (nil, "That folder needs a model.onnx or model.pt file.")
        }
        let name = source.lastPathComponent.trimmingCharacters(in: .whitespacesAndNewlines)
        let folder = name.isEmpty ? "custom" : name
        let target = dataRoot
            .appendingPathComponent("models", isDirectory: true)
            .appendingPathComponent("fill-custom", isDirectory: true)
            .appendingPathComponent(folder, isDirectory: true)
        do {
            try FileManager.default.createDirectory(
                at: target.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            if FileManager.default.fileExists(atPath: target.path) {
                try FileManager.default.removeItem(at: target)
            }
            try FileManager.default.copyItem(at: source, to: target)
            return (target.path, nil)
        } catch {
            return (nil, error.localizedDescription)
        }
    }

    /// Import a file already granted to the app, such as a Finder drag.
    func importVideo(at source: URL, mode: String = "new", projectID: String? = nil) async -> Bool {
        guard !isImporting else { return false }
        notice = nil
        isImporting = true
        defer { isImporting = false }
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        do {
            if let projectID, !projectID.isEmpty, !NativeAPIClient.isValidResourceID(projectID) {
                throw NativeAPIError.invalidProjectID
            }
            guard let dataRoot else { throw ImportError.noDataRoot }
            let folder = dataRoot
                .appendingPathComponent("imports", isDirectory: true)
                .appendingPathComponent(UUID().uuidString.lowercased(), isDirectory: true)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var keepCopy = false
            defer {
                if !keepCopy {
                    try? FileManager.default.removeItem(at: folder)
                }
            }
            let ext = source.pathExtension.isEmpty ? "mp4" : source.pathExtension.lowercased()
            let target = folder.appendingPathComponent("source.\(ext)")
            try FileManager.default.copyItem(at: source, to: target)

            if let projectID, !projectID.isEmpty, mode == "scenes" || mode == "full" {
                let started = try await request(
                    path: "api/projects/\(projectID)/append/job",
                    method: "POST",
                    body: try JSONSerialization.data(withJSONObject: [
                        "source_path": target.path,
                        "mode": mode,
                        "cleanup": true,
                    ]),
                    timeout: 30
                )
                guard
                    let object = try JSONSerialization.jsonObject(with: started) as? [String: Any],
                    let job = object["job"] as? [String: Any],
                    let jobID = job["id"] as? String,
                    NativeAPIClient.isValidResourceID(jobID)
                else {
                    throw ImportError.badResponse
                }
                keepCopy = true
                let completed = try await waitForAppendJob(projectID: projectID, jobID: jobID)
                await loadProjects()
                let added = mode == "scenes"
                    ? "Added scenes from \(source.lastPathComponent)"
                    : "Added the full video \(source.lastPathComponent)"
                if let warning = completed["warning"] as? String, !warning.isEmpty {
                    notice = "\(added). \(warning)"
                } else {
                    notice = added
                }
                return true
            }
            _ = try await request(
                path: "api/projects",
                method: "POST",
                body: try JSONSerialization.data(withJSONObject: [
                    "name": source.deletingPathExtension().lastPathComponent,
                    "source_path": target.path,
                ])
            )
            keepCopy = true
            await loadProjects()
            notice = "Imported \(source.lastPathComponent)"
            return true
        } catch {
            notice = "Import failed: \(error.localizedDescription)"
            return false
        }
    }

    private func waitForAppendJob(projectID: String, jobID: String) async throws -> [String: Any] {
        var consecutiveErrors = 0
        for _ in 0..<7200 {
            let data: Data
            do {
                data = try await request(
                    path: "api/projects/\(projectID)/append/job/\(jobID)",
                    timeout: 30
                )
                consecutiveErrors = 0
            } catch {
                consecutiveErrors += 1
                if consecutiveErrors >= 8 {
                    throw error
                }
                try await Task.sleep(nanoseconds: 1_000_000_000)
                continue
            }
            guard
                let object = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                let job = object["job"] as? [String: Any]
            else {
                throw ImportError.badResponse
            }
            switch job["state"] as? String {
            case "done":
                return job
            case "failed":
                throw ImportError.server((job["error"] as? String) ?? "Import failed.")
            default:
                try await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
        throw ImportError.server("The import took too long.")
    }

    func deleteProject(_ project: Project) async {
        do {
            guard NativeAPIClient.isValidResourceID(project.id) else {
                throw NativeAPIError.invalidProjectID
            }
            _ = try await request(
                path: "api/projects/\(project.id)",
                method: "DELETE"
            )
            await loadProjects()
        } catch {
            notice = "Delete failed: \(error.localizedDescription)"
        }
    }

    private func request(
        path: String,
        method: String = "GET",
        body: Data? = nil,
        timeout: TimeInterval = 60
    ) async throws -> Data {
        guard let apiClient else { throw ImportError.notReady }
        let (data, http) = try await apiClient.data(
            path: path,
            method: method,
            body: body,
            timeout: timeout
        )
        guard (200..<300).contains(http.statusCode) else {
            let detail = String(data: data, encoding: .utf8) ?? "HTTP \(http.statusCode)"
            throw ImportError.server(detail)
        }
        return data
    }

    private static func randomToken() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        precondition(status == errSecSuccess, "Could not create a launch token.")
        return bytes.map { String(format: "%02x", $0) }.joined()
    }

    private static func defaultDataRoot() throws -> URL {
        let support = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let root = support.appendingPathComponent("DuckSuite", isDirectory: true)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
}

/// Nonisolated owner for the NSApplication.willTerminate observer token so deinit can remove it.
/// Uses queue: nil for synchronous main-thread delivery so stop() finishes before process exit.
final class WillTerminateObserver {
    private let observer: NSObjectProtocol

    init(
        name: Notification.Name = NSApplication.willTerminateNotification,
        handler: @escaping @Sendable () -> Void
    ) {
        observer = NotificationCenter.default.addObserver(
            forName: name,
            object: nil,
            queue: nil
        ) { _ in handler() }
    }

    deinit {
        NotificationCenter.default.removeObserver(observer)
    }
}

private enum ImportError: LocalizedError {
    case notReady
    case noDataRoot
    case badResponse
    case server(String)

    var errorDescription: String? {
        switch self {
        case .notReady:
            return "The local core is not ready."
        case .noDataRoot:
            return "The DuckSuite data folder is missing."
        case .badResponse:
            return "The local core returned an invalid response."
        case .server(let detail):
            return detail
        }
    }
}
