import SwiftUI
import AppKit

final class MolerAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(self)
                break
            }
        }
        sender.activate(ignoringOtherApps: true)
        return true
    }
}

@main
struct MolerApp: App {
    @NSApplicationDelegateAdaptor(MolerAppDelegate.self) private var appDelegate
    @State private var appState = AppState()

    var body: some Scene {
        @Bindable var prefs = appState.preferences

        Window("Moler", id: "main") {
            MainShellView()
                .environment(appState)
                .preferredColorScheme(appState.preferences.appearanceMode.colorScheme)
                .frame(minWidth: 980, minHeight: 660)
        }
        .defaultSize(width: 1180, height: 780)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unified(showsTitle: false))
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appState.selectedSection = .settings
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }

        MenuBarExtra(isInserted: $prefs.showMenuBarExtra) {
            MenuBarMonitorView()
                .environment(appState)
                .preferredColorScheme(appState.preferences.appearanceMode.colorScheme)
        } label: {
            menuBarLabel
        }
        .menuBarExtraStyle(.window)
    }

    @ViewBuilder
    private var menuBarLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "sparkles")
            switch appState.preferences.menuBarMetric {
            case .diskFree:
                if let disk = appState.status?.primaryDisk {
                    Text(DS.Format.bytes(disk.freeBytes))
                        .monospacedDigit()
                }
            case .memoryPercent:
                if let mem = appState.status?.memory?.usedPercent {
                    Text(String(format: "%.0f%%", mem))
                        .monospacedDigit()
                }
            case .cpuPercent:
                if let cpu = appState.status?.cpu?.usage {
                    Text(String(format: "%.0f%%", cpu))
                        .monospacedDigit()
                }
            case .healthScore:
                if let score = appState.status?.healthScore {
                    Text("\(score)")
                        .monospacedDigit()
                }
            case .iconOnly:
                EmptyView()
            }
        }
    }
}
