import SwiftUI
import AppKit

struct MainShellView: View {
    @Environment(AppState.self) private var state
    @State private var hoveredSection: NavigationSection? = nil

    var body: some View {
        ZStack {
            // Full-bleed atmospheric gradient spanning the entire window
            DSAtmosphericCanvas(section: state.selectedSection)

            HStack(spacing: 0) {
                sidebar
                    .frame(width: DS.Size.sidebarWidth)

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
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(DS.Colors.success)
                        Text(toast)
                            .font(DS.Font.bodyStrong)
                            .foregroundStyle(.white)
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
        .animation(DS.Motion.snappy, value: state.toastMessage)
        .task {
            await state.bootstrap()
        }
    }

    // MARK: - CleanMyMac-Inspired Floating Minimal Glass Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Breathing room for macOS traffic-light buttons
            Spacer().frame(height: 52)

            VStack(alignment: .leading, spacing: 6) {
                ForEach(NavigationSection.primarySidebarItems) { section in
                    sidebarPillButton(for: section)
                }
            }
            .padding(.horizontal, DS.Space.sm)

            Spacer()

            // Bottom pinned Settings item (CleanMyMac Assistant position)
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                sidebarPillButton(for: .settings)
            }
            .padding(.horizontal, DS.Space.sm)
            .padding(.bottom, DS.Space.lg)
        }
    }

    private func sidebarPillButton(for section: NavigationSection) -> some View {
        let isSelected = state.selectedSection == section
        let isHovered = hoveredSection == section

        return Button {
            withAnimation(DS.Motion.snappy) {
                state.selectedSection = section
            }
        } label: {
            HStack(spacing: DS.Space.sm) {
                Image(systemName: section.icon)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : Color.white.opacity(0.78))
                    .frame(width: 22, alignment: .center)

                Text(section.rawValue)
                    .font(DS.Font.sidebarItem)
                    .foregroundStyle(isSelected ? .white : Color.white.opacity(0.84))
                    .lineLimit(1)

                Spacer(minLength: 4)

                sidebarBadge(for: section)
            }
            .padding(.horizontal, DS.Space.sm + 2)
            .padding(.vertical, 10)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .fill(DS.Surface.sidebarPill)
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)
                        )
                        .shadow(color: Color.black.opacity(0.18), radius: 10, y: 4)
                } else if isHovered {
                    RoundedRectangle(cornerRadius: DS.Radius.md, style: .continuous)
                        .fill(Color.white.opacity(0.07))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredSection = hovering ? section : (hoveredSection == section ? nil : hoveredSection)
        }
    }

    @ViewBuilder
    private func sidebarBadge(for section: NavigationSection) -> some View {
        switch section {
        case .systemJunk:
            if let preview = state.cleanPreview, preview.totalBytes > 0 {
                Text(preview.potentialLabel)
                    .font(DS.Font.micro.monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
        case .clutter:
            let total = state.installers.count + state.purgeArtifacts.count
            if total > 0 {
                Text("\(total)")
                    .font(DS.Font.micro.monospacedDigit())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.18), in: Capsule())
            }
        default:
            EmptyView()
        }
    }

    // MARK: - Detail Routing

    @ViewBuilder
    private var detailContent: some View {
        if !state.envInfo.isInstalled && state.envInfo.version != "Checking..." {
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
            DSGlassHeroEmblem(icon: "exclamationmark.triangle.fill", accentTop: DS.Colors.warning, accentBottom: DS.Colors.danger, size: 132)
            Text("Mole CLI Not Detected")
                .font(DS.Font.heroTitle)
                .foregroundStyle(.white)
            Text("Install Mole via Homebrew to power Moler:\nbrew install mole")
                .font(DS.Font.heroSubtitle)
                .multilineTextAlignment(.center)
                .foregroundStyle(DS.Colors.textSecondary)
            Button("Re-check Installation") {
                Task { state.envInfo = await MoleService.detectEnvironment() }
            }
            .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary))
            .padding(.top, DS.Space.xs)
        }
        .padding(DS.Space.xxl)
    }
}
