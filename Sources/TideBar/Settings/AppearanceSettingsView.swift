import SwiftUI
import TideBarCore

struct AppearanceSettingsView: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    private static let orderedAnimations: [AnimationPreset] = [.gentle, .standard, .fast]

    var body: some View {
        Form {
            Section {
                AppearancePreviewCard(
                    theme: model.applicationTheme,
                    iconSize: model.iconSize,
                    brightness: model.tidelineBrightness
                )
                .listRowInsets(EdgeInsets(top: 10, leading: 10, bottom: 10, trailing: 10))
            }

            Section {
                Picker(l10n.string("appearance.theme", table: .settings), selection: Binding(
                    get: { model.applicationTheme },
                    set: { model.setApplicationTheme($0) }
                )) {
                    ForEach(ApplicationTheme.allCases) { theme in
                        LocalizedText(theme.titleKey, table: .labels).tag(theme)
                    }
                }
                .pickerStyle(.segmented)

                Picker(l10n.string("appearance.iconSize", table: .settings), selection: Binding(
                    get: { model.iconSize },
                    set: { model.setIconSize($0) }
                )) {
                    ForEach(IconSizePreset.allCases) { value in
                        LocalizedText(value.titleKey, table: .labels).tag(value)
                    }
                }
                .pickerStyle(.segmented)

                Picker(l10n.string("appearance.brightness", table: .settings), selection: Binding(
                    get: { model.tidelineBrightness },
                    set: { model.setTidelineBrightness($0) }
                )) {
                    ForEach(TideLineBrightness.allCases) { value in
                        LocalizedText(value.titleKey, table: .labels).tag(value)
                    }
                }
                .pickerStyle(.segmented)
            } header: {
                Text(l10n.string("appearance.section.look", table: .settings))
            } footer: {
                Text(l10n.string("appearance.look.footer", table: .settings))
            }

            Section {
                Picker(l10n.string("appearance.motion", table: .settings), selection: Binding(
                    get: { model.reducedMotion },
                    set: { model.setReducedMotion($0) }
                )) {
                    ForEach(ReducedMotionPreference.allCases) { value in
                        LocalizedText(value.titleKey, table: .labels).tag(value)
                    }
                }
                .pickerStyle(.segmented)

                Picker(l10n.string("appearance.animation", table: .settings), selection: Binding(
                    get: { model.animation },
                    set: { model.setAnimation($0) }
                )) {
                    ForEach(Self.orderedAnimations) { value in
                        LocalizedText(value.titleKey, table: .labels).tag(value)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(model.isEffectivelyReducedMotion)
            } header: {
                Text(l10n.string("appearance.section.motion", table: .settings))
            } footer: {
                Text(l10n.string(model.isEffectivelyReducedMotion
                                 ? "appearance.motion.footerReduced"
                                 : "appearance.motion.footerNormal",
                                 table: .settings))
            }

            Section {
                Picker(l10n.string("appearance.fullscreen", table: .settings), selection: Binding(
                    get: { model.fullscreenBehavior },
                    set: { model.setFullscreenBehavior($0) }
                )) {
                    ForEach(FullscreenBehavior.allCases) { value in
                        LocalizedText(value.titleKey, table: .labels).tag(value)
                    }
                }
                .pickerStyle(.segmented)

                if !model.accessibilityTrusted {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                            .font(.caption)
                        Text(l10n.string("appearance.fullscreen.needsAccessibility", table: .settings))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button(l10n.string("action.openSystemSettings", table: .settings),
                               action: model.openAccessibilitySettings)
                            .controlSize(.mini)
                    }
                }
            } header: {
                Text(l10n.string("appearance.section.fullscreen", table: .settings))
            } footer: {
                Text(l10n.string("appearance.fullscreen.footer", table: .settings))
            }
        }
        .formStyle(.grouped)
    }
}

/// 实时迷你示意卡：同步反馈主题、收起态汐线亮度与展开态图标尺寸。
private struct AppearancePreviewCard: View {
    @Environment(\.l10n) private var l10n
    @Environment(\.colorScheme) private var systemColorScheme

    let theme: ApplicationTheme
    let iconSize: IconSizePreset
    let brightness: TideLineBrightness

    private var isDark: Bool {
        switch theme {
        case .system: systemColorScheme == .dark
        case .light: false
        case .dark: true
        }
    }

    private var previewIconSide: CGFloat {
        switch iconSize {
        case .compact: 20
        case .standard: 25
        case .spacious: 30
        }
    }

    private var tidelineOpacity: Double {
        brightness.opacity(isDark: isDark)
    }

    private var previewColors: [Color] {
        [
            Color(red: 0.25, green: 0.56, blue: 0.96),
            Color(red: 0.95, green: 0.44, blue: 0.34),
            Color(red: 0.96, green: 0.74, blue: 0.22),
            Color(red: 0.34, green: 0.77, blue: 0.49),
            Color(red: 0.62, green: 0.45, blue: 0.92),
        ]
    }

    var body: some View {
        HStack(spacing: 12) {
            previewTile(label: l10n.string("appearance.preview.collapsed", table: .settings)) {
                Capsule()
                    .fill(isDark ? Color.white : Color.black)
                    .opacity(tidelineOpacity)
                    .frame(width: 78, height: 3.5)
                    .shadow(color: (isDark ? Color.white : Color.black).opacity(0.18), radius: 2, y: 0)
                    .padding(.bottom, 10)
            }

            previewTile(label: l10n.string("appearance.preview.expanded", table: .settings)) {
                HStack(spacing: 6) {
                    ForEach(Array(previewColors.enumerated()), id: \.offset) { index, color in
                        VStack(spacing: 3) {
                            RoundedRectangle(cornerRadius: previewIconSide * 0.24, style: .continuous)
                                .fill(color.gradient)
                                .frame(width: previewIconSide, height: previewIconSide)
                            HStack(spacing: 2) {
                                Circle()
                                    .fill(isDark ? Color.white.opacity(index == 0 ? 0.9 : 0.45) : Color.black.opacity(index == 0 ? 0.8 : 0.35))
                                    .frame(width: 3, height: 3)
                                if index == 1 {
                                    Circle()
                                        .stroke(isDark ? Color.white.opacity(0.55) : Color.black.opacity(0.45), lineWidth: 0.8)
                                        .frame(width: 3, height: 3)
                                }
                            }
                            .opacity(index < 3 ? 1 : 0)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(isDark ? Color.white.opacity(0.14) : Color.white.opacity(0.75))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.08), lineWidth: 0.5)
                        )
                )
                .padding(.bottom, 8)
            }
        }
        .animation(.easeOut(duration: 0.18), value: theme)
        .animation(.easeOut(duration: 0.18), value: iconSize)
        .animation(.easeOut(duration: 0.18), value: brightness)
    }

    private func previewTile<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: isDark
                            ? [Color(red: 0.12, green: 0.15, blue: 0.22), Color(red: 0.08, green: 0.10, blue: 0.15)]
                            : [Color(red: 0.87, green: 0.92, blue: 0.98), Color(red: 0.94, green: 0.95, blue: 0.98)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08), lineWidth: 0.5)
                )

            Text(label)
                .font(.caption2.weight(.medium))
                .foregroundStyle(isDark ? Color.white.opacity(0.65) : Color.black.opacity(0.55))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(8)

            content()
        }
        .frame(maxWidth: .infinity)
        .frame(height: 92)
    }
}
