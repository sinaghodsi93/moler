import Foundation
import Darwin

/// Zero-subprocess native macOS telemetry sampler (Mach kernel + Foundation volume APIs).
/// Runs in < 0.2ms with 0 child processes and 0 MB extra daemon memory — used for instant startup,
/// background menu bar updates, and non-System-Health tabs so `status-go` only runs on demand.
final class NativeTelemetrySampler: @unchecked Sendable {
    private let lock = NSLock()
    private var prevUser: UInt64 = 0
    private var prevSystem: UInt64 = 0
    private var prevIdle: UInt64 = 0
    private var prevNice: UInt64 = 0
    private var hasPrevCPU: Bool = false

    func sample(merging previous: MoleStatusSnapshot? = nil) -> MoleStatusSnapshot {
        let disk = sampleRootDisk()
        let mem = sampleMemory()
        let cpuUsage = sampleCPUUsage()
        let load = sampleLoadAverage()
        let uptimeSec = Int(ProcessInfo.processInfo.systemUptime)

        let cpuInfo = CPUInfo(
            usage: cpuUsage,
            perCore: previous?.cpu?.perCore,
            load1: load.0,
            load5: load.1,
            load15: load.2,
            coreCount: ProcessInfo.processInfo.processorCount,
            logicalCPU: ProcessInfo.processInfo.activeProcessorCount,
            pCoreCount: previous?.cpu?.pCoreCount,
            eCoreCount: previous?.cpu?.eCoreCount
        )

        let diskUsedPct = disk.usedPercent ?? 0
        let memUsedPct = mem.usedPercent ?? 0
        let score = computeHealthScore(cpuPct: cpuUsage, memPct: memUsedPct, diskPct: diskUsedPct)
        let scoreMsg: String = {
            if score >= 85 { return "Excellent" }
            if score >= 70 { return "Good" }
            if score >= 50 { return "Fair" }
            return "Needs Care"
        }()

        let existingDisks = previous?.disks ?? []
        let mergedDisks: [DiskInfo] = {
            if existingDisks.isEmpty {
                return [disk]
            }
            var updated = existingDisks
            if let rootIdx = updated.firstIndex(where: { $0.mount == "/" }) {
                updated[rootIdx] = DiskInfo(
                    mount: "/",
                    device: updated[rootIdx].device,
                    used: disk.used,
                    total: disk.total,
                    usedPercent: disk.usedPercent,
                    fstype: updated[rootIdx].fstype ?? "apfs",
                    external: false,
                    smartStatus: updated[rootIdx].smartStatus
                )
            } else {
                updated.insert(disk, at: 0)
            }
            return updated
        }()

        let mergedMemory = MemoryInfo(
            used: mem.used,
            total: mem.total,
            available: mem.available,
            usedPercent: mem.usedPercent,
            swapUsed: previous?.memory?.swapUsed ?? 0,
            swapTotal: previous?.memory?.swapTotal ?? 0,
            cached: mem.cached,
            pressure: mem.pressure
        )

        return MoleStatusSnapshot(
            collectedAt: ISO8601DateFormatter().string(from: Date()),
            host: previous?.host ?? Host.current().localizedName,
            platform: previous?.platform,
            uptime: formatUptime(uptimeSec),
            uptimeSeconds: uptimeSec,
            procs: previous?.procs,
            hardware: previous?.hardware ?? sampleHardware(),
            healthScore: previous?.healthScore ?? score,
            healthScoreMsg: previous?.healthScoreMsg ?? scoreMsg,
            cpu: cpuInfo,
            gpu: previous?.gpu,
            memory: mergedMemory,
            disks: mergedDisks,
            trashSize: previous?.trashSize,
            diskIO: previous?.diskIO,
            network: previous?.network,
            networkHistory: previous?.networkHistory,
            proxy: previous?.proxy,
            batteries: previous?.batteries,
            thermal: previous?.thermal,
            bluetooth: previous?.bluetooth,
            topProcesses: previous?.topProcesses,
            zombieCount: previous?.zombieCount
        )
    }

