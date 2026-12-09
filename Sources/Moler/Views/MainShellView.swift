import SwiftUI
import AppKit

struct MainShellView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        @Bindable var bindableState = state

        ZStack(alignment: .bottom) {
            NavigationSplitView {
                sidebar
                    .navigationSplitViewColumnWidth(
                        min: DS.Size.sidebarMin,
                        ideal: DS.Size.sidebarIdeal,
                        max: DS.Size.sidebarMax
                    )
            } detail: {
                detailContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(DS.Surface.canvas)
            }
            .navigationSplitViewStyle(.balanced)

            if let toast = state.toastMessage {
                HStack(spacing: DS.Space.xs) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(DS.Colors.success)
                    Text(toast)
                        .font(DS.Font.bodyStrong)
                }
                .padding(.horizontal, DS.Space.md)
                .padding(.vertical, DS.Space.sm - 2)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(DS.Surface.borderMedium, lineWidth: 1))
                .shadow(color: .black.opacity(0.18), radius: 16, y: 6)
                .padding(.bottom, DS.Space.lg)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(DS.Motion.snappy, value: state.toastMessage)
        .task {
            await state.bootstrap()
        }
    }

    private var sidebar: some View {
        @Bindable var bindableState = state
        return VStack(spacing: 0) {
            // Brand mark + Health badge
            HStack(spacing: DS.Space.sm) {
                Group {
                    if let iconPath = Bundle.main.path(forResource: "MolerIcon3D", ofType: "png"),
                       let img = NSImage(contentsOfFile: iconPath) {
                        Image(nsImage: img)
                            .resizable()
                            .interpolation(.high)
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 40, height: 40)
                    } else {
                        ZStack {
                            RoundedRectangle(cornerRadius: DS.Radius.sm + 1, style: .continuous)
                                .fill(DS.Colors.heroGradient)
                                .frame(width: 36, height: 36)
                            Image(systemName: "sparkles")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text("Moler")
                        .font(DS.Font.sectionTitle)
                    Text(state.envInfo.isInstalled ? "Mole CLI v\(state.envInfo.version)" : "Mole CLI Missing")
                        .font(DS.Font.micro)
                        .foregroundStyle(DS.Colors.textSecondary)
                }
                Spacer()
                if let score = state.status?.healthScore {
                    DSStatusPill(text: "\(score)", color: DS.Colors.health(for: score), icon: "heart.fill")
                }
            }
            .padding(.horizontal, DS.Space.md)
            .padding(.top, DS.Space.sm)
            .padding(.bottom, DS.Space.sm)

            List(selection: $bindableState.selectedSection) {
                ForEach(NavigationSection.Group.allCases, id: \.self) { group in
                    Section {
                        ForEach(NavigationSection.allCases.filter { $0.group == group }) { section in
                            sidebarRow(for: section)
                                .tag(section)
                        }
                    } header: {
                        Text(group.rawValue.uppercased())
                            .font(DS.Font.micro)
                            .foregroundStyle(DS.Colors.textMuted)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            // Live visual disk footer
            if let disk = state.status?.primaryDisk, let usedPct = disk.usedPercent {
                Button {
                    state.selectedSection = .spaceLens
                } label: {
                    VStack(alignment: .leading, spacing: DS.Space.xs) {
                        HStack {
                            Label("Macintosh HD", systemImage: "internaldrive.fill")
                                .font(DS.Font.captionStrong)
                                .foregroundStyle(DS.Colors.textPrimary)
                            Spacer()
                            Text("\(DS.Format.bytes(disk.freeBytes)) free")
                                .font(DS.Font.micro.monospacedDigit())
                                .foregroundStyle(DS.Colors.usage(for: usedPct))
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(DS.Surface.track)
                                Capsule()
                                    .fill(
                                        LinearGradient(
                                            colors: [DS.Colors.usage(for: usedPct), DS.Colors.usage(for: usedPct).opacity(0.75)],
                                            startPoint: .leading,
                                            endPoint: .trailing
                                        )
                                    )
                                    .frame(width: geo.size.width * CGFloat(min(1, max(0.03, usedPct / 100))))
                            }
                        }
                        .frame(height: DS.Size.barHeightSM + 1)

                        HStack {
                            Text(String(format: "%.0f%% used", usedPct))
                            Spacer()
                            Text("Explore Space Lens →")
                        }
                        .font(DS.Font.micro)
                        .foregroundStyle(DS.Colors.textSecondary)
                    }
                    .padding(.horizontal, DS.Space.md)
                    .padding(.vertical, DS.Space.sm)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sidebarRow(for section: NavigationSection) -> some View {
        let isSelected = state.selectedSection == section
        return HStack(spacing: DS.Space.sm - 2) {
            ZStack {
                RoundedRectangle(cornerRadius: DS.Radius.xs + 1, style: .continuous)
                    .fill(isSelected ? section.accentColor : section.accentColor.opacity(0.14))
                    .frame(width: DS.Size.iconBadgeSM, height: DS.Size.iconBadgeSM)
                Image(systemName: section.icon)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(isSelected ? .white : section.accentColor)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(section.rawValue)
                    .font(isSelected ? DS.Font.bodyStrong : DS.Font.body)
                Text(section.subtitle)
                    .font(DS.Font.micro)
                    .foregroundStyle(DS.Colors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: 4)
            badge(for: section)
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private func badge(for section: NavigationSection) -> some View {
        switch section {
        case .systemJunk:
            if let preview = state.cleanPreview, preview.totalBytes > 0 {
                DSStatusPill(text: preview.potentialLabel, color: section.accentColor)
            }
        case .clutter:
            let total = state.installers.count + state.purgeArtifacts.count
            if total > 0 {
                DSStatusPill(text: "\(total)", color: section.accentColor)
            }
        default:
            EmptyView()
        }
    }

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
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 46))
                .foregroundStyle(DS.Colors.warning)
            Text("Mole CLI Not Detected")
                .font(DS.Font.pageTitle)
            Text("Install Mole via Homebrew to power this app:\nbrew install mole")
                .font(DS.Font.body)
                .multilineTextAlignment(.center)
                .foregroundStyle(DS.Colors.textSecondary)
            Button("Re-check Installation") {
                Task { state.envInfo = await MoleService.detectEnvironment() }
            }
            .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary))
        }
        .padding(DS.Space.xxl)
    }
}
