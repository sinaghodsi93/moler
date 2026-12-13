import SwiftUI

struct PerformanceView: View {
    @Environment(AppState.self) private var state
    @State private var selectedCategory: String = "All"

    private let categories = ["All", "System", "Storage", "Network", "Apps", "Security", "Privacy"]

    var body: some View {
        let enabledCount = state.optimizeTasks.filter { !$0.isSkipped }.count
        let appliedCount = state.optimizeTasks.filter { $0.lastOutcome == .applied }.count
        let optimalCount = state.optimizeTasks.filter { $0.lastOutcome == .unchanged }.count
        let attentionCount = state.optimizeTasks.filter { $0.lastOutcome == .attention || $0.lastOutcome == .failed }.count

        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "Performance",
                    subtitle: "Preview tasks before you run them.",
                    icon: NavigationSection.performance.icon,
                    accent: NavigationSection.performance.accentColor
                ) {
                    HStack(spacing: DS.Space.xs) {
                        Button {
                            Task { await state.freeUpRAM() }
                        } label: {
                            if state.isFreeingRAM {
                                HStack(spacing: 5) {
                                    ProgressView().controlSize(.mini)
                                    Text("Freeing...")
                                }
                            } else {
                                Label("Free Up RAM", systemImage: "memorychip")
                            }
                        }
                        .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        .disabled(state.isFreeingRAM)

                        Button {
                            Task { await state.runOptimize(dryRun: true) }
                        } label: {
                            Label("Preview", systemImage: "eye")
                        }
                        .buttonStyle(DSSecondaryButtonStyle(compact: true))
                        .disabled(state.isOptimizeRunning || state.isSmartScanning || enabledCount == 0)

                        Button {
                            Task { await state.runOptimize(dryRun: false) }
                        } label: {
                            HStack(spacing: DS.Space.xs) {
                                Image(systemName: "bolt.fill")
                                Text(state.isOptimizeRunning ? "Running..." : "Run tasks")
                            }
                        }
                        .buttonStyle(DSPrimaryButtonStyle(tint: NavigationSection.performance.accentColor, compact: true))
                        .disabled(state.isOptimizeRunning || state.isSmartScanning || enabledCount == 0)
                    }
                }

