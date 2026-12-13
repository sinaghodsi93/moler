import SwiftUI

struct ApplicationsView: View {
    enum Tab: String, CaseIterable {
        case uninstaller = "Uninstaller"
        case slimmer = "Universal Slimmer"
    }

    @Environment(AppState.self) private var state
    @State private var activeTab: Tab = .uninstaller

    // Uninstaller state
    @State private var searchText: String = ""
    @State private var sortBySize: Bool = true
    @State private var sourceFilter: String = "All"
    @State private var checkedAppIDs: Set<String> = []
    @State private var dataMode: UninstallDataMode = .appOwn
    @State private var permanentDelete: Bool = false
    @State private var showUninstallConfirm: Bool = false
    @State private var pendingUninstallApps: [InstalledAppItem] = []

    // Slimmer state
    @State private var selectedSlimPaths: Set<String> = []
    @State private var showSlimConfirm: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSPageHeader(
                    title: "Applications",
                    subtitle: "Review app data before uninstalling or slimming apps.",
                    icon: NavigationSection.applications.icon,
                    accent: NavigationSection.applications.accentColor
                ) {
                    Picker("", selection: $activeTab) {
                        ForEach(Tab.allCases, id: \.self) { tab in
                            Text(tab.rawValue).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 280)
                }
            }
            .padding(.horizontal, DS.Space.page)
            .padding(.top, DS.Space.page)
            .padding(.bottom, DS.Space.md)

            Divider()