    private func sampleRootDisk() -> DiskInfo {
        let rootURL = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        if let vals = try? rootURL.resourceValues(forKeys: keys),
           let total = vals.volumeTotalCapacity, total > 0 {
            let total64 = UInt64(total)
            let availSigned = vals.volumeAvailableCapacityForImportantUsage ?? Int64(vals.volumeAvailableCapacity ?? 0)
            let avail64 = UInt64(max(0, availSigned))
            let used64 = total64 >= avail64 ? (total64 - avail64) : 0
            let pct = (Double(used64) / Double(total64)) * 100.0
            return DiskInfo(
                mount: "/",
                device: nil,
                used: used64,
                total: total64,
                usedPercent: pct,
                fstype: "apfs",
                external: false,
                smartStatus: nil
            )
        }
        return DiskInfo(mount: "/", device: nil, used: 0, total: 1, usedPercent: 0, fstype: "apfs", external: false, smartStatus: nil)
    }

    private func sampleMemory() -> MemoryInfo {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, hostPort) }

        let result = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(hostPort, HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return MemoryInfo(used: 0, total: totalBytes, available: totalBytes, usedPercent: 0, swapUsed: 0, swapTotal: 0, cached: 0, pressure: "normal")
        }

        let pageSize = UInt64(vm_kernel_page_size)
        let active = UInt64(vmStats.active_count) * pageSize
        let wired = UInt64(vmStats.wire_count) * pageSize
        let compressed = UInt64(vmStats.compressor_page_count) * pageSize
        let speculative = UInt64(vmStats.speculative_count) * pageSize
        let inactive = UInt64(vmStats.inactive_count) * pageSize
        let free = UInt64(vmStats.free_count) * pageSize
        let external = UInt64(vmStats.external_page_count) * pageSize

        let used = min(totalBytes, active + wired + compressed)
        let available = free + inactive + speculative
        let usedPct = totalBytes > 0 ? (Double(used) / Double(totalBytes)) * 100.0 : 0
        let pressure = usedPct > 85 ? "warn" : "normal"

        return MemoryInfo(
            used: used,
            total: totalBytes,
            available: available,
            usedPercent: usedPct,
            swapUsed: 0,
            swapTotal: 0,
            cached: external,
            pressure: pressure
        )
    }

    private func sampleCPUUsage() -> Double {
        var loadInfo = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.size / MemoryLayout<integer_t>.size)
        let hostPort = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, hostPort) }

        let kr = withUnsafeMutablePointer(to: &loadInfo) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics(hostPort, HOST_CPU_LOAD_INFO, intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else { return 0 }

        let u = UInt64(loadInfo.cpu_ticks.0)
        let s = UInt64(loadInfo.cpu_ticks.1)
        let i = UInt64(loadInfo.cpu_ticks.2)
        let n = UInt64(loadInfo.cpu_ticks.3)

        lock.lock()
        defer { lock.unlock() }

        guard hasPrevCPU else {
            prevUser = u; prevSystem = s; prevIdle = i; prevNice = n
            hasPrevCPU = true
            return 0
        }

        let du = u >= prevUser ? u - prevUser : 0
        let ds = s >= prevSystem ? s - prevSystem : 0
        let di = i >= prevIdle ? i - prevIdle : 0
        let dn = n >= prevNice ? n - prevNice : 0

        prevUser = u; prevSystem = s; prevIdle = i; prevNice = n

        let total = du + ds + di + dn
        guard total > 0 else { return 0 }
        return min(100.0, max(0.0, (Double(du + ds + dn) / Double(total)) * 100.0))
    }

    private func sampleLoadAverage() -> (Double, Double, Double) {
        var avg = [Double](repeating: 0, count: 3)
        _ = getloadavg(&avg, 3)
        return (avg[0], avg[1], avg[2])
    }

    private func sampleHardware() -> HardwareInfo {
        let ramGB = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824.0
        let os = ProcessInfo.processInfo.operatingSystemVersion
        return HardwareInfo(
            model: "Mac",
            cpuModel: nil,
            totalRAM: String(format: "%.1f GB", ramGB),
            diskSize: nil,
            osVersion: "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)",
            refreshRate: nil
        )
    }

    private func computeHealthScore(cpuPct: Double, memPct: Double, diskPct: Double) -> Int {
        var score = 100.0
        if diskPct > 80 { score -= (diskPct - 80) * 1.1 }
        if memPct > 75 { score -= (memPct - 75) * 0.6 }
        if cpuPct > 70 { score -= (cpuPct - 70) * 0.4 }
        return max(30, min(100, Int(score.rounded())))
    }

    private func formatUptime(_ seconds: Int) -> String {
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let mins = (seconds % 3600) / 60
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(mins)m" }
        return "\(mins)m"
    }
}