                // Visual Matrix Hero
                DSTokenCard(padding: DS.Space.lg, accentGlow: NavigationSection.performance.accentColor) {
                    if state.isOptimizeRunning {
                        DSScanRadarPulse(
                            accent: NavigationSection.performance.accentColor,
                            icon: "bolt.fill",
                            title: state.optimizeIsDryRun ? "Previewing Maintenance Tasks..." : "Optimizing Your Mac...",
                            subtitle: state.optimizeLiveLines.last ?? "Checking DNS, QuickLook, SQLite databases, Spotlight & startup items"
                        )
                    } else {
                        HStack(spacing: DS.Space.xl) {
                            DSVisualRingGauge(
                                progress: Double(enabledCount) / Double(max(1, state.optimizeTasks.count)),
                                color: NavigationSection.performance.accentColor,
                                secondaryColor: DS.Colors.success,
                                lineWidth: 10,
                                valueText: "\(enabledCount)/\(state.optimizeTasks.count)",
                                labelText: "Enabled",
                                size: 110
                            )

                            VStack(alignment: .leading, spacing: DS.Space.sm) {
                                Text(state.optimizeError ?? state.optimizeSummary?.headline ?? "Choose your tasks")
                                    .font(DS.Font.sectionTitle)
                                Text("Turn off tasks to skip them. Moler remembers your choices. Preview makes no changes.")
                                    .font(DS.Font.caption)
                                    .foregroundStyle(DS.Colors.textSecondary)

                                if state.optimizeSummary != nil {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: DS.Space.sm) {
                                            miniCounterPill(label: state.optimizeIsDryRun ? "Would Apply" : "Applied", value: "\(appliedCount)", color: DS.Colors.success)
                                            miniCounterPill(label: "Optimal", value: "\(optimalCount)", color: DS.Colors.brandSecondary)
                                            if attentionCount > 0 {
                                                miniCounterPill(label: "Attention", value: "\(attentionCount)", color: DS.Colors.danger)
                                            }
                                        }
                                    }
                                }
                            }
                            Spacer()

                            DSMolerHeroArtwork(
                                pose: .memory,
                                size: 106,
                                aspectRatio: 1.62,
                                glowColor: DS.Colors.brandPrimary
                            )
                        }
                    }
                }

                if state.isOptimizeRunning || !state.optimizeLiveLines.isEmpty {
                    LiveConsoleDrawer(
                        title: state.isOptimizeRunning ? "Live Optimization Stream" : "Last Optimization Output",
                        lines: state.optimizeLiveLines,
                        isRunning: state.isOptimizeRunning
                    )
                }

                // Category filter chips
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: DS.Space.xs) {
                        ForEach(categories, id: \.self) { cat in
                            let active = selectedCategory == cat
                            Button {
                                withAnimation(DS.Motion.snappy) { selectedCategory = cat }
                            } label: {
                                Text(cat)
                                    .font(DS.Font.captionStrong)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, DS.Space.sm)
                                    .padding(.vertical, 6)
                                    .background(
                                        Capsule().fill(
                                            active
                                                ? NavigationSection.performance.accentColor.opacity(0.20)
                                                : DS.Surface.track
                                        )
                                    )
                                    .overlay(
                                        Capsule().strokeBorder(
                                            active ? NavigationSection.performance.accentColor.opacity(0.35) : .clear,
                                            lineWidth: 1
                                        )
                                    )
                                    .foregroundStyle(active ? NavigationSection.performance.accentColor : DS.Colors.textSecondary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                let visibleTasks = state.optimizeTasks.filter {
                    selectedCategory == "All" || $0.category == selectedCategory
                }

                // Visual 2-column Task Card Grid
                LazyVGrid(columns: [GridItem(.flexible(), spacing: DS.Space.sm), GridItem(.flexible(), spacing: DS.Space.sm)], spacing: DS.Space.sm) {
                    ForEach(visibleTasks) { task in
                        optimizeTaskCard(task)
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }

    private func miniCounterPill(label: String, value: String, color: Color) -> some View {
        HStack(spacing: DS.Space.xxs) {
            Text(value)
                .font(DS.Font.captionStrong.monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
            Text(label)
                .font(DS.Font.caption)
                .foregroundStyle(DS.Colors.textSecondary)
                .lineLimit(1)
        }
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, DS.Space.sm - 2)
        .padding(.vertical, 5)
        .background(color.opacity(0.11), in: Capsule())
    }

    private func optimizeTaskCard(_ task: OptimizeTaskItem) -> some View {
        let accent = task.isSkipped ? DS.Colors.slate : NavigationSection.performance.accentColor
        return DSTokenCard(padding: DS.Space.md, interactive: true) {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                HStack(spacing: DS.Space.sm) {
                    ZStack {
                        RoundedRectangle(cornerRadius: DS.Radius.sm, style: .continuous)
                            .fill(accent.opacity(0.15))
                            .frame(width: 34, height: 34)
                        Image(systemName: task.icon)
                            .font(.system(size: 14.5, weight: .semibold))
                            .foregroundStyle(accent)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(task.isSkipped ? DS.Colors.textSecondary : DS.Colors.textPrimary)
                            .lineLimit(2)
                        Text(task.category)
                            .font(DS.Font.micro)
                            .foregroundStyle(DS.Colors.textMuted)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { !task.isSkipped },
                        set: { enabled in
                            state.setOptimizeTaskSkipped(id: task.id, skipped: !enabled)
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .accessibilityLabel(task.title)
                    .disabled(state.isOptimizeRunning || state.isSmartScanning)
                }

                Text(task.lastDetail.isEmpty ? task.description : task.lastDetail)
                    .font(DS.Font.caption)
                    .foregroundStyle(task.lastOutcome == .attention ? DS.Colors.warning : DS.Colors.textSecondary)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .topLeading)

                if task.lastOutcome != .idle {
                    HStack {
                        outcomeBadge(for: task.lastOutcome)
                        Spacer()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func outcomeBadge(for outcome: OptimizeTaskOutcome) -> some View {
        switch outcome {
        case .idle:
            DSStatusPill(text: "Ready", color: DS.Colors.slate)
        case .running:
            HStack(spacing: 5) {
                ProgressView().controlSize(.mini)
                Text("Running...").font(DS.Font.micro).foregroundStyle(NavigationSection.performance.accentColor)
            }
        case .applied:
            DSStatusPill(text: state.optimizeIsDryRun ? "Would Apply" : "Applied", color: DS.Colors.success, icon: "checkmark")
        case .unchanged:
            DSStatusPill(text: "Already Optimal", color: DS.Colors.brandSecondary, icon: "checkmark.circle")
        case .skipped:
            DSStatusPill(text: "Whitelisted", color: DS.Colors.slate)
        case .attention:
            DSStatusPill(text: "Needs Attention", color: DS.Colors.warning, icon: "exclamationmark.triangle")
        case .failed:
            DSStatusPill(text: "Failed", color: DS.Colors.danger, icon: "xmark")
        }
    }
}
