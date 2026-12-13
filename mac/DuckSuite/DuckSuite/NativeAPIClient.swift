import Foundation

protocol NativeAPITransport: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
    func invalidate()
}

extension NativeAPITransport {
    func invalidate() {}
}

enum NativeAPIError: LocalizedError, Equatable {
    case invalidBaseURL
    case invalidPath
    case invalidProjectID
    case invalidResponse
    case unauthorized
    case externalResponse(URL)
    case server(status: Int, detail: String)

    var errorDescription: String? {
        switch self {
        case .invalidBaseURL:
            return "The local core endpoint must use HTTP on 127.0.0.1."
        case .invalidPath:
            return "The local core request path is invalid."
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

final class URLSessionNativeAPITransport: NativeAPITransport {
    private let session: URLSession

    init(configuration: URLSessionConfiguration = .ephemeral) {
        session = URLSession(
            configuration: configuration,
            delegate: RedirectRejectingDelegate(),
            delegateQueue: nil
        )
    }

    deinit {
        session.invalidateAndCancel()
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try await session.data(for: request)
    }

    func invalidate() {
        session.invalidateAndCancel()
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

struct Project: Decodable, Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let sourcePath: String
    let sourceBytes: Int
    let created: Double
    let updated: Double

    enum CodingKeys: String, CodingKey {
        case id, name, created, updated
        case sourcePath = "source_path"
        case sourceBytes = "source_bytes"
    }
}

struct ProjectListResponse: Decodable, Sendable {
    let projects: [Project]
}

struct ProjectResponse: Decodable, Sendable {
    let project: Project
}

struct SettingsSnapshot: Decodable, Sendable {
    let version: String

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(String.self, forKey: .version) ?? ""
    }

    private enum CodingKeys: String, CodingKey {
        case version
    }
}

@MainActor
final class NativeAPIClient {
    private let baseURL: URL
    private let token: String
    private let session: any NativeAPITransport
    private let decoder = JSONDecoder()

    init(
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

    func invalidate() {
        session.invalidate()
    }

    func listProjects() async throws -> [Project] {
        let response: ProjectListResponse = try await get(path: "api/projects")
        return response.projects
    }

    func openProject(id: String) async throws -> Project {
        guard Self.isValidResourceID(id) else {
            throw NativeAPIError.invalidProjectID
        }
        let response: ProjectResponse = try await get(path: "api/projects/\(id)")
        return response.project
    }

    func settings() async throws -> SettingsSnapshot {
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
        guard let segments = Self.validatedPathSegments(path) else {
            throw NativeAPIError.invalidPath
        }
        let requestURL = segments.reduce(baseURL) { url, segment in
            url.appendingPathComponent(segment, isDirectory: false)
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
              let responseURL = httpResponse.url else {
            throw NativeAPIError.invalidResponse
        }
        guard Self.isTrustedResponseURL(responseURL, relativeTo: baseURL) else {
            throw NativeAPIError.externalResponse(responseURL)
        }
        return (data, httpResponse)
    }

    static func isValidResourceID(_ id: String) -> Bool {
        !id.isEmpty && id.unicodeScalars.allSatisfy { scalar in
            switch scalar.value {
            case 0x30...0x39, 0x41...0x5A, 0x61...0x7A, 0x5F, 0x2D:
                return true
            default:
                return false
            }
        }
    }

    private static func validatedPathSegments(_ path: String) -> [String]? {
        guard !path.isEmpty, !path.hasPrefix("/"), !path.hasSuffix("/") else {
            return nil
        }
        let segments = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        for segment in segments {
            guard !segment.isEmpty,
                  segment != ".",
                  segment != "..",
                  segment.unicodeScalars.allSatisfy({ scalar in
                      switch scalar.value {
                      case 0x21...0x7E:
                          return scalar != "%" && scalar != "?" && scalar != "#" && scalar != "\\"
                      default:
                          return false
                      }
                  }) else {
                return nil
            }
        }
        return segments
    }

    private static func loopbackComponents(for url: URL) -> URLComponents? {
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              components.scheme?.lowercased() == "http",
              components.host?.lowercased() == "127.0.0.1",
              components.port != nil,
              components.user == nil,
              components.password == nil else {
            return nil
        }
        return components
    }

    private static func isTrustedBaseURL(_ url: URL) -> Bool {
        guard let components = loopbackComponents(for: url) else { return false }
        return (components.path.isEmpty || components.path == "/")
            && components.query == nil
            && components.fragment == nil
    }

    private static func isTrustedResponseURL(_ url: URL, relativeTo baseURL: URL) -> Bool {
        guard let components = loopbackComponents(for: url),
              let baseComponents = loopbackComponents(for: baseURL),
              components.port == baseComponents.port else {
            return false
        }
        return components.query == nil && components.fragment == nil
    }
}
