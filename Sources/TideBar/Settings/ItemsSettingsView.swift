import AppKit
import SwiftUI
import TideBarCore

struct ItemsSettingsView: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    @State private var showResetConfirmation = false
    @State private var isShowingApplicationPicker = false
    @State private var isShowingWidgetPicker = false
    @State private var pendingWidgetRemoval: PinnedItemInfo?

    var body: some View {
        Form {
            Section {
                if model.pinnedItems.isEmpty {
                    Text(l10n.string("items.empty", table: .settings))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.vertical, 24)
                } else {
                    List {
                        ForEach(model.pinnedItems) { item in
                            SettingsItemRow(item: item) {
                                handleRemoval(item)
                            }
                        }
                        .onMove { offsets, destination in
                            model.movePinnedItems(from: offsets, to: destination)
                        }
                    }
                    .frame(minHeight: 220, maxHeight: 340)
                }

                HStack(spacing: 8) {
                    Button(l10n.string("items.addApps", table: .settings)) {
                        isShowingApplicationPicker = true
                    }
                    Button(l10n.string("items.addResources", table: .settings),
                           action: model.addPinnedResources)
                    Button(l10n.string("items.addWidget", table: .settings)) {
                        isShowingWidgetPicker = true
                    }
                    Spacer()
                    Button(l10n.string("items.reset", table: .settings)) {
                        showResetConfirmation = true
                    }
                }
            } header: {
                Text(l10n.string("items.section.header", table: .settings))
            } footer: {
                Text(l10n.string("items.section.footer", table: .settings))
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isShowingApplicationPicker) {
            ApplicationPickerSheet(model: model)
        }
        .sheet(isPresented: $isShowingWidgetPicker) {
            WidgetPickerSheet(model: model)
        }
        .confirmationDialog(l10n.string("items.resetConfirmTitle", table: .settings),
                            isPresented: $showResetConfirmation) {
            Button(l10n.string("items.reset", table: .settings), role: .destructive, action: model.restoreDefaultPinned)
            Button(l10n.string("action.cancel", table: .settings), role: .cancel) {}
        } message: {
            Text(l10n.string("items.resetConfirmMessage", table: .settings))
        }
        .confirmationDialog(
            l10n.string("widgets.removeConfirmTitle", table: .settings),
            isPresented: Binding(
                get: { pendingWidgetRemoval != nil },
                set: { if !$0 { pendingWidgetRemoval = nil } }
            )
        ) {
            if let widget = pendingWidgetRemoval {
                Button(l10n.string("widgets.removeConfirmAction", table: .settings), role: .destructive) {
                    model.removeItem(widget)
                    pendingWidgetRemoval = nil
                }
            }
            Button(l10n.string("action.cancel", table: .settings), role: .cancel) {
                pendingWidgetRemoval = nil
            }
        } message: {
            Text(l10n.string("widgets.removeConfirmMessage", table: .settings,
                             arguments: pendingWidgetRemoval?.name ?? ""))
        }
    }

    private func handleRemoval(_ item: PinnedItemInfo) {
        if item.record.kind == .widget {
            pendingWidgetRemoval = item
        } else {
            model.removeItem(item)
        }
    }
}

