import AppKit
import SwiftUI

private enum NativeDestination: Hashable {
    case welcome
    case project
}

struct NativeShellView: View {
    @EnvironmentObject private var model: AppModel
    let onShowLegacy: () -> Void
    @State private var selection: NativeDestination = .welcome

    var body: some View {
        NavigationSplitView {
            NativeSidebar(selection: $selection)
        } detail: {
            switch selection {
            case .welcome:
                NativeWelcomeView {
                    selection = .project
                }
            case .project:
                if let project = model.selectedProject {
                    NativeProjectView(project: project)
                } else {
                    NativeWelcomeView {
                        selection = .project
                    }
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(id: "native-main") {
            ToolbarItem(id: "refresh", placement: .navigation) {
                Button {
                    model.refreshProjects()
                } label: {
                    Label("Refresh Projects", systemImage: "arrow.clockwise")
                }
                .keyboardShortcut("r", modifiers: .command)
                .help("Refresh projects")
                .disabled(model.isLoadingProjects)
            }
            ToolbarItem(id: "title", placement: .principal) {
                Text(model.selectedProject?.name ?? "Welcome")
                    .font(.headline)
                    .lineLimit(1)
                    .accessibilityIdentifier("native.toolbar.title")
            }
            ToolbarItem(id: "settings", placement: .primaryAction) {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
                .accessibilityIdentifier("native.settings")
                .help("Settings")
            }
            ToolbarItem(id: "legacy", placement: .secondaryAction) {
                Button {
                    onShowLegacy()
                } label: {
                    Label("Legacy Interface", systemImage: "rectangle.on.rectangle")
                }
                .accessibilityIdentifier("native.legacy")
                .help("Open legacy interface")
            }
        }
        .toolbarRole(.editor)
        .onChange(of: model.selectedProject?.id) { _, projectID in
            selection = projectID == nil ? .welcome : .project
        }
        .accessibilityIdentifier("native.window")
    }

    private struct NativeSidebar: View {
        @EnvironmentObject private var model: AppModel
        @Binding var selection: NativeDestination

        var body: some View {
            List(selection: $selection) {
                Section("Workspace") {
                    Label("Welcome", systemImage: "house")
                        .tag(NativeDestination.welcome)
                        .accessibilityIdentifier("native.welcome")

                    if let project = model.selectedProject {
                        Label(project.name, systemImage: "film")
                            .tag(NativeDestination.project)
                            .accessibilityIdentifier("native.project-navigation")
                    }
                }

                Section("Editroom") {
                    Label("Check", systemImage: "checkmark.circle")
                    Label("Edit", systemImage: "slider.horizontal.3")
                    Label("Clean", systemImage: "wand.and.stars")
                    Label("Preview", systemImage: "play.rectangle")
                    Label("Render", systemImage: "square.and.arrow.down")
                }
                .foregroundStyle(.secondary)
            }
            .listStyle(.sidebar)
            .navigationTitle("DuckSuite")
            .navigationSplitViewColumnWidth(min: 190, ideal: 230, max: 300)
            .accessibilityIdentifier("native.sidebar")
        }
    }
}

private struct NativeWelcomeView: View {
    @EnvironmentObject private var model: AppModel
    let onProjectOpened: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DuckDesign.spacingLarge) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                    Text("Welcome to DuckSuite")
                        .font(.largeTitle.weight(.semibold))
                    Text("Open a local project to continue.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("Native mode")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.quaternary, in: Capsule())
                    .accessibilityIdentifier("native.mode-marker")
            }

            HStack(spacing: DuckDesign.spacingMedium) {
                Button {
                    Task { await model.importVideo() }
                } label: {
                    Label("Import Video", systemImage: "plus")
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("o", modifiers: .command)
                .accessibilityIdentifier("native.import")

                Button {
                    model.refreshProjects()
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .disabled(model.isLoadingProjects)
            }

            if let notice = model.notice, !notice.isEmpty {
                Label(notice, systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .font(.callout)
                    .accessibilityIdentifier("native.notice")
            }

            VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                Text("Projects")
                    .font(.title2.weight(.semibold))
                if model.isLoadingProjects && model.projects.isEmpty {
                    ProgressView("Loading projects")
                        .controlSize(.small)
                        .padding(.vertical, DuckDesign.spacingMedium)
                } else if model.projects.isEmpty {
                    ContentUnavailableView(
                        "No projects yet",
                        systemImage: "film.stack",
                        description: Text("Import a local video to create your first project.")
                    )
                    .frame(maxWidth: .infinity, minHeight: 180)
                } else {
                    List {
                        ForEach(model.projects) { project in
                            NativeProjectRow(project: project) {
                                Task {
                                    await model.openProject(project)
                                    if model.selectedProject?.id == project.id {
                                        onProjectOpened()
                                    }
                                }
                            }
                        }
                    }
                    .listStyle(.inset)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .accessibilityIdentifier("native.projects")
        }
        .padding(DuckDesign.spacingLarge)
        .frame(maxWidth: 900, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("native.welcome")
    }
}

private struct NativeProjectRow: View {
    let project: Project
    let open: () -> Void

    var body: some View {
        HStack(spacing: DuckDesign.spacingMedium) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text(project.sourcePath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(project.sourceBytes), countStyle: .file))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("native.project-row.\(project.id)")

            Button("Open", action: open)
                .buttonStyle(.bordered)
                .accessibilityIdentifier("native.open-project.\(project.id)")
        }
        .padding(.vertical, 4)
        .accessibilityIdentifier("native.project.\(project.id)")
    }
}

private struct NativeProjectView: View {
    let project: Project

    var body: some View {
        VStack(alignment: .leading, spacing: DuckDesign.spacingLarge) {
            Label("Native project shell", systemImage: "film")
                .font(.title2.weight(.semibold))
            VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                LabeledContent("Project", value: project.name)
                LabeledContent("Project ID", value: project.id)
                LabeledContent("Source", value: project.sourcePath)
                LabeledContent(
                    "Source size",
                    value: ByteCountFormatter.string(fromByteCount: Int64(project.sourceBytes), countStyle: .file)
                )
            }
            .textSelection(.enabled)
            Divider()
            Text("Check, Edit, Clean, Preview, and Render arrive in later native screens.")
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(DuckDesign.spacingLarge)
        .frame(maxWidth: 900, maxHeight: .infinity, alignment: .topLeading)
        .navigationTitle(project.name)
        .accessibilityIdentifier("native.project-detail")
    }
}

struct NativeSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Interface") {
                LabeledContent("Mode", value: model.launchConfiguration.usesNativeUI ? "Native shell" : "Legacy web UI")
                LabeledContent("Platform", value: "macOS 26 or later")
            }

            Section("Local core") {
                LabeledContent("Endpoint", value: model.endpointDescription)
                LabeledContent("Data folder", value: model.dataRootPath ?? "Not started")
                if let version = model.settings?.version, !version.isEmpty {
                    LabeledContent("Core version", value: version)
                }
                Button {
                    Task { await model.loadSettings() }
                } label: {
                    Label("Refresh status", systemImage: "arrow.clockwise")
                }
            }

            Section {
                Label("DuckSuite keeps project data and processing on this Mac.", systemImage: "lock.shield")
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 470, height: 330)
        .padding(.vertical, DuckDesign.spacingSmall)
        .accessibilityIdentifier("native.settings")
    }
}

private enum DuckDesign {
    static let spacingSmall: CGFloat = 8
    static let spacingMedium: CGFloat = 12
    static let spacingLarge: CGFloat = 20
}
