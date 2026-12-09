import SwiftUI
import AppKit

final class MolerAppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static weak var shared: MolerAppDelegate?
    weak var appState: AppState?
    private weak var mainWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        Self.shared = self
        if let idx = CommandLine.arguments.firstIndex(of: "--render-screenshots"),
           idx + 1 < CommandLine.arguments.count {
            let outDir = CommandLine.arguments[idx + 1]
            NSApp.setActivationPolicy(.prohibited)
            Task { @MainActor in
                await Self.renderScreenshots(to: outDir)
                NSApp.terminate(nil)
            }
            return
        }

        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in
            self?.configureWindows()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        configureWindows()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        let keepRunning = UserDefaults.standard.object(forKey: "moler.keepRunningInMenuBarOnClose") == nil
            ? true
            : UserDefaults.standard.bool(forKey: "moler.keepRunningInMenuBarOnClose")
        let showMenuBar = UserDefaults.standard.object(forKey: "moler.showMenuBarExtra") == nil
            ? true
            : UserDefaults.standard.bool(forKey: "moler.showMenuBarExtra")
        return !(keepRunning && showMenuBar)
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let keepRunning = UserDefaults.standard.object(forKey: "moler.keepRunningInMenuBarOnClose") == nil
            ? true
            : UserDefaults.standard.bool(forKey: "moler.keepRunningInMenuBarOnClose")
        let showMenuBar = UserDefaults.standard.object(forKey: "moler.showMenuBarExtra") == nil
            ? true
            : UserDefaults.standard.bool(forKey: "moler.showMenuBarExtra")
        if keepRunning && showMenuBar {
            sender.orderOut(nil)
            // Remove from Dock while keeping Menu Bar monitor active
            NSApp.setActivationPolicy(.accessory)
            Task { @MainActor [weak self] in
                self?.appState?.setMainWindowVisible(false)
            }
            return false
        }
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        MainActor.assumeIsolated {
            appState?.stopAllBackgroundWork()
        }
    }

    @MainActor
    func showMainWindow() {
        NSApp.setActivationPolicy(.regular)
        if let win = mainWindow ?? NSApp.windows.first(where: { $0.canBecomeMain }) {
            mainWindow = win
            if win.isMiniaturized {
                win.deminiaturize(nil)
            }
            win.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
        appState?.setMainWindowVisible(true)
    }

    private func configureWindows() {
        for window in NSApp.windows where window.canBecomeMain {
            mainWindow = window
            window.delegate = self
            window.isMovableByWindowBackground = true
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.backgroundColor = .clear
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Task { @MainActor in
            showMainWindow()
        }
        return true
    }

    @MainActor
    private static func renderScreenshots(to outDir: String) async {
        try? FileManager.default.createDirectory(atPath: outDir, withIntermediateDirectories: true)

        let state = AppState()
        state.envInfo = await MoleService.detectEnvironment()
        state.hasFullDiskAccess = MoleService.checkFullDiskAccess()
        state.syncOptimizeSkipState()
        if state.envInfo.isInstalled,
           let snap = try? await MoleService.fetchStatusSnapshot(binaryPath: state.envInfo.binaryPath, libexecPath: state.envInfo.libexecPath) {
            state.status = snap
            let cpu = snap.cpu?.usage ?? 24
            let mem = snap.memory?.usedPercent ?? 68
            state.cpuHistory = (0..<24).map { i in max(5, min(95, cpu + sin(Double(i) * 0.5) * 12)) }
            state.memoryHistory = (0..<24).map { i in max(20, min(95, mem + cos(Double(i) * 0.3) * 4)) }
            state.rxHistory = (0..<24).map { i in max(0.05, 0.6 + sin(Double(i) * 0.6) * 0.45) }
            state.txHistory = (0..<24).map { i in max(0.02, 0.25 + cos(Double(i) * 0.5) * 0.18) }
        }
        await state.refreshTouchIDStatus()

        let shots: [(String, NavigationSection)] = [
            ("01-smart-care.png", .smartCare),
            ("02-cleanup.png", .systemJunk),
            ("03-performance.png", .performance),
            ("04-space-lens.png", .spaceLens),
            ("05-system-health.png", .systemHealth),
            ("06-settings.png", .settings)
        ]

        let size = NSSize(width: 1080, height: 690)
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .darkAqua)

        for (filename, section) in shots {
            state.selectedSection = section
            let rootView = MainShellView()
                .environment(state)
                .preferredColorScheme(.dark)
                .frame(width: size.width, height: size.height)

            let hosting = NSHostingView(rootView: rootView)
            hosting.frame = NSRect(origin: .zero, size: size)
            window.contentView = hosting
            window.layoutIfNeeded()
            hosting.layoutSubtreeIfNeeded()

            try? await Task.sleep(for: .milliseconds(250))

            if let rep = hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds) {
                hosting.cacheDisplay(in: hosting.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    let dst = URL(fileURLWithPath: outDir).appendingPathComponent(filename)
                    try? png.write(to: dst)
                }
            }
        }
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
                .preferredColorScheme(.dark)
                .frame(minWidth: 960, minHeight: 640)
                .onAppear {
                    appDelegate.appState = appState
                }
        }
        .defaultSize(width: 1080, height: 690)
        .windowStyle(.hiddenTitleBar)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings...") {
                    appState.selectedSection = .settings
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }

        // MenuBarExtra writes isInserted back on every scene update (especially on macOS 14).
        // Guarding equality prevents an observation invalidation loop on launch.
        MenuBarExtra(isInserted: Binding(
            get: { prefs.showMenuBarExtra },
            set: { newValue in
                if prefs.showMenuBarExtra != newValue {
                    prefs.showMenuBarExtra = newValue
                }
            }
        )) {
            MenuBarMonitorView()
                .environment(appState)
                .preferredColorScheme(.dark)
        } label: {
            MenuBarLabelView(telemetry: appState.telemetry, preferences: appState.preferences)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Isolated leaf view for the macOS Menu Bar label so telemetry ticks never re-evaluate MolerApp.body.
/// Uses Moler's custom template vector silhouette icon instead of a generic SF Symbol.
private struct MenuBarLabelView: View {
    let telemetry: TelemetryStore
    let preferences: UserPreferences

    var body: some View {
        HStack(spacing: 4) {
            Image(nsImage: MolerMenuBarIcon.templateImage)
                .renderingMode(.template)
                .interpolation(.high)
            switch preferences.menuBarMetric {
            case .diskFree:
                if let disk = telemetry.status?.primaryDisk {
                    Text(DS.Format.bytes(disk.freeBytes))
                        .monospacedDigit()
                }
            case .memoryPercent:
                if let mem = telemetry.status?.memory?.usedPercent {
                    Text(String(format: "%.0f%%", mem))
                        .monospacedDigit()
                }
            case .cpuPercent:
                if let cpu = telemetry.status?.cpu?.usage {
                    Text(String(format: "%.0f%%", cpu))
                        .monospacedDigit()
                }
            case .healthScore:
                if let score = telemetry.status?.healthScore {
                    Text("\(score)")
                        .monospacedDigit()
                }
            case .iconOnly:
                EmptyView()
            }
        }
    }
}
