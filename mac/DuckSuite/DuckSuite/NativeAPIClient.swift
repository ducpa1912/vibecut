import Foundation

public protocol NativeAPITransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

public enum NativeAPIError: LocalizedError, Equatable {
    case invalidBaseURL
    case invalidProjectID
    case invalidResponse
    case unauthorized
    case externalResponse(URL)
    case server(status: Int, detail: String)

    public var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The local core endpoint must use HTTP on 127.0.0.1."
        case .invalidProjectID:
            return "The project id is invalid."
        case .invalidResponse:
            return "The local core returned an invalid response."
        case .unauthorized:
            return "The local core rejected the launch token."
        case let .externalResponse(url):
            return "The local core returned an untrusted URL: \(url.absoluteString)"
        case let .server(status, detail):
            return detail.isEmpty ? "The local core returned HTTP \(status)." : detail
        }
    }
}

public final class URLSessionNativeAPITransport: NativeAPITransport {
    private let session: URLSession

    public init(session sourceSession: URLSession? = nil) {
        let configuration = sourceSession?.configuration ?? .ephemeral
        // URLSession retains its delegate for its own lifetime, so the
        // redirect delegate needs no separate stored property here. That
        // keeps this class's only stored property the Sendable session.
        session = URLSession(
            configuration: configuration,
            delegate: RedirectRejectingDelegate(),
            delegateQueue: nil
        )
    }

    public func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }
}

private final class RedirectRejectingDelegate: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(nil)
    }
}

public struct Project: Decodable, Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let sourcePath: String
    public let sourceBytes: Int
    public let created: Double
    public let updated: Double

    public init(
        id: String,
        name: String,
        sourcePath: String,
        sourceBytes: Int,
        created: Double,
        updated: Double
    ) {
        self.id = id
        self.name = name
        self.sourcePath = sourcePath
        self.sourceBytes = sourceBytes
        self.created = created
        self.updated = updated
    }

    enum CodingKeys: String, CodingKey {
        case id, name, created, updated
        case sourcePath = "source_path"
        case sourceBytes = "source_bytes"
    }
}

public struct ProjectListResponse: Decodable, Sendable {
    public let projects: [Project]
}

public struct ProjectResponse: Decodable, Sendable {
    public let project: Project
    public let check: CheckStatus?
}

public struct CheckHistoryEntry: Decodable, Equatable, Sendable {
    public let at: Double
    public let stage: String
    public let progress: Double
}

public struct CheckStatus: Decodable, Equatable, Sendable {
    public let state: String
    public let stage: String
    public let progress: Double
    public let message: String
    public let error: String
    public let editorReady: Bool
    public let history: [CheckHistoryEntry]
    public let result: JSONValue?

    enum CodingKeys: String, CodingKey {
        case state, stage, progress, message, error, history, result
        case editorReady = "editor_ready"
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        state = try values.decodeIfPresent(String.self, forKey: .state) ?? "idle"
        stage = try values.decodeIfPresent(String.self, forKey: .stage) ?? ""
        progress = try values.decodeIfPresent(Double.self, forKey: .progress) ?? 0
        message = try values.decodeIfPresent(String.self, forKey: .message) ?? ""
        error = try values.decodeIfPresent(String.self, forKey: .error) ?? ""
        editorReady = try values.decodeIfPresent(Bool.self, forKey: .editorReady) ?? false
        history = try values.decodeIfPresent([CheckHistoryEntry].self, forKey: .history) ?? []
        result = try values.decodeIfPresent(JSONValue.self, forKey: .result)
    }
}

public indirect enum JSONValue: Decodable, Equatable, Sendable {
    case null
    case boolean(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let values = try decoder.singleValueContainer()
        if values.decodeNil() {
            self = .null
        } else if let value = try? values.decode(Bool.self) {
            self = .boolean(value)
        } else if let value = try? values.decode(Double.self) {
            self = .number(value)
        } else if let value = try? values.decode(String.self) {
            self = .string(value)
        } else if let value = try? values.decode([JSONValue].self) {
            self = .array(value)
        } else if let value = try? values.decode([String: JSONValue].self) {
            self = .object(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: values,
                debugDescription: "Unsupported JSON value"
            )
        }
    }
}

public struct SettingsStorageSnapshot: Decodable, Sendable {
    public let dataRoot: String
    public let projectsBytes: Int
    public let modelsBytes: Int
    public let freeBytes: Int
    public let totalBytes: Int

