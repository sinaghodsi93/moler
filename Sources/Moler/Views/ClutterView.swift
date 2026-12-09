import SwiftUI
import AppKit

struct ClutterView: View {
    enum Tab: String, CaseIterable {
        case installers = "Installers (.dmg / .pkg)"
        case artifacts = "Project Build Artifacts"
    }

    @Environment(AppState.self) private var state
    @State private var activeTab: Tab = .installers

    @State private var selectedInstallerIDs: Set<String> = []
    @State private var showInstallerConfirm: Bool = false

    @State private var selectedPurgeIDs: Set<String> = []
    @State private var showPurgeConfirm: Bool = false
    @State private var showPathsSheet: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSPageHeader(
                    title: "Dev & Installers",
                    subtitle: "Visualize and clear forgotten .dmg/.pkg installers and heavy rebuildable dev build folders.",
                    icon: NavigationSection.clutter.icon,
                    accent: NavigationSection.clutter.accentColor
                ) {
                    Picker("", selection: $activeTab) {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 340)
                }
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.top, DS.Space.page)
            .padding(.bottom, DS.Space.md)

            Divider()

            if activeTab == .installers {
                installersTab
            } else {
                artifactsTab
            }
        }
        .task {
            if state.installers.isEmpty && !state.isScanningInstallers {
                await state.scanInstallers()
            }
        }
        .onChange(of: activeTab) { _, tab in
            if tab == .artifacts && state.purgeArtifacts.isEmpty && !state.isScanningPurge {
                Task { await state.scanPurgeArtifacts() }
            }
        }
        .sheet(isPresented: $showPathsSheet) {
            PurgePathsSheet()
        }
        .confirmationDialog(
            "Move \(selectedInstallerIDs.count) Installer(s) to Trash?",
            isPresented: $showInstallerConfirm,
            titleVisibility: .visible
        ) {
            Button("Move to Trash", role: .destructive) {
                let targets = state.installers.filter { selectedInstallerIDs.contains($0.id) }
                selectedInstallerIDs.removeAll()
                Task { await state.removeInstallers(targets) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Selected installer files will be moved safely to your Mac's Trash.")
        }
        .confirmationDialog(
            "Move \(selectedPurgeIDs.count) Build Artifact Folder(s) to Trash?",
            isPresented: $showPurgeConfirm,
            titleVisibility: .visible
        ) {
            Button("Move to Trash", role: .destructive) {
                let targets = state.purgeArtifacts.filter { selectedPurgeIDs.contains($0.id) }
                selectedPurgeIDs.removeAll()
                Task { await state.purgeSelectedArtifacts(targets) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("These build/dependency directories can be rebuilt anytime (e.g., npm install, cargo build, swift build). They will be moved safely to Trash.")
        }
    }

    // MARK: - Installers Tab

    private var installersTab: some View {
        let totalBytes = state.installers.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let selectedBytes = state.installers.filter { selectedInstallerIDs.contains($0.id) }.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let maxFileBytes = max(1, state.installers.first?.sizeBytes ?? 1)

        // Group by file type for visual segmented bar
        let groupedByExt = Dictionary(grouping: state.installers, by: \.fileExtension)
        let extBarItems: [DSSegmentedBarItem] = groupedByExt
            .map { (ext, list) in (ext, list.reduce(Int64(0)) { $0 + $1.sizeBytes }) }
            .sorted { $0.1 > $1.1 }
            .enumerated()
            .map { idx, pair in
                DSSegmentedBarItem(
                    id: pair.0,
                    label: ".\(pair.0)",
                    value: Double(pair.1),
                    valueText: DS.Format.bytes(pair.1),
                    color: DS.Colors.chartColor(at: idx)
                )
            }

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.clutter.accentColor) {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Installer Packages Found")
                                    .font(DS.Font.sectionTitle)
                                Text("Scans Downloads, Desktop, Documents, Homebrew cache, Mail & Telegram for .dmg, .pkg, .mpkg, .iso, .xip & installer .zip files.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Text(DS.Format.bytes(totalBytes))
                                .font(DS.Font.displayMetric)
                                .monospacedDigit()
                                .foregroundStyle(NavigationSection.clutter.accentColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        if !extBarItems.isEmpty {
                            DSSegmentedStorageBar(items: extBarItems, totalValue: Double(max(1, totalBytes)))
                        }
                    }
                }

                HStack(spacing: DS.Space.xs) {
                    Button {
                        Task { await state.scanInstallers() }
                    } label: {
                        Label(state.isScanningInstallers ? "Scanning..." : "Rescan", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    .disabled(state.isScanningInstallers)

                    Button("Select All") {
                        selectedInstallerIDs = Set(state.installers.map(\.id))
                    }
                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    .disabled(state.installers.isEmpty)

                    if !selectedInstallerIDs.isEmpty {
                        Button("Clear") { selectedInstallerIDs.removeAll() }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    }

                    Spacer()

                    Button {
                        showInstallerConfirm = true
                    } label: {
                        Label(
                            selectedBytes > 0 ? "Trash Selected (\(DS.Format.bytes(selectedBytes)))" : "Trash Selected",
                            systemImage: "trash.fill"
                        )
                    }
                    .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.danger, compact: true))
                    .disabled(selectedInstallerIDs.isEmpty)
                }

                if let banner = state.installerBannerMessage {
                    DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.success) {
                        Label(banner, systemImage: "checkmark.circle.fill")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.success)
                    }
                }

                if state.isScanningInstallers {
                    DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.clutter.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.clutter.accentColor,
                            icon: "shippingbox.fill",
                            title: "Scanning for Leftover Installers...",
                            subtitle: "Inspecting Downloads, Desktop, Homebrew cache & Mail downloads"
                        )
                    }
                } else if state.installers.isEmpty {
                    DSTokenCard(padding: DS.Space.xl) {
                        VStack(spacing: DS.Space.sm) {
                            DSVisualMedallion(icon: "checkmark.seal.fill", accent: DS.Colors.success, size: 74)
                            Text("No Leftover Installers Found")
                                .font(DS.Font.sectionTitle)
                            Text("Your Mac has no forgotten disk images or installer packages.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    LazyVStack(spacing: DS.Space.xs) {
                        ForEach(state.installers) { item in
                            let ratio = Double(item.sizeBytes) / Double(maxFileBytes)
                            DSTokenCard(padding: DS.Space.sm + 2, interactive: true) {
                                HStack(spacing: DS.Space.sm) {
                                    Toggle("", isOn: Binding(
                                        get: { selectedInstallerIDs.contains(item.id) },
                                        set: { isOn in
                                            if isOn { selectedInstallerIDs.insert(item.id) }
                                            else { selectedInstallerIDs.remove(item.id) }
                                        }
                                    ))
                                    .labelsHidden()
                                    .toggleStyle(.checkbox)

                                    AppIconView(path: item.path, size: 32)

                                    VStack(alignment: .leading, spacing: 4) {
                                        HStack(spacing: DS.Space.xs) {
                                            Text(item.name)
                                                .font(DS.Font.bodyStrong)
                                                .lineLimit(1)
                                            DSStatusPill(text: item.source, color: DS.Colors.brandSecondary)
                                            DSStatusPill(text: item.fileExtension, color: DS.Colors.slate)
                                            Spacer()
                                            Text(item.formattedSize)
                                                .font(DS.Font.bodyStrong.monospacedDigit())
                                                .lineLimit(1)
                                                .fixedSize(horizontal: true, vertical: false)
                                        }

                                        HStack(spacing: DS.Space.sm) {
                                            Text(ConfigManager.compactTilde(item.path))
                                                .font(DS.Font.monoSmall)
                                                .foregroundStyle(DS.Colors.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Spacer()
                                            GeometryReader { geo in
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(DS.Surface.track)
                                                    Capsule()
                                                        .fill(NavigationSection.clutter.accentColor)
                                                        .frame(width: max(4, geo.size.width * CGFloat(min(1, ratio))))
                                                }
                                            }
                                            .frame(width: 72, height: 5)
                                        }
                                    }

                                    Button { state.revealInFinder(item.path) } label: {
                                        Image(systemName: "folder")
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }

    // MARK: - Project Artifacts Tab

    private var artifactsTab: some View {
        let totalBytes = state.purgeArtifacts.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let selectedBytes = state.purgeArtifacts.filter { selectedPurgeIDs.contains($0.id) }.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let maxArtifactBytes = max(1, state.purgeArtifacts.first?.sizeBytes ?? 1)

        let groupedByKind = Dictionary(grouping: state.purgeArtifacts, by: \.artifactName)
        let kindBarItems: [DSSegmentedBarItem] = groupedByKind
            .map { (name, list) in (name, list.reduce(Int64(0)) { $0 + $1.sizeBytes }) }
            .sorted { $0.1 > $1.1 }
            .prefix(7)
            .enumerated()
            .map { idx, pair in
                DSSegmentedBarItem(
                    id: pair.0,
                    label: pair.0,
                    value: Double(pair.1),
                    valueText: DS.Format.bytes(pair.1),
                    color: DS.Colors.chartColor(at: idx)
                )
            }

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.clutter.accentColor) {
                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Rebuildable Dev Build Artifacts")
                                    .font(DS.Font.sectionTitle)
                                Text("Scanning \(state.purgePaths.count) workspace root(s) for node_modules, target, .build, dist, venv, .next, Pods & more.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            Text(DS.Format.bytes(totalBytes))
                                .font(DS.Font.displayMetric)
                                .monospacedDigit()
                                .foregroundStyle(NavigationSection.clutter.accentColor)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }

                        if !kindBarItems.isEmpty {
                            DSSegmentedStorageBar(items: kindBarItems, totalValue: Double(max(1, totalBytes)))
                        }
                    }
                }

                HStack(spacing: DS.Space.xs) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DS.Space.xs) {
                            Button {
                                Task { await state.scanPurgeArtifacts() }
                            } label: {
                                Label(state.isScanningPurge ? "Scanning..." : "Scan Projects", systemImage: "magnifyingglass")
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            .disabled(state.isScanningPurge)

                            Button {
                                showPathsSheet = true
                            } label: {
                                Label("Scan Folders (\(state.purgePaths.count))", systemImage: "folder.badge.gearshape")
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))

                            Button("Select Stale (\(state.preferences.purgeProtectMonths)mo+)") {
                                let protectDays = state.preferences.purgeProtectDays
                                selectedPurgeIDs = Set(state.purgeArtifacts.filter { !$0.isActive(protectDays: protectDays) }.map(\.id))
                            }
                            .help("Selects build folders in projects untouched for \(state.preferences.purgeProtectMonths)+ months. Change this in Settings → Safety.")
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            .disabled(state.purgeArtifacts.isEmpty)

                            if !selectedPurgeIDs.isEmpty {
                                Button("Clear") { selectedPurgeIDs.removeAll() }
                                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            }
                        }
                    }

                    Button {
                        showPurgeConfirm = true
                    } label: {
                        Label(
                            selectedBytes > 0 ? "Purge Selected (\(DS.Format.bytes(selectedBytes)))" : "Purge Selected",
                            systemImage: "flame.fill"
                        )
                    }
                    .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.danger, compact: true))
                    .fixedSize(horizontal: true, vertical: false)
                    .disabled(selectedPurgeIDs.isEmpty)
                }

                if let banner = state.purgeBannerMessage {
                    DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.success) {
                        Label(banner, systemImage: "checkmark.circle.fill")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.success)
                    }
                }

                if state.isScanningPurge {
                    DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.clutter.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.clutter.accentColor,
                            icon: "hammer.fill",
                            title: "Scanning Project Workspaces...",
                            subtitle: "Finding heavy node_modules, target, .build, venv & dist folders"
                        )
                    }
                } else if state.purgeArtifacts.isEmpty {
                    DSTokenCard(padding: DS.Space.xl) {
                        VStack(spacing: DS.Space.sm) {
                            DSVisualMedallion(icon: "hammer.fill", accent: NavigationSection.clutter.accentColor, size: 74)
                            Text("No Project Artifacts Found")
                                .font(DS.Font.sectionTitle)
                            Text("Add your code folders via Scan Folders or click Scan Projects.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    LazyVStack(spacing: DS.Space.xs) {
                        ForEach(state.purgeArtifacts) { artifact in
                            let ratio = Double(artifact.sizeBytes) / Double(maxArtifactBytes)
                            DSTokenCard(padding: DS.Space.sm + 2, interactive: true) {
                                HStack(spacing: DS.Space.sm) {
                                    Toggle("", isOn: Binding(
                                        get: { selectedPurgeIDs.contains(artifact.id) },
                                        set: { isOn in
                                            if isOn { selectedPurgeIDs.insert(artifact.id) }
                                            else { selectedPurgeIDs.remove(artifact.id) }
                                        }
                                    ))
                                    .labelsHidden()
                                    .toggleStyle(.checkbox)

                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: DS.Space.xs) {
                                            Text(artifact.projectName)
                                                .font(DS.Font.bodyStrong)
                                                .lineLimit(1)
                                            DSStatusPill(text: artifact.artifactName, color: NavigationSection.clutter.accentColor)
                                            if let days = artifact.ageDays {
                                                let active = artifact.isActive(protectDays: state.preferences.purgeProtectDays)
                                                DSStatusPill(
                                                    text: active ? "Active (\(days)d)" : "\(days)d old",
                                                    color: active ? DS.Colors.warning : DS.Colors.slate
                                                )
                                            }
                                            Spacer()
                                            Text(artifact.formattedSize)
                                                .font(DS.Font.bodyStrong.monospacedDigit())
                                                .lineLimit(1)
                                                .fixedSize(horizontal: true, vertical: false)
                                        }

                                        HStack(spacing: DS.Space.sm) {
                                            Text(artifact.tildePath)
                                                .font(DS.Font.monoSmall)
                                                .foregroundStyle(DS.Colors.textSecondary)
                                                .lineLimit(1)
                                                .truncationMode(.middle)
                                            Spacer()
                                            GeometryReader { geo in
                                                ZStack(alignment: .leading) {
                                                    Capsule().fill(DS.Surface.track)
                                                    Capsule()
                                                        .fill(NavigationSection.clutter.accentColor)
                                                        .frame(width: max(4, geo.size.width * CGFloat(min(1, ratio))))
                                                }
                                            }
                                            .frame(width: 72, height: 5)
                                        }
                                    }

                                    Button { state.revealInFinder(artifact.path) } label: {
                                        Image(systemName: "folder")
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }
}

struct PurgePathsSheet: View {
    @Environment(AppState.self) private var state
    @Environment(\.dismiss) private var dismiss
    @State private var paths: [String] = []

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.md) {
            HStack {
                Text("Project Scan Folders")
                    .font(DS.Font.sectionTitle)
                Spacer()
                Button("Add Folder...") {
                    let panel = NSOpenPanel()
                    panel.canChooseDirectories = true
                    panel.canChooseFiles = false
                    panel.allowsMultipleSelection = true
                    if panel.runModal() == .OK {
                        for url in panel.urls where !paths.contains(url.path) {
                            paths.append(url.path)
                        }
                    }
                }
                .buttonStyle(DSSecondaryButtonStyle(compact: true))
            }

            Text("Saved to ~/.config/mole/purge_paths and shared with your Mole CLI.")
                .font(DS.Font.caption)
                .foregroundStyle(DS.Colors.textSecondary)

            List {
                ForEach(paths, id: \.self) { path in
                    HStack {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(NavigationSection.clutter.accentColor)
                        Text(ConfigManager.compactTilde(path))
                            .font(DS.Font.mono)
                        Spacer()
                        Button {
                            paths.removeAll { $0 == path }
                        } label: {
                            Image(systemName: "trash")
                                .foregroundStyle(DS.Colors.danger)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .frame(height: 240)
            .clipShape(RoundedRectangle(cornerRadius: DS.Radius.sm))

            HStack {
                Button("Reset to Defaults") {
                    paths = ConfigManager.defaultPurgePaths.filter { FileManager.default.fileExists(atPath: $0) }
                }
                .buttonStyle(DSSecondaryButtonStyle(compact: true))
                Spacer()
                Button("Cancel") { dismiss() }
                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                Button("Save & Rescan") {
                    Task {
                        await state.updatePurgePaths(paths)
                        dismiss()
                    }
                }
                .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.clutter.accentColor, compact: true))
            }
        }
        .padding(DS.Space.lg)
        .frame(width: 520)
        .onAppear {
            paths = state.purgePaths
        }
    }
}
