import Foundation

struct OptimizeTaskItem: Identifiable, Equatable {
    let id: String
    let title: String
    let description: String
    let icon: String
    let category: String
    var isSkipped: Bool = false
    var lastOutcome: OptimizeTaskOutcome = .idle
    var lastDetail: String = ""
}

enum OptimizeTaskOutcome: String, Equatable {
    case idle
    case running
    case applied
    case unchanged
    case skipped
    case attention
    case failed
}

struct OptimizeRunSummary: Equatable {
    let completedAt: Date
    let isDryRun: Bool
    let headline: String
    let details: [String]
    let rawOutput: String
    let succeeded: Bool
}

enum OptimizeCatalog {
    static let allTasks: [OptimizeTaskItem] = [
        OptimizeTaskItem(id: "cache_refresh", title: "Finder Cache Refresh", description: "Refresh QuickLook thumbnails & icon services cache", icon: "eye.fill", category: "System"),
        OptimizeTaskItem(id: "saved_state_cleanup", title: "App State Cleanup", description: "Remove old saved application states (30+ days)", icon: "macwindow", category: "Apps"),
        OptimizeTaskItem(id: "fix_broken_configs", title: "Broken Config Repair", description: "Detect and repair corrupted preference plist files", icon: "wrench.and.screwdriver.fill", category: "System"),
        OptimizeTaskItem(id: "network_optimization", title: "Network Cache Refresh", description: "Flush macOS DNS cache for cleaner lookups", icon: "network", category: "Network"),
        OptimizeTaskItem(id: "sqlite_vacuum", title: "Database Optimization", description: "Compact SQLite databases for Mail, Safari & Messages", icon: "cylinder.split.1x2.fill", category: "Storage"),
        OptimizeTaskItem(id: "prevent_network_dsstore", title: "Prevent Network .DS_Store", description: "Stop Finder writing .DS_Store files on network & USB drives", icon: "externaldrive.connected.to.line.below", category: "Storage"),
        OptimizeTaskItem(id: "legacy_overrides_audit", title: "Legacy Overrides Audit", description: "Remove hidden App Nap & DMG overrides left by old tweak tools", icon: "slider.horizontal.3", category: "System"),
        OptimizeTaskItem(id: "network_stack_optimize", title: "Network Stack Refresh", description: "Flush routing table and ARP cache to clear stale routes", icon: "wifi", category: "Network"),
        OptimizeTaskItem(id: "disk_permissions_repair", title: "Permission Repair", description: "Fix user directory permission issues", icon: "lock.open.fill", category: "Security"),
        OptimizeTaskItem(id: "spotlight_index_optimize", title: "Spotlight Optimization", description: "Rebuild Spotlight index if search responsiveness degrades", icon: "magnifyingglass", category: "Storage"),
        OptimizeTaskItem(id: "spotlight_orphan_rules_cleanup", title: "Spotlight Orphan Rules", description: "Remove Spotlight search rules for apps no longer installed", icon: "doc.text.magnifyingglass", category: "Storage"),
        OptimizeTaskItem(id: "periodic_maintenance", title: "Periodic Maintenance", description: "Run macOS daily, weekly & monthly maintenance jobs if stale", icon: "calendar.badge.clock", category: "System"),
        OptimizeTaskItem(id: "shared_file_list_repair", title: "Shared File Lists", description: "Repair corrupted Finder favorites and recent document lists", icon: "star.fill", category: "System"),
        OptimizeTaskItem(id: "disk_verify", title: "Disk Health", description: "Verify startup volume filesystem integrity", icon: "internaldrive.fill", category: "Storage"),
        OptimizeTaskItem(id: "login_items_audit", title: "Login Items Audit", description: "Audit login items for broken or orphaned entries", icon: "person.badge.key.fill", category: "Apps"),
        OptimizeTaskItem(id: "quarantine_cleanup", title: "Quarantine History Cleanup", description: "Clear old Gatekeeper download tracking history", icon: "shield.checkered", category: "Security"),
        OptimizeTaskItem(id: "launch_agents_cleanup", title: "Launch Agents Cleanup", description: "Identify LaunchAgents pointing to removed binaries", icon: "terminal.fill", category: "Apps"),
        OptimizeTaskItem(id: "notification_cleanup", title: "Notification Cleanup", description: "Clear old delivered notifications to reduce database bloat", icon: "bell.slash.fill", category: "System"),
        OptimizeTaskItem(id: "coreduet_cleanup", title: "Usage Data Cleanup", description: "Clean old CoreDuet usage tracking databases", icon: "chart.bar.fill", category: "Privacy")
    ]
}
