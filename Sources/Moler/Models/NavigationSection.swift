import Foundation
import SwiftUI

enum NavigationSection: String, CaseIterable, Identifiable {
    case smartCare = "Smart Care"
    case systemJunk = "Cleanup"
    case historyProtection = "Protection"
    case performance = "Performance"
    case applications = "Applications"
    case clutter = "My Clutter"
    case spaceLens = "Space Lens"
    case systemHealth = "System Health"
    case settings = "Settings"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .smartCare: return "sparkles"
        case .systemJunk: return "trash.slash.fill"
        case .historyProtection: return "hand.raised.fill"
        case .performance: return "bolt.fill"
        case .applications: return "square.grid.2x2.fill"
        case .clutter: return "folder.fill"
        case .spaceLens: return "magnifyingglass.circle.fill"
        case .systemHealth: return "waveform.path.ecg"
        case .settings: return "gearshape.fill"
        }
    }

    var subtitle: String {
        switch self {
        case .smartCare: return "All-in-one Mac checkup"
        case .systemJunk: return "Caches, logs & leftovers"
        case .historyProtection: return "Whitelist & cleanup history"
        case .performance: return "19 macOS maintenance tasks"
        case .applications: return "Uninstaller & Intel slimmer"
        case .clutter: return "Installers & dev artifacts"
        case .spaceLens: return "Interactive visual disk map"
        case .systemHealth: return "Live Mac telemetry cockpit"
        case .settings: return "Login, menu bar & Mole CLI"
        }
    }

    var accentColor: Color {
        switch self {
        case .smartCare: return DS.Colors.brandPrimary
        case .systemJunk: return DS.Colors.brandSecondary
        case .historyProtection: return DS.Colors.brandSecondary
        case .performance: return DS.Colors.warning
        case .applications: return DS.Colors.coral
        case .clutter: return DS.Colors.violet
        case .spaceLens: return DS.Colors.teal
        case .systemHealth: return DS.Colors.success
        case .settings: return DS.Colors.slate
        }
    }

    static var primarySidebarItems: [NavigationSection] {
        [
            .smartCare,
            .systemJunk,
            .historyProtection,
            .performance,
            .applications,
            .clutter,
            .spaceLens,
            .systemHealth
        ]
    }
}