    enum CodingKeys: String, CodingKey {
        case dataRoot = "data_root"
        case projectsBytes = "projects_bytes"
        case modelsBytes = "models_bytes"
        case freeBytes = "free_bytes"
        case totalBytes = "total_bytes"
    }
}

public struct SettingsSnapshot: Decodable, Sendable {
    public let version: String
    public let language: String
    public let storage: SettingsStorageSnapshot?

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(String.self, forKey: .version) ?? ""
        language = try values.decodeIfPresent(String.self, forKey: .language) ?? "auto"
        storage = try values.decodeIfPresent(SettingsStorageSnapshot.self, forKey: .storage)
    }

    private enum CodingKeys: String, CodingKey {
        case version, language, storage
    }
}

@MainActor
public final class NativeAPIClient {
    private let baseURL: URL
    private let token: String
    private let session: any NativeAPITransport
    private let decoder = JSONDecoder()

    public init(
        baseURL: URL,
        token: String,
        session: any NativeAPITransport = URLSessionNativeAPITransport()
    ) throws {
        guard Self.isTrustedBaseURL(baseURL) else {
            throw NativeAPIError.invalidBaseURL
        }
        self.baseURL = baseURL
        self.token = token
        self.session = session
    }

    public convenience init(
        baseURL: URL,
        token: String,
        session: URLSession
    ) throws {
        try self.init(
            baseURL: baseURL,
            token: token,
            session: URLSessionNativeAPITransport(session: session)
        )
    }

    public func listProjects() async throws -> [Project] {
        let response: ProjectListResponse = try await get(path: "api/projects")
        return response.projects
    }

    public func openProject(id: String) async throws -> Project {
        guard Self.isValidProjectID(id) else {
            throw NativeAPIError.invalidProjectID
        }
        let response: ProjectResponse = try await get(path: "api/projects/\(id)")
        return response.project
    }

    public func settings() async throws -> SettingsSnapshot {
        try await get(path: "api/settings")
    }

    private func get<Response: Decodable>(path: String) async throws -> Response {
        let (data, httpResponse) = try await self.data(path: path, timeout: 30)
        guard (200..<300).contains(httpResponse.statusCode) else {
            if httpResponse.statusCode == 401 {
                throw NativeAPIError.unauthorized
            }
            let detail = String(data: data, encoding: .utf8) ?? ""
            throw NativeAPIError.server(status: httpResponse.statusCode, detail: detail)
        }
        do {
            return try decoder.decode(Response.self, from: data)
        } catch {
            throw NativeAPIError.invalidResponse
        }
    }

    func data(
        path: String,
        method: String = "GET",
        body: Data? = nil,
        timeout: TimeInterval = 60
    ) async throws -> (Data, HTTPURLResponse) {
        let requestURL = baseURL.appendingPathComponent(path)
        guard Self.isTrustedResponseURL(requestURL, relativeTo: baseURL) else {
            throw NativeAPIError.invalidBaseURL
        }

        var request = URLRequest(url: requestURL)
        request.httpMethod = method
        request.timeoutInterval = timeout
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response) = try await session.data(for: request)
        try Task.checkCancellation()
        guard let httpResponse = response as? HTTPURLResponse,
              let responseURL = httpResponse.url,
              Self.isTrustedResponseURL(responseURL, relativeTo: baseURL) else {
            throw NativeAPIError.invalidResponse
        }
        return (data, httpResponse)
    }

    private static func isTrustedBaseURL(_ url: URL) -> Bool {
        guard isTrustedLoopbackHTTPURL(url) else { return false }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return false
        }
        return components.path.isEmpty || components.path == "/"
    }

    private static func isTrustedResponseURL(_ url: URL, relativeTo baseURL: URL) -> Bool {
        guard isTrustedLoopbackHTTPURL(url),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let baseComponents = URLComponents(url: baseURL, resolvingAgainstBaseURL: false),
              components.host?.lowercased() == baseComponents.host?.lowercased(),
              components.port == baseComponents.port else {
            return false
        }
        return components.query == nil && components.fragment == nil
    }

    private static func isTrustedLoopbackHTTPURL(_ url: URL) -> Bool {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "http",
              components.host?.lowercased() == "127.0.0.1",
              components.port != nil,
              components.user == nil,
              components.password == nil else {
            return false
        }
        return true
    }

    private static func isValidProjectID(_ id: String) -> Bool {
        !id.isEmpty && id.unicodeScalars.allSatisfy {
            CharacterSet.alphanumerics.contains($0) || $0 == "_" || $0 == "-"
        }
    }
}
