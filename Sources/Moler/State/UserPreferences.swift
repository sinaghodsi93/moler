import Foundation
import SwiftUI
import ServiceManagement

enum AppAppearanceMode: String, CaseIterable, Identifiable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum MenuBarMetricDisplay: String, CaseIterable, Identifiable {
    case diskFree = "Disk Free"
    case memoryPercent = "Memory %"
    case cpuPercent = "CPU %"
    case healthScore = "Health Score"
    case iconOnly = "Icon Only"

    var id: String { rawValue }
}

@MainActor
@Observable
final class UserPreferences {
    private let defaults = UserDefaults.standard

    var keepRunningInMenuBarOnClose: Bool {
        didSet { defaults.set(keepRunningInMenuBarOnClose, forKey: "moler.keepRunningInMenuBarOnClose") }
    }

    var showMenuBarExtra: Bool {
        didSet { defaults.set(showMenuBarExtra, forKey: "moler.showMenuBarExtra") }
    }

    var menuBarMetric: MenuBarMetricDisplay {
        didSet { defaults.set(menuBarMetric.rawValue, forKey: "moler.menuBarMetric") }
    }

    var telemetryIntervalSeconds: Int {
        didSet { defaults.set(telemetryIntervalSeconds, forKey: "moler.telemetryInterval") }
    }

    var appearanceMode: AppAppearanceMode {
        didSet { defaults.set(appearanceMode.rawValue, forKey: "moler.appearanceMode") }
    }

    var defaultIncludeSystemCaches: Bool {
        didSet { defaults.set(defaultIncludeSystemCaches, forKey: "moler.defaultIncludeSystemCaches") }
    }

    var defaultUninstallDataMode: UninstallDataMode {
        didSet { defaults.set(defaultUninstallDataMode.rawValue, forKey: "moler.defaultUninstallDataMode") }
    }

    var defaultUseTrashForUninstall: Bool {
        didSet { defaults.set(defaultUseTrashForUninstall, forKey: "moler.defaultUseTrashForUninstall") }
    }

    /// Projects touched within this many months are treated as active and are not
    /// pre-selected by "Select Stale" in Dev & Installers.
    static let purgeProtectMonthOptions = [1, 3, 6, 12]

    var purgeProtectMonths: Int {
        didSet { defaults.set(purgeProtectMonths, forKey: "moler.purgeProtectMonths") }
    }

    var purgeProtectDays: Int { purgeProtectMonths * 30 }

    var launchAtLoginEnabled: Bool = false
    var launchAtLoginStatusNote: String = ""

    init() {
        if defaults.object(forKey: "moler.keepRunningInMenuBarOnClose") != nil {
            self.keepRunningInMenuBarOnClose = defaults.bool(forKey: "moler.keepRunningInMenuBarOnClose")
        } else {
            self.keepRunningInMenuBarOnClose = true
        }

        if defaults.object(forKey: "moler.showMenuBarExtra") != nil {
            self.showMenuBarExtra = defaults.bool(forKey: "moler.showMenuBarExtra")
        } else {
            self.showMenuBarExtra = true
        }

        if let rawMetric = defaults.string(forKey: "moler.menuBarMetric"),
           let parsedMetric = MenuBarMetricDisplay(rawValue: rawMetric) {
            self.menuBarMetric = parsedMetric
        } else {
            self.menuBarMetric = .diskFree
        }

        let savedInterval = defaults.integer(forKey: "moler.telemetryInterval")
        self.telemetryIntervalSeconds = [1, 2, 5, 10].contains(savedInterval) ? savedInterval : 2

        if let rawAppearance = defaults.string(forKey: "moler.appearanceMode"),
           let parsedAppearance = AppAppearanceMode(rawValue: rawAppearance) {
            self.appearanceMode = parsedAppearance
        } else {
            self.appearanceMode = .system
        }

        self.defaultIncludeSystemCaches = defaults.bool(forKey: "moler.defaultIncludeSystemCaches")

        if let rawMode = defaults.string(forKey: "moler.defaultUninstallDataMode"),
           let parsedMode = UninstallDataMode(rawValue: rawMode) {
            self.defaultUninstallDataMode = parsedMode
        } else {
            self.defaultUninstallDataMode = .appOwn
        }

        if defaults.object(forKey: "moler.defaultUseTrashForUninstall") != nil {
            self.defaultUseTrashForUninstall = defaults.bool(forKey: "moler.defaultUseTrashForUninstall")
        } else {
            self.defaultUseTrashForUninstall = true
        }

        let savedProtectMonths = defaults.integer(forKey: "moler.purgeProtectMonths")
        self.purgeProtectMonths = Self.purgeProtectMonthOptions.contains(savedProtectMonths) ? savedProtectMonths : 6

        refreshLaunchAtLoginStatus()
    }

    func refreshLaunchAtLoginStatus() {
        let status = SMAppService.mainApp.status
        switch status {
        case .enabled:
            launchAtLoginEnabled = true
            launchAtLoginStatusNote = "Moler will start automatically when you sign in to macOS."
        case .requiresApproval:
            launchAtLoginEnabled = true
            launchAtLoginStatusNote = "Registered — approve Moler in System Settings → General → Login Items."
        case .notRegistered:
            launchAtLoginEnabled = false
            launchAtLoginStatusNote = "Disabled — Moler only launches when you open it manually."
        case .notFound:
            launchAtLoginEnabled = false
            launchAtLoginStatusNote = "Install Moler in /Applications to enable Launch at Login."
        @unknown default:
            launchAtLoginEnabled = false
            launchAtLoginStatusNote = "Check Login Items in macOS System Settings."
        }
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            launchAtLoginStatusNote = "Could not update Login Item: \(error.localizedDescription)"
        }
        refreshLaunchAtLoginStatus()
    }
}
