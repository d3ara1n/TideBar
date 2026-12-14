import KeyboardShortcuts
import SwiftUI

struct ShortcutsSettingsView: View {
    @Environment(\.l10n) private var l10n
    @ObservedObject var model: SettingsModel

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder(l10n.string("shortcuts.toggle", table: .settings),
                                           name: .toggleTideBar)
                KeyboardShortcuts.Recorder(l10n.string("shortcuts.cycle", table: .settings),
                                           name: .cycleTideBarApplication)
            } header: {
                Text(l10n.string("shortcuts.section.global", table: .settings))
            } footer: {
                Text(l10n.string("shortcuts.global.footer", table: .settings))
            }

            Section {
                HStack {
                    Text(l10n.string("shortcuts.commitDelay", table: .settings))
                    Slider(value: Binding(
                        get: { model.switcherCommitDelay },
                        set: { model.setSwitcherCommitDelay($0) }
                    ), in: 0.2...5.0, step: 0.1)
                    Text(l10n.string("shortcuts.delayValue", table: .settings, arguments: model.switcherCommitDelay))
                        .monospacedDigit()
                        .frame(width: 56, alignment: .trailing)
                }
            } header: {
                Text(l10n.string("shortcuts.section.switcher", table: .settings))
            } footer: {
                Text(l10n.string("shortcuts.switcher.footer", table: .settings))
            }

            Section {
                Button(l10n.string("shortcuts.resetDefaults", table: .settings)) {
                    model.restoreDefaultShortcuts()
                }
            }
        }
        .formStyle(.grouped)
    }
}
