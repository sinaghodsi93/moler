import Foundation

struct MoleHistoryResponse: Codable, Equatable {
    let logs: HistoryLogsInfo?
    let limit: Int?
    let sessions: [HistorySession]?
    let deletions: [HistoryDeletion]?
}

struct HistoryLogsInfo: Codable, Equatable {
    let operations: String?
    let deletions: String?
}

struct HistorySession: Codable, Equatable, Identifiable {
    let timestamp: String?
    let command: String?
    let action: String?
    let items: Int?
    let freedKB: Int64?
    let freedHuman: String?
    let status: String?
    let detail: String?

    var id: String { "\(timestamp ?? "")-\(command ?? "")-\(items ?? 0)-\(freedKB ?? 0)" }

    enum CodingKeys: String, CodingKey {
        case timestamp, command, action, items, status, detail
        case freedKB = "freed_kb"
        case freedHuman = "freed_human"
    }
}

struct HistoryDeletion: Codable, Equatable, Identifiable {
    let timestamp: String?
    let command: String?
    let path: String?
    let size: String?
    let mode: String?

    var id: String { "\(timestamp ?? "")-\(path ?? UUID().uuidString)" }
}

struct WhitelistEntryItem: Identifiable, Hashable {
    let id: String
    let displayName: String
    let pattern: String
    let category: String
    var isProtected: Bool
    let isCustom: Bool

    var categoryLabel: String {
        switch category {
        case "ide_cache": return "IDEs & Editors"
        case "ai_ml_cache": return "AI & Browsers"
        case "compiler_cache": return "Compilers & Build"
        case "package_manager": return "Package Managers"
        case "browser_cache": return "Web Browsers"
        case "network_tools": return "Network & CLI"
        case "container_cache": return "Containers & VMs"
        case "system_cache": return "System & Finder"
        default: return "Custom Paths"
        }
    }
}
