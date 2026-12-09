import SwiftUI

struct SmartCareView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Group {
            if state.isSmartScanning {
                scanningStage
            } else if state.smartScanCompletedAt != nil {
                resultsStage
            } else {
                welcomeHeroStage
            }
        }
    }

    // MARK: - Moler "CleanMyMac+" Welcome Hero Stage

    private var welcomeHeroStage: some View {
        ZStack {
            // Top-right "Mac Pulse" live telemetry capsule (isolated leaf view so SmartCareView stays idle)
            VStack {
                HStack {
                    Spacer()
                    SmartCarePulsePill(telemetry: state.telemetry) {
                        withAnimation(DS.Motion.snappy) { state.selectedSection = .systemHealth }
                    }
                }
                .padding(.top, DS.Space.lg)
                .padding(.horizontal, DS.Space.xl)
                Spacer()
            }

            VStack(spacing: 0) {
                Spacer(minLength: 42)

                DSMolerHeroArtwork(
                    pose: .sweeping,
                    size: 214,
                    glowColor: DS.Colors.brandPrimary
                )
                .padding(.bottom, DS.Space.sm)

                Text("Welcome back!")
                    .font(DS.Font.heroTitle)
                    .foregroundStyle(.white)

                Text("One intelligent sweep across caches, maintenance, installers & dev clutter.")
                    .font(DS.Font.heroSubtitle)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .padding(.top, DS.Space.xs)

                Spacer(minLength: 18)

                // Symmetrical Orbital Command Arc: Satellite — Circular Scan Orb — Satellite
                HStack(spacing: DS.Space.lg) {
                    satelliteQuickButton(title: "Space Lens", icon: "magnifyingglass.circle.fill", accent: DS.Colors.teal) {
                        withAnimation(DS.Motion.snappy) { state.selectedSection = .spaceLens }
                    }

                    DSCircularActionOrb(
                        title: "Scan",
                        subtitle: "Smart Care",
                        section: .smartCare,
                        isLoading: state.isSmartScanning
                    ) {
                        Task { await state.runSmartScan() }
                    }

                    satelliteQuickButton(title: "App Slimmer", icon: "scissors", accent: DS.Colors.coral) {
                        withAnimation(DS.Motion.snappy) { state.selectedSection = .applications }
                    }
                }
                .padding(.bottom, DS.Space.md)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, DS.Space.page)

            // Bottom corner utilities
            VStack {
                Spacer()
                HStack {
                    if !state.hasFullDiskAccess {
                        Button {
                            state.openFullDiskAccessSettings()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "lock.shield.fill")
                                    .foregroundStyle(DS.Colors.warning)
                                Text("Grant Full Disk Access")
                                    .font(DS.Font.captionStrong)
                                    .foregroundStyle(DS.Colors.textSecondary)
                                    .lineLimit(1)
                            }
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, DS.Space.sm)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.07), in: Capsule())
                            .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Text("powered by")
                            .foregroundStyle(DS.Colors.textMuted)
                        Text("Mole v\(state.envInfo.version)")
                            .fontWeight(.semibold)
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .font(DS.Font.caption)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, DS.Space.xl)
                .padding(.bottom, DS.Space.md)
            }
        }
    }

    private func satelliteQuickButton(title: String, icon: String, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Space.xs) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(DS.Font.captionStrong)
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, DS.Space.md)
            .padding(.vertical, 9)
            .background(Color.white.opacity(0.08), in: Capsule())
            .overlay(Capsule().strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Active Scanning Stage

    private var scanningStage: some View {
        VStack(spacing: DS.Space.lg) {
            Spacer()
            DSScanRadarPulse(
                accent: DS.Colors.brandPrimary,
                icon: "sparkles",
                title: "Scanning your Mac...",
                subtitle: state.smartScanStep,
                mascotPose: .sweeping,
                progress: state.smartScanProgress,
                stageLabels: ["System Junk", "Maintenance", "Clutter"],
                completedStages: state.smartScanCompletedStages
            )
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(DS.Space.page)
    }

    // MARK: - Post-Scan Visual Results Stage

    private var resultsStage: some View {
        let junkBytes = state.cleanPreview?.totalBytes ?? 0
        let clutterBytes = state.installers.reduce(Int64(0)) { $0 + $1.sizeBytes }
            + state.purgeArtifacts.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let totalReclaimable = junkBytes + clutterBytes
        let score = state.status?.healthScore ?? 0

        return ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                // Summary Hero Card
                DSTokenCard(padding: DS.Space.xl, accentGlow: DS.Colors.brandPrimary) {
                    HStack(spacing: DS.Space.xl) {
                        DSVisualRingGauge(
                            progress: Double(score) / 100.0,
                            color: DS.Colors.health(for: score),
                            secondaryColor: DS.Colors.brandSecondary,
                            lineWidth: 11,
                            valueText: "\(score)",
                            labelText: state.status?.healthScoreMsg ?? "Healthy",
                            size: 116
                        )

                        VStack(alignment: .leading, spacing: DS.Space.xs) {
                            HStack(spacing: DS.Space.sm) {
                                Text("Smart Care Complete")
                                    .font(DS.Font.pageTitle)
                                    .foregroundStyle(.white)
                                if let completedAt = state.smartScanCompletedAt {
                                    DSStatusPill(
                                        text: "Checked \(completedAt.formatted(date: .omitted, time: .shortened))",
                                        color: DS.Colors.slate,
                                        icon: "clock"
                                    )
                                }
                            }
                            Text(
                                totalReclaimable > 0
                                    ? "Found \(DS.Format.bytes(totalReclaimable)) of safe reclaimable space across junk caches, installers & dev artifacts."
                                    : "Checked caches, 19 maintenance routines, installers & dev folders — nothing significant to clean."
                            )
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)

                            HStack(spacing: DS.Space.sm) {
                                Button {
                                    state.selectedSection = .systemJunk
                                } label: {
                                    Label("Review Cleanup", systemImage: "sparkles")
                                }
                                .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary, compact: true))

                                Button {
                                    Task { await state.runSmartScan() }
                                } label: {
                                    Label("Scan Again", systemImage: "arrow.clockwise")
                                }
                                .buttonStyle(DSSecondaryButtonStyle(compact: true))
                            }
                            .padding(.top, DS.Space.xxs)
                        }
                        Spacer()
                    }
                }

                // 4 Care Module Result Cards
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.Space.md), GridItem(.flexible(), spacing: DS.Space.md)], spacing: DS.Space.md) {
                    careResultCard(
                        section: .systemJunk,
                        metric: state.cleanPreview?.potentialLabel ?? "Clean",
                        detail: state.cleanPreview.map { "\($0.totalItems) items in \($0.categories.count) categories" } ?? "No significant junk found",
                        cta: "Review Junk"
                    )

                    let appliedCount = state.optimizeTasks.filter { $0.lastOutcome == .applied }.count
                    let attentionCount = state.optimizeTasks.filter { $0.lastOutcome == .attention || $0.lastOutcome == .failed }.count
                    let checkedCount = state.optimizeTasks.filter { $0.lastOutcome != .idle && $0.lastOutcome != .skipped }.count
                    let perfMetric: String = {
                        if attentionCount > 0 { return "\(attentionCount) Attention" }
                        if appliedCount > 0 { return "\(appliedCount) Ready" }
                        if checkedCount > 0 { return "\(checkedCount) Optimal" }
                        return "Not Checked"
                    }()
                    careResultCard(
                        section: .performance,
                        metric: perfMetric,
                        detail: checkedCount > 0
                            ? "\(checkedCount) of \(state.optimizeTasks.count) macOS maintenance routines checked"
                            : "Run a preview in Performance to inspect all 19 routines",
                        cta: "Open Performance"
                    )

                    careResultCard(
                        section: .clutter,
                        metric: clutterBytes > 0 ? DS.Format.bytes(clutterBytes) : "Clean",
                        detail: "\(state.installers.count) installer(s) · \(state.purgeArtifacts.count) project build folder(s)",
                        cta: "Inspect Clutter"
                    )

                    let diskFree = state.status?.primaryDisk.map { DS.Format.bytes($0.freeBytes) } ?? "—"
                    careResultCard(
                        section: .spaceLens,
                        metric: "\(diskFree) free",
                        detail: "Explore folders visually with the interactive Space Lens map",
                        cta: "Open Space Lens"
                    )
                }

                // Startup Disk Breakdown Bar
                if let disk = state.status?.primaryDisk {
                    storageBarCard(disk, junkBytes: junkBytes, clutterBytes: clutterBytes)
                }
            }
            .padding(DS.Space.page)
            .padding(.top, DS.Space.md)
        }
    }

    private func careResultCard(section: NavigationSection, metric: String, detail: String, cta: String) -> some View {
        Button {
            withAnimation(DS.Motion.snappy) { state.selectedSection = section }
        } label: {
            DSTokenCard(padding: DS.Space.lg, accentGlow: section.accentColor, interactive: true) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack(spacing: DS.Space.sm) {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                                .fill(section.accentColor.opacity(0.24))
                                .frame(width: 38, height: 38)
                            Image(systemName: section.icon)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(section.rawValue)
                                .font(DS.Font.cardTitle)
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            Text(section.subtitle)
                                .font(DS.Font.caption)
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: DS.Space.xs)
                        Text(metric)
                            .font(DS.Font.metricMedium)
                            .monospacedDigit()
                            .foregroundStyle(section.accentColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .fixedSize(horizontal: true, vertical: false)
                            .layoutPriority(1)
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
                        .foregroundStyle(.white)
                    }
                }
            }
        }
        .buttonStyle(.plain)
    }

    private func storageBarCard(_ disk: DiskInfo, junkBytes: Int64, clutterBytes: Int64) -> some View {
        let total = Double(disk.total ?? 1)
        let used = Double(disk.used ?? 0)
        let free = Double(disk.freeBytes)
        let activeUsed = max(0, used - Double(junkBytes) - Double(clutterBytes))

        var items: [DSSegmentedBarItem] = [
            DSSegmentedBarItem(id: "used", label: "macOS & Active Files", value: activeUsed, valueText: DS.Format.bytes(Int64(activeUsed)), color: DS.Colors.brandPrimary)
        ]
        if junkBytes > 0 {
            items.append(DSSegmentedBarItem(id: "junk", label: "System Junk", value: Double(junkBytes), valueText: DS.Format.bytes(junkBytes), color: DS.Colors.brandSecondary))
        }
        if clutterBytes > 0 {
            items.append(DSSegmentedBarItem(id: "clutter", label: "My Clutter", value: Double(clutterBytes), valueText: DS.Format.bytes(clutterBytes), color: DS.Colors.violet))
        }
        items.append(DSSegmentedBarItem(id: "free", label: "Available", value: free, valueText: DS.Format.bytes(Int64(free)), color: DS.Colors.success))

        return DSTokenCard(padding: DS.Space.md) {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                HStack {
                    Label("Macintosh HD Storage", systemImage: "internaldrive.fill")
                        .font(DS.Font.cardTitle)
                        .foregroundStyle(.white)
                    Spacer()
                    Text("\(DS.Format.bytes(disk.used ?? 0)) of \(DS.Format.bytes(disk.total ?? 0))")
                        .font(DS.Font.captionStrong.monospacedDigit())
                        .foregroundStyle(DS.Colors.textSecondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                DSSegmentedStorageBar(items: items, totalValue: total)
            }
        }
    }
}

