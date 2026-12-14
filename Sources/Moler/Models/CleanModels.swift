import Foundation

struct CleanCandidateItem: Identifiable, Hashable {
    let id = UUID()
    let path: String
    let sizeText: String
    let estimatedBytes: Int64
    let itemCount: Int
    let coveredBy: String?
    let section: String

    var displayName: String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    var tildePath: String {
        let home = NSHomeDirectory()
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

struct CleanCategoryGroup: Identifiable, Hashable {
    let id: String
    let name: String
    let items: [CleanCandidateItem]

    var nonOverlappingBytes: Int64 {
        items.filter { $0.coveredBy == nil }.reduce(0) { $0 + $1.estimatedBytes }
    }

    var totalItemCount: Int {
        items.filter { $0.coveredBy == nil }.reduce(0) { $0 + max(1, $1.itemCount) }
    }

    var icon: String {
        let lower = name.lowercased()
        if lower.contains("system") { return "gearshape.2.fill" }
        if lower.contains("browser") { return "safari.fill" }
        if lower.contains("developer") { return "hammer.fill" }
        if lower.contains("cloud") || lower.contains("office") { return "icloud.fill" }
        if lower.contains("virtual") { return "shippingbox.fill" }
        if lower.contains("leftover") { return "tray.full.fill" }
        if lower.contains("apple silicon") { return "cpu.fill" }
        if lower.contains("backup") || lower.contains("firmware") { return "iphone" }
        if lower.contains("time machine") { return "clock.arrow.circlepath" }
        if lower.contains("large") { return "doc.badge.ellipsis" }
        if lower.contains("project") { return "folder.badge.gearshape" }
        if lower.contains("app") { return "app.badge.fill" }
        return "sparkles"
    }
}

struct CleanPreviewReport: Equatable {
    let generatedAt: Date
    let potentialLabel: String
    let totalBytes: Int64
    let totalItems: Int
    let categories: [CleanCategoryGroup]
    let rawOutput: String
}

struct CleanRunSummary: Equatable {
    let completedAt: Date
    let heading: String
    let removedText: String
    let freeSpaceText: String
    let rawOutput: String
    let succeeded: Bool
}

/// A reviewed scan owns its target even after its view has been dismissed.
struct CleanupScope: Equatable {
    let includeSystem: Bool
    let externalVolume: String?

    let basic: Bool

    init(includeSystem: Bool, externalVolume: String?, basic: Bool = false) {
        self.basic = basic && externalVolume == nil && !includeSystem
        self.externalVolume = externalVolume
        self.includeSystem = includeSystem && externalVolume == nil
    }

    var label: String {
        if basic { return "User caches and logs" }
        return externalVolume ?? (includeSystem ? "This Mac including system caches" : "This Mac")
    }
}
