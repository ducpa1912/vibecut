import AppKit
import SwiftUI

@MainActor
final class DuckSuiteAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
            self.keepWindowsOnScreen(NSApp)
        }
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        keepWindowsOnScreen(sender)
        if !flag {
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
                sender.activate(ignoringOtherApps: true)
                return true
            }
        }
        return true
    }

    private func keepWindowsOnScreen(_ app: NSApplication) {
        guard let screen = NSScreen.screens.first ?? NSScreen.main else { return }
        let visible = screen.visibleFrame
        for window in app.windows where window.canBecomeMain {
            window.styleMask.insert(.fullSizeContentView)
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.titlebarSeparatorStyle = .none
            window.backgroundColor = NSColor(calibratedRed: 0.965, green: 0.941, blue: 0.91, alpha: 1)
            window.isMovableByWindowBackground = true
            var frame = window.frame
            let intersectsActiveScreen = visible.intersects(frame)
            if !intersectsActiveScreen || frame.width > visible.width || frame.height > visible.height {
                frame.size.width = min(frame.width, visible.width)
                frame.size.height = min(frame.height, visible.height)
                frame.origin.x = visible.midX - frame.width / 2
                frame.origin.y = visible.midY - frame.height / 2
            } else {
                frame.origin.x = min(max(frame.minX, visible.minX), visible.maxX - frame.width)
                frame.origin.y = min(max(frame.minY, visible.minY), visible.maxY - frame.height)
            }
            if frame != window.frame {
                window.setFrame(frame, display: true)
            }
        }
    }
}

@main
enum DuckSuiteApp {
    @MainActor
    static func main() {
        // SceneBuilder cannot conditionally include Settings, so select the App type up front.
        if AppLaunchConfiguration.current.usesNativeUI {
            NativeDuckSuiteApp.main()
        } else {
            LegacyDuckSuiteApp.main()
        }
    }
}

private struct LegacyDuckSuiteApp: App {
    @NSApplicationDelegateAdaptor(DuckSuiteAppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 1280, minHeight: 800)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1440, height: 900)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New Project") {}
                    .keyboardShortcut("n", modifiers: .command)
                    .disabled(true)
            }
        }
    }
}

private struct NativeDuckSuiteApp: App {
    @StateObject private var model = AppModel()
    private let requestedSize = AppLaunchConfiguration.current.windowSize

    var body: some Scene {
        Window("DuckSuite", id: "native.window") {
            ContentView()
                .environmentObject(model)
                .frame(minWidth: 800, minHeight: 560)
                .background(NativeWindowAccessibility())
        }
        .defaultLaunchBehavior(.presented)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: true))
        .windowResizability(.contentMinSize)
        .defaultSize(
            width: requestedSize?.width ?? 1440,
            height: requestedSize?.height ?? 900
        )
        .restorationBehavior(requestedSize == nil ? .automatic : .disabled)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Import Video…") {
                    Task { _ = await model.importVideo() }
                }
                .keyboardShortcut("o", modifiers: .command)
                .disabled(model.url == nil || model.isImporting || model.showingLegacyUI)
            }
            CommandGroup(after: .toolbar) {
                Button("Refresh Projects") {
                    model.refreshProjects()
                }
                .keyboardShortcut("r", modifiers: .command)
                .disabled(model.url == nil || model.isLoadingProjects || model.showingLegacyUI)

                Button("Show Welcome") {
                    model.showWelcome()
                }
                .keyboardShortcut("1", modifiers: [.command, .control])
                .disabled(model.url == nil)

                Button(model.showingLegacyUI ? "Return to Native Shell" : "Switch to Legacy Interface") {
                    if model.showingLegacyUI {
                        model.returnToNativeUI()
                    } else {
                        model.showLegacyUIForCurrentContext()
                    }
                }
                .keyboardShortcut("l", modifiers: [.command, .option])
                .disabled(model.url == nil)
            }
        }

        Settings {
            NativeSettingsView(model: model)
        }
    }
}

private struct NativeWindowAccessibility: NSViewRepresentable {
    func makeNSView(context: Context) -> WindowMarker {
        WindowMarker()
    }

    func updateNSView(_ nsView: WindowMarker, context: Context) {}

    final class WindowMarker: NSView {
        private var appliedRequestedSize = false

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            window.setAccessibilityIdentifier("native.window")
            guard !appliedRequestedSize, let size = AppLaunchConfiguration.current.windowSize else {
                return
            }
            appliedRequestedSize = true
            // SwiftUI clamps defaultSize to the launching display's usable area.
            // Only explicit capture sizes may move to a different display.
            DispatchQueue.main.async { [weak window] in
                guard let window, window.frame.size != size else { return }
                let screens = NSScreen.screens
                guard let screen = screens.first(where: {
                    $0.visibleFrame.width >= size.width && $0.visibleFrame.height >= size.height
                }) else { return }
                let bounds = screen.visibleFrame
                let origin = NSPoint(x: bounds.midX - size.width / 2,
                                     y: bounds.midY - size.height / 2)
                window.setFrame(NSRect(origin: origin, size: size), display: true)
            }
        }
    }
}