private struct SettingsItemRow: View {
    @Environment(\.l10n) private var l10n
    let item: PinnedItemInfo
    let onRemove: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "line.3.horizontal")
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)

            Image(nsImage: item.icon)
                .resizable()
                .frame(width: 26, height: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                if let subtitle = itemSubtitle {
                    Text(subtitle.text)
                        .font(.caption)
                        .foregroundStyle(subtitle.color)
                }
            }

            Spacer()

            if isHovered {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 18, height: 18)
                        .background(Circle().fill(.red))
                }
                .buttonStyle(.plain)
                .help(l10n.string("action.remove", table: .settings))
                .transition(.opacity)
            }
        }
        .padding(.vertical, 1)
        .onHover { hovering in
            withAnimation(.easeOut(duration: 0.12)) { isHovered = hovering }
        }
        .contextMenu {
            Button(l10n.string("action.remove", table: .settings), role: .destructive, action: onRemove)
        }
    }

    private var itemSubtitle: (text: String, color: Color)? {
        if !item.isInstalled {
            return (l10n.string("items.unavailable", table: .settings), .orange)
        }
        switch item.record.kind {
        case .application:
            return nil
        case .directory:
            return (l10n.string("items.kind.directory", table: .settings), .secondary)
        case .file:
            return (l10n.string("items.kind.file", table: .settings), .secondary)
        case .widget:
            let widgetType = WidgetReferences.payload(for: item.record.reference)?.type ?? .applicationLauncher
            let typeName = l10n.string("widgets.\(widgetType.rawValue)", table: .settings)
            return (l10n.string("items.kind.widget", table: .settings, arguments: typeName), .secondary)
        default:
            return nil
        }
    }
}

// MARK: - 小工具选择器

private struct WidgetPickerSheet: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(l10n.string("widgets.picker.title", table: .settings))
                .font(.title3.weight(.semibold))
            ForEach(WidgetType.allCases, id: \.self) { type in
                Button {
                    switch type {
                    case .applicationLauncher: model.addApplicationLauncherWidget()
                    case .taskTray: model.addTaskTrayWidget()
                    }
                    dismiss()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: type == .applicationLauncher ? "square.grid.2x2" : "tray.and.arrow.down.fill")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                            .frame(width: 36, height: 36)
                            .background(Color.accentColor.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(l10n.string("widgets.\(type.rawValue)", table: .settings))
                            Text(l10n.string("widgets.\(type.rawValue).description", table: .settings))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Image(systemName: "plus.circle.fill")
                            .font(.system(size: 16))
                            .foregroundStyle(.tertiary)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .background(.quaternary.opacity(0.5),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }
                .buttonStyle(.plain)
            }
            Text(l10n.string("widgets.picker.footer", table: .settings))
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            HStack {
                Spacer()
                Button(l10n.string("action.cancel", table: .settings)) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 380, height: 280)
    }
}

// MARK: - 应用选择器

private struct InstalledApplicationInfo: Sendable {
    let bundleIdentifier: String
    let name: String
    let path: String
}

private struct PinnedApplication: Identifiable, Equatable {
    let bundleIdentifier: String
    let name: String
    let icon: NSImage
    let isInstalled: Bool
    let path: String

    var id: String {
        URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath().path
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.isInstalled == rhs.isInstalled
    }
}

private enum ApplicationScanner {
    static func scanInstalledApplications() -> [InstalledApplicationInfo] {
        let roots = ["/Applications", "/System/Applications",
                     NSString(string: "~/Applications").expandingTildeInPath]
        let fileManager = FileManager.default
        var urls: [URL] = []
        for root in roots {
            guard let entries = try? fileManager.contentsOfDirectory(atPath: root) else { continue }
            for entry in entries where entry.hasSuffix(".app") {
                urls.append(URL(fileURLWithPath: root).appendingPathComponent(entry))
            }
            for entry in entries {
                guard !entry.hasSuffix(".app") else { continue }
                let directory = URL(fileURLWithPath: root).appendingPathComponent(entry)
                var isDirectory: ObjCBool = false
                guard fileManager.fileExists(atPath: directory.path, isDirectory: &isDirectory),
                      isDirectory.boolValue,
                      let subEntries = try? fileManager.contentsOfDirectory(atPath: directory.path)
                else { continue }
                urls.append(contentsOf: subEntries
                    .filter { $0.hasSuffix(".app") }
                    .map { directory.appendingPathComponent($0) })
            }
        }

        var seenApplicationPaths = Set<String>()
        var infos: [InstalledApplicationInfo] = []
        for url in urls {
            guard let bundle = Bundle(url: url),
                  let bundleIdentifier = bundle.bundleIdentifier,
                  seenApplicationPaths.insert(url.standardizedFileURL.resolvingSymlinksInPath().path).inserted
            else { continue }
            let name = bundle.localizedInfoDictionary?["CFBundleDisplayName"] as? String
                ?? bundle.infoDictionary?["CFBundleName"] as? String
                ?? url.deletingPathExtension().lastPathComponent
            infos.append(InstalledApplicationInfo(bundleIdentifier: bundleIdentifier,
                                                  name: name,
                                                  path: url.path))
        }
        infos.sort { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return infos
    }
}

private struct ApplicationPickerSheet: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    @Environment(\.dismiss) private var dismiss
    @State private var installedApps: [PinnedApplication] = []
    @State private var isScanning = true
    @State private var searchText = ""
    @State private var selectedApplicationPaths: Set<String> = []

