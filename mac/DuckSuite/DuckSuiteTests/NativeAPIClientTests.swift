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
        let externalURL = URL(string: "http://example.com/")!
        let transport = StubTransport { _ in
            self.response(
                status: 200,
                json: "{\"projects\":[]}",
                url: externalURL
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
            XCTAssertEqual(error, .externalResponse(externalURL))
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
            let untrustedURL = URL(string: url)!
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
                        self.response(status: 200, json: "{}", url: untrustedURL)
                    }
                )

                do {
                    _ = try await client.data(path: path, method: method)
                    XCTFail("An untrusted response origin must be rejected")
                } catch let error as NativeAPIError {
                    XCTAssertEqual(error, .externalResponse(untrustedURL))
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

    func testDataRejectsPathTraversalAndMalformedPathsWithoutTransport() async throws {
        let transport = StubTransport { request in
            XCTFail("Malformed path \(request.url?.absoluteString ?? "") must not reach transport")
            return self.response(status: 500, json: "{}")
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )

        let badPaths = [
            "",
            "/api/projects",
            "api/projects/",
            "api//projects",
            ".",
            "..",
            "../secret",
            "api/../secret",
            "api/./projects",
            "api/%2e%2e/secret",
            "api/projects?q=1",
            "api/projects#frag",
            "api\\projects",
            "api/projects\n",
            "api/proj ects",
        ]

        for badPath in badPaths {
            do {
                _ = try await client.data(path: badPath)
                XCTFail("Malformed path '\(badPath)' must be rejected")
            } catch let error as NativeAPIError {
                XCTAssertEqual(error, .invalidPath, "Expected invalidPath for '\(badPath)'")
            }
        }
    }

    func testAppModelDeleteProjectRejectsInvalidProjectIDBeforeTransport() async throws {
        let transport = StubTransport { _ in
            XCTFail("Invalid project id must not reach transport")
            return self.response(status: 500, json: "{}")
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite"], environment: [:]),
            apiClient: client
        )
        let badProject = Project(
            id: "../escape",
            name: "Bad",
            sourcePath: "/scratch/bad.mp4",
            sourceBytes: 0,
            created: 1,
            updated: 1
        )

        await model.deleteProject(badProject)

        XCTAssertEqual(model.notice, "Delete failed: \(NativeAPIError.invalidProjectID.localizedDescription)")
    }

    func testAppModelImportVideoAppendRejectsInvalidProjectIDBeforeCopyOrTransport() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("ducksuite-unit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let sourceFile = tempRoot.appendingPathComponent("clip.mp4")
        try Data("stub".utf8).write(to: sourceFile)
        let dataRoot = tempRoot.appendingPathComponent("data", isDirectory: true)
        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)

        let transport = StubTransport { _ in
            XCTFail("Invalid append project id must not reach transport")
            return self.response(status: 500, json: "{}")
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite"], environment: [:]),
            apiClient: client,
            dataRoot: dataRoot
        )

        let imported = await model.importVideo(at: sourceFile, mode: "scenes", projectID: "../escape")

        XCTAssertFalse(imported)
        XCTAssertFalse(
            FileManager.default.fileExists(atPath: dataRoot.appendingPathComponent("imports").path),
            "Import must reject invalid projectID before copying media into dataRoot"
        )
        XCTAssertEqual(model.notice, "Import failed: \(NativeAPIError.invalidProjectID.localizedDescription)")
    }

    func testAppModelImportVideoRejectsInvalidJobIDFromAppendResponse() async throws {
        let tempRoot = FileManager.default.temporaryDirectory
            .appendingPathComponent("ducksuite-unit-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempRoot, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let sourceFile = tempRoot.appendingPathComponent("clip.mp4")
        try Data("stub".utf8).write(to: sourceFile)
        let dataRoot = tempRoot.appendingPathComponent("data", isDirectory: true)
        try FileManager.default.createDirectory(at: dataRoot, withIntermediateDirectories: true)

        var requests = 0
        let transport = StubTransport { request in
            requests += 1
            XCTAssertEqual(request.url?.path, "/api/projects/prj_valid/append/job")
            return self.response(
                status: 202,
                json: "{\"job\":{\"id\":\"../bad-job\"}}",
                url: request.url!
            )
        }
        let client = try NativeAPIClient(
            baseURL: URL(string: "http://127.0.0.1:8832/")!,
            token: "test-token",
            session: transport
        )
        let model = AppModel(
            configuration: AppLaunchConfiguration(arguments: ["DuckSuite"], environment: [:]),
            apiClient: client,
            dataRoot: dataRoot
        )

        let imported = await model.importVideo(at: sourceFile, mode: "scenes", projectID: "prj_valid")

        XCTAssertFalse(imported)
        XCTAssertEqual(requests, 1, "Invalid jobID must fail before polling the append job endpoint")
        let importEntries = (try? FileManager.default.contentsOfDirectory(
            atPath: dataRoot.appendingPathComponent("imports").path
        )) ?? []
        XCTAssertTrue(importEntries.isEmpty, "Failed append must clean up the copied import directory")
        XCTAssertEqual(model.notice, "Import failed: The local core returned an invalid response.")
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

    func testEmptyTestDataRootEnvironmentThrowsMissingTestDataRoot() {
        for emptyValue in ["", "   "] {
            let configuration = AppLaunchConfiguration(
                arguments: ["DuckSuite", "--native-ui"],
                environment: [
                    "DUCK_N1_TEST_INSTANCE": "1",
                    "DUCK_N1_TEST_DATA_ROOT": emptyValue,
                ]
            )

            XCTAssertNil(configuration.dataRootOverride)
            XCTAssertThrowsError(
                try configuration.dataRoot(default: URL(fileURLWithPath: "/tmp/ducksuite-default"))
            ) { error in
                XCTAssertEqual(error as? LaunchConfigurationError, .missingTestDataRoot)
            }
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
        let nativeLast = AppLaunchConfiguration(
            arguments: [
                "DuckSuite",
                "--data-root",
                "/scratch/n1",
                "--window-size",
                "1024x700",
                "--native-ui",
            ],
            environment: ["DUCK_N1_TEST_INSTANCE": "1"]
        )
        let nativeFirst = AppLaunchConfiguration(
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

        for configuration in [nativeLast, nativeFirst] {
            XCTAssertTrue(configuration.usesNativeUI)
            XCTAssertEqual(configuration.dataRootOverride?.path, "/scratch/n1")
            XCTAssertEqual(configuration.windowSize, CGSize(width: 1024, height: 700))
        }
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
