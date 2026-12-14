import SwiftUI
import AppKit

struct SystemJunkView: View {
    @Environment(AppState.self) private var state
    @State private var searchText: String = ""
    @State private var selectedCategoryID: String? = nil
    @State private var expandedCategories: Set<String> = []
    @State private var showCleanConfirmation: Bool = false
    @State private var confirmationDate: Date?
    @State private var selectedExternalVolume: String? = nil

    var body: some View {
        Group {
            if state.isCleanScanning || state.isCleanRunning {
                activePulseStage
            } else if let preview = state.cleanPreview {
                previewResultsStage(preview)
            } else if let summary = state.cleanLastSummary {
                completedStage(summary)
            } else {
                readyHeroStage
            }
        }
        .onChange(of: state.cleanPreview?.generatedAt) { _, _ in
            if state.cleanPreview == nil {
                searchText = ""
                expandedCategories.removeAll()
                selectedCategoryID = nil
            } else if let selectedCategoryID,
                      state.cleanPreview?.categories.contains(where: { $0.id == selectedCategoryID }) != true {
                self.selectedCategoryID = nil
            }
        }
        .confirmationDialog(
            "Clean all unprotected items?",
            isPresented: $showCleanConfirmation,
            titleVisibility: .visible
        ) {
            Button("Clean Now", role: .destructive) {
                if let date = confirmationDate { Task { await state.runSystemClean(reviewedAt: date) } }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            if let preview = state.cleanPreview {
                Text("Target — \(state.reviewedScope.label). Mole will scan again and remove unprotected items across all categories, including those hidden by filters. The estimate is \(preview.potentialLabel) and may change.")
            } else {
                Text("Moler will safely clear caches, logs, and orphaned leftovers while respecting your whitelist.")
            }
        }
    }

    private var readyHeroStage: some View {
        @Bindable var settings = state
        let target = CleanupScope(includeSystem: state.cleanIncludeSystem, externalVolume: selectedExternalVolume, basic: state.basicScan)
        return WorkshopScene(section: .systemJunk, headline: "Sort out\nthe clutter.",
                             explanation: selectedExternalVolume == nil
                                ? "Preview app caches, logs and leftover files. Protect the ones you want to keep."
                                : "Check the selected drive for hidden macOS metadata before removing anything.",
                             tip: "Filters only change what you see. Use the shield in your preview to keep a file.") {
            DSScanButton(title: "Preview cleanup", section: .systemJunk, isDisabled: state.isSmartScanning) {
                Task { await state.scanSystemJunk(includeSystem: target.includeSystem, externalVolume: target.externalVolume) }
            }
        } footer: {
            VStack(alignment: .leading, spacing: 12) {
                if let error = state.cleanError {
                    Text(error).font(DS.Font.captionStrong).foregroundStyle(DS.Colors.warning).lineLimit(2)
                }
                HStack {
                    Text("Scan options").font(DS.Font.sectionTitle)
                    Spacer()
                    if selectedExternalVolume == nil { ScanAccessToggle() }
                }
                HStack(spacing: 14) {
                    Image(systemName: selectedExternalVolume == nil ? "desktopcomputer" : "externaldrive.fill")
                        .font(.title2).foregroundStyle(DS.Colors.brandSecondary)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(target.label).font(DS.Font.bodyStrong).lineLimit(1).truncationMode(.middle)
                        if selectedExternalVolume == nil {
                            if state.basicScan {
                                Text("Private folders skipped").font(DS.Font.caption)
                            } else {
                                Toggle("Include system caches (admin)", isOn: $settings.cleanIncludeSystem)
                                    .font(DS.Font.caption)
                            }
                        } else {
                            Text("External drive only").font(DS.Font.caption)
                        }
                    }
                    Spacer()
                    Button(selectedExternalVolume == nil ? "Choose external drive…" : "Switch to this Mac") {
                        if selectedExternalVolume == nil { pickExternalVolume() } else { selectedExternalVolume = nil }
                    }.buttonStyle(DSSecondaryButtonStyle(compact: true))
                }
                .padding(20)
                .background(DS.Surface.card, in: RoundedRectangle(cornerRadius: 18))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(DS.Surface.borderSubtle))
            }
        }
    }

    // MARK: - Active Scan / Clean Pulse

    private var activePulseStage: some View {
        VStack(spacing: DS.Space.lg) {
            Spacer()
            DSScanRadarPulse(
                accent: NavigationSection.systemJunk.accentColor,
                icon: state.isCleanRunning ? "sparkles" : "magnifyingglass",
                title: state.isCleanRunning ? "Cleaning System Junk..." : "Scanning Caches & Leftovers...",
                subtitle: state.cleanLiveLines.last ?? "Inspecting user caches, browser data, developer tools & app leftovers"
            )
            if !state.cleanLiveLines.isEmpty {
                LiveConsoleDrawer(
                    title: state.isCleanRunning ? "Live Cleanup Log" : "Scan Output",
                    lines: state.cleanLiveLines,
                    isRunning: true
                )
                .frame(maxWidth: 640)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(DS.Space.page)
    }

    // MARK: - Completed Summary Stage

    private func completedStage(_ summary: CleanRunSummary) -> some View {
        VStack(spacing: DS.Space.lg) {
            Spacer()
            DSVisualRingGauge(
                progress: 1.0,
                color: summary.succeeded ? DS.Colors.success : DS.Colors.warning,
                secondaryColor: DS.Colors.brandSecondary,
                lineWidth: 12,
                valueText: summary.succeeded ? "✓" : "!",
                labelText: summary.succeeded ? "Cleaned" : "Incomplete",
                size: 132
            )
            Text(summary.heading)
                .font(DS.Font.heroTitle)
                .foregroundStyle(.white)
            HStack(spacing: DS.Space.md) {
                DSStatusPill(text: "Removed: \(summary.removedText)", color: DS.Colors.success, icon: "sparkles")
                if !summary.freeSpaceText.isEmpty {
                    DSStatusPill(text: "Free: \(summary.freeSpaceText)", color: DS.Colors.brandSecondary, icon: "internaldrive.fill")
                }
            }
            if !state.cleanLiveLines.isEmpty {
                LiveConsoleDrawer(title: "Cleanup Details", lines: state.cleanLiveLines, isRunning: false)
                    .frame(maxWidth: 640)
            }
            Spacer()
            DSScanButton(title: "Scan again", section: .systemJunk) {
                state.cleanLastSummary = nil
                Task {
                    await state.scanSystemJunk(
                        includeSystem: state.reviewedScope.includeSystem,
                        externalVolume: state.reviewedScope.externalVolume, basic: state.reviewedScope.basic
                    )
                }
            }
            .padding(.bottom, DS.Space.xxl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(DS.Space.page)
    }

    // MARK: - Visual Results Stage (Donut + Expandable Categories)

    private func previewResultsStage(_ preview: CleanPreviewReport) -> some View {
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

        return ScrollView {
            LazyVStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "Cleanup Preview",
                    subtitle: state.reviewedScope.label + " · Use the shield to keep an item.",
                    icon: NavigationSection.systemJunk.icon,
                    accent: NavigationSection.systemJunk.accentColor
                ) {
                    HStack(spacing: DS.Space.xs) {
                        Button {
                            Task {
                                await state.scanSystemJunk(
                                    includeSystem: state.reviewedScope.includeSystem,
                                    externalVolume: state.reviewedScope.externalVolume, basic: state.reviewedScope.basic
                                )
                            }
                        } label: {
                            Label("Rescan", systemImage: "arrow.clockwise")
                        }
                        .disabled(state.isSmartScanning)
                        .buttonStyle(DSSecondaryButtonStyle(compact: true))

                        Button {
                            confirmationDate = preview.generatedAt
                            showCleanConfirmation = true
                        } label: {
                            Label("Clean all · \(preview.potentialLabel)", systemImage: "sparkles")
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.systemJunk.accentColor, compact: true))
                        .disabled(preview.categories.isEmpty || state.isSmartScanning)
                    }
                }

                HStack {
                    Button("Change scan options") { state.resetCleanup() }
                        .buttonStyle(.link).disabled(state.isSmartScanning)
                    Spacer()
                    if preview.categories.isEmpty { Text("No unprotected items found.") }
                }
                // Donut Chart Breakdown
                DSTokenCard(padding: DS.Space.xl, accentGlow: NavigationSection.systemJunk.accentColor) {
                    VStack(alignment: .leading, spacing: DS.Space.md) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Space by category")
                                    .font(DS.Font.sectionTitle)
                                    .foregroundStyle(.white)
                                Text("Filters change the list only. Cleanup includes all unprotected categories.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)
                            }
                            Spacer()
                            if selectedCategoryID != nil {
                                Button("Show All") {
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

                // Search input
                HStack(spacing: DS.Space.xs) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(DS.Colors.textSecondary)
                    TextField("Filter caches, apps, or folder paths...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(DS.Font.body)
                        .foregroundStyle(.white)
                    if !searchText.isEmpty {
                        Button { searchText = "" } label: {
                            Image(systemName: "xmark.circle.fill").foregroundStyle(DS.Colors.textSecondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(DS.Space.sm - 2)
                .background(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous).fill(DS.Surface.card))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous).strokeBorder(DS.Surface.borderSubtle, lineWidth: 1))

                if filteredCategories.isEmpty {
                    DSTokenCard(padding: DS.Space.xl) {
                        Text(preview.categories.isEmpty ? "No items found for this scan." : "No items match your filter.")
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .frame(maxWidth: .infinity)
                    }
                } else {
                    ForEach(filteredCategories) { group in
                        let idx = preview.categories.firstIndex(where: { $0.id == group.id }) ?? 0
                        categoryCard(group, maxBytes: max(1, preview.totalBytes), color: DS.Colors.chartColor(at: idx))
                    }
                }
            }
            .padding(DS.Space.page)
            .padding(.top, DS.Space.sm)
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
                                .fill(color.opacity(0.22))
                                .frame(width: 34, height: 34)
                            Image(systemName: group.icon)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(.white)
                        }

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: DS.Space.xs) {
                                Text(group.name)
                                    .font(DS.Font.cardTitle)
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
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
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Rectangle().fill(DS.Surface.borderSubtle).frame(height: 1)
                    let maxItemBytes = max(1, group.items.first?.estimatedBytes ?? 1)
                    LazyVStack(alignment: .leading, spacing: DS.Space.xs) {
                        ForEach(group.items) { item in
                            HStack(spacing: DS.Space.sm) {
                                AppIconView(path: item.path, size: 22)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.displayName)
                                        .font(DS.Font.bodyStrong)
                                        .foregroundStyle(.white)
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
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(DS.Surface.track)
                                        Capsule()
                                            .fill(color.opacity(0.82))
                                            .frame(width: max(3, geo.size.width * CGFloat(Double(item.estimatedBytes) / Double(maxItemBytes))))
                                    }
                                }
                                .frame(width: 56, height: 5)

                                Text(item.sizeText)
                                    .font(DS.Font.captionStrong.monospacedDigit())
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .frame(minWidth: 68, alignment: .trailing)

                                Button { state.revealInFinder(item.path) } label: {
                                    Image(systemName: "folder").foregroundStyle(DS.Colors.textSecondary)
                                }
                                .buttonStyle(.borderless)
                                .help("Reveal in Finder")

                                Button {
                                    Task { await state.protectJunkPath(item.path) }
                                } label: {
                                    Image(systemName: "shield.lefthalf.filled")
                                        .foregroundStyle(DS.Colors.brandSecondary)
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
