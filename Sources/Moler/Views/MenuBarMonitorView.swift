import SwiftUI
import AppKit

struct MenuBarMonitorView: View {
    @Environment(AppState.self) private var state
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.sm) {
            HStack(spacing: DS.Space.sm) {
                if let img = DSAssetCache.shared.bundledImage(named: "MolerIcon3D", ext: "png", maxPixelDimension: 56) {
                    Image(nsImage: img)
                        .resizable()
                        .interpolation(.high)
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 28, height: 28)
                } else {
                    ZStack {
                        RoundedRectangle(cornerRadius: DS.Radius.xs + 1, style: .continuous)
                            .fill(DS.Colors.heroGradient)
                            .frame(width: 26, height: 26)
                        Image(systemName: "sparkles")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                Text("Moler")
                    .font(DS.Font.cardTitle)
                Spacer()
                if let score = state.status?.healthScore {
                    DSStatusPill(text: "Health \(score)", color: DS.Colors.health(for: score), icon: "heart.fill")
                }
            }

            Divider()

            if let snap = state.status {
                VStack(spacing: DS.Space.sm - 2) {
                    if let disk = snap.primaryDisk {
                        barRow(
                            icon: "internaldrive.fill",
                            title: "Macintosh HD",
                            rightText: "\(DS.Format.bytes(disk.freeBytes)) free",
                            percent: disk.usedPercent ?? 0,
                            color: DS.Colors.usage(for: disk.usedPercent ?? 0)
                        )
                    }
                    if let mem = snap.memory {
                        VStack(alignment: .leading, spacing: 6) {
                            barRow(
                                icon: "memorychip.fill",
                                title: "Memory",
                                rightText: String(format: "%.0f%% · %@", mem.usedPercent ?? 0, (mem.pressure ?? "normal").capitalized),
                                percent: mem.usedPercent ?? 0,
                                color: DS.Colors.brandPrimary
                            )
                            HStack(spacing: DS.Space.xs) {
                                if let freedMsg = state.lastFreedRAMMessage {
                                    Text(freedMsg)
                                        .font(DS.Font.micro)
                                        .foregroundStyle(DS.Colors.success)
                                        .lineLimit(1)
                                } else {
                                    Text("\(DS.Format.bytes(mem.available ?? 0)) available")
                                        .font(DS.Font.micro.monospacedDigit())
                                        .foregroundStyle(DS.Colors.textMuted)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Button {
                                    Task { await state.freeUpRAM() }
                                } label: {
                                    HStack(spacing: 4) {
                                        if state.isFreeingRAM {
                                            ProgressView().controlSize(.mini)
                                        } else {
                                            Image(systemName: "bolt.circle.fill")
                                                .font(.system(size: 10.5, weight: .semibold))
                                        }
                                        Text(state.isFreeingRAM ? "Freeing..." : "Free Up RAM")
                                            .font(DS.Font.micro)
                                    }
                                    .foregroundStyle(.white)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3.5)
                                    .background(DS.Colors.brandPrimary.opacity(0.24), in: Capsule())
                                    .overlay(Capsule().strokeBorder(DS.Colors.brandPrimary.opacity(0.45), lineWidth: 0.75))
                                }
                                .buttonStyle(.plain)
                                .disabled(state.isFreeingRAM)
                            }
                        }
                    }
                    if let cpu = snap.cpu {
                        barRow(
                            icon: "cpu.fill",
                            title: "CPU Load",
                            rightText: String(format: "%.1f%%", cpu.usage ?? 0),
                            percent: cpu.usage ?? 0,
                            color: DS.Colors.brandSecondary
                        )
                    }
                    if let bat = snap.primaryBattery {
                        HStack {
                            Label("Battery", systemImage: "battery.100.bolt")
                                .font(DS.Font.captionStrong)
                                .lineLimit(1)
                            Spacer()
                            Text("\(Int(bat.percent ?? 0))% · \(bat.status ?? "")")
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                    }
                }
            } else {
                Text("Streaming Mac telemetry...")
                    .font(DS.Font.caption)
                    .foregroundStyle(DS.Colors.textSecondary)
            }

            Divider()

            VStack(spacing: 4) {
                menuActionRow(title: "Open Smart Care", icon: "sparkles", color: DS.Colors.brandPrimary) {
                    openMainWindow(section: .smartCare)
                }
                menuActionRow(title: "Scan System Junk", icon: "trash.slash.fill", color: DS.Colors.brandSecondary) {
                    openMainWindow(section: .systemJunk)
                }
                menuActionRow(title: "Visual Space Lens", icon: "chart.pie.fill", color: DS.Colors.teal) {
                    openMainWindow(section: .spaceLens)
                }
                menuActionRow(title: "Settings", icon: "gearshape.fill", color: DS.Colors.slate) {
                    openMainWindow(section: .settings)
                }
            }

            Divider()

            Button("Quit Moler") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(DS.Font.caption)
            .foregroundStyle(DS.Colors.textSecondary)
        }
        .padding(DS.Space.md)
        .frame(width: 288)
        .background(DSAtmosphericCanvas(section: state.selectedSection))
        .onAppear {
            state.setMenuBarPopoverOpen(true)
        }
        .onDisappear {
            state.setMenuBarPopoverOpen(false)
        }
    }

    private func menuActionRow(title: String, icon: String, color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: DS.Space.xs) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(width: 18)
                Text(title)
                    .font(DS.Font.bodyStrong)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(DS.Colors.textMuted)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, DS.Space.xs)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func barRow(icon: String, title: String, rightText: String, percent: Double, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label(title, systemImage: icon)
                    .font(DS.Font.captionStrong)
                    .lineLimit(1)
                Spacer()
                Text(rightText)
                    .font(DS.Font.micro.monospacedDigit())
                    .foregroundStyle(DS.Colors.textSecondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(DS.Surface.track)
                    Capsule()
                        .fill(color)
                        .frame(width: max(3, geo.size.width * CGFloat(min(1, percent / 100))))
                }
            }
            .frame(height: DS.Size.barHeightSM)
        }
    }

    private func openMainWindow(section: NavigationSection) {
        state.selectedSection = section
        if let delegate = MolerAppDelegate.shared {
            delegate.showMainWindow()
        } else {
            NSApplication.shared.setActivationPolicy(.regular)
            NSApplication.shared.activate(ignoringOtherApps: true)
            if let existing = NSApplication.shared.windows.first(where: { $0.canBecomeMain }) {
                existing.makeKeyAndOrderFront(nil)
            } else {
                openWindow(id: "main")
            }
        }
    }
}
