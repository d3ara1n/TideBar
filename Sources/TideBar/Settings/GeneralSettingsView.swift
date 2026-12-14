import SwiftUI

struct GeneralSettingsView: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel
    @State private var automaticChecks = UpdateCoordinator.shared.automaticallyChecksForUpdates

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
            ?? l10n.string("about.devVersion", table: .settings)
    }

    private var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
    }

    private var feedbackURL: URL {
        URL(string: "https://github.com/d3ara1n/TideBar/issues")!
    }

    var body: some View {
        Form {
            Section {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(l10n.string("general.accessibility.title", table: .settings))
                        Text(l10n.string("general.accessibility.description", table: .settings))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(model.accessibilityTrusted ? Color.green : Color.orange)
                            .frame(width: 7, height: 7)
                        Text(l10n.string(model.accessibilityTrusted ? "state.granted" : "state.notGranted", table: .settings))
                            .font(.callout)
                            .foregroundStyle(model.accessibilityTrusted ? .green : .orange)
                    }
                    if !model.accessibilityTrusted {
                        Button(l10n.string("action.openSystemSettings", table: .settings),
                               action: model.openAccessibilitySettings)
                            .controlSize(.small)
                    }
                }
            } header: {
                Text(l10n.string("general.section.permissions", table: .settings))
            } footer: {
                Text(l10n.string(model.accessibilityTrusted
                                 ? "general.accessibility.footerGranted"
                                 : "general.accessibility.footerNotGranted",
                                 table: .settings))
            }

            if RuntimeEnvironment.isProduction {
                Section {
                    Toggle(l10n.string("general.loginItem", table: .settings), isOn: Binding(
                        get: { model.loginItemState == .enabled },
                        set: { model.setLoginItem($0) }
                    ))
                    if model.loginItemState == .requiresApproval {
                        HStack {
                            Text(l10n.string("general.loginItemRequiresApproval", table: .settings))
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Spacer()
                            Button(l10n.string("action.openSystemSettings", table: .settings),
                                   action: model.openLoginItemsSettings)
                                .controlSize(.small)
                        }
                    }

                    Toggle(l10n.string("general.automaticChecks", table: .settings), isOn: $automaticChecks)
                        .onChange(of: automaticChecks) { _, value in
                            UpdateCoordinator.shared.automaticallyChecksForUpdates = value
                        }

                    LabeledContent(l10n.string("general.softwareUpdate", table: .settings)) {
                        Button(l10n.string("general.checkForUpdates", table: .settings)) {
                            UpdateCoordinator.shared.checkForUpdates(nil)
                        }
                        .controlSize(.small)
                    }
                } header: {
                    Text(l10n.string("general.section.startupUpdates", table: .settings))
                } footer: {
                    Text(l10n.string("general.loginItemFooter", table: .settings))
                }
            }

            Section {
                LanguagePicker(title: l10n.string("general.language", table: .settings))
            } header: {
                Text(l10n.string("general.section.language", table: .settings))
            } footer: {
                Text(l10n.string("general.language.footer", table: .settings))
            }

            Section {
                HStack(spacing: 14) {
                    BrandMark()
                        .frame(width: 40, height: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(l10n.string("about.name", table: .settings))
                            .font(.headline)
                        Text(l10n.string("about.tagline", table: .settings))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(aboutVersionText)
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }
                    Spacer()
                    Link(l10n.string("about.feedbackLink", table: .settings), destination: feedbackURL)
                        .font(.callout)
                }
                .padding(.vertical, 2)
            } header: {
                Text(l10n.string("general.section.about", table: .settings))
            } footer: {
                Text(l10n.string("about.footer", table: .settings,
                                 arguments: Calendar.current.component(.year, from: Date())))
            }

            if RuntimeEnvironment.isDevelopment {
                Section {
                    LabeledContent(l10n.string("developer.environment.mode", table: .settings),
                                   value: l10n.string("developer.environment.modeValue", table: .settings))
                    LabeledContent(l10n.string("developer.section.onboarding", table: .settings)) {
                        Button(l10n.string("developer.replayOnboarding", table: .settings)) {
                            OnboardingWindowController.shared.showWindow(nil)
                        }
                        .controlSize(.small)
                    }
                } header: {
                    Text(l10n.string("developer.header.title", table: .settings))
                } footer: {
                    Text(l10n.string("developer.environment.note", table: .settings))
                }
            }
        }
        .formStyle(.grouped)
    }

    private var aboutVersionText: String {
        if RuntimeEnvironment.isDevelopment {
            return l10n.string("about.devVersion", table: .settings)
        }
        return l10n.string("about.version", table: .settings, arguments: version, build)
    }
}
