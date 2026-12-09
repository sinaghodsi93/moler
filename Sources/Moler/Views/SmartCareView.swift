import SwiftUI

struct SmartCareView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                heroStage

                if !state.hasFullDiskAccess {
                    fullDiskAccessBanner
                }

                liveVisualGaugesRow

                if let disk = state.status?.primaryDisk {
                    storageOverviewBar(disk)
                }

                careModulesSection
            }
            .padding(DS.Space.page)
        }
    }

    // MARK: - Hero Visual Stage

    private var heroStage: some View {
        let score = state.status?.healthScore ?? 0
        let scoreMsg = state.status?.healthScoreMsg ?? "Ready"
        let hw = state.status?.hardware
        let accent = score > 0 ? DS.Colors.health(for: score) : DS.Colors.brandPrimary

        return DSTokenCard(padding: DS.Space.xl, accentGlow: accent) {
            if state.isSmartScanning {
                DSScanRadarPulse(
                    accent: DS.Colors.brandPrimary,
                    icon: "sparkles",
                    title: "Running Smart Care Checkup...",
                    subtitle: state.smartScanStep
                )
            } else {
                HStack(spacing: DS.Space.xl) {
                    DSVisualRingGauge(
                        progress: Double(score) / 100.0,
                        color: accent,
                        secondaryColor: DS.Colors.brandSecondary,
                        lineWidth: 13,
                        valueText: score > 0 ? "\(score)" : "—",
                        labelText: scoreMsg,
                        size: 138
                    )

                    VStack(alignment: .leading, spacing: DS.Space.sm) {
                        HStack(spacing: DS.Space.xs) {
                            Text("Smart Care")
                                .font(DS.Font.displayHero)
                            if let model = hw?.model {
                                DSStatusPill(text: model, color: DS.Colors.brandPrimary, icon: "laptopcomputer")
                            }
                            if let uptime = state.status?.uptime {
                                DSStatusPill(text: "Up \(uptime)", color: DS.Colors.brandSecondary, icon: "clock")
                            }
                        }

                        Text("Your visual Mac command center. Run a safe, non-destructive scan across junk caches, system maintenance, leftover installers, and dev artifacts.")
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)

                        if let hw {
                            HStack(spacing: DS.Space.md) {
                                if let cpu = hw.cpuModel {
                                    Label(cpu, systemImage: "cpu.fill")
                                }
                                if let ram = hw.totalRAM {
                                    Label(ram, systemImage: "memorychip.fill")
                                }
                                if let os = hw.osVersion {
                                    Label(os, systemImage: "apple.logo")
                                }
                            }
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                        }

                        HStack(spacing: DS.Space.sm) {
                            Button {
                                Task { await state.runSmartScan() }
                            } label: {
                                HStack(spacing: DS.Space.xs) {
                                    Image(systemName: "sparkles")
                                    Text(state.smartScanCompletedAt == nil ? "Run Smart Scan" : "Scan Mac Again")
                                }
                            }
                            .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary))

                            Button {
                                state.selectedSection = .spaceLens
                            } label: {
                                Label("Open Space Lens", systemImage: "chart.pie.fill")
                            }
                            .buttonStyle(DSSecondaryButtonStyle())

                            if let completed = state.smartScanCompletedAt {
                                Text("Checked \(completed.formatted(.relative(presentation: .named)))")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textMuted)
                            }
                        }
                        .padding(.top, DS.Space.xxs)
                    }

                    Spacer(minLength: DS.Space.md)

                    DSMolerMascotView(pose: .sweeping, size: 124, accent: accent, animated: true)
                }
            }
        }
    }

    // MARK: - Live Visual Telemetry Gauges

    private var liveVisualGaugesRow: some View {
        let disk = state.status?.primaryDisk
        let mem = state.status?.memory
        let cpu = state.status?.cpu
        let bat = state.status?.primaryBattery

        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: DS.Space.md), count: 4), spacing: DS.Space.md) {
            visualKPICard(
                title: "Storage Free",
                value: disk.map { DS.Format.bytes($0.freeBytes) } ?? "—",
                subtitle: disk.map { String(format: "%.0f%% used", $0.usedPercent ?? 0) } ?? "Reading...",
                progress: (disk?.usedPercent ?? 0) / 100.0,
                icon: "internaldrive.fill",
                color: DS.Colors.usage(for: disk?.usedPercent ?? 0)
            ) { state.selectedSection = .spaceLens }

            visualKPICard(
                title: "Memory",
                value: mem.map { String(format: "%.0f%%", $0.usedPercent ?? 0) } ?? "—",
                subtitle: mem.map { "\(DS.Format.bytes($0.used ?? 0)) · \((($0.pressure ?? "normal").capitalized))" } ?? "Reading...",
                progress: (mem?.usedPercent ?? 0) / 100.0,
                icon: "memorychip.fill",
                color: DS.Colors.brandPrimary
            ) { state.selectedSection = .systemHealth }

            visualKPICard(
                title: "CPU Activity",
                value: cpu.map { String(format: "%.1f%%", $0.usage ?? 0) } ?? "—",
                subtitle: cpu.map { "\($0.coreCount ?? 0) cores · Load \(String(format: "%.1f", $0.load1 ?? 0))" } ?? "Reading...",
                progress: (cpu?.usage ?? 0) / 100.0,
                icon: "cpu.fill",
                color: DS.Colors.brandSecondary
            ) { state.selectedSection = .systemHealth }

            visualKPICard(
                title: "Battery",
                value: bat.map { "\(Int($0.percent ?? 0))%" } ?? "AC",
                subtitle: bat.map { "\($0.cycleCount ?? 0) cycles · \($0.health ?? "Normal")" } ?? "Power Adapter",
                progress: (bat?.percent ?? 100) / 100.0,
                icon: "battery.100.bolt",
                color: (bat?.health?.lowercased().contains("check") ?? false) ? DS.Colors.warning : DS.Colors.success
            ) { state.selectedSection = .systemHealth }
        }
    }

    private func visualKPICard(
        title: String,
        value: String,
        subtitle: String,
        progress: Double,
        icon: String,
        color: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            DSTokenCard(padding: DS.Space.md, interactive: true) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.xs, style: .continuous)
                                .fill(color.opacity(0.16))
                                .frame(width: 26, height: 26)
                            Image(systemName: icon)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(color)
                        }
                        Text(title)
                            .font(DS.Font.captionStrong)
                            .foregroundStyle(DS.Colors.textSecondary)
                        Spacer()
                    }

                    Text(value)
                        .font(DS.Font.displayMetric)
                        .monospacedDigit()
                        .foregroundStyle(DS.Colors.textPrimary)

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.Surface.track)
                            Capsule()
                                .fill(color)
                                .frame(width: max(4, geo.size.width * CGFloat(min(1, max(0, progress)))))
                                .animation(DS.Motion.gauge, value: progress)
                        }
                    }
                    .frame(height: DS.Size.barHeightSM)

                    Text(subtitle)
                        .font(DS.Font.micro)
                        .foregroundStyle(DS.Colors.textSecondary)
                        .lineLimit(1)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Storage Visual Bar

    private func storageOverviewBar(_ disk: DiskInfo) -> some View {
        let total = Double(disk.total ?? 1)
        let used = Double(disk.used ?? 0)
        let free = Double(disk.freeBytes)
        let reclaimableJunk = Double(state.cleanPreview?.totalBytes ?? 0)
        let clutter = Double(
            state.installers.reduce(Int64(0)) { $0 + $1.sizeBytes }
            + state.purgeArtifacts.reduce(Int64(0)) { $0 + $1.sizeBytes }
        )
        let activeUsed = max(0, used - reclaimableJunk - clutter)

        var items: [DSSegmentedBarItem] = [
            DSSegmentedBarItem(id: "used", label: "Active Files & macOS", value: activeUsed, valueText: DS.Format.bytes(Int64(activeUsed)), color: DS.Colors.brandPrimary)
        ]
        if reclaimableJunk > 0 {
            items.append(DSSegmentedBarItem(id: "junk", label: "Reclaimable Junk", value: reclaimableJunk, valueText: DS.Format.bytes(Int64(reclaimableJunk)), color: DS.Colors.brandSecondary))
        }
        if clutter > 0 {
            items.append(DSSegmentedBarItem(id: "clutter", label: "Installers & Builds", value: clutter, valueText: DS.Format.bytes(Int64(clutter)), color: DS.Colors.violet))
        }
        items.append(DSSegmentedBarItem(id: "free", label: "Available", value: free, valueText: DS.Format.bytes(Int64(free)), color: DS.Colors.success.opacity(0.65)))

        return DSTokenCard(padding: DS.Space.md) {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                HStack {
                    Label("Startup Disk Visual Breakdown", systemImage: "internaldrive.fill")
                        .font(DS.Font.cardTitle)
                    Spacer()
                    Text("\(DS.Format.bytes(disk.used ?? 0)) of \(DS.Format.bytes(disk.total ?? 0))")
                        .font(DS.Font.captionStrong.monospacedDigit())
                        .foregroundStyle(DS.Colors.textSecondary)
                }
                DSSegmentedStorageBar(items: items, totalValue: total)
            }
        }
    }

    // MARK: - Visual Care Modules Grid

    private var careModulesSection: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            Text("Care Modules")
                .font(DS.Font.sectionTitle)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.Space.md), GridItem(.flexible(), spacing: DS.Space.md)], spacing: DS.Space.md) {
                let junkSize = state.cleanPreview?.potentialLabel ?? "Ready"
                let junkDetail = state.cleanPreview.map { "\($0.totalItems) reclaimable items in \($0.categories.count) categories" }
                    ?? "Caches, browser leftovers, Xcode & developer artifacts"
                careModuleCard(section: .systemJunk, metric: junkSize, detail: junkDetail, cta: state.cleanPreview == nil ? "Scan Junk" : "Review Junk")

                let appliedCount = state.optimizeTasks.filter { $0.lastOutcome == .applied }.count
                let perfMetric = state.optimizeSummary == nil ? "19 Tasks" : (appliedCount > 0 ? "\(appliedCount) Ready" : "Optimal")
                let perfDetail = state.optimizeSummary == nil
                    ? "DNS refresh, QuickLook rebuild, SQLite vacuum & diagnostics"
                    : "Previewed all enabled safe macOS maintenance tasks"
                careModuleCard(section: .performance, metric: perfMetric, detail: perfDetail, cta: "Tune Mac")

                let slimBytes = state.slimCandidates.reduce(Int64(0)) { $0 + $1.intelBytes }
                let appMetric = slimBytes > 0 ? DS.Format.bytes(slimBytes) : (state.installedApps.isEmpty ? "Apps" : "\(state.installedApps.count) Apps")
                let appDetail = slimBytes > 0
                    ? "\(state.slimCandidates.count) universal apps have removable Intel code"
                    : "Complete uninstaller with leftover cleanup + Apple Silicon slimmer"
                careModuleCard(section: .applications, metric: appMetric, detail: appDetail, cta: "Manage Apps")

                let clutterBytes = state.installers.reduce(Int64(0)) { $0 + $1.sizeBytes }
                    + state.purgeArtifacts.reduce(Int64(0)) { $0 + $1.sizeBytes }
                let clutterMetric = clutterBytes > 0 ? DS.Format.bytes(clutterBytes) : "Ready"
                let clutterDetail = clutterBytes > 0
                    ? "\(state.installers.count) installer(s) & \(state.purgeArtifacts.count) dev build folder(s)"
                    : "Forgotten .dmg/.pkg files & heavy node_modules / build folders"
                careModuleCard(section: .clutter, metric: clutterMetric, detail: clutterDetail, cta: "Inspect Clutter")
            }
        }
    }

    private func careModuleCard(section: NavigationSection, metric: String, detail: String, cta: String) -> some View {
        Button {
            state.selectedSection = section
        } label: {
            DSTokenCard(padding: DS.Space.lg, accentGlow: section.accentColor, interactive: true) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack(spacing: DS.Space.sm) {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .fill(section.accentColor.opacity(0.16))
                                .frame(width: DS.Size.iconBadgeMD, height: DS.Size.iconBadgeMD)
                            Image(systemName: section.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(section.accentColor)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(section.rawValue)
                                .font(DS.Font.cardTitle)
                                .foregroundStyle(DS.Colors.textPrimary)
                            Text(section.subtitle)
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                        }
                        Spacer()
                        Text(metric)
                            .font(DS.Font.metricMedium)
                            .monospacedDigit()
                            .foregroundStyle(section.accentColor)
                    }

                    Text(detail)
                        .font(DS.Font.caption)
                        .foregroundStyle(DS.Colors.textSecondary)
                        .lineLimit(2)

                    HStack {
                        Spacer()
                        HStack(spacing: 4) {
                            Text(cta)
                            Image(systemName: "arrow.right")
                        }
                        .font(DS.Font.captionStrong)
                        .foregroundStyle(section.accentColor)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var fullDiskAccessBanner: some View {
        DSTokenCard(padding: DS.Space.md, accentGlow: DS.Colors.warning) {
            HStack(spacing: DS.Space.sm) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(DS.Colors.warning)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Grant Full Disk Access for Deepest Cleanup")
                        .font(DS.Font.bodyStrong)
                    Text("macOS protects Safari, Mail, and certain app caches until Moler has Full Disk Access in System Settings.")
                        .font(DS.Font.caption)
                        .foregroundStyle(DS.Colors.textSecondary)
                }
                Spacer()
                Button("Open Settings") {
                    state.openFullDiskAccessSettings()
                }
                .buttonStyle(DSSecondaryButtonStyle(compact: true))
            }
        }
    }
}
