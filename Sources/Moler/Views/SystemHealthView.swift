import SwiftUI

struct SystemHealthView: View {
    @Environment(AppState.self) private var state

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DS.Space.lg) {
                DSPageHeader(
                    title: "System Health",
                    subtitle: "Live visual cockpit streaming CPU cores, memory composition, storage, network, battery, thermals & processes.",
                    icon: NavigationSection.systemHealth.icon,
                    accent: NavigationSection.systemHealth.accentColor
                ) {
                    if let snap = state.status {
                        HStack(spacing: DS.Space.xs) {
                            DSStatusPill(text: "Live · \(state.preferences.telemetryIntervalSeconds)s", color: DS.Colors.success, icon: "dot.radiowaves.left.and.right")
                            if let procs = snap.procs {
                                DSStatusPill(text: "\(procs) processes", color: DS.Colors.slate)
                            }
                        }
                    }
                }

                if let snap = state.status {
                    heroSummary(snap)
                    cpuAndMemorySection(snap)
                    storageAndNetworkSection(snap)
                    batteryAndBluetoothSection(snap)
                    topProcessesCard(snap)
                } else {
                    DSTokenCard(padding: DS.Space.xxl, accentGlow: NavigationSection.systemHealth.accentColor) {
                        DSScanRadarPulse(
                            accent: NavigationSection.systemHealth.accentColor,
                            icon: "waveform.path.ecg",
                            title: "Connecting Live Telemetry...",
                            subtitle: "Streaming real-time system metrics from Mole Status"
                        )
                    }
                }
            }
            .padding(DS.Space.page)
        }
    }

    private func heroSummary(_ snap: MoleStatusSnapshot) -> some View {
        let score = snap.healthScore ?? 0
        let accent = DS.Colors.health(for: score)

        return DSTokenCard(padding: DS.Space.lg, accentGlow: accent) {
            HStack(spacing: DS.Space.xl) {
                DSVisualRingGauge(
                    progress: Double(score) / 100.0,
                    color: accent,
                    secondaryColor: DS.Colors.brandSecondary,
                    lineWidth: 11,
                    valueText: "\(score)",
                    labelText: snap.healthScoreMsg ?? "Healthy",
                    size: 108
                )

                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    let displayTitle = [snap.hardware?.model, snap.host].compactMap { $0 }.first(where: { !$0.isEmpty }) ?? "Mac"
                    let specParts = [snap.hardware?.cpuModel, snap.hardware?.totalRAM, snap.hardware?.osVersion]
                        .compactMap { $0 }
                        .filter { !$0.isEmpty }

                    Text(displayTitle)
                        .font(DS.Font.pageTitle)
                    if !specParts.isEmpty {
                        Text(specParts.joined(separator: " · "))
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)
                    } else if let platform = snap.platform, !platform.isEmpty {
                        Text(platform)
                            .font(DS.Font.body)
                            .foregroundStyle(DS.Colors.textSecondary)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: DS.Space.xs) {
                            if let uptime = snap.uptime {
                                DSStatusPill(text: "Uptime \(uptime)", color: DS.Colors.brandSecondary, icon: "clock")
                            }
                            if let proxy = snap.proxy, proxy.enabled == true {
                                DSStatusPill(text: "VPN / \(proxy.type ?? "Proxy")", color: DS.Colors.brandPrimary, icon: "lock.shield")
                            }
                            if let gpu = snap.gpu?.first, let cores = gpu.coreCount, cores > 0 {
                                DSStatusPill(text: "\(cores)-core GPU", color: DS.Colors.violet, icon: "display")
                            }
                        }
                    }
                    .padding(.top, 2)
                }
                Spacer()
            }
        }
    }

    private func cpuAndMemorySection(_ snap: MoleStatusSnapshot) -> some View {
        HStack(alignment: .top, spacing: DS.Space.md) {
            // CPU Cockpit Card
            DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.brandSecondary) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("CPU Load", systemImage: "cpu.fill")
                            .font(DS.Font.sectionTitle)
                            .foregroundStyle(DS.Colors.brandSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        Text(String(format: "%.1f%%", snap.cpu?.usage ?? 0))
                            .font(DS.Font.displayMetric)
                            .monospacedDigit()
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }

                    DSLiveAreaChart(values: state.cpuHistory, maxValue: 100, color: DS.Colors.brandSecondary)
                        .frame(height: 68)

                    if let cpu = snap.cpu {
                        HStack {
                            Text("Load avg: \(String(format: "%.2f", cpu.load1 ?? 0)) / \(String(format: "%.2f", cpu.load5 ?? 0)) / \(String(format: "%.2f", cpu.load15 ?? 0))")
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                            Spacer()
                            if let p = cpu.pCoreCount, let e = cpu.eCoreCount, p + e > 0 {
                                DSStatusPill(text: "\(p)P + \(e)E cores", color: DS.Colors.brandSecondary)
                            }
                        }
                        .font(DS.Font.caption.monospacedDigit())
                        .foregroundStyle(DS.Colors.textSecondary)

                        if let perCore = cpu.perCore, !perCore.isEmpty {
                            Divider()
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
                                ForEach(Array(perCore.enumerated()), id: \.offset) { idx, val in
                                    HStack(spacing: 6) {
                                        Text("C\(idx + 1)")
                                            .font(DS.Font.micro.monospacedDigit())
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .frame(width: 26, alignment: .leading)
                                        GeometryReader { geo in
                                            ZStack(alignment: .leading) {
                                                Capsule().fill(DS.Surface.track)
                                                Capsule()
                                                    .fill(DS.Colors.usage(for: val))
                                                    .frame(width: max(3, geo.size.width * CGFloat(min(1, val / 100))))
                                            }
                                        }
                                        .frame(height: 6)
                                        Text(String(format: "%3.0f%%", val))
                                            .font(DS.Font.micro.monospacedDigit())
                                            .foregroundStyle(DS.Colors.textSecondary)
                                            .lineLimit(1)
                                            .fixedSize(horizontal: true, vertical: false)
                                            .frame(width: 36, alignment: .trailing)
                                    }
                                }
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)

            // Memory Visual Donut + Area Card
            DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.brandPrimary) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("Memory Composition", systemImage: "memorychip.fill")
                            .font(DS.Font.sectionTitle)
                            .foregroundStyle(DS.Colors.brandPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        if let pressure = snap.memory?.pressure, !pressure.isEmpty {
                            DSStatusPill(
                                text: pressure.capitalized,
                                color: pressure.lowercased() == "normal" ? DS.Colors.success : DS.Colors.warning
                            )
                        }
                    }

                    if let mem = snap.memory {
                        let used = Double(mem.used ?? 0)
                        let cached = Double(mem.cached ?? 0)
                        let avail = Double(mem.available ?? 0)
                        let activeApp = max(0, used - cached)
                        let memSlices: [DSDonutSlice] = {
                            var list = [
                                DSDonutSlice(id: "active", label: "Active & Wired", value: activeApp, valueText: DS.Format.bytes(Int64(activeApp)), color: DS.Colors.brandPrimary)
                            ]
                            if cached > 0 {
                                list.append(DSDonutSlice(id: "cached", label: "Cached Files", value: cached, valueText: DS.Format.bytes(Int64(cached)), color: DS.Colors.brandSecondary))
                            }
                            list.append(DSDonutSlice(id: "avail", label: "Available", value: avail, valueText: DS.Format.bytes(Int64(avail)), color: DS.Colors.success))
                            return list
                        }()

                        DSDonutChartView(
                            slices: memSlices,
                            centerTitle: String(format: "%.0f%%", mem.usedPercent ?? 0),
                            centerSubtitle: DS.Format.bytes(mem.total ?? 0),
                            verticalLayout: true
                        )

                        Divider()

                        HStack(spacing: DS.Space.sm) {
                            metricBadge(label: "Swap Used", value: DS.Format.bytes(mem.swapUsed ?? 0), color: (mem.swapUsed ?? 0) > 1_000_000_000 ? DS.Colors.warning : DS.Colors.slate)
                            Spacer()
                            Button {
                                Task { await state.freeUpRAM() }
                            } label: {
                                if state.isFreeingRAM {
                                    HStack(spacing: 5) {
                                        ProgressView().controlSize(.mini)
                                        Text("Freeing RAM...")
                                    }
                                } else {
                                    Label("Free Up RAM", systemImage: "bolt.circle.fill")
                                }
                            }
                            .buttonStyle(DSPrimaryButtonStyle(tint: DS.Colors.brandPrimary, compact: true))
                            .disabled(state.isFreeingRAM)
                        }

                        if let freedMsg = state.lastFreedRAMMessage {
                            Text(freedMsg)
                                .font(DS.Font.micro)
                                .foregroundStyle(DS.Colors.success)
                                .lineLimit(1)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func storageAndNetworkSection(_ snap: MoleStatusSnapshot) -> some View {
        HStack(alignment: .top, spacing: DS.Space.md) {
            DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.teal) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("Storage & Disk I/O", systemImage: "internaldrive.fill")
                            .font(DS.Font.sectionTitle)
                            .foregroundStyle(DS.Colors.teal)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                        Spacer()
                        if let io = snap.diskIO {
                            DSStatusPill(text: String(format: "R %.1f · W %.1f MB/s", io.readRate ?? 0, io.writeRate ?? 0), color: DS.Colors.teal)
                        }
                    }

                    ForEach(snap.disks ?? []) { disk in
                        let pct = disk.usedPercent ?? 0
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(disk.mount == "/" ? "Macintosh HD" : (disk.mount ?? "Volume"))
                                    .font(DS.Font.bodyStrong)
                                    .lineLimit(1)
                                if let smart = disk.smartStatus, !smart.isEmpty {
                                    DSStatusPill(text: "SMART: \(smart.capitalized)", color: DS.Colors.success)
                                }
                                Spacer()
                                Text("\(DS.Format.bytes(disk.freeBytes)) free")
                                    .font(DS.Font.captionStrong.monospacedDigit())
                                    .foregroundStyle(DS.Colors.usage(for: pct))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(DS.Surface.track)
                                    Capsule()
                                        .fill(DS.Colors.usage(for: pct))
                                        .frame(width: geo.size.width * CGFloat(min(1, pct / 100)))
                                }
                            }
                            .frame(height: DS.Size.barHeightMD)
                            HStack {
                                Text("\(DS.Format.bytes(disk.used ?? 0)) used of \(DS.Format.bytes(disk.total ?? 0))")
                                Spacer()
                                Text((disk.fstype ?? "apfs").uppercased())
                            }
                            .font(DS.Font.micro.monospacedDigit())
                            .foregroundStyle(DS.Colors.textSecondary)
                        }
                    }

                    if let trash = snap.trashSize {
                        Divider()
                        metricRow("Trash Footprint", value: DS.Format.bytes(trash))
                    }
                }
            }
            .frame(maxWidth: .infinity)

            DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.warning) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    HStack {
                        Label("Network Activity", systemImage: "network")
                            .font(DS.Font.sectionTitle)
                            .foregroundStyle(DS.Colors.warning)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        if let ip = snap.primaryIP {
                            DSStatusPill(text: ip, color: DS.Colors.slate)
                        }
                    }

                    HStack(spacing: DS.Space.lg) {
                        metricBadge(label: "Download", value: String(format: "%.2f MB/s", snap.totalRxMBs), color: DS.Colors.success)
                        metricBadge(label: "Upload", value: String(format: "%.2f MB/s", snap.totalTxMBs), color: DS.Colors.brandSecondary)
                        Spacer()
                    }

                    DSLiveAreaChart(
                        values: state.rxHistory,
                        maxValue: 2.0,
                        color: DS.Colors.success,
                        secondaryValues: state.txHistory,
                        secondaryColor: DS.Colors.brandSecondary
                    )
                    .frame(height: 68)

                    if let proxy = snap.proxy, proxy.enabled == true {
                        metricRow("Active Tunnel / Proxy", value: "\(proxy.type ?? "VPN") (\(proxy.host ?? ""))")
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func batteryAndBluetoothSection(_ snap: MoleStatusSnapshot) -> some View {
        HStack(alignment: .top, spacing: DS.Space.md) {
            DSTokenCard(padding: DS.Space.lg, accentGlow: DS.Colors.success) {
                HStack(spacing: DS.Space.lg) {
                    if let bat = snap.primaryBattery {
                        let batPct = bat.percent ?? 0
                        DSVisualRingGauge(
                            progress: batPct / 100.0,
                            color: (bat.health?.lowercased().contains("check") ?? false) ? DS.Colors.warning : DS.Colors.success,
                            lineWidth: 9,
                            valueText: "\(Int(batPct))%",
                            labelText: bat.status ?? "Power",
                            size: 96
                        )
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Label("Battery & Power", systemImage: "battery.100.bolt")
                            .font(DS.Font.cardTitle)
                        if let bat = snap.primaryBattery {
                            metricRow("Health", value: bat.health ?? "Normal")
                            metricRow("Cycle Count", value: "\(bat.cycleCount ?? 0)")
                            if let cap = bat.capacity, cap > 0 {
                                metricRow("Max Capacity", value: "\(cap)%")
                            }
                        }
                        if let thermal = snap.thermal {
                            if let sysP = thermal.systemPower, sysP > 0 {
                                metricRow("System Draw", value: String(format: "%.1f W", sysP))
                            }
                            if let adapterP = thermal.adapterPower, adapterP > 0 {
                                metricRow("Power Adapter", value: String(format: "%.0f W", adapterP))
                            }
                            if let batT = thermal.batteryTemp, batT > 0 {
                                metricRow("Battery Temp", value: String(format: "%.1f °C", batT))
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .frame(maxWidth: .infinity)

            DSTokenCard(padding: DS.Space.lg) {
                VStack(alignment: .leading, spacing: DS.Space.sm) {
                    let connected = (snap.bluetooth ?? []).filter { $0.connected == true }
                    HStack {
                        Label("Connected Peripherals", systemImage: "wave.3.right")
                            .font(DS.Font.cardTitle)
                            .foregroundStyle(DS.Colors.brandSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        Spacer()
                        DSStatusPill(text: "\(connected.count) active", color: DS.Colors.brandSecondary)
                    }

                    if connected.isEmpty {
                        Text("No Bluetooth peripherals currently connected.")
                            .font(DS.Font.caption)
                            .foregroundStyle(DS.Colors.textSecondary)
                            .padding(.vertical, DS.Space.sm)
                    } else {
                        ForEach(connected) { dev in
                            HStack(spacing: DS.Space.sm) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .font(.system(size: 12))
                                    .foregroundStyle(DS.Colors.success)
                                Text(dev.name ?? "Device")
                                    .font(DS.Font.bodyStrong)
                                    .lineLimit(1)
                                Spacer()
                                if let bat = dev.battery, !bat.isEmpty {
                                    DSStatusPill(text: bat, color: DS.Colors.success, icon: "battery.100")
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func topProcessesCard(_ snap: MoleStatusSnapshot) -> some View {
        let procs = snap.topProcesses ?? []
        let maxCPU = max(10.0, procs.compactMap(\.cpu).max() ?? 10.0)

        return DSTokenCard(padding: DS.Space.lg) {
            VStack(alignment: .leading, spacing: DS.Space.sm) {
                Label("Top Active Processes", systemImage: "list.bullet.rectangle.portrait")
                    .font(DS.Font.sectionTitle)

                if procs.isEmpty {
                    Text("Collecting process metrics...")
                        .font(DS.Font.caption)
                        .foregroundStyle(DS.Colors.textSecondary)
                } else {
                    HStack {
                        Text("PROCESS").frame(maxWidth: .infinity, alignment: .leading)
                        Text("CPU ACTIVITY").frame(width: 150, alignment: .leading)
                        Text("PID").frame(width: 56, alignment: .trailing)
                        Text("MEMORY").frame(width: 84, alignment: .trailing)
                    }
                    .font(DS.Font.micro)
                    .foregroundStyle(DS.Colors.textMuted)

                    Divider()

                    ForEach(procs.prefix(10)) { proc in
                        let cpuVal = proc.cpu ?? 0
                        HStack(spacing: DS.Space.xs) {
                            Text(proc.name ?? "Unknown")
                                .font(DS.Font.bodyStrong)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            HStack(spacing: 6) {
                                GeometryReader { geo in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(DS.Surface.track)
                                        Capsule()
                                            .fill(cpuVal > 60 ? DS.Colors.danger : DS.Colors.brandSecondary)
                                            .frame(width: max(3, geo.size.width * CGFloat(min(1, cpuVal / maxCPU))))
                                    }
                                }
                                .frame(height: 5)
                                Text(String(format: "%.1f%%", cpuVal))
                                    .font(DS.Font.captionStrong.monospacedDigit())
                                    .foregroundStyle(cpuVal > 60 ? DS.Colors.danger : DS.Colors.textPrimary)
                                    .frame(width: 46, alignment: .trailing)
                            }
                            .frame(width: 150)

                            Text("\(proc.pid ?? 0)")
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                                .frame(width: 56, alignment: .trailing)

                            Text(DS.Format.bytes(proc.memoryBytes ?? 0))
                                .font(DS.Font.caption.monospacedDigit())
                                .foregroundStyle(DS.Colors.textSecondary)
                                .frame(width: 84, alignment: .trailing)
                        }
                        .padding(.vertical, 3)
                    }
                }
            }
        }
    }

    private func metricBadge(label: String, value: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label.uppercased())
                .font(DS.Font.micro)
                .foregroundStyle(DS.Colors.textMuted)
                .lineLimit(1)
            Text(value)
                .font(DS.Font.cardTitle.monospacedDigit())
                .foregroundStyle(color)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private func metricRow(_ label: String, value: String) -> some View {
        HStack(spacing: DS.Space.xs) {
            Text(label)
                .font(DS.Font.caption)
                .foregroundStyle(DS.Colors.textSecondary)
                .lineLimit(1)
            Spacer()
            Text(value)
                .font(DS.Font.captionStrong.monospacedDigit())
                .lineLimit(1)
                .truncationMode(.tail)
        }
    }
}
