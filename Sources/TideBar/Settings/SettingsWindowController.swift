import AppKit
import SwiftUI

private extension NSToolbarItem.Identifier {
    static let settingsTabs = NSToolbarItem.Identifier("TideBar.settings.tabs")
    static let masterSwitch = NSToolbarItem.Identifier("TideBar.settings.masterSwitch")
}

@MainActor
final class SettingsWindowController: NSWindowController {
    private let model: SettingsModel
    private static let permissionDemand = "settings.permission"
    private var languageObserver: NSObjectProtocol?

    convenience init() {
        self.init(model: SettingsModel())
    }

    private init(model: SettingsModel) {
        self.model = model
        let hosting = NSHostingController(rootView: LocalizedContent {
            SettingsRootView(model: model)
        })
        let window = NSWindow(contentViewController: hosting)
        window.title = Self.windowTitle()
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.toolbarStyle = .unified
        window.titleVisibility = .hidden
        window.setContentSize(NSSize(width: 640, height: 580))
        window.minSize = NSSize(width: 560, height: 480)
        window.center()
        window.isReleasedWhenClosed = false
        window.setFrameAutosaveName("TideBar.SettingsWindow.v2")
        super.init(window: window)
        window.delegate = self

        let toolbar = NSToolbar(identifier: "TideBar.settings.v2")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        toolbar.centeredItemIdentifiers = [.settingsTabs]
        window.toolbar = toolbar
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    /// 正式版标题即产品名；开发运行追加后缀，与正式版窗口一眼可辨。
    private static func windowTitle() -> String {
        let name = L10nManager.shared.current.string("window.title", table: .settings)
        guard RuntimeEnvironment.isDevelopment else { return name }
        return name + " — " + L10nManager.shared.current.string("window.title.development", table: .settings)
    }

    override func showWindow(_ sender: Any?) {
        window?.title = Self.windowTitle()
        if languageObserver == nil {
            languageObserver = NotificationCenter.default.addObserver(
                forName: L10nManager.languageDidChange, object: nil, queue: .main
            ) { [weak self] _ in
                MainThreadBridge { [weak self] in
                    self?.window?.title = Self.windowTitle()
                }.call()
            }
        }
        // AX 授权没有通知渠道：窗口可见期间注册轮询需求（关窗即注销），开窗先送一拍
        PollScheduler.shared.register(Self.permissionDemand, interval: 1) {
            NotificationCenter.default.post(name: .settingsPermissionTick, object: nil)
        }
        NotificationCenter.default.post(name: .settingsPermissionTick, object: nil)
        DockController.shared.checkStatus()
        model.refresh()
        super.showWindow(sender)
        window?.makeKeyAndOrderFront(sender)
        NSApp.activate(ignoringOtherApps: true)
    }

    @objc func windowWillClose(_ notification: Notification) {
        PollScheduler.shared.unregister(Self.permissionDemand)
        if let languageObserver {
            NotificationCenter.default.removeObserver(languageObserver)
            self.languageObserver = nil
        }
    }
}

extension SettingsWindowController: NSWindowDelegate {}

extension SettingsWindowController: NSToolbarDelegate {
    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, .settingsTabs, .flexibleSpace, .masterSwitch]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.flexibleSpace, .settingsTabs, .masterSwitch]
    }

    func toolbar(_ toolbar: NSToolbar,
                 itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
                 willBeInsertedIntoToolbar flag: Bool) -> NSToolbarItem? {
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        item.isNavigational = false
        switch itemIdentifier {
        case .settingsTabs:
            let view = NSHostingView(rootView: LocalizedContent {
                SettingsToolbarTabsView(model: model)
            })
            view.sizingOptions = [.intrinsicContentSize]
            item.view = view
            item.isBordered = false
            return item
        case .masterSwitch:
            let view = NSHostingView(rootView: LocalizedContent {
                SettingsToolbarMasterControl(model: model)
            })
            view.sizingOptions = [.intrinsicContentSize]
            item.view = view
            item.isBordered = false
            return item
        default:
            return nil
        }
    }
}
