import SwiftUI
import AppKit

struct HistoryProtectionView: View {
    enum Tab: String, CaseIterable {
        case whitelist = "Protection Whitelist"
        case history = "Cleanup History"
    }

    @Environment(AppState.self) private var state
    @State private var activeTab: Tab = .whitelist
    @State private var whitelistSearch: String = ""

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSPageHeader(
                    title: "Protection & History",
                    subtitle: "Control protected caches and inspect your cleanup audit history.",
                    icon: NavigationSection.historyProtection.icon,
                    accent: NavigationSection.historyProtection.accentColor
                ) {
                    Picker("", selection: $activeTab) {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 290)
                }
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.top, DS.Space.page)
            .padding(.bottom, DS.Space.md)

            Divider()

            switch activeTab {
            case .whitelist:
                whitelistTab
            case .history:
                historyTab
            }
        }
        .task {
            await state.ensureProtectionLoaded()
        }
    }

    // MARK: - Whitelist Tab

    private var whitelistTab: some View {
        let filtered = state.whitelistEntries.filter { entry in
            whitelistSearch.isEmpty
                || entry.displayName.localizedCaseInsensitiveContains(whitelistSearch)
                || entry.pattern.localizedCaseInsensitiveContains(whitelistSearch)
                || entry.categoryLabel.localizedCaseInsensitiveContains(whitelistSearch)
        }
        let grouped = Dictionary(grouping: filtered, by: \.categoryLabel)
        let sortedKeys = grouped.keys.sorted { a, b in
            if a == "Custom Paths" { return true }
            if b == "Custom Paths" { return false }
            return a < b
        }
        let protectedCount = state.whitelistEntries.filter(\.isProtected).count

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.historyProtection.accentColor) {
                    HStack(spacing: DS.Space.md) {
                        DSVisualRingGauge(
                            progress: Double(protectedCount) / Double(max(1, state.whitelistEntries.count)),
                            color: NavigationSection.historyProtection.accentColor,
                            lineWidth: 8,
                            valueText: "\(protectedCount)",
                            labelText: "Protected",
                            size: 86
                        )
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Whitelist Shield")
                                .font(DS.Font.sectionTitle)
                            Text("Protected paths are saved directly to ~/.config/mole/whitelist and honored by both the GUI and CLI.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        Spacer()
                        Button {
                            pickCustomProtectedPath()
                        } label: {
                            Label("Protect Path...", systemImage: "plus.circle.fill")
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.historyProtection.accentColor))
                    }
                }

                HStack(spacing: DS.Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DS.Colors.textSecondary)
                    TextField("Search caches (Xcode, Chrome, npm, Docker, Trash...)", text: $whitelistSearch)
                        .textFieldStyle(.plain)
                        .font(DS.Font.body)
                    if !whitelistSearch.isEmpty {
                        Button { whitelistSearch = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(DS.Colors.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DS.Space.sm - 2)
                .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(DS.Surface.card))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.sm).strokeBorder(DS.Surface.borderSubtle))

                if state.isLoadingWhitelist {
                    ProgressView().frame(maxWidth: .infinity).padding(DS.Space.xl)
                } else {
                    ForEach(sortedKeys, id: \.self) { category in
                        let catItems = grouped[category] ?? []
                        let activeInCat = catItems.filter(\.isProtected).count

                        DSTokenCard(padding: DS.Space.md) {
                            VStack(alignment: .leading, spacing: DS.Space.sm) {
                                HStack {
                                    Text(category)
                                        .font(DS.Font.cardTitle)
                                    Spacer()
                                    if activeInCat > 0 {
                                        DSStatusPill(text: "\(activeInCat) protected", color: DS.Colors.brandPrimary)
                                    }
                                }
                                Divider()
                                ForEach(catItems) { entry in
                                    HStack(spacing: DS.Space.sm) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(entry.displayName)
                                                .font(DS.Font.bodyStrong)
                                            Text(entry.pattern)
                                                .font(DS.Font.monoSmall)
                                                .foregroundStyle(DS.Colors.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                        }
                                        Spacer()
                                        if entry.isCustom {
                                            Button {
                                                state.removeCustomWhitelistEntry(entry)
                                            } label: {
                                                Image(systemName: "trash")
                                                    .foregroundStyle(DS.Colors.danger)
                                            }
                                            .buttonStyle(.borderless)
                                        }
                                        Toggle("", isOn: Binding(
                                            get: { entry.isProtected },
                                            set: { _ in state.toggleWhitelistEntry(entry) }
                                        ))
                                        .labelsHidden()
                                        .toggleStyle(.switch)
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }

    // MARK: - History Tab

    private var historyTab: some View {
        let sessions = state.historyResponse?.sessions ?? []
        let deletions = state.historyResponse?.deletions ?? []
        let totalFreedKB = sessions.reduce(Int64(0)) { $0 + ($1.freedKB ?? 0) }
        let totalItems = sessions.reduce(0) { $0 + ($1.items ?? 0) }

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.success) {
                    HStack(spacing: DS.Space.xl) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("LIFETIME RECLAIMED")
                                .font(DS.Font.micro)
                                .foregroundStyle(DS.Colors.textMuted)
                                .lineLimit(1)
                            Text(DS.Format.bytes(totalFreedKB * 1024))
                                .font(DS.Font.displayHero)
                                .monospacedDigit()
                                .foregroundStyle(DS.Colors.success)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                        Divider().frame(height: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("SESSIONS")
                                .font(DS.Font.micro)
                                .foregroundStyle(DS.Colors.textMuted)
                                .lineLimit(1)
                            Text("\(sessions.count)")
                                .font(DS.Font.displayMetric)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        Divider().frame(height: 44)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("ITEMS PROCESSED")
                                .font(DS.Font.micro)
                                .foregroundStyle(DS.Colors.textMuted)
                                .lineLimit(1)
                            Text("\(totalItems)")
                                .font(DS.Font.displayMetric)
                                .monospacedDigit()
                                .lineLimit(1)
                        }
                        Spacer()
                        Button {
                            Task { await state.refreshHistory() }
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    }
                }

                if sessions.isEmpty {
                    DSTokenCard(padding: DS.Space.xl) {
                        VStack(spacing: DS.Space.sm) {
                            DSVisualMedallion(icon: "clock.arrow.circlepath", accent: NavigationSection.historyProtection.accentColor, size: 74)
                            Text("No Cleanup Sessions Recorded Yet")
                                .font(DS.Font.sectionTitle)
                            Text("Every clean, optimize, uninstall, and slim run is automatically logged here.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    LazyVStack(spacing: DS.Space.xs) {
                        ForEach(sessions) { session in
                            DSTokenCard(padding: DS.Space.md) {
                                HStack(spacing: DS.Space.sm) {
                                    DSStatusPill(
                                        text: (session.command ?? "mole").uppercased(),
                                        color: DS.Colors.brandPrimary
                                    )
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(session.detail ?? session.action ?? "Operation completed")
                                            .font(DS.Font.bodyStrong)
                                            .lineLimit(1)
                                        Text(session.timestamp ?? "")
                                            .font(DS.Font.monoSmall)
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if let items = session.items, items > 0 {
                                        Text("\(items) items")
                                            .font(DS.Font.caption)
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                    if let freed = session.freedHuman, !freed.isEmpty {
                                        DSStatusPill(text: freed, color: DS.Colors.success)
                                    }
                                }
                            }
                        }
                    }
                }

                if !deletions.isEmpty {
                    Text("Recent Removed Paths")
                        .font(DS.Font.sectionTitle)
                        .padding(.top, DS.Space.xs)
                    DSTokenCard(padding: DS.Space.md) {
                        LazyVStack(alignment: .leading, spacing: 6) {
                            ForEach(deletions.prefix(40)) { item in
                                HStack {
                                    Text(ConfigManager.compactTilde(item.path ?? ""))
                                        .font(DS.Font.monoSmall)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    if let size = item.size {
                                        Text(size)
                                            .font(DS.Font.captionStrong.monospacedDigit())
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }

    // MARK: - Settings & CLI Tab

    private var settingsTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.success) {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack {
                            Label("Mole Engine", systemImage: "terminal.fill")
                                .font(DS.Font.sectionTitle)
                            Spacer()
                            DSStatusPill(text: "v\(state.envInfo.version)", color: DS.Colors.success, icon: "checkmark.seal.fill")
                        }
                        HStack {
                            Text("Binary Path").font(DS.Font.caption).foregroundStyle(DS.Colors.textSecondary)
                            Spacer()
                            Text(state.envInfo.binaryPath).font(DS.Font.mono)
                        }
                        HStack {
                            Text("Install Method").font(DS.Font.caption).foregroundStyle(DS.Colors.textSecondary)
                            Spacer()
                            Text(state.envInfo.installMethod).font(DS.Font.captionStrong)
                        }
                        Divider()
                        HStack {
                            Text(state.moleUpdateMessage ?? "Keep the underlying Homebrew Mole CLI updated with one click.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(2)
                            Spacer()
                            Button {
                                Task { await state.updateMoleCLI() }
                            } label: {
                                if state.isUpdatingMole {
                                    ProgressView().controlSize(.small)
                                } else {
                                    Label("Check for Updates", systemImage: "arrow.triangle.2.circlepath")
                                }
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            .disabled(state.isUpdatingMole)
                        }
                    }
                }

                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.pink) {
                    HStack(spacing: DS.Space.md) {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .fill(DS.Colors.pink.opacity(0.15))
                                .frame(width: 44, height: 44)
                            Image(systemName: "touchid")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(DS.Colors.pink)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Touch ID for sudo")
                                .font(DS.Font.cardTitle)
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
                }

                DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.warning) {
                    HStack(spacing: DS.Space.md) {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .fill(DS.Colors.warning.opacity(0.15))
                                .frame(width: 44, height: 44)
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(DS.Colors.warning)
                        }
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: DS.Space.xs) {
                                Text("Full Disk Access")
                                    .font(DS.Font.cardTitle)
                                DSStatusPill(
                                    text: state.hasFullDiskAccess ? "Granted" : "Not Granted",
                                    color: state.hasFullDiskAccess ? DS.Colors.success : DS.Colors.warning
                                )
                            }
                            Text("Enables cleaning Safari caches, Mail downloads, and protected app containers.")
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
            .padding(DS.Space.page)
        }
    }

    private func pickCustomProtectedPath() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = true
        panel.allowsMultipleSelection = true
        panel.message = "Select files or folders to protect from Mole cleanups"
        if panel.runModal() == .OK {
            for url in panel.urls {
                state.addCustomWhitelistPath(url.path)
            }
        }
    }
}
