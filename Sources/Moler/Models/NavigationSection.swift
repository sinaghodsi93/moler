import Foundation
import SwiftUI

enum NavigationSection: String, CaseIterable, Identifiable {
    case smartCare = "Smart Care"
    case systemJunk = "System Junk"
    case performance = "Performance"
    case applications = "Applications"
    case spaceLens = "Space Lens"
    case clutter = "Dev & Installers"
    case systemHealth = "System Health"
    case historyProtection = "Protection & History"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .smartCare: return "sparkles"
        case .systemJunk: return "trash.slash.fill"
        case .performance: return "bolt.fill"
        case .applications: return "square.grid.2x2.fill"
        case .spaceLens: return "chart.pie.fill"
        case .clutter: return "hammer.fill"
        case .systemHealth: return "waveform.path.ecg"
        case .historyProtection: return "shield.lefthalf.filled"
        case .settings: return "gearshape.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .smartCare: return "All-in-one checkup"
        case .systemJunk: return "Caches & leftovers"
        case .performance: return "19 maintenance tasks"
        case .applications: return "Uninstall & slim"
        case .spaceLens: return "Visual disk map"
        case .clutter: return "DMGs & dev builds"
        case .systemHealth: return "Live Mac telemetry"
        case .historyProtection: return "Whitelist & logs"
        case .settings: return "Login, menu bar & CLI"
        }
    }

    var accentColor: Color {
        switch self {
        case .smartCare: return DS.Colors.brandPrimary
        case .systemJunk: return DS.Colors.brandSecondary
        case .performance: return DS.Colors.warning
        case .applications: return DS.Colors.pink
        case .spaceLens: return DS.Colors.teal
        case .clutter: return DS.Colors.violet
        case .systemHealth: return DS.Colors.success
        case .historyProtection: return DS.Colors.brandPrimary
        case .settings: return DS.Colors.slate
        }
    }

    enum Group: String, CaseIterable {
        case overview = "Overview"
        case cleanup = "Cleanup & Speed"
        case tools = "Explore & Protect"
    }

    var group: Group {
        switch self {
        case .smartCare:
            return .overview
        case .systemJunk, .performance, .applications, .clutter:
            return .cleanup
        case .spaceLens, .systemHealth, .historyProtection, .settings:
            return .tools
        }
    }
}
