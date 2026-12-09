import SwiftUI
import AppKit

struct SystemJunkView: View {
    @Environment(AppState.self) private var state
    @State private var searchText: String = ""
    @State private var selectedCategoryID: String? = nil
    @State private var expandedCategories: Set<String> = []
    @State private var showCleanConfirmation: Bool = false
    @State private var selectedExternalVolume: String? = nil

    private var currentFlowStep: Int {
        if state.cleanLastSummary != nil && state.cleanPreview == nil { return 3 }
        if state.isCleanRunning { return 2 }
        if state.cleanPreview != nil { return 1 }
        return 0
    }

    var body: some View {
        @Bindable var bindableState = state

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "System Junk",
                    subtitle: "Visually inspect every cache, log, and app leftover before removing a single byte.",
                    icon: NavigationSection.systemJunk.icon,
                    accent: NavigationSection.systemJunk.accentColor
                ) {
                    HStack(spacing: DS.Space.xs) {
                        Button {
                            Task {
                                await state.scanSystemJunk(
                                    includeSystem: state.cleanIncludeSystem,
                                    externalVolume: selectedExternalVolume
                                )
                            }
                        } label: {
                            Label(state.isCleanScanning ? "Scanning..." : "Preview Scan", systemImage: "magnifyingglass")
                        }
                        .buttonStyle(DSSecondaryButtonStyle())
                        .disabled(state.isCleanScanning || state.isCleanRunning)

                        Button {
                            showCleanConfirmation = true
                        } label: {
                            HStack(spacing: DS.Space.xs) {
                                Image(systemName: "sparkles")
                                Text(state.isCleanRunning ? "Cleaning..." : "Clean Now")
                            }
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.systemJunk.accentColor))
                        .disabled(state.isCleanScanning || state.isCleanRunning)
                    }
                }

                // Intuitive 3-Step Flow Ribbon
                DSFlowStepRibbon(
                    steps: [
                        .init(id: 0, title: "1. Dry-Run Scan", icon: "magnifyingglass"),
                        .init(id: 1, title: "2. Review & Protect", icon: "shield.lefthalf.filled"),
                        .init(id: 2, title: "3. Clean Safely", icon: "sparkles")
                    ],
                    currentStep: currentFlowStep,
                    accent: NavigationSection.systemJunk.accentColor
                )

                // Options Bar
                DSTokenCard(padding: DS.Space.md) {
                    HStack(spacing: DS.Space.lg) {
                        Toggle(isOn: $bindableState.cleanIncludeSystem) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Include System Caches & Snapshots (Admin)")
                                    .font(DS.Font.bodyStrong)
                                Text("Requests macOS admin access to include system-level caches and logs.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                        }
                        .toggleStyle(.switch)

                        Spacer()
                        Divider().frame(height: 28)

                        if let vol = selectedExternalVolume {
                            DSStatusPill(text: URL(fileURLWithPath: vol).lastPathComponent, color: DS.Colors.brandSecondary, icon: "externaldrive.fill")
                            Button("Clear") { selectedExternalVolume = nil }
                                .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        } else {
                            Button {
                                pickExternalVolume()
                            } label: {
                                Label("External Drive...", systemImage: "externaldrive")
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        }
                    }
                }

                if let error = state.cleanError {
                    DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.danger) {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.danger)
                    }
                }

                if state.isCleanScanning || state.isCleanRunning {
                    DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.systemJunk.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.systemJunk.accentColor,
                            icon: state.isCleanRunning ? "sparkles" : "magnifyingglass",
                            title: state.isCleanRunning ? "Cleaning System Junk..." : "Scanning Caches & Leftovers...",
                            subtitle: state.cleanLiveLines.last ?? "Inspecting user caches, browser data, developer tools & app leftovers"
                        )
                    }
                }

                if let summary = state.cleanLastSummary {
                    cleanSummaryCard(summary)
                }

                if state.isCleanScanning || state.isCleanRunning || !state.cleanLiveLines.isEmpty {
                    LiveConsoleDrawer(
                        title: state.isCleanRunning ? "Live Cleanup Log" : "Mole Output Details",
                        lines: state.cleanLiveLines,
                        isRunning: state.isCleanScanning || state.isCleanRunning
                    )
                }

                if let preview = state.cleanPreview, !state.isCleanScanning {
                    visualPreviewSection(preview)
                } else if !state.isCleanScanning && !state.isCleanRunning && state.cleanLastSummary == nil {
                    emptyVisualStage
                }
            }
            .padding(DS.Space.page)
        }
        .confirmationDialog(
            "Clean System Junk Now?",
            isPresented: $showCleanConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clean Now", role: .destructive) {
                Task { await state.runSystemClean(externalVolume: selectedExternalVolume) }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let preview = state.cleanPreview {
                Text("Mole will remove approximately \(preview.potentialLabel) across \(preview.categories.count) categories. Your protected whitelist items are skipped automatically.")
            } else {
                Text("Mole will safely clear caches, logs, and orphaned leftovers while respecting your whitelist.")
            }
        }
    }

    private func visualPreviewSection(_ preview: CleanPreviewReport) -> some View {
        let donutSlices: [DSDonutSlice] = preview.categories.enumerated().map { idx, cat in
            DSDonutSlice(
                id: cat.id,
                label: cat.name,
                value: Double(max(1, cat.nonOverlappingBytes)),
                valueText: DS.Format.bytes(cat.nonOverlappingBytes),
                color: DS.Colors.chartColor(at: idx)
            )
        }

        let filteredCategories = preview.categories.compactMap { group -> CleanCategoryGroup? in
            if let sel = selectedCategoryID, group.id != sel { return nil }
            if searchText.isEmpty { return group }
            let matching = group.items.filter {
                $0.path.localizedCaseInsensitiveContains(searchText) ||
                group.name.localizedCaseInsensitiveContains(searchText)
            }
            return matching.isEmpty ? nil : CleanCategoryGroup(id: group.id, name: group.name, items: matching)
        }

        return VStack(alignment: .leading, spacing: DS.Space.md) {
            // Interactive Donut Chart Card
            DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.systemJunk.accentColor) {
                VStack(alignment: .leading, spacing: DS.Space.md) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Visual Junk Breakdown")
                                .font(DS.Font.sectionTitle)
                            Text("Click any slice or category in the legend to filter. Hover the shield icon on any path to protect it.")
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        Spacer()
                        if selectedCategoryID != nil {
                            Button("Show All Categories") {
                                withAnimation(DS.Motion.snappy) { selectedCategoryID = nil }
                            }
                            .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        }
                    }

                    DSDonutChartView(
                        slices: donutSlices,
                        centerTitle: preview.potentialLabel,
                        centerSubtitle: "\(preview.totalItems) items",
                        selectedID: selectedCategoryID
                    ) { tapped in
                        withAnimation(DS.Motion.snappy) {
                            selectedCategoryID = tapped
                            if let tapped { expandedCategories.insert(tapped) }
                        }
                    }
                }
            }

            // Search bar
            HStack(spacing: DS.Space.xs) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(DS.Colors.textSecondary)
                TextField("Filter caches, apps, or folder paths...", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(DS.Font.body)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(DS.Space.sm - 2)
            .background(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous).fill(DS.Surface.card))
            .overlay(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous).strokeBorder(DS.Surface.borderSubtle, lineWidth: 1))

            if filteredCategories.isEmpty {
                DSTokenCard(padding: DS.Space.xl) {
                    Text(preview.categories.isEmpty ? "Your Mac is already sparkling clean!" : "No items match your filter.")
                        .font(DS.Font.body)
                        .foregroundStyle(DS.Colors.textSecondary)
                        .frame(maxWidth: .infinity)
                }
            } else {
                ForEach(Array(filteredCategories.enumerated()), id: \.element.id) { idx, group in
                    categoryCard(group, maxBytes: max(1, preview.totalBytes), color: DS.Colors.chartColor(at: idx))
                }
            }
        }
    }

    private func categoryCard(_ group: CleanCategoryGroup, maxBytes: Int64, color: Color) -> some View {
        let isExpanded = expandedCategories.contains(group.id) || !searchText.isEmpty || selectedCategoryID == group.id
        let ratio = min(1.0, max(0.02, Double(group.nonOverlappingBytes) / Double(maxBytes)))

        return DSTokenCard(padding: DS.Space.md, interactive: true) {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                Button {
                    withAnimation(DS.Motion.snappy) {
                        if expandedCategories.contains(group.id) {
                            expandedCategories.remove(group.id)
                        } else {
                            expandedCategories.insert(group.id)
                        }
                    }
                } label: {
                    HStack(spacing: DS.Space.sm) {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                .fill(color.opacity(0.16))
                                .frame(width: 34, height: 34)
                            Image(systemName: group.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(color)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: DS.Space.xs) {
                                Text(group.name)
                                    .font(DS.Font.cardTitle)
                                DSStatusPill(text: "\(group.items.count) items", color: color)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(DS.Surface.track)
                                    Capsule()
                                        .fill(color)
                                        .frame(width: geo.size.width * ratio)
                                }
                            }
                            .frame(height: DS.Size.barHeightSM + 1)
                        }

                        Spacer(minLength: DS.Space.sm)

                        Text(DS.Format.bytes(group.nonOverlappingBytes))
                            .font(DS.Font.cardTitle.monospacedDigit())
                            .foregroundStyle(color)

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Divider()
                    let maxItemBytes = max(1, group.items.first?.estimatedBytes ?? 1)
                    LazyVStack(alignment: .leading, spacing: DS.Space.xs) {
                        ForEach(group.items.prefix(120)) { item in
                            HStack(spacing: DS.Space.sm) {
                                AppIconView(path: item.path, size: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.displayName)
                                        .font(DS.Font.bodyStrong)
                                        .lineLimit(1)
                                    Text(item.tildePath)
                                        .font(DS.Font.monoSmall)
                                        .foregroundStyle(DS.Colors.textSecondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                Spacer()
                                if item.coveredBy != nil {
                                    DSStatusPill(text: "Included above", color: DS.Colors.slate)
                                }
                                // Proportional mini size bar
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(DS.Surface.track)
                                        Capsule()
                                            .fill(color.opacity(0.75))
                                            .frame(width: max(3, geo.size.width * CGFloat(Double(item.estimatedBytes) / Double(maxItemBytes))))
                                    }
                                }
                                .frame(width: 56, height: 5)

                                Text(item.sizeText)
                                    .font(DS.Font.captionStrong.monospacedDigit())
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .frame(minWidth: 66, alignment: .trailing)

                                Button { state.revealInFinder(item.path) } label: {
                                    Image(systemName: "folder")
                                }
                                .buttonStyle(.borderless)
                                .help("Reveal in Finder")

                                Button {
                                    Task { await state.protectJunkPath(item.path) }
                                } label: {
                                    Image(systemName: "shield.lefthalf.filled")
                                        .foregroundStyle(DS.Colors.brandPrimary)
                                }
                                .buttonStyle(.borderless)
                                .help("Protect in Whitelist")
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
        }
    }

    private func cleanSummaryCard(_ summary: CleanRunSummary) -> some View {
        DSTokenCard(padding: DS.Space.lg, accentGlow: summary.succeeded ? DS.Colors.success : DS.Colors.warning) {
            HStack(spacing: DS.Space.md) {
                DSVisualRingGauge(
                    progress: 1.0,
                    color: summary.succeeded ? DS.Colors.success : DS.Colors.warning,
                    lineWidth: 8,
                    valueText: "✓",
                    labelText: "Cleaned",
                    size: 76
                )
                VStack(alignment: .leading, spacing: 4) {
                    Text(summary.heading)
                        .font(DS.Font.sectionTitle)
                    HStack(spacing: DS.Space.md) {
                        Text("Freed: \(summary.removedText)")
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(DS.Colors.success)
                        if !summary.freeSpaceText.isEmpty {
                            Text("Free Space: \(summary.freeSpaceText)")
                                .font(DS.Font.body)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                    }
                }
                Spacer()
                Button("Scan Again") {
                    Task { await state.scanSystemJunk(includeSystem: state.cleanIncludeSystem, externalVolume: selectedExternalVolume) }
                }
                .buttonStyle(DSSecondaryButtonStyle(compact: true))
            }
        }
    }

    private var emptyVisualStage: some View {
        DSTokenCard(padding: DS.Space.xxl, accentGlow: NavigationSection.systemJunk.accentColor) {
            VStack(spacing: DS.Space.md) {
                DSMolerMascotView(
                    pose: .sweeping,
                    size: 112,
                    accent: NavigationSection.systemJunk.accentColor,
                    animated: true
                )
                Text("Preview Everything Before Deleting")
                    .font(DS.Font.sectionTitle)
                Text("Run a safe dry-run scan to visualize reclaimable caches, browser junk, Xcode builds, and orphaned leftovers in an interactive breakdown chart.")
                    .font(DS.Font.body)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 460)
                Button {
                    Task { await state.scanSystemJunk(includeSystem: state.cleanIncludeSystem, externalVolume: selectedExternalVolume) }
                } label: {
                    Label("Start Visual Dry-Run Scan", systemImage: "magnifyingglass")
                }
                .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.systemJunk.accentColor))
                .padding(.top, DS.Space.xxs)
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func pickExternalVolume() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: "/Volumes")
        panel.message = "Select an external volume to clean macOS metadata (.DS_Store, ._ files)"
        if panel.runModal() == .OK, let url = panel.url {
            selectedExternalVolume = url.path
        }
    }
}
