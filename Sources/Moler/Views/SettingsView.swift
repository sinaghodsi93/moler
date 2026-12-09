import SwiftUI
import AppKit

struct SettingsView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var prefs = state.preferences

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "Settings",
                    subtitle: "Control startup behavior, Menu Bar telemetry, safety defaults, Touch ID, and the Mole cleaning engine.",
                    icon: NavigationSection.settings.icon,
                    accent: NavigationSection.settings.accentColor
                ) {
                    DSMolerHeroArtwork(pose: .appIcon, size: 44, glowColor: DS.Colors.brandPrimary)
                }

                // 1. Startup & Menu Bar
                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.brandPrimary) {
                    VStack(alignment: .leading, spacing: DS.Space.md) {
                        Label("Startup & Menu Bar", systemImage: "menubar.rectangle")
                            .font(DS.Font.sectionTitle)

                        HStack(spacing: DS.Space.md) {
                            settingIcon("power.circle.fill", color: DS.Colors.success)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Start Moler at Login")
                                    .font(DS.Font.bodyStrong)
                                Text(prefs.launchAtLoginStatusNote)
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { prefs.launchAtLoginEnabled },
                                set: { newVal in
                                    prefs.setLaunchAtLogin(newVal)
                                    state.showToast(newVal ? "Launch at Login enabled" : "Launch at Login disabled")
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }

                        Divider()

                        HStack(spacing: DS.Space.md) {
                            settingIcon("menubar.arrow.up.rectangle", color: DS.Colors.brandSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Show Menu Bar Monitor")
                                    .font(DS.Font.bodyStrong)
                                Text("Keep live storage, memory, CPU, and quick actions in the macOS menu bar.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $prefs.showMenuBarExtra)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .onChange(of: prefs.showMenuBarExtra) { _, _ in
                                    state.updateTelemetryMode()
                                }
                        }

                        if prefs.showMenuBarExtra {
                            Divider()

                            HStack(spacing: DS.Space.md) {
                                settingIcon("macwindow.on.rectangle", color: DS.Colors.teal)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Keep Running in Menu Bar When Window Closes")
                                        .font(DS.Font.bodyStrong)
                                    Text("Closing the window (⌘W / Red button) hides Moler from the Dock while keeping it active in the menu bar. Use ⌘Q or Quit Moler to exit completely.")
                                        .font(DS.Font.caption)
                                        .foregroundStyle(DS.Colors.textSecondary)
                                }
                                Spacer()
                                Toggle("", isOn: $prefs.keepRunningInMenuBarOnClose)
                                    .labelsHidden()
                                    .toggleStyle(.switch)
                            }

                            Divider()

                            HStack(spacing: DS.Space.md) {
                                settingIcon("gauge.with.dots.needle.67percent", color: DS.Colors.brandPrimary)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Menu Bar Live Metric")
                                        .font(DS.Font.bodyStrong)
                                    Text("Choose what appears next to the Moler icon in your menu bar.")
                                        .font(DS.Font.caption)
                                        .foregroundStyle(DS.Colors.textSecondary)
                                }
                                Spacer()
                                Picker("", selection: $prefs.menuBarMetric) {
                                    ForEach(MenuBarMetricDisplay.allCases) { opt in
                                        Text(opt.rawValue).tag(opt)
                                    }
                                }
                                .frame(width: 150)
                                .onChange(of: prefs.menuBarMetric) { _, _ in
                                    state.updateTelemetryMode()
                                }
                            }
                        }
                    }
                }

                // 2. Live Monitoring
                DSTokenCard(padding: DS.Space.lg) {
                    VStack(alignment: .leading, spacing: DS.Space.md) {
                        Label("Live Telemetry", systemImage: "waveform.path.ecg")
                            .font(DS.Font.sectionTitle)

                        HStack(spacing: DS.Space.md) {
                            settingIcon("waveform.path.ecg", color: DS.Colors.success)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Live Telemetry Refresh Rate")
                                    .font(DS.Font.bodyStrong)
                                Text("Faster updates look smoother; slower intervals save battery on laptops.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Picker("", selection: $prefs.telemetryIntervalSeconds) {
                                Text("1 sec").tag(1)
                                Text("2 sec (Default)").tag(2)
                                Text("5 sec").tag(5)
                                Text("10 sec").tag(10)
                            }
                            .frame(width: 150)
                            .onChange(of: prefs.telemetryIntervalSeconds) { _, newInterval in
                                state.startStatusWatcher()
                                state.showToast("Telemetry refresh set to every \(newInterval)s")
                            }
                        }
                    }
                }

                // 3. Cleanup & Safety Defaults
                DSTokenCard(padding: DS.Space.lg) {
                    VStack(alignment: .leading, spacing: DS.Space.md) {
                        Label("Cleanup & Uninstaller Defaults", systemImage: "shield.checkered")
                            .font(DS.Font.sectionTitle)

                        HStack(spacing: DS.Space.md) {
                            settingIcon("lock.desktopcomputer", color: DS.Colors.brandSecondary)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Include System Caches by Default")
                                    .font(DS.Font.bodyStrong)
                                Text("Pre-enable Admin system cache & snapshot cleaning in System Junk.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $prefs.defaultIncludeSystemCaches)
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .onChange(of: prefs.defaultIncludeSystemCaches) { _, val in
                                    state.cleanIncludeSystem = val
                                }
                        }

                        Divider()

                        HStack(spacing: DS.Space.md) {
                            settingIcon("trash.fill", color: DS.Colors.success)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Move Uninstalled Apps to Trash (Safe Mode)")
                                    .font(DS.Font.bodyStrong)
                                Text("Recommended: lets you recover uninstalled apps from macOS Trash.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Toggle("", isOn: $prefs.defaultUseTrashForUninstall)
                                .labelsHidden()
                                .toggleStyle(.switch)
                        }

                        Divider()

                        HStack(spacing: DS.Space.md) {
                            settingIcon("doc.on.doc.fill", color: DS.Colors.pink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Default App Data Removal Mode")
                                    .font(DS.Font.bodyStrong)
                                Text(prefs.defaultUninstallDataMode.explanation)
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Picker("", selection: $prefs.defaultUninstallDataMode) {
                                ForEach(UninstallDataMode.allCases) { mode in
                                    Text(mode.rawValue).tag(mode)
                                }
                            }
                            .frame(width: 190)
                        }

                        Divider()

                        HStack(spacing: DS.Space.md) {
                            settingIcon("hammer.fill", color: DS.Colors.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Protect Active Projects")
                                    .font(DS.Font.bodyStrong)
                                Text("Build folders (node_modules, target, dist…) are only picked by \"Select Stale\" when the project root has not changed for this long.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Picker("", selection: $prefs.purgeProtectMonths) {
                                ForEach(UserPreferences.purgeProtectMonthOptions, id: \.self) { months in
                                    Text(months == 1 ? "1 month" : "\(months) months").tag(months)
                                }
                            }
                            .frame(width: 190)
                        }
                    }
                }

                // 4. Security & Permissions
                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.warning) {
                    VStack(alignment: .leading, spacing: DS.Space.md) {
                        Label("Security & Permissions", systemImage: "lock.shield.fill")
                            .font(DS.Font.sectionTitle)

                        HStack(spacing: DS.Space.md) {
                            settingIcon("touchid", color: DS.Colors.pink)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Touch ID for Administrator Actions (sudo)")
                                    .font(DS.Font.bodyStrong)
                                Text(state.touchIDMessage)
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            if state.isUpdatingTouchID {
                                ProgressView().controlSize(.small)
                            } else {
                                Toggle("", isOn: Binding(
                                    get: { state.touchIDEnabled },
                                    set: { newVal in Task { await state.setTouchID(enabled: newVal) } }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                            }
                        }

                        Divider()

                        HStack(spacing: DS.Space.md) {
                            settingIcon("externaldrive.badge.checkmark", color: DS.Colors.warning)
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: DS.Space.xs) {
                                    Text("Full Disk Access")
                                        .font(DS.Font.bodyStrong)
                                    DSStatusPill(
                                        text: state.hasFullDiskAccess ? "Granted" : "Not Granted",
                                        color: state.hasFullDiskAccess ? DS.Colors.success : DS.Colors.warning
                                    )
                                }
                                Text("Allows Moler to clean Safari caches, Mail downloads, and protected app containers.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Button("Open System Settings") {
                                state.openFullDiskAccessSettings()
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        }
                    }
                }

                // 5. Mole Engine & Config Paths
                DSTokenCard(padding: DS.Space.lg, accentGlow: state.envInfo.isInstalled ? DS.Colors.success : DS.Colors.warning) {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack {
                            Label("Mole Cleaning Engine", systemImage: "cpu.fill")
                                .font(DS.Font.sectionTitle)
                            Spacer()
                            if state.envInfo.isInstalled {
                                DSStatusPill(
                                    text: "\(state.envInfo.installMethod) · v\(state.envInfo.version)",
                                    color: DS.Colors.success,
                                    icon: "checkmark.seal.fill"
                                )
                            } else {
                                DSStatusPill(
                                    text: state.isInstallingMole ? "Installing..." : "Not Installed",
                                    color: DS.Colors.warning,
                                    icon: "arrow.down.circle"
                                )
                            }
                        }

                        Text(state.envInfo.isBundled
                             ? "Moler includes a built-in Universal Mole engine so everything works right out of the box on Apple Silicon and Intel Macs — no Terminal or Homebrew required."
                             : state.envInfo.isInstalled
                                ? "Moler is using your installed Mole engine. Click below anytime to keep it up to date automatically."
                                : "Click Install Mole Automatically below to set up the engine in one click — no Terminal or Homebrew required.")
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)

                        if state.envInfo.isInstalled {
                            HStack {
                                Text("Engine Location")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                Spacer(minLength: DS.Space.md)
                                Text(state.envInfo.isBundled ? "Built-in (Moler.app)" : state.envInfo.binaryPath)
                                    .font(DS.Font.mono)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                        }

                        Divider()

                        HStack(spacing: DS.Space.xs) {
                            Button {
                                ConfigManager.ensureConfigDir()
                                state.revealInFinder(ConfigManager.configDir)
                            } label: {
                                Label("Open Config Folder", systemImage: "folder")
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))

                            Button {
                                state.revealInFinder("\(NSHomeDirectory())/Library/Logs/mole")
                            } label: {
                                Label("Open Logs Folder", systemImage: "doc.text")
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))

                            Spacer()

                            Button {
                                Task { await state.updateMoleCLI() }
                            } label: {
                                if state.isUpdatingMole || state.isInstallingMole {
                                    HStack(spacing: 6) {
                                        ProgressView().controlSize(.small)
                                        Text(state.isInstallingMole ? "Installing..." : "Updating...")
                                    }
                                } else {
                                    Label(
                                        state.envInfo.isInstalled ? "Check for Mole Updates" : "Install Mole Automatically",
                                        systemImage: state.envInfo.isInstalled ? "arrow.triangle.2.circlepath" : "arrow.down.circle.fill"
                                    )
                                }
                            }
                            .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary, compact: true))
                            .disabled(state.isUpdatingMole || state.isInstallingMole)
                        }

                        if let msg = state.moleUpdateMessage {
                            Text(msg)
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                                .padding(.top, 2)
                        }
                    }
                }
            }
            .padding(DS.Space.page)
        }
        .onAppear {
            state.preferences.refreshLaunchAtLoginStatus()
            state.hasFullDiskAccess = MoleService.checkFullDiskAccess()
        }
        .task {
            await state.ensureTouchIDLoaded()
        }
    }

    private func settingIcon(_ symbol: String, color: Color) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                .fill(color.opacity(0.15))
                .frame(width: 34, height: 34)
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(color)
        }
    }
}
