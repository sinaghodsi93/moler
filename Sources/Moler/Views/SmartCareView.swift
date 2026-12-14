import SwiftUI

struct SmartCareView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        Group {
            if state.isSmartScanning {
                WorkshopScene(section: .smartCare, headline: "Checking\nyour Mac…",
                              explanation: state.smartScanStep,
                              tip: "You can explore other sections during a scan. Come back here for the results.") {
                    Label("Read-only scan", systemImage: "checkmark.shield")
                        .font(DS.Font.bodyStrong).foregroundStyle(DS.Colors.brandPrimary)
                } footer: {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Step \(min(3, state.smartScanCompletedStages + 1)) of 3")
                            .font(DS.Font.sectionTitle)
                        HStack(spacing: 12) {
                            scanStage("Caches", 0, error: state.cleanError != nil)
                            scanStage("Maintenance", 1, error: state.optimizeError != nil)
                            scanStage("Storage", 2, error: false)
                        }
                    }.padding(.bottom, 20)
                }
            } else if let date = state.smartScanCompletedAt {
                results(date)
            } else {
                welcome
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func scanStage(_ name: String, _ index: Int, error: Bool) -> some View {
        let done = state.smartScanCompletedStages > index
        let current = state.smartScanCompletedStages == index
        let tint = done && error ? DS.Colors.warning : DS.Colors.brandPrimary
        return VStack(alignment: .leading, spacing: 10) {
            Capsule().fill(done ? tint : current ? tint.opacity(0.55) : DS.Surface.track).frame(height: 5)
            Label(name, systemImage: done ? (error ? "exclamationmark.triangle" : "checkmark.circle.fill") : current ? "magnifyingglass" : "circle")
                .foregroundStyle(done || current ? tint : DS.Colors.textMuted).font(DS.Font.bodyStrong)
        }
    }

    private var scanButton: some View {
        DSScanButton(title: state.smartScanCompletedAt == nil ? "Scan my Mac" : "Scan again",
                     section: .smartCare, isDisabled: !state.canStartSmartScan) {
            Task { await state.runSmartScan() }
        }
        .help("Check for files and maintenance tasks without removing anything")
    }

    private var welcome: some View {
        WorkshopScene(section: .smartCare, headline: "Make room\non your Mac.",
                      explanation: "Find old installers, caches and build files. You choose what to remove.",
                      tip: "To keep a file out of future cleanups, select the shield beside it in Cleanup.") {
            VStack(alignment: .leading, spacing: 12) {
                scanButton
                Label(state.canStartSmartScan ? "Scanning won’t delete files" : "Waiting for other tasks",
                      systemImage: "checkmark.shield")
                    .font(DS.Font.caption).foregroundStyle(DS.Colors.textSecondary)
            }
        } footer: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Your Mac").font(DS.Font.sectionTitle)
                    Spacer()
                    Button { state.selectedSection = .historyProtection } label: {
                        Label("Protection & history", systemImage: "shield")
                    }.buttonStyle(.plain).font(DS.Font.captionStrong).foregroundStyle(DS.Colors.textSecondary)
                }
                MacReadings(telemetry: state.telemetry) { state.selectedSection = $0 }
                ScanAccessToggle()
            }
        }
    }

    private func results(_ date: Date) -> some View {
        let clutter = state.installers.reduce(Int64(0)) { $0 + $1.sizeBytes }
            + state.purgeArtifacts.reduce(Int64(0)) { $0 + $1.sizeBytes }
        let junk = state.cleanPreview?.totalBytes ?? 0
        let partial = state.smartScanIncomplete
        return ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Label(partial ? "Some checks need attention" : "Scan complete",
                          systemImage: partial ? "exclamationmark.triangle" : "checkmark.circle.fill")
                        .foregroundStyle(partial ? DS.Colors.warning : DS.Colors.brandPrimary)
                        .font(DS.Font.sectionTitle)
                    Text(date, style: .time).foregroundStyle(DS.Colors.textMuted)
                    Spacer()
                    scanButton
                }
                ScanAccessToggle()
                HStack(spacing: 22) {
                    if let score = state.status?.healthScore {
                        DSVisualRingGauge(progress: Double(score) / 100, color: DS.Colors.health(for: score),
                                          secondaryColor: DS.Colors.brandSecondary, lineWidth: 8,
                                          valueText: String(score), labelText: "Health", size: 92)
                    }
                    VStack(alignment: .leading, spacing: 5) {
                    Text("\(DS.Format.bytes(junk + clutter)) to review")
                        .font(DS.Font.heroTitle)
                    Text(state.reviewedScope.basic ? "Private app data and personal folders skipped. Nothing was deleted." : "Estimated from caches, installers and build files. Nothing was deleted.")
                        .font(DS.Font.body).foregroundStyle(DS.Colors.textSecondary)
                    }
                }.padding(.vertical, 8)
                VStack(spacing: 1) {
                    resultRow(.systemJunk, "Cleanup", state.cleanError ?? "Review caches and logs, or protect files you want to keep.",
                              state.cleanPreview?.potentialLabel ?? "Retry scan")
                    resultRow(.clutter, "Installers & Builds", "Review old downloads and generated project files.", clutter == 0 ? "No files found" : DS.Format.bytes(clutter))
                    resultRow(.performance, "Maintenance", state.optimizeError ?? "Choose which maintenance tasks to run.",
                              state.optimizeSummary?.succeeded == true ? "Review tasks" : "Check again")
                }.clipShape(RoundedRectangle(cornerRadius: 18))
                MacReadings(telemetry: state.telemetry) { state.selectedSection = $0 }
            }.padding(DS.Space.page)
        }
    }

    private func resultRow(_ section: NavigationSection, _ title: String, _ detail: String, _ action: String) -> some View {
        Button { state.selectedSection = section } label: {
            HStack(spacing: 14) {
                Image(systemName: section.icon).font(.title3)
                    .foregroundStyle(section.accentColor).frame(width: 38, height: 38)
                    .background(section.accentColor.opacity(0.14), in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(DS.Font.sectionTitle)
                    Text(detail).font(DS.Font.caption).foregroundStyle(DS.Colors.textSecondary).lineLimit(2)
                }
                Spacer()
                Text(action).font(DS.Font.bodyStrong).foregroundStyle(section.accentColor)
                Image(systemName: "chevron.right").foregroundStyle(DS.Colors.textMuted)
            }.padding(17).background(DS.Surface.card).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}

private struct MacReadings: View {
    let telemetry: TelemetryStore
    let navigate: (NavigationSection) -> Void

    var body: some View {
        let disk = telemetry.status?.primaryDisk
        let cpu = telemetry.status?.cpu?.usage
        let memory = telemetry.status?.memory?.usedPercent
        HStack(spacing: 0) {
            reading("Free space", disk.map { DS.Format.bytes($0.freeBytes) } ?? "—", .spaceLens, DS.Colors.teal) {
                ZStack {
                    Circle().stroke(DS.Surface.track, lineWidth: 5)
                    Circle().trim(from: 0, to: min(1, max(0, 1 - (disk?.usedPercent ?? 100) / 100)))
                        .stroke(DS.Colors.teal.gradient, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "internaldrive.fill").font(.caption)
                }.frame(width: 38, height: 38)
            }
            Divider().frame(height: 42)
            reading("CPU usage", format(cpu), .systemHealth, DS.Colors.brandSecondary) {
                if telemetry.cpuHistory.count > 1 {
                    DSLiveAreaChart(values: Array(telemetry.cpuHistory.suffix(16)), maxValue: 100,
                                    color: DS.Colors.brandSecondary)
                        .frame(width: 54, height: 32)
                } else {
                    Image(systemName: "cpu").font(.title)
                }
            }
            Divider().frame(height: 42)
            reading("Memory used", format(memory), .systemHealth, DS.Colors.violet) {
                HStack(spacing: 2) {
                    ForEach(0..<10, id: \.self) { index in
                        Capsule().fill(Double(index) * 10 < (memory ?? 0) ? DS.Colors.violet : DS.Surface.track)
                            .frame(width: 3, height: 27)
                    }
                }
            }
        }
        .background(DS.Surface.card, in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(DS.Surface.borderSubtle))
    }

    private func format(_ percent: Double?) -> String {
        percent.map { String(format: "%.0f%%", $0) } ?? "—"
    }

    private func reading<Graphic: View>(_ title: String, _ value: String, _ section: NavigationSection,
                                        _ color: Color, @ViewBuilder graphic: () -> Graphic) -> some View {
        Button { navigate(section) } label: {
            HStack(spacing: 10) {
                graphic().foregroundStyle(color).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(DS.Font.captionStrong).foregroundStyle(DS.Colors.textSecondary)
                    Text(value).font(DS.Font.metricMedium.monospacedDigit()).lineLimit(1).minimumScaleFactor(0.8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 82)
            .contentShape(Rectangle())
        }.buttonStyle(ReadingStyle()).help("Open " + section.rawValue)
    }
}

private struct ReadingStyle: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(.white.opacity(configuration.isPressed ? 0.13 : hovering ? 0.06 : 0),
                        in: RoundedRectangle(cornerRadius: 18))
            .onHover { hovering = $0 }
    }
}

struct ScanAccessToggle: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var settings = state
        if !state.hasFullDiskAccess {
            Toggle("Include private app data and personal folders", isOn: $settings.expandedScan)
                .toggleStyle(.checkbox)
                .font(DS.Font.caption)
                .help("Applies to Smart Care, Cleanup and Installers & Builds this session. macOS may ask for access again after you quit.")
                .disabled(state.isSmartScanning || state.isCleanScanning || state.isCleanRunning || state.isScanningInstallers || state.isScanningPurge)
        }
    }
}
