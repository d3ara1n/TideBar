import SwiftUI

/// 标题栏居中导航：精炼的 4 段分段控制器。
struct SettingsToolbarTabsView: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        Picker("", selection: $model.selectedTab) {
            ForEach(SettingsTab.allCases) { tab in
                LocalizedText(tab.titleKey, table: .settings)
                    .tag(tab)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .frame(minWidth: 260)
    }
}

/// 标题栏右侧全局核心开关：控制汐是否接管系统 Dock，并直观呈现实时状态。
struct SettingsToolbarMasterControl: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    var body: some View {
        if RuntimeEnvironment.isProduction {
            HStack(spacing: 8) {
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusTint)
                        .frame(width: 7, height: 7)
                    Text(statusTitle)
                        .font(.callout.weight(.medium))
                        .foregroundStyle(statusTextColor)
                }
                .accessibilityElement(children: .combine)

                if model.isDockBusy {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 32, height: 18)
                } else {
                    Toggle("", isOn: Binding(
                        get: { model.isTakeoverActiveOrDrifted },
                        set: { model.requestTakeoverChange(to: $0) }
                    ))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .disabled(!model.canToggleTakeover)
                    .accessibilityLabel(l10n.string("toolbar.takeover.accessibility", table: .settings))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .help(statusTooltip)
        } else {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color.accentColor)
                    .frame(width: 7, height: 7)
                Text(l10n.string("toolbar.devPreview", table: .settings))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(.quaternary.opacity(0.75), in: Capsule())
            .help(l10n.string("toolbar.devPreview.help", table: .settings))
        }
    }

    private var statusTint: Color {
        switch model.dockState {
        case .takeover: .green
        case .notEnabled: .secondary.opacity(0.5)
        case .drifted: .orange
        case .manualRecoveryRequired, .failed: .red
        }
    }

    private var statusTextColor: Color {
        switch model.dockState {
        case .takeover: .primary
        case .notEnabled: .secondary
        case .drifted: .orange
        case .manualRecoveryRequired, .failed: .red
        }
    }

    private var statusTitle: String {
        switch model.dockState {
        case .takeover: l10n.string("toolbar.state.active", table: .settings)
        case .notEnabled: l10n.string("toolbar.state.off", table: .settings)
        case .drifted: l10n.string("toolbar.state.drifted", table: .settings)
        case .manualRecoveryRequired, .failed: l10n.string("toolbar.state.attention", table: .settings)
        }
    }

    private var statusTooltip: String {
        switch model.dockState {
        case .takeover: l10n.string("toolbar.tooltip.active", table: .settings)
        case .notEnabled: l10n.string("toolbar.tooltip.off", table: .settings)
        case .drifted: l10n.string("toolbar.tooltip.drifted", table: .settings)
        case .manualRecoveryRequired, .failed: l10n.string("toolbar.tooltip.attention", table: .settings)
        }
    }
}

/// 仅在系统 Dock 接管发生异常时出现的全局动作条；正常态不占任何空间。
private struct DockAttentionBanner: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    var body: some View {
        switch model.dockState {
        case .takeover, .notEnabled:
            EmptyView()
        case .drifted:
            banner(
                symbol: "exclamationmark.triangle.fill",
                tint: .orange,
                title: l10n.string("dock.banner.drifted.title", table: .settings),
                message: l10n.string("dock.banner.drifted.message", table: .settings),
                actionTitle: l10n.string("dock.banner.reapply", table: .settings),
                action: model.repairDock
            )
        case .manualRecoveryRequired:
            banner(
                symbol: "exclamationmark.octagon.fill",
                tint: .red,
                title: l10n.string("dock.banner.manualRecovery.title", table: .settings),
                message: l10n.string("dock.banner.manualRecovery.message", table: .settings),
                actionTitle: l10n.string("dock.banner.retry", table: .settings),
                action: model.recheckDockAfterError
            )
        case .failed(let failure):
            banner(
                symbol: "xmark.circle.fill",
                tint: .red,
                title: l10n.string("dock.banner.failed.title", table: .settings),
                message: failure.message(in: l10n),
                actionTitle: l10n.string("dock.banner.retry", table: .settings),
                action: model.recheckDockAfterError
            )
        }
    }

    private func banner(symbol: String, tint: Color, title: String, message: String,
                        actionTitle: String, action: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.callout.weight(.semibold))
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(actionTitle, action: action)
                .controlSize(.small)
                .disabled(model.isDockBusy)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(tint.opacity(0.10))
        .overlay(alignment: .bottom) { Divider() }
    }
}

struct SettingsRootView: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    var body: some View {
        VStack(spacing: 0) {
            DockAttentionBanner(model: model)

            Group {
                switch model.selectedTab {
                case .general: GeneralSettingsView(model: model)
                case .appearance: AppearanceSettingsView(model: model)
                case .items: ItemsSettingsView(model: model)
                case .shortcuts: ShortcutsSettingsView(model: model)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .confirmationDialog(
            l10n.string("takeover.confirmTitle", table: .settings),
            isPresented: Binding(
                get: { model.pendingDockConfirmation == .enable },
                set: { if !$0 && model.pendingDockConfirmation == .enable { model.pendingDockConfirmation = nil } }
            )
        ) {
            Button(l10n.string("takeover.confirmEnable", table: .settings)) {
                model.confirmPendingDockAction()
            }
            Button(l10n.string("action.cancel", table: .settings), role: .cancel) {
                model.pendingDockConfirmation = nil
            }
        } message: {
            Text(l10n.string("takeover.confirmMessage", table: .settings))
        }
        .confirmationDialog(
            l10n.string("restore.confirmTitle", table: .settings),
            isPresented: Binding(
                get: { model.pendingDockConfirmation == .restore },
                set: { if !$0 && model.pendingDockConfirmation == .restore { model.pendingDockConfirmation = nil } }
            )
        ) {
            Button(l10n.string("restore.confirmAction", table: .settings), role: .destructive) {
                model.confirmPendingDockAction()
            }
            Button(l10n.string("action.cancel", table: .settings), role: .cancel) {
                model.pendingDockConfirmation = nil
            }
        } message: {
            Text(l10n.string("restore.confirmMessage", table: .settings))
        }
    }
}
