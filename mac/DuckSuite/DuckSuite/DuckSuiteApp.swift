import AppKit
import SwiftUI

@MainActor
final class DuckSuiteAppDelegate: NSObject, NSApplicationDelegate {
    private let launchConfiguration = AppLaunchConfiguration.current

    func applicationDidFinishLaunching(_ notification: Notification) {
        if launchConfiguration.usesNativeUI {
            DispatchQueue.main.async {
                self.keepWindowsOnScreen(NSApp)
            }
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                self.keepWindowsOnScreen(NSApp)
            }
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
            if launchConfiguration.usesNativeUI {
                // Reverse the scene's hidden-title-bar style (see body):
                // SwiftUI cannot switch windowStyle at runtime, so the
                // native chrome is applied here through AppKit.
                window.styleMask.remove(.fullSizeContentView)
                window.toolbarStyle = .unified
                window.identifier = NSUserInterfaceItemIdentifier("native.window")
                window.setAccessibilityIdentifier("native.window")
                window.title = "DuckSuite"
                window.titleVisibility = .visible
                window.titlebarAppearsTransparent = false
                window.titlebarSeparatorStyle = .automatic
                window.isMovableByWindowBackground = false
                if let requestedSize = launchConfiguration.windowSize {
                    window.setContentSize(requestedSize)
                    var requestedFrame = window.frame
                    requestedFrame.origin.x = visible.midX - requestedFrame.width / 2
                    requestedFrame.origin.y = visible.midY - requestedFrame.height / 2
                    window.setFrame(requestedFrame, display: true)
                }
            } else {
                // Legacy chrome, verbatim from the base commit. SwiftUI
                // cannot retitle an existing window, so the hidden title
                // bar is also declared on the scene (.windowStyle below);
                // AppKit applies the rest here per window.
                window.styleMask.insert(.fullSizeContentView)
                window.titlebarAppearsTransparent = true
                window.titleVisibility = .hidden
                window.titlebarSeparatorStyle = .none
                window.backgroundColor = NSColor(calibratedRed: 0.965, green: 0.941, blue: 0.91, alpha: 1)
                window.isMovableByWindowBackground = true
            }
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
struct DuckSuiteApp: App {
    @NSApplicationDelegateAdaptor(DuckSuiteAppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()

    // SceneBuilder in this SDK has no conditional scenes: a multi-scene
    // if/else and a conditional Settings scene both fail to compile
    // (probed with swiftc -c). So there is one scene graph:
    // - windowStyle is the legacy hidden title bar for everyone; the
    //   native chrome (full-size off, unified toolbar, visible opaque
    //   title) is set through AppKit in keepWindowsOnScreen.
    // - CommandsBuilder does support if/else, so the menu is exact per mode.
    // - The Settings scene must exist for the native SettingsLink to work;
    //   legacy mode removes its menu item, so it stays unreachable there.
    // - Frame minimum switches on the launch flag, fixed per process.
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .frame(
                    minWidth: model.launchConfiguration.usesNativeUI ? 800 : 1280,
                    minHeight: model.launchConfiguration.usesNativeUI ? 560 : 800
                )
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1440, height: 900)
        .commands {
            // Both modes keep one window: closing any window stops the core.
            CommandGroup(replacing: .newItem) {
                Button("New Project") {}
                    .keyboardShortcut("n", modifiers: .command)
                    .disabled(true)
            }
            if model.launchConfiguration.usesNativeUI {
                CommandGroup(after: .toolbar) {
                    Button("Refresh Projects") {
                        model.refreshProjects()
                    }
                    .keyboardShortcut("r", modifiers: .command)
                    Button("Show Welcome") {
                        model.showWelcome()
                    }
                    .keyboardShortcut("1", modifiers: [.command, .control])
                }
            } else {
                // The base app has no Settings menu item.
                CommandGroup(replacing: .appSettings) {}
            }
        }
        Settings {
            if model.launchConfiguration.usesNativeUI {
                NativeSettingsView(model: model)
            } else {
                EmptyView()
            }
        }
    }
}
