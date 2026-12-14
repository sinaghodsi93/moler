import SwiftUI
import AppKit

struct MainShellView: View {
    @Environment(AppState.self) private var state
    @State private var hoveredSection: NavigationSection? = nil

    var body: some View {
        ZStack {
            if showsArtwork {
                Color(red: 0.023, green: 0.043, blue: 0.09).ignoresSafeArea()
            } else {
                DSAtmosphericCanvas(section: state.selectedSection)
            }

            HStack(spacing: 0) {
                sidebar
                    .frame(width: DS.Size.sidebarWidth)
                    .background(Color(red: 0.045, green: 0.065, blue: 0.11).opacity(0.84).ignoresSafeArea())

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [.clear, DS.Surface.sidebarHairline, DS.Surface.sidebarHairline, .clear],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: 1)
                    .padding(.vertical, DS.Space.xl)

                detailContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            // Floating translucent toast notification
            if let toast = state.toastMessage {
                VStack {
                    Spacer()
                    HStack(spacing: DS.Space.xs) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(DS.Colors.success)
                        Text(toast)
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm - 2)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(DS.Surface.borderMedium, lineWidth: 1))
                    .shadow(color: .black.opacity(0.32), radius: 18, y: 8)
                    .padding(.bottom, DS.Space.lg)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .background(WindowVisibility { state.setMainWindowVisible($0) })
        .animation(DS.Motion.snappy, value: state.toastMessage)
        .onChange(of: state.selectedSection) { _, _ in
            state.updateTelemetryMode()
        }
        .task {
            await state.bootstrap()
        }
    }

    private var showsArtwork: Bool {
        switch state.selectedSection {
        case .smartCare: return state.smartScanCompletedAt == nil || state.isSmartScanning
        case .spaceLens: return state.analyzeResponse == nil && !state.isAnalyzing
        case .systemJunk: return state.cleanPreview == nil && state.cleanLastSummary == nil && !state.isCleanRunning && !state.isCleanScanning
        default: return false
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Subtle Moler Brand Header below macOS traffic lights
            HStack(spacing: DS.Space.xs + 2) {
                if let img = DSAssetCache.shared.bundledImage(named: "MolerIcon3D", ext: "png", maxPixelDimension: 80) {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 38, height: 38)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Moler")
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                    let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.10"
                    Text("v\(appVersion)")
                        .font(.system(size: 10, weight: .medium).monospacedDigit())
                        .foregroundStyle(DS.Colors.textMuted)
                }
                Spacer()
            }
            .padding(.horizontal, DS.Space.md)
            .padding(.top, 19)
            .padding(.bottom, DS.Space.md)

            VStack(alignment: .leading, spacing: 3) {
                sidebarPillButton(for: .smartCare)
                sidebarHeading("Storage")
                ForEach([NavigationSection.systemJunk, .spaceLens, .applications, .clutter]) { sidebarPillButton(for: $0) }
                sidebarHeading("System")
                ForEach([NavigationSection.systemHealth, .performance, .historyProtection]) { sidebarPillButton(for: $0) }
            }
            .padding(.horizontal, DS.Space.sm)

            Spacer()

            // Mini Storage Pill (isolated leaf view so telemetry ticks don't redraw MainShellView) + Settings
            VStack(alignment: .leading, spacing: DS.Space.xs) {
                SidebarStoragePill(telemetry: state.telemetry) {
                    withAnimation(DS.Motion.snappy) { state.selectedSection = .spaceLens }
                }

                sidebarPillButton(for: .settings)
            }
            .padding(.horizontal, DS.Space.sm)
            .padding(.bottom, DS.Space.md)
        }
    }

    private func sidebarHeading(_ title: String) -> some View {
        Text(title)
            .font(DS.Font.captionStrong)
            .foregroundStyle(DS.Colors.textMuted)
            .padding(.leading, 12)
            .padding(.top, 12)
            .padding(.bottom, 3)
    }

