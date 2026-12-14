import AppKit
import KeyboardShortcuts
import ServiceManagement
import SwiftUI
import TideBarCore

enum SettingsTab: String, CaseIterable, Identifiable {
    case general
    case appearance
    case items
    case shortcuts

    var id: String { rawValue }
    var titleKey: String { "tab.\(rawValue)" }
}

struct PinnedItemInfo: Identifiable {
    let record: PinnedItemRecord
    let name: String
    let icon: NSImage
    let isInstalled: Bool
    var id: ItemID { record.id }
}

extension Notification.Name {
    /// 设置窗口可见期间的 AX 授权状态刷新节拍（PollScheduler 需求驱动）
    static let settingsPermissionTick = Notification.Name("TideBar.settingsPermissionTick")
}

/// 设置窗口单一状态真值：供顶部标题栏总控与各标签页共享。
@MainActor
final class SettingsModel: ObservableObject {
    enum LoginItemState: Equatable {
        case enabled
        case notRegistered
        case requiresApproval
    }

    enum PendingDockConfirmation: Equatable {
        case enable
        case restore
    }

    @Published var selectedTab: SettingsTab = .general
    @Published var pendingDockConfirmation: PendingDockConfirmation?

    @Published private(set) var dockState: DockController.State = .notEnabled
    @Published private(set) var isDockBusy = false
    @Published private(set) var accessibilityTrusted = false
    @Published private(set) var pinnedItems: [PinnedItemInfo] = []
    @Published private(set) var applicationTheme: ApplicationTheme = .system
    @Published private(set) var iconSize: IconSizePreset = .standard
    @Published private(set) var tidelineBrightness: TideLineBrightness = .automatic
    @Published private(set) var animation: AnimationPreset = .standard
    @Published private(set) var reducedMotion: ReducedMotionPreference = .automatic
    @Published private(set) var systemReduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    @Published private(set) var fullscreenBehavior: FullscreenBehavior = .clickToExpand
    @Published private(set) var switcherCommitDelay: Double = 0.9
    @Published private(set) var loginItemState: LoginItemState = .notRegistered

    private var observers: [NSObjectProtocol] = []
    private var workspaceObservers: [NSObjectProtocol] = []

