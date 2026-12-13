import CoreGraphics
import Foundation

struct AppLaunchConfiguration: Sendable, Equatable {
    let usesNativeUI: Bool
    let isTestInstance: Bool
    let dataRootOverride: URL?
    let windowSize: CGSize?

    init(
        arguments: [String] = ProcessInfo.processInfo.arguments,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        let hasNativeFlag = arguments.contains("--native-ui")
        let hasLegacyFlag = arguments.contains("--legacy-ui")
        let testInstance = Self.isEnabled(environment["DUCK_N1_TEST_INSTANCE"])
        usesNativeUI = (hasNativeFlag || testInstance) && !hasLegacyFlag
        isTestInstance = testInstance
        let envDataRoot = environment["DUCK_N1_TEST_DATA_ROOT"].flatMap { value -> URL? in
            guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return nil
            }
            return URL(fileURLWithPath: value).standardizedFileURL
        }
        dataRootOverride = Self.value(
            after: ["--data-root", "--duck-data-root"],
            in: arguments
        ).map { URL(fileURLWithPath: $0).standardizedFileURL } ?? envDataRoot
        let sizeValue = Self.value(after: ["--window-size", "--duck-window-size"], in: arguments)
            ?? environment["DUCK_N1_WINDOW_SIZE"]
        windowSize = Self.parseSize(sizeValue)
    }

    static var current: AppLaunchConfiguration {
        AppLaunchConfiguration()
    }

    func dataRoot(default defaultRoot: URL) throws -> URL {
        if isTestInstance && dataRootOverride == nil {
            throw LaunchConfigurationError.missingTestDataRoot
        }
        let root = dataRootOverride ?? defaultRoot
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }

    private static func isEnabled(_ value: String?) -> Bool {
        guard let value else { return false }
        return ["1", "true", "yes"].contains(value.lowercased())
    }

    private static func value(after flags: [String], in arguments: [String]) -> String? {
        for index in arguments.indices {
            guard flags.contains(arguments[index]), arguments.indices.contains(index + 1) else {
                continue
            }
            let value = arguments[index + 1]
            guard !value.hasPrefix("--"), !value.isEmpty else { continue }
            return value
        }
        return nil
    }

    private static func parseSize(_ value: String?) -> CGSize? {
        guard let value else { return nil }
        let pieces = value.split(separator: "x", omittingEmptySubsequences: true)
        guard pieces.count == 2,
              let width = Double(pieces[0]),
              let height = Double(pieces[1]),
              width >= 600,
              height >= 400 else {
            return nil
        }
        return CGSize(width: width, height: height)
    }
}

enum LaunchConfigurationError: LocalizedError, Equatable {
    case missingTestDataRoot

    var errorDescription: String? {
        "DUCK_N1_TEST_INSTANCE requires DUCK_N1_TEST_DATA_ROOT or --data-root."
    }
}