    private var filteredApps: [PinnedApplication] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        guard !keyword.isEmpty else { return installedApps }
        return installedApps.filter { $0.name.localizedCaseInsensitiveContains(keyword) }
    }

    private var pinnedApplicationPaths: Set<String> {
        Set(model.pinnedItems.compactMap {
            guard let locator = ItemReferences.applicationLocator($0.record.reference),
                  locator.bookmark != nil,
                  let url = ItemReferences.applicationURL($0.record.reference) else { return nil }
            return url.standardizedFileURL.resolvingSymlinksInPath().path
        })
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField(l10n.string("items.searchPlaceholder", table: .settings), text: $searchText)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(12)

            Divider()

            List(filteredApps) { app in
                ApplicationPickerRow(app: app,
                                     isPinned: pinnedApplicationPaths.contains(app.id),
                                     isSelected: selectedApplicationPaths.contains(app.id)) {
                    toggleSelection(app)
                }
            }
            .listStyle(.inset)
            .overlay {
                if isScanning {
                    ProgressView(l10n.string("items.scanning", table: .settings))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }

            Divider()

            HStack {
                Text(l10n.string("items.selectedCount", table: .settings, arguments: selectedApplicationPaths.count))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                Spacer()
                Button(l10n.string("action.cancel", table: .settings), action: { dismiss() })
                Button(l10n.string("items.addShort", table: .settings), action: confirmAdd)
                    .disabled(selectedApplicationPaths.isEmpty)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .frame(minWidth: 460, idealWidth: 460, minHeight: 420, idealHeight: 480)
        .task {
            guard installedApps.isEmpty else { return }
            let infos = await Task.detached(priority: .userInitiated) {
                ApplicationScanner.scanInstalledApplications()
            }.value
            installedApps = Self.pinnedApplications(from: infos)
            isScanning = false
        }
    }

    private static func pinnedApplications(from infos: [InstalledApplicationInfo]) -> [PinnedApplication] {
        let workspace = NSWorkspace.shared
        return infos.map { info in
            PinnedApplication(bundleIdentifier: info.bundleIdentifier,
                              name: info.name,
                              icon: workspace.icon(forFile: info.path),
                              isInstalled: true,
                              path: info.path)
        }
    }

    private func toggleSelection(_ app: PinnedApplication) {
        if !selectedApplicationPaths.insert(app.id).inserted {
            selectedApplicationPaths.remove(app.id)
        }
    }

    private func confirmAdd() {
        let paths = installedApps
            .filter { selectedApplicationPaths.contains($0.id) }
            .map(\.path)
        model.addPinnedApplicationPaths(paths)
        dismiss()
    }
}

private struct ApplicationPickerRow: View {
    @Environment(\.l10n) private var l10n
    let app: PinnedApplication
    let isPinned: Bool
    let isSelected: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 24, height: 24)
            Text(app.name)
                .foregroundStyle(isPinned ? .secondary : .primary)
            Spacer()
            if isPinned {
                Text(l10n.string("items.pinnedBadge", table: .settings))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isSelected ? Color.blue : Color.secondary.opacity(0.35))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if !isPinned { onToggle() }
        }
    }
}
