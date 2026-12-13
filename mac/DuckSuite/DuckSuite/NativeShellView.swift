import SwiftUI

private enum NativeDestination: Hashable {
    case welcome
    case project
}

struct NativeShellView: View {
    @EnvironmentObject private var model: AppModel
    @State private var selection: NativeDestination = .welcome

    private var detailTitle: String {
        if selection == .project, let project = model.selectedProject {
            return project.name
        }
        return "DuckSuite"
    }

    var body: some View {
        NavigationSplitView {
            NativeSidebar(selection: $selection)
        } detail: {
            detailView
                .navigationTitle(detailTitle)
        }
        .navigationSplitViewStyle(.balanced)
        .toolbar(id: "native-shell") {
            ToolbarItem(id: "refresh", placement: .primaryAction) {
                Button {
                    model.refreshProjects()
                } label: {
                    Label("Refresh Projects", systemImage: "arrow.clockwise")
                }
                .help("Refresh projects (⌘R)")
                .disabled(model.isLoadingProjects)
            }
            ToolbarItem(id: "legacy", placement: .primaryAction) {
                Button {
                    model.showLegacyUI()
                } label: {
                    // HStack prevents NSToolbarItem from collapsing a top-level Label to icon-only.
                    HStack(spacing: 0) {
                        Label("Legacy Interface", systemImage: "rectangle.on.rectangle")
                            .labelStyle(.titleAndIcon)
                            .lineLimit(1)
                    }
                }
                .accessibilityIdentifier("native.legacy")
                .help("Switch to the legacy web editor")
            }
            ToolbarItem(id: "settings", placement: .primaryAction) {
                SettingsLink {
                    Label("Settings", systemImage: "gearshape")
                }
                .accessibilityIdentifier("native.settings")
                .help("Settings (⌘,)")
            }
        }
        .onChange(of: model.selectedProject?.id, initial: true) { _, projectID in
            selection = projectID == nil ? .welcome : .project
        }
    }

    @ViewBuilder
    private var detailView: some View {
        if selection == .project, let project = model.selectedProject {
            NativeProjectView(project: project)
        } else {
            NativeWelcomeView()
        }
    }

    private struct NativeSidebar: View {
        @EnvironmentObject private var model: AppModel
        @Binding var selection: NativeDestination

        private static let upcomingStages: [(title: String, symbol: String)] = [
            ("Check", "checkmark.circle"),
            ("Edit", "slider.horizontal.3"),
            ("Clean", "wand.and.stars"),
            ("Preview", "play.rectangle"),
            ("Render", "square.and.arrow.down"),
        ]

        var body: some View {
            List(selection: $selection) {
                Section("Workspace") {
                    Label("Welcome", systemImage: "house")
                        .tag(NativeDestination.welcome)
                        .accessibilityIdentifier("native.welcome-navigation")

                    if let project = model.selectedProject {
                        Label(project.name, systemImage: "film")
                            .help(project.name)
                            .tag(NativeDestination.project)
                            .accessibilityIdentifier("native.project-navigation")
                    }
                }

                Section("Coming Soon") {
                    ForEach(Self.upcomingStages, id: \.title) { stage in
                        Label(stage.title, systemImage: stage.symbol)
                            .disabled(true)
                            .help("Available in Legacy Interface while native screens are built.")
                    }
                }
            }
            .listStyle(.sidebar)
            .navigationSplitViewColumnWidth(min: 190, ideal: 230, max: 300)
            .accessibilityIdentifier("native.sidebar")
        }
    }
}