    private func sidebarPillButton(for section: NavigationSection) -> some View {
        let isSelected = state.selectedSection == section
        let isHovered = hoveredSection == section

        return Button {
            withAnimation(DS.Motion.snappy) {
                state.selectedSection = section
            }
        } label: {
            HStack(spacing: DS.Space.xs + 2) {
                Image(systemName: section.icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(section.accentColor)
                    .frame(width: 26, height: 26)
                    .background(section.accentColor.opacity(0.13), in: RoundedRectangle(cornerRadius: 8))

                Text(section == .clutter ? "Installers & Builds" : section.rawValue)
                    .font(DS.Font.sidebarItem)
                    .foregroundStyle(isSelected ? .white : Color.white.opacity(0.80))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 6)

                sidebarBadge(for: section)
                    .layoutPriority(1)
            }
            .padding(.horizontal, DS.Space.sm)
            .padding(.vertical, 6)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .fill(section.accentColor.opacity(0.16))
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(section.accentColor)
                                .frame(width: 3, height: 18)
                                .padding(.leading, 4)
                        }
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .strokeBorder(section.accentColor.opacity(0.35), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.20), radius: 10, y: 4)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .fill(Color.white.opacity(0.06))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .help(section.subtitle)
        .onHover { hovering in
            hoveredSection = hovering ? section : (hoveredSection == section ? nil : hoveredSection)
        }
    }

    @ViewBuilder
    private func sidebarBadge(for section: NavigationSection) -> some View {
        switch section {
        case .smartCare where state.isSmartScanning,
             .systemJunk where state.isCleanRunning || state.isCleanScanning,
             .spaceLens where state.isAnalyzing,
             .performance where state.isOptimizeRunning:
            ProgressView().controlSize(.small)
        case .systemJunk:
            if let preview = state.cleanPreview, preview.totalBytes > 0 {
                Text(preview.potentialLabel)
                    .font(DS.Font.micro.monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
        case .clutter:
            let total = state.installers.count + state.purgeArtifacts.count
            if total > 0 {
                Text("\(total)")
                    .font(DS.Font.micro.monospacedDigit())
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Detail Routing

    @ViewBuilder
    private var detailContent: some View {
        if state.selectedSection == .settings {
            SettingsView()
        } else if !state.envInfo.isInstalled && state.envInfo.version != "Checking..." {
            missingMoleView
        } else {
            switch state.selectedSection {
            case .smartCare:
                SmartCareView()
            case .systemJunk:
                SystemJunkView()
            case .performance:
                PerformanceView()
            case .applications:
                ApplicationsView()
            case .spaceLens:
                SpaceLensView()
            case .clutter:
                ClutterView()
            case .systemHealth:
                SystemHealthView()
            case .historyProtection:
                HistoryProtectionView()
            case .settings:
                SettingsView()
            }
        }
    }

    private var missingMoleView: some View {
        VStack(spacing: DS.Space.md) {
            if state.isInstallingMole {
                DSGlassHeroEmblem(icon: "arrow.down.circle.fill", accentTop: DS.Colors.brandPrimary, accentBottom: DS.Colors.brandSecondary, size: 124)
                Text("Setting Up Moler Engine")
                    .font(DS.Font.heroTitle)
                    .foregroundStyle(.white)
                Text(state.installMoleStatus.isEmpty ? "Downloading and configuring the Mole cleaning engine automatically..." : state.installMoleStatus)
                    .font(DS.Font.heroSubtitle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .frame(maxWidth: 460)
                ProgressView()
                    .controlSize(.regular)
                    .padding(.top, DS.Space.xs)
            } else {
                DSGlassHeroEmblem(icon: "sparkles", accentTop: DS.Colors.brandPrimary, accentBottom: DS.Colors.brandSecondary, size: 124)
                Text("Finish One-Click Setup")
                    .font(DS.Font.heroTitle)
                    .foregroundStyle(.white)
                Text("Moler needs its built-in Mole cleaning engine to scan your Mac.\nClick below to install it automatically — no Terminal or Homebrew required.")
                    .font(DS.Font.heroSubtitle)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .frame(maxWidth: 480)

                if let err = state.installMoleError, !err.isEmpty {
                    Text(err)
                        .font(DS.Font.caption)
                        .foregroundStyle(DS.Colors.warning)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                        .frame(maxWidth: 460)
                        .padding(.horizontal, DS.Space.md)
                        .padding(.vertical, DS.Space.xs)
                        .background(DS.Colors.warning.opacity(0.12), in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                }

                HStack(spacing: DS.Space.sm) {
                    Button {
                        Task { await state.autoInstallMole(triggeredAutomatically: false) }
                    } label: {
                        Label("Install Mole Automatically", systemImage: "arrow.down.circle.fill")
                    }
                    .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary))

                    Button("Re-check") {
                        Task { await state.recheckAndBootstrap() }
                    }
                    .buttonStyle(DSSecondaryButtonStyle())
                }
                .padding(.top, DS.Space.xs)
            }
        }
        .padding(DS.Space.xxl)
    }
}

/// Isolated leaf view so telemetry refreshes never re-evaluate the entire sidebar or atmospheric canvas.
private struct SidebarStoragePill: View {
    let telemetry: TelemetryStore
    let onTap: () -> Void

    var body: some View {
        if let disk = telemetry.status?.primaryDisk, let usedPct = disk.usedPercent {
            Button(action: onTap) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text("Storage")
                            .font(DS.Font.micro)
                            .foregroundStyle(DS.Colors.textMuted)
                            .lineLimit(1)
                        Spacer()
                        Text("\(DS.Format.bytes(disk.freeBytes)) free")
                            .font(DS.Font.micro.monospacedDigit())
                            .foregroundStyle(DS.Colors.usage(for: usedPct))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(DS.Surface.track)
                            Capsule()
                                .fill(DS.Colors.usage(for: usedPct))
                                .frame(width: max(4, geo.size.width * CGFloat(min(1, usedPct / 100))))
                        }
                    }
                    .frame(height: 4)
                }
                .padding(.horizontal, DS.Space.sm)
                .padding(.vertical, 9)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous).strokeBorder(DS.Surface.borderSubtle, lineWidth: 0.75))
            }
            .buttonStyle(.plain)
        }
    }
}