    init() {
        refresh()

        let dockBridge = MainThreadBridge { [weak self] in self?.refreshDock() }
        observers.append(NotificationCenter.default.addObserver(
            forName: DockController.didChange, object: nil, queue: .main
        ) { _ in dockBridge() })

        let configBridge = MainThreadBridge { [weak self] in self?.refresh() }
        observers.append(NotificationCenter.default.addObserver(
            forName: AppConfiguration.didChange, object: nil, queue: .main
        ) { _ in configBridge() })
        observers.append(NotificationCenter.default.addObserver(
            forName: AppConfiguration.pinnedDidChange, object: nil, queue: .main
        ) { _ in configBridge() })
        observers.append(NotificationCenter.default.addObserver(
            forName: AppConfiguration.appearanceDidChange, object: nil, queue: .main
        ) { _ in configBridge() })
        observers.append(NotificationCenter.default.addObserver(
            forName: AppConfiguration.layoutDidChange, object: nil, queue: .main
        ) { _ in configBridge() })
        observers.append(NotificationCenter.default.addObserver(
            forName: AppConfiguration.behaviorDidChange, object: nil, queue: .main
        ) { _ in configBridge() })

        // AX 授权没有通知渠道：控制器在窗口可见期间驱动的权限刷新经通知送达
        let permissionBridge = MainThreadBridge { [weak self] in self?.refreshPermission() }
        observers.append(NotificationCenter.default.addObserver(
            forName: .settingsPermissionTick, object: nil, queue: .main
        ) { _ in permissionBridge() })

        // 系统减弱动态效果变化时同步 UI 联动状态
        let displayBridge = MainThreadBridge { [weak self] in self?.refreshSystemDisplayOptions() }
        workspaceObservers.append(NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil, queue: .main
        ) { _ in displayBridge() })
    }

    var isEffectivelyReducedMotion: Bool {
        reducedMotion.isEnabled(systemValue: systemReduceMotion)
    }

    var isTakeoverActiveOrDrifted: Bool {
        switch dockState {
        case .takeover, .drifted: return true
        case .notEnabled, .manualRecoveryRequired, .failed: return false
        }
    }

    var canToggleTakeover: Bool {
        guard RuntimeEnvironment.isProduction, !isDockBusy else { return false }
        switch dockState {
        case .takeover, .notEnabled, .drifted: return true
        case .manualRecoveryRequired, .failed: return false
        }
    }

    func refresh() {
        refreshDock()
        refreshPermission()
        refreshPinnedItems()
        refreshSystemDisplayOptions()
        let configuration = AppConfiguration.shared
        applicationTheme = configuration.appearance
        iconSize = configuration.iconSize
        tidelineBrightness = configuration.tidelineBrightness
        animation = configuration.animation
        reducedMotion = configuration.reducedMotion
        fullscreenBehavior = configuration.fullscreenBehavior
        switcherCommitDelay = configuration.switcherCommitDelay
        refreshLoginItem()
    }

    func refreshDock() {
        dockState = DockController.shared.state
    }

    private func refreshSystemDisplayOptions() {
        systemReduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private func refreshPermission() {
        let trusted = AXIsProcessTrusted()
        guard trusted != accessibilityTrusted else { return }
        accessibilityTrusted = trusted
        // 授权边沿顺便驱动主功能恢复：UI 轮询已在跑，零新增轮询
        if trusted {
            NotificationCenter.default.post(name: .axPermissionGranted, object: nil)
        }
    }

    // MARK: - 标题栏总控与 Dock 恢复

    func requestTakeoverChange(to enabled: Bool) {
        guard RuntimeEnvironment.isProduction, !isDockBusy else { return }
        if enabled {
            guard !isTakeoverActiveOrDrifted else { return }
            pendingDockConfirmation = .enable
        } else {
            guard isTakeoverActiveOrDrifted else { return }
            pendingDockConfirmation = .restore
        }
    }

    func confirmPendingDockAction() {
        guard let pending = pendingDockConfirmation else { return }
        pendingDockConfirmation = nil
        switch pending {
        case .enable: enableTakeover()
        case .restore: restoreDock()
        }
    }

    func enableTakeover() {
        runDockAction { DockController.shared.applyTakeover() }
    }

    func restoreDock() {
        runDockAction { DockController.shared.restore() }
    }

    func repairDock() {
        runDockAction { DockController.shared.repair() }
    }

    func recheckDockAfterError() {
        runDockAction { DockController.shared.checkStatus() }
    }

    private func runDockAction(_ action: @escaping () -> Void) {
        guard RuntimeEnvironment.isProduction, !isDockBusy else { return }
        isDockBusy = true
        Task { @MainActor [weak self] in
            await Task.yield()
            action()
            self?.refreshDock()
            self?.isDockBusy = false
        }
    }

    // MARK: - 外观与交互偏好

    func setApplicationTheme(_ theme: ApplicationTheme) {
        applicationTheme = theme
        AppConfiguration.shared.appearance = theme
    }

    func setIconSize(_ value: IconSizePreset) {
        iconSize = value
        AppConfiguration.shared.iconSize = value
    }

    func setTidelineBrightness(_ value: TideLineBrightness) {
        tidelineBrightness = value
        AppConfiguration.shared.tidelineBrightness = value
    }

    func setAnimation(_ value: AnimationPreset) {
        animation = value
        AppConfiguration.shared.animation = value
    }

    func setReducedMotion(_ value: ReducedMotionPreference) {
        reducedMotion = value
        AppConfiguration.shared.reducedMotion = value
    }

    func setFullscreenBehavior(_ value: FullscreenBehavior) {
        fullscreenBehavior = value
        AppConfiguration.shared.fullscreenBehavior = value
    }

    func setSwitcherCommitDelay(_ value: Double) {
        switcherCommitDelay = value
        AppConfiguration.shared.switcherCommitDelay = value
    }

    // MARK: - 登录项与系统设置

    func refreshLoginItem() {
        guard RuntimeEnvironment.isProduction else { return }
        switch SMAppService.mainApp.status {
        case .enabled: loginItemState = .enabled
        case .requiresApproval: loginItemState = .requiresApproval
        case .notRegistered, .notFound: loginItemState = .notRegistered
        @unknown default: loginItemState = .notRegistered
        }
    }

    func setLoginItem(_ enabled: Bool) {
        LoginItem.set(enabled)
        refreshLoginItem()
    }

    func openLoginItemsSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") else { return }
        NSWorkspace.shared.open(url)
    }

    func openAccessibilitySettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") else { return }
        NSWorkspace.shared.open(url)
    }

    func restoreDefaultShortcuts() {
        KeyboardShortcuts.reset(.toggleTideBar, .cycleTideBarApplication)
        AppConfiguration.shared.restoreDefaultSwitcherDelay()
        refresh()
    }

    // MARK: - 条目（固定项与小工具统一管理）

    func refreshPinnedItems() {
        pinnedItems = PinnedItemStore.shared.records.map { record in
            let presentation = ItemBehaviors.presentation(for: record)
            return PinnedItemInfo(record: record, name: presentation.name,
                                  icon: presentation.icon, isInstalled: presentation.isAvailable)
        }
    }

    func addPinnedResources() {
        let panel = NSOpenPanel()
        panel.prompt = L10nManager.shared.current.string("items.addShort", table: .settings)
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = true
        panel.canCreateDirectories = false
        guard panel.runModal() == .OK else { return }
        do {
            let prepared = try ItemPinOperation.prepare(panel.urls.map(ItemReferences.externalFile),
                                                        existing: PinnedItemStore.shared.records)
            try PinnedItemStore.shared.replace(prepared.records)
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }

    func addPinnedApplicationPaths(_ paths: [String]) {
        do {
            let references = paths.map { ItemReferences.externalFile(URL(fileURLWithPath: $0)) }
            let prepared = try ItemPinOperation.prepare(references,
                                                        existing: PinnedItemStore.shared.records)
            try PinnedItemStore.shared.replace(prepared.records)
        } catch {
            ItemErrors.report(error)
        }
        refreshPinnedItems()
    }

    func addApplicationLauncherWidget() {
        do {
            let name = WidgetReferences.defaultApplicationLauncherName()
            let reference = try WidgetReferences.applicationLauncher(displayName: name)
            let record = PinnedItemRecord(id: .resource(), kind: .widget,
                                          reference: reference, fallbackName: name)
            try PinnedItemStore.shared.replace(PinnedItemStore.shared.records + [record])
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }

    func addTaskTrayWidget() {
        do {
            let name = L10nManager.shared.current.string("widgets.taskTray", table: .settings)
            let reference = try WidgetReferences.taskTray(displayName: name)
            let record = PinnedItemRecord(id: .resource(), kind: .widget,
                                          reference: reference, fallbackName: name)
            try PinnedItemStore.shared.replace(PinnedItemStore.shared.records + [record])
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }

    func movePinnedItems(from offsets: IndexSet, to destination: Int) {
        do {
            try PinnedItemStore.shared.move(from: offsets, to: destination)
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }

    func removeItem(_ item: PinnedItemInfo) {
        do {
            if item.record.kind == .widget {
                try TaskTrayStore.shared.validateRemoval(of: item.record.reference)
            }
            try PinnedItemStore.shared.remove([item.id])
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }

    func restoreDefaultPinned() {
        do {
            try PinnedItemStore.shared.restoreDefaultApplicationsPreservingWidgets()
        } catch { ItemErrors.report(error) }
        refreshPinnedItems()
    }
}