private struct NativeWelcomeView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        VStack(alignment: .leading, spacing: DuckDesign.spacingLarge) {
            HStack(alignment: .firstTextBaseline, spacing: DuckDesign.spacingMedium) {
                VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                    Text("Welcome to DuckSuite")
                        .accessibilityIdentifier("native.welcome")
                        .font(.largeTitle.weight(.semibold))
                    Text("Open a local project to continue.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: DuckDesign.spacingMedium)
                Text("Native mode")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(contrast == .increased ? .primary : .secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(.quaternary, in: Capsule())
                    .overlay(
                        Capsule()
                            .strokeBorder(
                                contrast == .increased ? Color.primary.opacity(0.45) : Color.clear,
                                lineWidth: 1
                            )
                    )
                    .accessibilityIdentifier("native.mode-marker")
            }

            Button {
                Task { _ = await model.importVideo() }
            } label: {
                Label("Import Video", systemImage: "plus")
            }
            .buttonStyle(.borderedProminent)
            .disabled(model.isImporting)
            .accessibilityIdentifier("native.import")

            if let notice = model.notice, !notice.isEmpty {
                Label(notice, systemImage: "info.circle")
                    .foregroundStyle(.secondary)
                    .font(.callout)
                    .accessibilityIdentifier("native.notice")
            }

            VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                Text("Projects")
                    .accessibilityIdentifier("native.projects")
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
                            NativeProjectRow(
                                project: project,
                                isDisabled: model.isOpeningProject
                            ) {
                                Task { await model.openProject(project) }
                            }
                        }
                    }
                    .listStyle(.inset)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: 900, maxHeight: .infinity, alignment: .topLeading)
        .padding(DuckDesign.spacingLarge)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

private struct NativeProjectRow: View {
    let project: Project
    let isDisabled: Bool
    let open: () -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: DuckDesign.spacingMedium) {
            Button(action: open) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(project.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(project.sourcePath)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Text(ByteCountFormatter.string(fromByteCount: Int64(project.sourceBytes), countStyle: .file))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isDisabled)
            .accessibilityIdentifier("native.project-row.\(project.id)")

            Button("Open", action: open)
                .buttonStyle(.bordered)
                .disabled(isDisabled)
                .accessibilityIdentifier("native.open-project.\(project.id)")
        }
        .padding(.vertical, 4)
        .padding(.horizontal, 6)
        .background(
            isHovered && !isDisabled ? Color.primary.opacity(0.05) : Color.clear,
            in: RoundedRectangle(cornerRadius: 6)
        )
        .onHover { isHovered = $0 }
    }
}

private struct NativeProjectView: View {
    @EnvironmentObject private var model: AppModel
    let project: Project

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DuckDesign.spacingLarge) {
                Text(project.name)
                    .font(.title2.weight(.semibold))
                    .accessibilityIdentifier("native.project-detail")

                GroupBox {
                    VStack(alignment: .leading, spacing: DuckDesign.spacingSmall) {
                        metadataRow("Project ID") {
                            Text(project.id)
                                .font(.system(.body, design: .monospaced))
                                .textSelection(.enabled)
                        }
                        metadataRow("Source") {
                            Text(project.sourcePath)
                                .textSelection(.enabled)
                        }
                        metadataRow("Source size") {
                            Text(ByteCountFormatter.string(fromByteCount: Int64(project.sourceBytes), countStyle: .file))
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(DuckDesign.spacingSmall)
                }

                VStack(alignment: .leading, spacing: DuckDesign.spacingMedium) {
                    Text("Check, Edit, Clean, Preview, and Render arrive in later native screens.")
                        .foregroundStyle(.secondary)

                    Button {
                        model.showLegacyUI()
                    } label: {
                        Label("Open in Legacy Interface", systemImage: "rectangle.on.rectangle")
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("native.project.open-legacy")
                }
            }
            .frame(maxWidth: 900, alignment: .topLeading)
            .padding(DuckDesign.spacingLarge)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
    }

    private func metadataRow<Value: View>(_ label: String, @ViewBuilder value: () -> Value) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: DuckDesign.spacingLarge) {
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 88, alignment: .trailing)
            value()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct NativeSettingsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Form {
            Section("Interface") {
                LabeledContent("Mode", value: model.showingLegacyUI ? "Legacy web editor" : "Native shell")
                LabeledContent("Platform", value: "macOS 26 or later")
            }

            Section("Local core") {
                LabeledContent("Endpoint") {
                    Text(model.endpointDescription)
                        .textSelection(.enabled)
                }
                LabeledContent("Data folder") {
                    Text(model.dataRootPath ?? "Not started")
                        .textSelection(.enabled)
                }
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
        .frame(width: 540)
        .frame(minHeight: 470)
        .accessibilityIdentifier("native.settings-window")
    }
}

private enum DuckDesign {
    static let spacingSmall: CGFloat = 8
    static let spacingMedium: CGFloat = 12
    static let spacingLarge: CGFloat = 20
}