private struct SmartCarePulsePill: View {
    let telemetry: TelemetryStore
    let onTap: () -> Void

    var body: some View {
        if let snap = telemetry.status {
            Button(action: onTap) {
                HStack(spacing: DS.Space.sm) {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(DS.Colors.health(for: snap.healthScore ?? 85))
                            .frame(width: 7, height: 7)
                        Text("Health \(snap.healthScore ?? 0)")
                            .font(DS.Font.captionStrong.monospacedDigit())
                    }
                    Rectangle().fill(Color.white.opacity(0.16)).frame(width: 1, height: 12)
                    if let cpu = snap.cpu?.usage {
                        Text(String(format: "CPU %.0f%%", cpu))
                            .font(DS.Font.caption.monospacedDigit())
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                    if let mem = snap.memory?.usedPercent {
                        Text(String(format: "RAM %.0f%%", mem))
                            .font(DS.Font.caption.monospacedDigit())
                            .foregroundStyle(DS.Colors.textSecondary)
                    }
                }
                .foregroundStyle(.white)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, DS.Space.sm + 2)
                .padding(.vertical, 7)
                .background(Color.white.opacity(0.08), in: Capsule())
                .overlay(Capsule().strokeBorder(DS.Surface.borderSubtle, lineWidth: 1))
            }
            .buttonStyle(.plain)
        }
    }
}
