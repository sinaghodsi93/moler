import Foundation

struct MoleStatusSnapshot: Codable, Equatable {
    let collectedAt: String?
    let host: String?
    let platform: String?
    let uptime: String?
    let uptimeSeconds: Int?
    let procs: Int?
    let hardware: HardwareInfo?
    let healthScore: Int?
    let healthScoreMsg: String?
    let cpu: CPUInfo?
    let gpu: [GPUInfo]?
    let memory: MemoryInfo?
    let disks: [DiskInfo]?
    let trashSize: UInt64?
    let diskIO: DiskIOInfo?
    let network: [NetworkInterfaceInfo]?
    let networkHistory: NetworkHistoryInfo?
    let proxy: ProxyInfo?
    let batteries: [BatteryInfo]?
    let thermal: ThermalInfo?
    let bluetooth: [BluetoothDeviceInfo]?
    let topProcesses: [ProcessMetricInfo]?
    let zombieCount: Int?

    enum CodingKeys: String, CodingKey {
        case collectedAt = "collected_at"
        case host, platform, uptime, procs, hardware, cpu, gpu, memory, disks, network, proxy, batteries, thermal, bluetooth
        case uptimeSeconds = "uptime_seconds"
        case healthScore = "health_score"
        case healthScoreMsg = "health_score_msg"
        case trashSize = "trash_size"
        case diskIO = "disk_io"
        case networkHistory = "network_history"
        case topProcesses = "top_processes"
        case zombieCount = "zombie_count"
    }

    var primaryDisk: DiskInfo? {
        disks?.first(where: { $0.mount == "/" }) ?? disks?.first
    }

    var primaryBattery: BatteryInfo? {
        batteries?.first
    }

    var totalRxMBs: Double {
        network?.reduce(0) { $0 + ($1.rxRateMBs ?? 0) } ?? 0
    }

    var totalTxMBs: Double {
        network?.reduce(0) { $0 + ($1.txRateMBs ?? 0) } ?? 0
    }

    var primaryIP: String? {
        network?.first(where: { !($0.ip ?? "").isEmpty })?.ip
    }
}

struct HardwareInfo: Codable, Equatable {
    let model: String?
    let cpuModel: String?
    let totalRAM: String?
    let diskSize: String?
    let osVersion: String?
    let refreshRate: String?

    enum CodingKeys: String, CodingKey {
        case model
        case cpuModel = "cpu_model"
        case totalRAM = "total_ram"
        case diskSize = "disk_size"
        case osVersion = "os_version"
        case refreshRate = "refresh_rate"
    }
}

struct CPUInfo: Codable, Equatable {
    let usage: Double?
    let perCore: [Double]?
    let load1: Double?
    let load5: Double?
    let load15: Double?
    let coreCount: Int?
    let logicalCPU: Int?
    let pCoreCount: Int?
    let eCoreCount: Int?

    enum CodingKeys: String, CodingKey {
        case usage, load1, load5, load15
        case perCore = "per_core"
        case coreCount = "core_count"
        case logicalCPU = "logical_cpu"
        case pCoreCount = "p_core_count"
        case eCoreCount = "e_core_count"
    }
}

struct GPUInfo: Codable, Equatable {
    let name: String?
    let usage: Double?
    let coreCount: Int?

    enum CodingKeys: String, CodingKey {
        case name, usage
        case coreCount = "core_count"
    }
}

struct MemoryInfo: Codable, Equatable {
    let used: UInt64?
    let total: UInt64?
    let available: UInt64?
    let usedPercent: Double?
    let swapUsed: UInt64?
    let swapTotal: UInt64?
    let cached: UInt64?
    let pressure: String?

    enum CodingKeys: String, CodingKey {
        case used, total, available, cached, pressure
        case usedPercent = "used_percent"
        case swapUsed = "swap_used"
        case swapTotal = "swap_total"
    }
}

struct DiskInfo: Codable, Equatable, Identifiable {
    let mount: String?
    let device: String?
    let used: UInt64?
    let total: UInt64?
    let usedPercent: Double?
    let fstype: String?
    let external: Bool?
    let smartStatus: String?

    var id: String { mount ?? device ?? UUID().uuidString }

    var freeBytes: UInt64 {
        guard let t = total, let u = used, t >= u else { return 0 }
        return t - u
    }

    enum CodingKeys: String, CodingKey {
        case mount, device, used, total, fstype, external
        case usedPercent = "used_percent"
        case smartStatus = "smart_status"
    }
}

struct DiskIOInfo: Codable, Equatable {
    let readRate: Double?
    let writeRate: Double?

    enum CodingKeys: String, CodingKey {
        case readRate = "read_rate"
        case writeRate = "write_rate"
    }
}

struct NetworkInterfaceInfo: Codable, Equatable, Identifiable {
    let name: String?
    let rxRateMBs: Double?
    let txRateMBs: Double?
    let ip: String?

    var id: String { name ?? UUID().uuidString }

    enum CodingKeys: String, CodingKey {
        case name, ip
        case rxRateMBs = "rx_rate_mbs"
        case txRateMBs = "tx_rate_mbs"
    }
}

struct NetworkHistoryInfo: Codable, Equatable {
    let rxHistory: [Double]?
    let txHistory: [Double]?

    enum CodingKeys: String, CodingKey {
        case rxHistory = "rx_history"
        case txHistory = "tx_history"
    }
}

struct ProxyInfo: Codable, Equatable {
    let enabled: Bool?
    let type: String?
    let host: String?
}

struct BatteryInfo: Codable, Equatable {
    let percent: Double?
    let status: String?
    let timeLeft: String?
    let health: String?
    let cycleCount: Int?
    let capacity: Int?

    enum CodingKeys: String, CodingKey {
        case percent, status, health, capacity
        case timeLeft = "time_left"
        case cycleCount = "cycle_count"
    }
}

struct ThermalInfo: Codable, Equatable {
    let cpuTemp: Double?
    let gpuTemp: Double?
    let batteryTemp: Double?
    let fanSpeed: Int?
    let fanCount: Int?
    let systemPower: Double?
    let adapterPower: Double?
    let batteryPower: Double?

    enum CodingKeys: String, CodingKey {
        case cpuTemp = "cpu_temp"
        case gpuTemp = "gpu_temp"
        case batteryTemp = "battery_temp"
        case fanSpeed = "fan_speed"
        case fanCount = "fan_count"
        case systemPower = "system_power"
        case adapterPower = "adapter_power"
        case batteryPower = "battery_power"
    }
}

struct BluetoothDeviceInfo: Codable, Equatable, Identifiable {
    let name: String?
    let connected: Bool?
    let battery: String?

    var id: String { name ?? UUID().uuidString }
}

struct ProcessMetricInfo: Codable, Equatable, Identifiable {
    let pid: Int?
    let ppid: Int?
    let name: String?
    let command: String?
    let cpu: Double?
    let memory: Double?
    let memoryBytes: UInt64?

    var id: String { "\(pid ?? 0)-\(name ?? "")" }

    enum CodingKeys: String, CodingKey {
        case pid, ppid, name, command, cpu, memory
        case memoryBytes = "memory_bytes"
    }
}
