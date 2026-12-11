import XCTest
@testable import DuckSuite

@MainActor
final class NativeAPIClientTests: XCTestCase {
    func testListProjectsDecodesTypedModelsAndSendsBearerToken() async throws {
        let project = projectJSON(id: "prj_test", name: "Local fixture")
        let transport = StubTransport { request in
            XCTAssertEqual(request.url?.path, "/api/projects")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
            return self.response(
                status: 200,
                json: "{\"projects\":[\(project)]}",
                url: request.url!
            )
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        let projects = try await client.listProjects()

        XCTAssertEqual(projects.map(\.id), ["prj_test"])
        XCTAssertEqual(projects.first?.name, "Local fixture")
        XCTAssertEqual(projects.first?.sourcePath, "/scratch/source.mp4")
    }

    func testOpenProjectDecodesProjectEnvelope() async throws {
        let projectFixtureJSON = projectJSON(id: "prj_test", name: "Opened fixture")
        let transport = StubTransport { request in
            XCTAssertEqual(request.url?.path, "/api/projects/prj_test")
            return self.response(
                status: 200,
                json: "{\"project\":\(projectFixtureJSON),\"check\":{}}",
                url: request.url!
            )
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        let project = try await client.openProject(id: "prj_test")

        XCTAssertEqual(project.id, "prj_test")
        XCTAssertEqual(project.name, "Opened fixture")
    }

    func testClientRejectsNonLoopbackBaseURLBeforeRequest() {
        XCTAssertThrowsError(
            try NativeAPIClient(
                baseURL: URL(string: "https://example.com/")!,
                token: "test-token",
                session: StubTransport { _ in
                    XCTFail("A non-loopback URL must not reach transport")
                    return self.response(status: 500, json: "{}")
                }
            )
        )
    }

    func testClientRejectsExternalResponseURL() async throws {
        let transport = StubTransport { _ in
            self.response(
                status: 200,
                json: "{\"projects\":[]}",
                url: URL(string: "http://example.com/")!
            )
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        do {
            _ = try await client.listProjects()
            XCTFail("An external response URL must be rejected")
        } catch let error as NativeAPIError {
            XCTAssertEqual(error, .invalidResponse)
        }
    }

    func testBearerRequestsPreserveEndpointMethodsBodiesAndTimeouts() async throws {
        for (path, method, status) in [
            ("api/projects", "POST", 201),
            ("api/projects/prj_test/append/job", "POST", 202),
            ("api/projects/prj_test/append/job/job_test", "GET", 200),
            ("api/projects/prj_test", "DELETE", 204),
        ] {
            let body = method == "POST" ? Data("{\"source_path\":\"/scratch/source.mp4\"}".utf8) : nil
            let transport = StubTransport { request in
                XCTAssertEqual(request.url?.path, "/\(path)")
                XCTAssertEqual(request.httpMethod, method)
                XCTAssertEqual(request.httpBody, body)
                XCTAssertEqual(request.timeoutInterval, 17)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-token")
                XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), body == nil ? nil : "application/json")
                return self.response(status: status, json: "{}", url: request.url!)
            }
            let client = try NativeAPIClient(
                baseURL: URL(string: "http://127.0.0.1:8832/")!,
                token: "test-token",
                session: transport
            )

            let (data, http) = try await client.data(path: path, method: method, body: body, timeout: 17)

            XCTAssertEqual(data, Data("{}".utf8))
            XCTAssertEqual(http.statusCode, status)
        }
    }

    func testBearerRequestsRejectExternalAndDifferentPortResponses() async throws {
        for url in ["http://example.com/api/projects", "http://127.0.0.1:8833/api/projects"] {
            for (path, method) in [
                ("api/projects", "POST"),
                ("api/projects/prj_test/append/job", "POST"),
                ("api/projects/prj_test/append/job/job_test", "GET"),
                ("api/projects/prj_test", "DELETE"),
            ] {
                let client = try NativeAPIClient(
                    baseURL: URL(string: "http://127.0.0.1:8832/")!,
                    token: "test-token",
                    session: StubTransport { _ in
                        self.response(status: 200, json: "{}", url: URL(string: url)!)
                    }
                )

                do {
                    _ = try await client.data(path: path, method: method)
                    XCTFail("An untrusted response origin must be rejected")
                } catch let error as NativeAPIError {
                    XCTAssertEqual(error, .invalidResponse)
                }
            }
        }
    }

    func testClientMapsUnauthorizedResponse() async throws {
        let transport = StubTransport { request in
            self.response(status: 401, json: "{\"detail\":\"bad token\"}", url: request.url!)
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        do {
            _ = try await client.listProjects()
            XCTFail("A 401 response must be surfaced as unauthorized")
        } catch let error as NativeAPIError {
            XCTAssertEqual(error, .unauthorized)
        }
    }

    func testClientRejectsPathTraversalProjectIDWithoutTransport() async throws {
        let transport = StubTransport { _ in
            XCTFail("An invalid project id must not reach transport")
            return self.response(status: 500, json: "{}")
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        do {
            _ = try await client.openProject(id: "../other-project")
            XCTFail("A path traversal project id must be rejected")
        } catch let error as NativeAPIError {
            XCTAssertEqual(error, .invalidProjectID)
        }
    }

    func testTestInstanceRequiresAnExplicitDataRoot() throws {
        let configuration = AppLaunchConfiguration(
            arguments: ["DuckSuite", "--native-ui"],
            environment: ["DUCK_N1_TEST_INSTANCE": "1"]
        )

        XCTAssertThrowsError(
            try configuration.dataRoot(default: URL(fileURLWithPath: "/tmp/ducksuite-default"))
        ) { error in
            XCTAssertEqual(error as? LaunchConfigurationError, .missingTestDataRoot)
        }
    }

    func testLegacyFlagWinsOverNativeFlag() {
        let configuration = AppLaunchConfiguration(
            arguments: ["DuckSuite", "--native-ui", "--legacy-ui"],
            environment: [:]
        )

        XCTAssertFalse(configuration.usesNativeUI)
    }

    func testNativeLaunchReadsIsolatedRootAndWindowSize() throws {
        let configuration = AppLaunchConfiguration(
            arguments: [
                "DuckSuite",
                "--native-ui",
                "--data-root",
                "/scratch/n1",
                "--window-size",
                "1024x700",
            ],
            environment: ["DUCK_N1_TEST_INSTANCE": "1"]
        )

        XCTAssertTrue(configuration.usesNativeUI)
        XCTAssertEqual(configuration.dataRootOverride?.path, "/scratch/n1")
        XCTAssertEqual(configuration.windowSize, CGSize(width: 1024, height: 700))
    }

    private func response(
        status: Int,
        json: String,
        url: URL = URL(string: "http://127.0.0.1:8832/")!
    ) -> (HTTPURLResponse, Data) {
        (
            HTTPURLResponse(
                url: url,
                statusCode: status,
                httpVersion: nil,
                headerFields: ["Content-Type": "application/json"]
            )!,
            Data(json.utf8)
        )
    }

    private func projectJSON(id: String, name: String) -> String {
        "{\"id\":\"\(id)\",\"name\":\"\(name)\",\"source_path\":\"/scratch/source.mp4\",\"source_bytes\":12,\"created\":1,\"updated\":2}"
    }
}

private final class StubTransport: NativeAPITransport {
    // @MainActor handler: test closures capture the @MainActor test case
    // (asserts + response helpers), which a @Sendable closure cannot do.
    // A @MainActor function type is itself Sendable, so this class can
    // satisfy NativeAPITransport: Sendable.
    private let handler: @MainActor (URLRequest) -> (HTTPURLResponse, Data)

    init(handler: @escaping @MainActor (URLRequest) -> (HTTPURLResponse, Data)) {
        self.handler = handler
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let (response, data) = await handler(request)
        return (data, response)
    }
}