            if activeTab == .uninstaller {
                uninstallerContent
            } else {
                slimmerContent
            }
        }
        .task {
            dataMode = state.preferences.defaultUninstallDataMode
            permanentDelete = !state.preferences.defaultUseTrashForUninstall
            await state.loadInstalledApps()
        }
        .onDisappear { state.stopSizingApps() }
        .onChange(of: activeTab) { _, newTab in
            if newTab == .slimmer && state.slimCandidates.isEmpty && !state.isScanningSlim {
                Task { await state.scanSlimCandidates() }
            }
        }
        .confirmationDialog(
            permanentDelete ? "Permanently Uninstall \(pendingUninstallApps.count) App(s)?" : "Uninstall \(pendingUninstallApps.count) App(s) to Trash?",
            isPresented: $showUninstallConfirm,
            titleVisibility: .visible
        ) {
            Button(permanentDelete ? "Delete Permanently" : "Move to Trash", role: .destructive) {
                let targets = pendingUninstallApps
                checkedAppIDs.subtract(targets.map(\.id))
                Task {
                    await state.uninstallApps(targets, dataMode: dataMode, permanent: permanentDelete)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let names = pendingUninstallApps.prefix(4).map(\.name).joined(separator: ", ")
            let suffix = pendingUninstallApps.count > 4 ? " and \(pendingUninstallApps.count - 4) more" : ""
            Text("\(names)\(suffix). \(dataMode.explanation)")
        }
        .confirmationDialog(
            "Slim \(selectedSlimPaths.count) Universal App(s)?",
            isPresented: $showSlimConfirm,
            titleVisibility: .visible
        ) {
            Button("Slim Selected Apps") {
                let targets = state.slimCandidates.filter { selectedSlimPaths.contains($0.path) && !$0.isRunning }
                selectedSlimPaths.removeAll()
                Task { await state.slimSelectedApps(targets) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Mole clones each app, strips x86_64 Intel code, verifies code signing & Gatekeeper, swaps it in, and moves the original safely to Trash.")
        }
    }

    // MARK: - Uninstaller Tab

    private var filteredApps: [InstalledAppItem] {
        let base = state.installedApps.filter { app in
            let matchesSource = sourceFilter == "All"
                || (sourceFilter == "Homebrew" && app.isHomebrew)
                || (sourceFilter == "Standard" && !app.isHomebrew)
            let matchesSearch = searchText.isEmpty
                || app.name.localizedCaseInsensitiveContains(searchText)
                || app.bundleId.localizedCaseInsensitiveContains(searchText)
            return matchesSource && matchesSearch
        }
        if sortBySize {
            return base.sorted { ($0.computedBytes ?? -1) > ($1.computedBytes ?? -1) }
        }
        return base.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    private var selectedApp: InstalledAppItem? {
        state.installedApps.first { $0.id == state.selectedAppID }
    }

    private var uninstallerContent: some View {
        let maxAppBytes = max(1, filteredApps.compactMap(\.computedBytes).max() ?? 1)

        return HSplitView {
            // Left: Visual App List
            VStack(spacing: 0) {
                HStack(spacing: DS.Space.xs) {
                    HStack(spacing: 6) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(DS.Colors.textSecondary)
                        TextField("Search \(state.installedApps.count) apps...", text: $searchText)
                            .textFieldStyle(.plain)
                            .font(DS.Font.body)
                        if !searchText.isEmpty {
                            Button { searchText = "" } label: {
                                Image(systemName: "xmark.circle.fill").foregroundStyle(DS.Colors.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(DS.Space.xs)
                    .background(RoundedRectangle(cornerRadius: DS.Radius.sm).fill(DS.Surface.card))
                    .overlay(RoundedRectangle(cornerRadius: DS.Radius.sm).strokeBorder(DS.Surface.borderSubtle))

                    Picker("", selection: $sourceFilter) {
                        Text("All").tag("All")
                        Text("Apps").tag("Standard")
                        Text("Brew").tag("Homebrew")
                    }
                    .frame(width: 84)

                    Button {
                        sortBySize.toggle()
                    } label: {
                        Image(systemName: sortBySize ? "arrow.down.wide.short" : "textformat.abc")
                    }
                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    .help(sortBySize ? "Sorted by Size" : "Sorted A–Z")

                    Button {
                        Task { await state.loadInstalledApps(force: true) }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                    .disabled(state.isLoadingApps)
                }
                .padding(DS.Space.sm)

                Divider()

                if state.isLoadingApps && state.installedApps.isEmpty {
                    DSScanRadarPulse(
                        accent: NavigationSection.applications.accentColor,
                        icon: "square.grid.2x2.fill",
                        title: "Indexing Applications...",
                        subtitle: "Reading bundles, Homebrew casks, and disk sizes"
                    )
                    .frame(maxHeight: .infinity)
                } else {
                    List(filteredApps) { app in
                        let isSelected = state.selectedAppID == app.id
                        let sizeRatio = Double(app.computedBytes ?? 0) / Double(maxAppBytes)

                        HStack(spacing: DS.Space.sm - 2) {
                            Toggle("", isOn: Binding(
                                get: { checkedAppIDs.contains(app.id) },
                                set: { isOn in
                                    if isOn { checkedAppIDs.insert(app.id) } else { checkedAppIDs.remove(app.id) }
                                }
                            ))
                            .labelsHidden()
                            .toggleStyle(.checkbox)

                            AppIconView(path: app.path, size: 34)

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: DS.Space.xs) {
                                    Text(app.name)
                                        .font(DS.Font.bodyStrong)
                                        .lineLimit(1)
                                    if app.isHomebrew {
                                        DSStatusPill(text: "Brew", color: DS.Colors.warning)
                                    }
                                    Spacer()
                                    Text(app.displaySize)
                                        .font(DS.Font.captionStrong.monospacedDigit())
                                        .foregroundStyle(isSelected ? NavigationSection.applications.accentColor : DS.Colors.textSecondary)
                                        .lineLimit(1)
                                        .fixedSize(horizontal: true, vertical: false)
                                }

                                // Visual size proportion bar
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(DS.Surface.track)
                                        Capsule()
                                            .fill(NavigationSection.applications.accentColor.opacity(isSelected ? 0.9 : 0.55))
                                            .frame(width: max(3, geo.size.width * CGFloat(min(1, sizeRatio))))
                                    }
                                }
                                .frame(height: 4)
                            }
                        }
                        .padding(.vertical, 5)
                        .padding(.horizontal, DS.Space.xs)
                        .background(
                            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                .fill(isSelected ? NavigationSection.applications.accentColor.opacity(0.14) : .clear)
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            state.selectedAppID = app.id
                            Task { await state.previewUninstall(app: app, dataMode: dataMode) }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }

                if !checkedAppIDs.isEmpty {
                    Divider()
                    HStack {
                        Text("\(checkedAppIDs.count) app(s) checked")
                            .font(DS.Font.bodyStrong)
                            .lineLimit(1)
                        Spacer()
                        Button("Clear") { checkedAppIDs.removeAll() }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        Button("Uninstall Selected") {
                            pendingUninstallApps = state.installedApps.filter { checkedAppIDs.contains($0.id) }
                            showUninstallConfirm = true
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.danger, compact: true))
                        .disabled(state.isUninstalling)
                    }
                    .padding(DS.Space.sm)
                    .background(DS.Surface.cardElevated)
                }
            }
            .frame(minWidth: 360, idealWidth: 440)

            // Right: Visual Inspector
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.md) {
                    if let banner = state.uninstallBannerMessage {
                        DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.success) {
                            Label(banner, systemImage: "checkmark.circle.fill")
                                .font(DS.Font.bodyStrong)
                                .foregroundStyle(DS.Colors.success)
                        }
                    }

                    if state.isUninstalling || !state.uninstallLiveLines.isEmpty {
                        LiveConsoleDrawer(
                            title: state.isUninstalling ? "Uninstalling..." : "Last Uninstall Log",
                            lines: state.uninstallLiveLines,
                            isRunning: state.isUninstalling
                        )
                    }

                    if let app = selectedApp {
                        appInspectorCard(app)
                    } else {
                        DSTokenCard(padding: DS.Space.xxl, accentGlow: NavigationSection.applications.accentColor) {
                            VStack(spacing: DS.Space.sm) {
                                DSVisualMedallion(icon: "square.stack.3d.up.fill", accent: NavigationSection.applications.accentColor, size: 78)
                                Text("Click Any App to Inspect Leftovers")
                                    .font(DS.Font.sectionTitle)
                                Text("Mole automatically traces every cache, preference plist, Application Support directory, sandbox container, and LaunchAgent before removing anything.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 340)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(DS.Space.lg)
            }
            .frame(minWidth: 340, maxWidth: .infinity)
        }
    }

    private func appInspectorCard(_ app: InstalledAppItem) -> some View {
        VStack(alignment: .leading, spacing: DS.Space.md) {
            DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.applications.accentColor) {
                VStack(alignment: .leading, spacing: DS.Space.md) {
                    HStack(spacing: DS.Space.md) {
                        AppIconView(path: app.path, size: 60)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(app.name)
                                .font(DS.Font.sectionTitle)
                                .lineLimit(1)
                            Text(app.bundleId)
                                .font(DS.Font.monoSmall)
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: DS.Space.xs) {
                                    DSStatusPill(text: app.displaySize, color: NavigationSection.applications.accentColor)
                                    DSStatusPill(text: app.source, color: app.isHomebrew ? DS.Colors.warning : DS.Colors.slate)
                                    DSStatusPill(text: permanentDelete ? "Permanent" : "Safe Trash", color: permanentDelete ? DS.Colors.danger : DS.Colors.success)
                                }
                            }
                        }
                        Spacer()
                        Button {
                            state.revealInFinder(app.path)
                        } label: {
                            Image(systemName: "folder")
                        }
                        .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        .help("Reveal in Finder")
                    }

                    Divider()

                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        Text("Data to remove")
                            .font(DS.Font.micro)
                            .foregroundStyle(DS.Colors.textMuted)
                        Picker("", selection: $dataMode) {
                            ForEach(UninstallDataMode.allCases) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: dataMode) { _, newMode in
                            Task { await state.previewUninstall(app: app, dataMode: newMode) }
                        }
                        Text(dataMode.explanation)
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                    }

                    Toggle("Delete immediately (skip Trash — cannot be undone)", isOn: $permanentDelete)
                        .font(DS.Font.caption)
                        .toggleStyle(.switch)

                    Button {
                        pendingUninstallApps = [app]
                        showUninstallConfirm = true
                    } label: {
                        HStack {
                            Image(systemName: permanentDelete ? "trash.slash.fill" : "trash.fill")
                            Text(permanentDelete ? "Permanently Uninstall \(app.name)" : "Uninstall \(app.name) to Trash")
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.danger))
                    .disabled(state.isUninstalling || state.isPreviewingUninstall || state.uninstallPreview?.appPath != app.path)
                }
            }

            DSTokenCard(padding: DS.Space.md) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("App files and leftovers", systemImage: "doc.on.doc.fill")
                            .font(DS.Font.cardTitle)
                        Spacer()
                        if state.isPreviewingUninstall {
                            ProgressView().controlSize(.small)
                        } else if let preview = state.uninstallPreview, preview.appPath == app.path {
                            DSStatusPill(text: "\(preview.relatedPaths.count) items", color: NavigationSection.applications.accentColor)
                        }
                    }

                    if state.isPreviewingUninstall {
                        Text("Tracing Library caches, preferences, containers, receipts & LaunchAgents...")
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .padding(.vertical, DS.Space.xs)
                    } else if let preview = state.uninstallPreview, preview.appPath == app.path {
                        if preview.relatedPaths.isEmpty {
                            Text("No external leftovers detected — only the app bundle will be removed.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        } else {
                            LazyVStack(alignment: .leading, spacing: 6) {
                                ForEach(preview.relatedPaths, id: \.self) { item in
                                    HStack(spacing: DS.Space.xs) {
                                        Image(systemName: iconForLeftover(item))
                                            .font(.system(size: 11))
                                            .foregroundStyle(NavigationSection.applications.accentColor)
                                            .frame(width: 16)
                                        Text(item)
                                            .font(DS.Font.monoSmall)
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                        Spacer()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func iconForLeftover(_ line: String) -> String {
        if line.contains(".app") { return "app.fill" }
        if line.contains("Caches") { return "memorychip" }
        if line.contains("Preferences") || line.contains(".plist") { return "slider.horizontal.3" }
        if line.contains("LaunchAgents") { return "bolt.fill" }
        if line.contains("Containers") { return "shippingbox.fill" }
        return "folder.fill"
    }

    // MARK: - Visual Universal App Slimmer Tab

    private var slimmerContent: some View {
        let totalBytes = state.slimCandidates.reduce(Int64(0)) { $0 + $1.intelBytes }
        let selectedBytes = state.slimCandidates
            .filter { selectedSlimPaths.contains($0.path) && !$0.isRunning }
            .reduce(Int64(0)) { $0 + $1.intelBytes }
        let maxIntel = max(1, state.slimCandidates.first?.intelBytes ?? 1)

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.md) {
                DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.applications.accentColor) {
                    HStack(spacing: DS.Space.lg) {
                        DSVisualRingGauge(
                            progress: state.slimCandidates.isEmpty ? 0.02 : 1.0,
                            color: NavigationSection.applications.accentColor,
                            secondaryColor: DS.Colors.brandPrimary,
                            lineWidth: 10,
                            valueText: DS.Format.bytes(totalBytes),
                            labelText: "Intel Code",
                            size: 112
                        )

                        VStack(alignment: .leading, spacing: DS.Space.xs) {
                            Text("Apple Silicon App Slimmer")
                                .font(DS.Font.sectionTitle)
                            Text("Universal macOS apps carry a second Intel (x86_64) binary that never runs on Apple Silicon. Mole slims a clone, verifies code signatures & Gatekeeper, swaps it in, and sends the original to Trash.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: DS.Space.xs) {
                                    Button {
                                        Task { await state.scanSlimCandidates() }
                                    } label: {
                                        Label(state.isScanningSlim ? "Scanning..." : "Scan Universal Apps", systemImage: "magnifyingglass")
                                    }
                                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                                    .disabled(state.isScanningSlim || state.isSlimming)

                                    Button("Select All Eligible") {
                                        selectedSlimPaths = Set(state.slimCandidates.filter { !$0.isRunning }.map(\.path))
                                    }
                                    .buttonStyle(DSSecondaryButtonStyle(compact: true))
                                    .disabled(state.slimCandidates.isEmpty)

                                    Button {
                                        showSlimConfirm = true
                                    } label: {
                                        Label(
                                            selectedBytes > 0 ? "Slim Selected (\(DS.Format.bytes(selectedBytes)))" : "Slim Selected",
                                            systemImage: "scissors"
                                        )
                                    }
                                    .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.applications.accentColor, compact: true))
                                    .disabled(selectedSlimPaths.isEmpty || state.isSlimming)
                                }
                            }
                            .padding(.top, DS.Space.xxs)
                        }
                        Spacer()
                    }
                }

                if let banner = state.slimBannerMessage {
                    DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.brandSecondary) {
                        Label(banner, systemImage: "info.circle.fill")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.brandSecondary)
                    }
                }

                if state.isSlimming || !state.slimLiveLines.isEmpty {
                    LiveConsoleDrawer(
                        title: state.isSlimming ? "Slimming Universal Apps..." : "Slim Output",
                        lines: state.slimLiveLines,
                        isRunning: state.isSlimming
                    )
                }

                if state.isScanningSlim {
                    DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.applications.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.applications.accentColor,
                            icon: "scissors",
                            title: "Inspecting Universal App Binaries...",
                            subtitle: "Analyzing Mach-O fat headers, code signatures, and Gatekeeper assessments"
                        )
                    }
                } else if state.slimCandidates.isEmpty {
                    DSTokenCard(padding: DS.Space.xl) {
                        VStack(spacing: DS.Space.sm) {
                            DSVisualMedallion(icon: "checkmark.seal.fill", accent: DS.Colors.success, size: 74)
                            Text("All Scanned Apps Are Native Apple Silicon")
                                .font(DS.Font.sectionTitle)
                            Text("Click Scan Universal Apps above to check /Applications for removable x86_64 code.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                } else {
                    LazyVStack(spacing: DS.Space.xs) {
                        ForEach(state.slimCandidates) { candidate in
                            let ratio = Double(candidate.intelBytes) / Double(maxIntel)
                            DSTokenCard(padding: DS.Space.sm + 2, interactive: true) {
                                HStack(spacing: DS.Space.sm) {
                                    Toggle("", isOn: Binding(
                                        get: { selectedSlimPaths.contains(candidate.path) },
                                        set: { isOn in
                                            if isOn { selectedSlimPaths.insert(candidate.path) }
                                            else { selectedSlimPaths.remove(candidate.path) }
                                        }
                                    ))
                                    .labelsHidden()
                                    .toggleStyle(.checkbox)
                                    .disabled(candidate.isRunning)

                                    AppIconView(path: candidate.path, size: 34)

                                    VStack(alignment: .leading, spacing: 5) {
                                        HStack(spacing: DS.Space.xs) {
                                            Text(candidate.name)
                                                .font(DS.Font.bodyStrong)
                                                .lineLimit(1)
                                            if candidate.isRunning {
                                                DSStatusPill(text: "Running — quit to slim", color: DS.Colors.warning)
                                            } else {
                                                DSStatusPill(text: "arm64 + x86_64", color: DS.Colors.brandPrimary)
                                            }
                                            Spacer()
                                            Text("Reclaim \(candidate.formattedSize)")
                                                .font(DS.Font.bodyStrong.monospacedDigit())
                                                .foregroundStyle(NavigationSection.applications.accentColor)
                                                .lineLimit(1)
                                                .fixedSize(horizontal: true, vertical: false)
                                        }

                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(DS.Surface.track)
                                                Capsule()
                                                    .fill(
                                                        LinearGradient(
                                                            colors: [NavigationSection.applications.accentColor, DS.Colors.brandPrimary],
                                                            startPoint: .leading,
                                                            endPoint: .trailing
                                                        )
                                                    )
                                                    .frame(width: max(6, geo.size.width * CGFloat(min(1, ratio))))
                                            }
                                        }
                                        .frame(height: 6)
                                    }

                                    Button {
                                        state.revealInFinder(candidate.path)
                                    } label: {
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
