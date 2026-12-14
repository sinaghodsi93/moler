import Foundation
import SwiftUI
import AppKit

@MainActor
@Observable
final class TelemetryStore {
    var status: MoleStatusSnapshot?
    var cpuHistory: [Double] = []
    var memoryHistory: [Double] = []
    var rxHistory: [Double] = []
    var txHistory: [Double] = []

    func ingest(_ snapshot: MoleStatusSnapshot) {
        self.status = snapshot
        let maxPoints = 40
        if let cpu = snapshot.cpu?.usage {
            cpuHistory.append(cpu)
            if cpuHistory.count > maxPoints { cpuHistory.removeFirst() }
        }
        if let mem = snapshot.memory?.usedPercent {
            memoryHistory.append(mem)
            if memoryHistory.count > maxPoints { memoryHistory.removeFirst() }
        }
        rxHistory.append(snapshot.totalRxMBs)
        if rxHistory.count > maxPoints { rxHistory.removeFirst() }
        txHistory.append(snapshot.totalTxMBs)
        if txHistory.count > maxPoints { txHistory.removeFirst() }
    }
}

@MainActor
@Observable
final class AppState {
    // Navigation & User Preferences
    var selectedSection: NavigationSection = .smartCare
    let preferences = UserPreferences()

    // Isolated live telemetry store (prevents telemetry ticks from redrawing unrelated views)
    let telemetry = TelemetryStore()
    var status: MoleStatusSnapshot? {
        get { telemetry.status }
        set { telemetry.status = newValue }
    }
    var cpuHistory: [Double] {
        get { telemetry.cpuHistory }
        set { telemetry.cpuHistory = newValue }
    }
    var memoryHistory: [Double] {
        get { telemetry.memoryHistory }
        set { telemetry.memoryHistory = newValue }
    }
    var rxHistory: [Double] {
        get { telemetry.rxHistory }
        set { telemetry.rxHistory = newValue }
    }
    var txHistory: [Double] {
        get { telemetry.txHistory }
        set { telemetry.txHistory = newValue }
    }

    // Environment
    var envInfo = MoleEnvironmentInfo(
        binaryPath: "",
        libexecPath: "",
        version: "Checking...",
        installMethod: "",
        isInstalled: false,
        isBundled: false
    )
    var hasFullDiskAccess: Bool = false
    var isInstallingMole: Bool = false
    var installMoleStatus: String = ""
    var installMoleError: String? = nil

    // Power-aware telemetry internals
    private let statusWatcher = StatusStreamWatcher()
    private let nativeSampler = NativeTelemetrySampler()
    private var nativeTimerTask: Task<Void, Never>? = nil
    private var isMainWindowVisible: Bool = true
    private var isMenuBarPopoverOpen: Bool = false

    // Smart Care
    var isSmartScanning: Bool = false
    var smartScanStep: String = ""
    var smartScanCompletedStages: Int = 0
    var smartScanCompletedAt: Date?
    var smartScanIncomplete = false
    var canStartSmartScan: Bool {
        envInfo.isInstalled && !isSmartScanning && !isCleanScanning && !isCleanRunning
            && !isOptimizeRunning && !isScanningInstallers && !isScanningPurge
    }

    // Free Up RAM
    var isFreeingRAM: Bool = false
    var lastFreedRAMMessage: String? = nil

    // System Junk (`mo clean`)
    // An expanded scan is a per-session choice. A folder prompt does not
    // confer lasting access to another app’s private data.
    var expandedScan = false {
        didSet {
            guard oldValue != expandedScan else { return }
            cleanIncludeSystem = !basicScan && preferences.defaultIncludeSystemCaches
            resetCleanup()
            installers = []
            purgeArtifacts = []
        }
    }
    var basicScan: Bool { !hasFullDiskAccess && !expandedScan }
    var cleanIncludeSystem: Bool = false
    var isCleanScanning: Bool = false
    var isCleanRunning: Bool = false
    private(set) var cleanPreview: CleanPreviewReport?
    private(set) var reviewedScope = CleanupScope(includeSystem: false, externalVolume: nil)

    func resetCleanup() {
        guard !isCleanRunning, !isCleanScanning, !isSmartScanning else { return }
        cleanPreview = nil
        cleanLastSummary = nil
        smartScanCompletedAt = nil
        cleanError = nil
    }
    var cleanLastSummary: CleanRunSummary?
    var cleanLiveLines: [String] = []
    var cleanError: String?

    // Performance (`mo optimize`)
    var optimizeTasks: [OptimizeTaskItem] = OptimizeCatalog.allTasks
    var isOptimizeRunning: Bool = false
    var optimizeIsDryRun: Bool = false
    var optimizeSummary: OptimizeRunSummary?
    var optimizeLiveLines: [String] = []
    var optimizeError: String?

    // Applications (`mo uninstall` & `mo slim`)
    var installedApps: [InstalledAppItem] = []
    var isLoadingApps: Bool = false
    var selectedAppID: String?
    var uninstallPreview: UninstallPreviewInfo?
    private var previewRequest = UUID()
    var isPreviewingUninstall: Bool = false
    var isUninstalling: Bool = false
    var uninstallLiveLines: [String] = []
    var uninstallBannerMessage: String?

    var slimCandidates: [SlimAppCandidate] = []
    var isScanningSlim: Bool = false
    var isSlimming: Bool = false
    var slimLiveLines: [String] = []
    var slimBannerMessage: String?

    // Space Lens (`mo analyze`)
    var analyzingPath: String?
    var analyzeCurrentPath: String? = nil
    var analyzePathStack: [String?] = []
    var analyzeResponse: AnalyzeResponse?
    var isAnalyzing: Bool = false
    var analyzeError: String?

    // Dev & Installers (`mo installer` & `mo purge`)
    var installers: [InstallerFileItem] = []
    var isScanningInstallers: Bool = false
    var installerBannerMessage: String?

    var purgePaths: [String] = []
    var purgeArtifacts: [PurgeArtifactItem] = []
    var isScanningPurge: Bool = false
    var purgeBannerMessage: String?

    // History & Protection
    var historyResponse: MoleHistoryResponse?
    var isLoadingHistory: Bool = false
    var whitelistEntries: [WhitelistEntryItem] = []
    var isLoadingWhitelist: Bool = false
    var touchIDEnabled: Bool = false
    var touchIDMessage: String = "Checking..."
    var isUpdatingTouchID: Bool = false
    var isUpdatingMole: Bool = false
    var moleUpdateMessage: String?

    // Global toast
    var toastMessage: String?

    private var didBootstrap = false
    private var didLoadProtection = false
    private var didLoadTouchID = false

    func bootstrap(force: Bool = false) async {
        if didBootstrap && !force { return }
        didBootstrap = true

        // 1. Instant (< 2ms, zero subprocesses) initial state & native telemetry
        hasFullDiskAccess = MoleService.checkFullDiskAccess()
        cleanIncludeSystem = !basicScan && preferences.defaultIncludeSystemCaches
        syncOptimizeSkipState()
        purgePaths = ConfigManager.loadPurgePaths()
        telemetry.ingest(nativeSampler.sample())

        // 2. Fast environment detection (reads script header in Swift — < 0.2ms, zero subprocess)
        envInfo = await MoleService.detectEnvironment()

        // If no bundled or system Mole binary was found, install Mole automatically (zero Terminal needed)
        if !envInfo.isInstalled {
            await autoInstallMole(triggeredAutomatically: true)
            guard envInfo.isInstalled else { return }
        }

        // 3. Start power-aware telemetry (zero background Go daemon unless System Health or Menu Bar popover is open!)
        updateTelemetryMode()
    }

    func setMainWindowVisible(_ visible: Bool) {
        guard isMainWindowVisible != visible else { return }
        isMainWindowVisible = visible
        updateTelemetryMode()
    }

    func setMenuBarPopoverOpen(_ open: Bool) {
        guard isMenuBarPopoverOpen != open else { return }
        isMenuBarPopoverOpen = open
        updateTelemetryMode()
    }

    func stopAllBackgroundWork() {
        stopSizingApps()
        statusWatcher.stop()
        nativeTimerTask?.cancel()
        nativeTimerTask = nil
    }

    /// Adaptive power-aware telemetry:
    /// - Runs `status-go` ONLY when System Health is actively visible or the Menu Bar popover is open.
    /// - Uses zero-subprocess Mach/Foundation sampling on all other screens (0 child processes, ~0.1% CPU).
    /// - Pauses completely (0.00% CPU, 0 child processes) when hidden with Icon-Only or disabled Menu Bar.
    func updateTelemetryMode() {
        let needsRichStream = envInfo.isInstalled && (
            (isMainWindowVisible && selectedSection == .systemHealth) || isMenuBarPopoverOpen
        )

        if needsRichStream {
            nativeTimerTask?.cancel()
            nativeTimerTask = nil
            statusWatcher.start(
                binaryPath: envInfo.binaryPath,
                libexecPath: envInfo.libexecPath,
                intervalSeconds: preferences.telemetryIntervalSeconds
            ) { [weak self] snapshot in
                self?.telemetry.ingest(snapshot)
            }
            return
        }

        // Release the 22 MB status-go process immediately when not viewing System Health / popover
        statusWatcher.stop()

        let visibleDashboard = isMainWindowVisible && selectedSection == .smartCare
        let needsLightSampling = isMainWindowVisible || (preferences.showMenuBarExtra && preferences.menuBarMetric != .iconOnly)
        nativeTimerTask?.cancel()
        nativeTimerTask = nil

        guard needsLightSampling else { return }

        let intervalSeconds = visibleDashboard ? max(5, preferences.telemetryIntervalSeconds * 2) : 30
        let sampler = self.nativeSampler

        nativeTimerTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(intervalSeconds), tolerance: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                let prev = self.telemetry.status
                let snap = await Task.detached(priority: .utility) {
                    sampler.sample(merging: prev)
                }.value
                if !Task.isCancelled {
                    self.telemetry.ingest(snap)
                }
            }
        }
    }

    func ensureProtectionLoaded() async {
        guard envInfo.isInstalled, !didLoadProtection else { return }
        didLoadProtection = true
        async let histTask: () = refreshHistory()
        async let wlTask: () = refreshWhitelist()
        _ = await (histTask, wlTask)
    }

    func ensureTouchIDLoaded() async {
        guard envInfo.isInstalled, !didLoadTouchID else { return }
        didLoadTouchID = true
        await refreshTouchIDStatus()
    }

    func startStatusWatcher() {
        updateTelemetryMode()
    }

    func freeUpRAM() async {
        guard !isFreeingRAM else { return }
        isFreeingRAM = true
        lastFreedRAMMessage = nil

        let result = await MoleService.freeUpRAM(sampler: nativeSampler)
        isFreeingRAM = false

        if result.success {
            lastFreedRAMMessage = result.message
            await refreshStatusNow()
            performCompletionHaptic()
            showToast(result.message)
        } else {
            showToast(result.message)
        }
    }

    func recheckAndBootstrap() async {
        installMoleError = nil
        envInfo = await MoleService.detectEnvironment()
        if envInfo.isInstalled {
            await bootstrap(force: true)
            showToast("Mole v\(envInfo.version) ready")
        }
    }

    func autoInstallMole(triggeredAutomatically: Bool = false) async {
        guard !isInstallingMole else { return }
        isInstallingMole = true
        installMoleError = nil
        installMoleStatus = "Setting up Mole engine automatically..."

        let res = await MoleService.autoInstallMole { [weak self] line in
            let cleaned = ShellRunner.stripANSI(line).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return }
            Task { @MainActor [weak self] in
                self?.installMoleStatus = cleaned
            }
        }

        envInfo = await MoleService.detectEnvironment()
        isInstallingMole = false

        if res.success && envInfo.isInstalled {
            installMoleStatus = ""
            installMoleError = nil
            showToast("Mole v\(envInfo.version) installed and ready")
            if !triggeredAutomatically {
                await bootstrap(force: true)
            }
        } else {
            installMoleStatus = ""
            installMoleError = res.output
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3.5))
            if toastMessage == message {
                toastMessage = nil
            }
        }
    }

    func refreshStatusNow() async {
        let prev = telemetry.status
        let sampler = self.nativeSampler
        let quickSnap = await Task.detached(priority: .userInitiated) {
            sampler.sample(merging: prev)
        }.value
        telemetry.ingest(quickSnap)

        // If System Health is open, also pull full rich snapshot from status-go
        if envInfo.isInstalled && (selectedSection == .systemHealth || isMenuBarPopoverOpen),
           let rich = try? await MoleService.fetchStatusSnapshot(binaryPath: envInfo.binaryPath, libexecPath: envInfo.libexecPath) {
            telemetry.ingest(rich)
        }
    }

    private func performCompletionHaptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    // MARK: - Smart Care

    func runSmartScan() async {
        guard canStartSmartScan else { return }
        isSmartScanning = true
        smartScanCompletedStages = 0
        smartScanStep = "Looking for caches, old installers and generated project files."

        // Run independent read-only installers & project artifact scans IN PARALLEL with System Junk!
        async let instScan: () = scanInstallers()
        async let purgeScan: () = scanPurgeArtifacts()
        await scanSystemJunk(includeSystem: false, smart: true)

        smartScanCompletedStages = 1
        smartScanStep = "Previewing the maintenance tasks you’ve enabled."
        await runOptimize(dryRun: true, smart: true)

        smartScanCompletedStages = 2
        smartScanStep = "Adding up the results and checking free space."
        _ = await (instScan, purgeScan)

        await refreshStatusNow()
        smartScanCompletedStages = 3
        smartScanCompletedAt = Date()
        smartScanStep = ""
        isSmartScanning = false
        smartScanIncomplete = cleanError != nil || optimizeError != nil || optimizeSummary?.succeeded != true
        if !smartScanIncomplete { performCompletionHaptic() }
        showToast(smartScanIncomplete ? "Some checks could not finish. Review the results." : "Scan complete. Nothing was deleted.")
    }

    // MARK: - System Junk

    func scanSystemJunk(includeSystem: Bool? = nil, externalVolume: String? = nil, basic: Bool? = nil, smart: Bool = false) async {
        guard envInfo.isInstalled, !isCleanScanning, !isCleanRunning, !isSmartScanning || smart else { return }
        cleanPreview = nil
        cleanLastSummary = nil
        smartScanCompletedAt = nil
        isCleanScanning = true
        cleanError = nil
        cleanLiveLines = []
        let scope = CleanupScope(includeSystem: includeSystem ?? cleanIncludeSystem, externalVolume: externalVolume, basic: basic ?? basicScan)

        do {
            let report = try await MoleService.runCleanDryRun(
                binaryPath: envInfo.binaryPath,
                includeSystem: scope.includeSystem,
                externalVolume: externalVolume,
                basic: scope.basic
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.appendCleanLine(line)
                }
            }
            reviewedScope = scope
            cleanPreview = report
        } catch {
            cleanError = error.localizedDescription
        }
        isCleanScanning = false
    }

    func runSystemClean(reviewedAt: Date) async {
        guard envInfo.isInstalled, !isCleanRunning, !isCleanScanning, !isSmartScanning,
              let preview = cleanPreview, preview.generatedAt == reviewedAt, !preview.categories.isEmpty else {
            showToast("Review the latest scan before cleaning.")
            return
        }
        smartScanCompletedAt = nil
        isCleanRunning = true
        cleanError = nil
        cleanLiveLines = []

        do {
            let summary = try await MoleService.runCleanLive(
                binaryPath: envInfo.binaryPath,
                includeSystem: reviewedScope.includeSystem,
                externalVolume: reviewedScope.externalVolume,
                basic: reviewedScope.basic
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.appendCleanLine(line)
                }
            }
            cleanLastSummary = summary
            cleanPreview = nil
            if summary.succeeded { performCompletionHaptic() }
            showToast(summary.succeeded ? "Cleanup complete: \(summary.removedText)" : "Cleanup finished with warnings")
            async let histRefresh: () = refreshHistory()
            async let statusRefresh: () = refreshStatusNow()
            _ = await (histRefresh, statusRefresh)
        } catch {
            cleanPreview = nil
            cleanError = error.localizedDescription
        }
        isCleanRunning = false
    }

    func protectJunkPath(_ path: String) async {
        do {
            try ConfigManager.addCleanWhitelistPath(path)
            await refreshWhitelist()
            showToast("Protected \(URL(fileURLWithPath: path).lastPathComponent) in whitelist")
            if let preview = cleanPreview {
                let updatedCats = preview.categories.compactMap { group -> CleanCategoryGroup? in
                    let filtered = group.items.filter { $0.path != path }
                    return filtered.isEmpty ? nil : CleanCategoryGroup(id: group.id, name: group.name, items: filtered)
                }
                let newBytes = updatedCats.reduce(Int64(0)) { $0 + $1.nonOverlappingBytes }
                let newCount = updatedCats.reduce(0) { $0 + $1.totalItemCount }
                cleanPreview = CleanPreviewReport(
                    generatedAt: Date(),
                    potentialLabel: ByteCountFormatter.string(fromByteCount: newBytes, countStyle: .file),
                    totalBytes: newBytes,
                    totalItems: newCount,
                    categories: updatedCats,
                    rawOutput: preview.rawOutput
                )
            }
        } catch {
            showToast("Failed to update whitelist: \(error.localizedDescription)")
        }
    }

    private func appendCleanLine(_ line: String) {
        cleanLiveLines.append(line)
        if cleanLiveLines.count > 300 {
            cleanLiveLines.removeFirst(cleanLiveLines.count - 300)
        }
    }

    // MARK: - Performance / Optimize

    func syncOptimizeSkipState() {
        let skipped = ConfigManager.loadOptimizeSkippedIDs()
        for idx in optimizeTasks.indices {
            optimizeTasks[idx].isSkipped = skipped.contains(optimizeTasks[idx].id)
        }
    }

    func setOptimizeTaskSkipped(id: String, skipped: Bool) {
        if let idx = optimizeTasks.firstIndex(where: { $0.id == id }) {
            optimizeTasks[idx].isSkipped = skipped
        }
        let allSkipped = Set(optimizeTasks.filter(\.isSkipped).map(\.id))
        do {
            try ConfigManager.saveOptimizeSkippedIDs(allSkipped)
        } catch {
            syncOptimizeSkipState()
            showToast("Couldn’t save maintenance settings. Check folder permissions.")
        }
    }

    func runOptimize(dryRun: Bool, smart: Bool = false) async {
        guard envInfo.isInstalled, !isOptimizeRunning, !isSmartScanning || smart else { return }
        optimizeSummary = nil
        isOptimizeRunning = true
        optimizeIsDryRun = dryRun
        optimizeError = nil
        optimizeLiveLines = []

        for idx in optimizeTasks.indices {
            optimizeTasks[idx].lastOutcome = optimizeTasks[idx].isSkipped ? .skipped : .idle
            optimizeTasks[idx].lastDetail = optimizeTasks[idx].isSkipped ? "Excluded via whitelist" : ""
        }

        var currentTaskTitle: String? = nil

        do {
            let summary = try await MoleService.runOptimize(
                binaryPath: envInfo.binaryPath,
                dryRun: dryRun
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.optimizeLiveLines.append(line)
                    if self.optimizeLiveLines.count > 300 {
                        self.optimizeLiveLines.removeFirst(self.optimizeLiveLines.count - 300)
                    }
                    self.updateOptimizeTaskFromLine(line, currentTitle: &currentTaskTitle)
                }
            }
            optimizeSummary = summary
            if !summary.succeeded {
                optimizeError = "The maintenance check failed. Review the details and try again."
            } else if !dryRun {
                await refreshHistory()
                showToast("System optimization complete")
            }
        } catch {
            optimizeError = error.localizedDescription
        }
        isOptimizeRunning = false
    }

    private func updateOptimizeTaskFromLine(_ line: String, currentTitle: inout String?) {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.hasPrefix("➤ ") || trimmed.hasPrefix("-> ") {
            let title = trimmed
                .replacingOccurrences(of: "➤ ", with: "")
                .replacingOccurrences(of: "-> ", with: "")
                .trimmingCharacters(in: .whitespaces)
            currentTitle = title
            if let idx = matchOptimizeTaskIndex(for: title) {
                optimizeTasks[idx].lastOutcome = .running
            }
            return
        }

        guard let title = currentTitle, let idx = matchOptimizeTaskIndex(for: title) else { return }

        if trimmed.hasPrefix("✓") || trimmed.hasPrefix("○") {
            let detail = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            if detail.localizedCaseInsensitiveContains("already") || detail.localizedCaseInsensitiveContains("no ") || detail.localizedCaseInsensitiveContains("valid") {
                optimizeTasks[idx].lastOutcome = .unchanged
            } else if detail.localizedCaseInsensitiveContains("skipped") || detail.localizedCaseInsensitiveContains("whitelisted") {
                optimizeTasks[idx].lastOutcome = .skipped
            } else {
                optimizeTasks[idx].lastOutcome = .applied
            }
            optimizeTasks[idx].lastDetail = detail
        } else if trimmed.hasPrefix("◎") || trimmed.hasPrefix("!") {
            let detail = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            optimizeTasks[idx].lastOutcome = .attention
            optimizeTasks[idx].lastDetail = detail
        } else if trimmed.hasPrefix("✗") {
            let detail = String(trimmed.dropFirst()).trimmingCharacters(in: .whitespaces)
            optimizeTasks[idx].lastOutcome = .failed
            optimizeTasks[idx].lastDetail = detail
        }
    }

    private func matchOptimizeTaskIndex(for heading: String) -> Int? {
        let lower = heading.lowercased()
        return optimizeTasks.firstIndex { task in
            task.title.lowercased() == lower ||
            lower.contains(task.title.lowercased()) ||
            task.title.lowercased().contains(lower)
        }
    }

    // MARK: - Applications

    func loadInstalledApps(force: Bool = false) async {
        guard envInfo.isInstalled, !isLoadingApps else { return }
        if !force && !installedApps.isEmpty {
            startSizingApps()
            return
        }
        stopSizingApps()

        isLoadingApps = true
        do {
            let apps = try await MoleService.listInstalledApps(binaryPath: envInfo.binaryPath)
            installedApps = apps
            // Asynchronously fill missing sizes for cold apps so the table feels instantaneous
            startSizingApps()
        } catch {
            showToast("Failed to load applications: \(error.localizedDescription)")
        }
        isLoadingApps = false
    }

    private var sizeTask: Task<Void, Never>?

    func stopSizingApps() {
        sizeTask?.cancel()
        sizeTask = nil
    }

    private func startSizingApps() {
        guard sizeTask == nil, selectedSection == .applications else { return }
        sizeTask = Task(priority: .utility) { [weak self] in
            await self?.hydrateMissingAppSizes()
            if !Task.isCancelled { self?.sizeTask = nil }
        }
    }

    private func hydrateMissingAppSizes() async {
        let missing = Array(installedApps.filter { $0.computedBytes == nil }.prefix(80))
        guard !missing.isEmpty else { return }

        let maxConcurrency = ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 2
        var nextIndex = 0

        await withTaskGroup(of: (String, Int64).self) { group in
            let initial = min(maxConcurrency, missing.count)
            for _ in 0..<initial {
                let app = missing[nextIndex]
                nextIndex += 1
                group.addTask {
                    let bytes = await MoleService.computeDirectorySizeBytes(path: app.path)
                    return (app.id, bytes)
                }
            }

            while let (id, bytes) = await group.next() {
                guard !Task.isCancelled else { group.cancelAll(); break }
                if bytes > 0, let idx = installedApps.firstIndex(where: { $0.id == id }) {
                    installedApps[idx].computedBytes = bytes
                }
                if nextIndex < missing.count {
                    let app = missing[nextIndex]
                    nextIndex += 1
                    group.addTask {
                        let bytes = await MoleService.computeDirectorySizeBytes(path: app.path)
                        return (app.id, bytes)
                    }
                }
            }
        }
    }

    func previewUninstall(app: InstalledAppItem, dataMode: UninstallDataMode) async {
        guard envInfo.isInstalled else { return }
        let request = UUID()
        previewRequest = request
        isPreviewingUninstall = true
        uninstallPreview = nil
        do {
            let preview = try await MoleService.previewUninstall(
                binaryPath: envInfo.binaryPath,
                app: app,
                dataMode: dataMode
            )
            guard request == previewRequest else { return }
            uninstallPreview = preview
        } catch {
            guard request == previewRequest else { return }
            showToast("Couldn’t inspect this app. Select it again to retry.")
        }
        isPreviewingUninstall = false
    }

    func uninstallApps(_ apps: [InstalledAppItem], dataMode: UninstallDataMode, permanent: Bool) async {
        guard envInfo.isInstalled, !apps.isEmpty, !isUninstalling else { return }
        isUninstalling = true
        uninstallLiveLines = []
        uninstallBannerMessage = nil

        do {
            let res = try await MoleService.uninstallApps(
                binaryPath: envInfo.binaryPath,
                apps: apps,
                dataMode: dataMode,
                permanent: permanent
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.uninstallLiveLines.append(line)
                }
            }

            if res.exitCode == 0 {
                let removedIDs = Set(apps.map(\.id))
                installedApps.removeAll { removedIDs.contains($0.id) }
                if let sel = selectedAppID, removedIDs.contains(sel) {
                    selectedAppID = nil
                    uninstallPreview = nil
                }
                let msg = permanent
                    ? "Permanently uninstalled \(apps.count) app(s)"
                    : "Moved \(apps.count) app(s) and leftovers to Trash"
                uninstallBannerMessage = msg
                performCompletionHaptic()
                showToast(msg)
                async let histRefresh: () = refreshHistory()
                async let statusRefresh: () = refreshStatusNow()
                _ = await (histRefresh, statusRefresh)
            } else {
                uninstallBannerMessage = "Uninstall completed with warnings — check details below."
            }
        } catch {
            uninstallBannerMessage = "Uninstall failed: \(error.localizedDescription)"
        }
        isUninstalling = false
    }

    func scanSlimCandidates() async {
        guard envInfo.isInstalled, !isScanningSlim else { return }
        isScanningSlim = true
        slimBannerMessage = nil
        do {
            slimCandidates = try await MoleService.scanSlimCandidates(libexecPath: envInfo.libexecPath)
        } catch {
            slimBannerMessage = "Scan failed: \(error.localizedDescription)"
        }
        isScanningSlim = false
    }

    func slimSelectedApps(_ candidates: [SlimAppCandidate]) async {
        guard envInfo.isInstalled, !candidates.isEmpty, !isSlimming else { return }
        isSlimming = true
        slimLiveLines = []
        slimBannerMessage = nil

        do {
            let res = try await MoleService.slimApps(
                libexecPath: envInfo.libexecPath,
                appPaths: candidates.map(\.path)
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.slimLiveLines.append(line)
                }
            }
            if res.exitCode == 0 {
                slimBannerMessage = "Slimmed \(candidates.count) app(s). Originals moved to Trash."
                performCompletionHaptic()
                showToast("Universal apps slimmed successfully")
                await scanSlimCandidates()
                async let histRefresh: () = refreshHistory()
                async let statusRefresh: () = refreshStatusNow()
                _ = await (histRefresh, statusRefresh)
            } else {
                slimBannerMessage = "Some apps were skipped (quit running apps and retry)."
                await scanSlimCandidates()
            }
        } catch {
            slimBannerMessage = "Slim failed: \(error.localizedDescription)"
        }
        isSlimming = false
    }

    // MARK: - Space Lens

    func analyzePath(_ path: String?, pushHistory: Bool = true) async {
        guard envInfo.isInstalled, !isAnalyzing else { return }
        isAnalyzing = true
        analyzeError = nil

        analyzingPath = path

        do {
            let response = try await MoleService.analyzeDisk(
                binaryPath: envInfo.binaryPath,
                libexecPath: envInfo.libexecPath,
                path: path
            )
            if pushHistory && analyzeResponse != nil && path != analyzeCurrentPath {
                analyzePathStack.append(analyzeCurrentPath)
            }
            analyzeResponse = response
            analyzeCurrentPath = path
        } catch {
            analyzeError = error.localizedDescription
            showToast("Could not open this folder. Check access and try again.")
        }
        isAnalyzing = false
    }

    func analyzeNavigateBack() async {
        guard envInfo.isInstalled, !isAnalyzing, let prev = analyzePathStack.last else { return }
        await analyzePath(prev, pushHistory: false)
        if analyzeError == nil { analyzePathStack.removeLast() }
    }

    func trashAnalyzedPath(_ path: String) async {
        let res = await MoleService.trashPaths([path])
        if res.removedCount > 0 {
            showToast("Moved \(URL(fileURLWithPath: path).lastPathComponent) to Trash")
            await analyzePath(analyzeCurrentPath, pushHistory: false)
        } else if let firstErr = res.failures.first {
            showToast("Could not move to Trash: \(firstErr)")
        }
    }

    // MARK: - Installers & Purge

    func scanInstallers() async {
        guard !isScanningInstallers else { return }
        isScanningInstallers = true
        installerBannerMessage = nil
        installers = await MoleService.scanInstallers(basic: basicScan)
        isScanningInstallers = false
    }

    func removeInstallers(_ items: [InstallerFileItem]) async {
        guard !items.isEmpty else { return }
        let res = await MoleService.trashPaths(items.map(\.path))
        let removedSet = Set(items.map(\.path))
        installers.removeAll { removedSet.contains($0.path) && !FileManager.default.fileExists(atPath: $0.path) }
        let freedStr = ByteCountFormatter.string(fromByteCount: res.freedBytes, countStyle: .file)
        let msg = "Moved \(res.removedCount) installer(s) to Trash (\(freedStr))"
        installerBannerMessage = msg
        performCompletionHaptic()
        showToast(msg)
        await refreshStatusNow()
    }

    func scanPurgeArtifacts() async {
        guard !isScanningPurge else { return }
        isScanningPurge = true
        purgeBannerMessage = nil
        purgePaths = ConfigManager.loadPurgePaths()
        let roots = basicScan ? purgePaths.filter(ConfigManager.isBasicProjectRoot) : purgePaths
        purgeArtifacts = await MoleService.scanPurgeArtifacts(roots: roots)
        isScanningPurge = false
    }

    func updatePurgePaths(_ newPaths: [String]) async {
        do {
            try ConfigManager.savePurgePaths(newPaths)
        } catch {
            showToast("Couldn’t save the project folders.")
            return
        }
        purgePaths = ConfigManager.loadPurgePaths()
        showToast("Updated project scan folders")
        await scanPurgeArtifacts()
    }

    func purgeSelectedArtifacts(_ items: [PurgeArtifactItem]) async {
        guard !items.isEmpty else { return }
        let res = await MoleService.trashPaths(items.map(\.path))
        let removedSet = Set(items.map(\.path))
        purgeArtifacts.removeAll { removedSet.contains($0.path) && !FileManager.default.fileExists(atPath: $0.path) }
        let freedStr = ByteCountFormatter.string(fromByteCount: res.freedBytes, countStyle: .file)
        let msg = "Moved \(res.removedCount) build artifact folder(s) to Trash (\(freedStr))"
        purgeBannerMessage = msg
        performCompletionHaptic()
        showToast(msg)
        await refreshStatusNow()
    }

    // MARK: - History, Whitelist, Touch ID, Updates

    func refreshHistory() async {
        guard envInfo.isInstalled, !isLoadingHistory else { return }
        isLoadingHistory = true
        historyResponse = try? await MoleService.fetchHistory(binaryPath: envInfo.binaryPath)
        isLoadingHistory = false
    }

    func refreshWhitelist() async {
        guard envInfo.isInstalled, !isLoadingWhitelist else { return }
        isLoadingWhitelist = true
        whitelistEntries = await ConfigManager.loadWhitelistCatalog(libexecPath: envInfo.libexecPath)
        isLoadingWhitelist = false
    }

    func toggleWhitelistEntry(_ entry: WhitelistEntryItem) {
        guard !isSmartScanning, !isCleanScanning, !isCleanRunning, !isLoadingWhitelist else {
            showToast("Wait for the current task before changing protection.")
            return
        }
        guard let idx = whitelistEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        whitelistEntries[idx].isProtected.toggle()
        persistWhitelist()
    }

    func addCustomWhitelistPath(_ path: String) {
        guard !isSmartScanning, !isCleanScanning, !isCleanRunning, !isLoadingWhitelist else {
            showToast("Wait for the current task before changing protection.")
            return
        }
        let compacted = ConfigManager.compactTilde(path)
        guard !whitelistEntries.contains(where: { ConfigManager.expandTilde($0.pattern) == ConfigManager.expandTilde(compacted) }) else {
            showToast("Path is already protected")
            return
        }
        let item = WhitelistEntryItem(
            id: compacted,
            displayName: URL(fileURLWithPath: ConfigManager.expandTilde(compacted)).lastPathComponent,
            pattern: compacted,
            category: "custom",
            isProtected: true,
            isCustom: true
        )
        whitelistEntries.insert(item, at: 0)
        if persistWhitelist() { showToast("Added to protection whitelist") }
    }

    func removeCustomWhitelistEntry(_ entry: WhitelistEntryItem) {
        guard !isSmartScanning, !isCleanScanning, !isCleanRunning, !isLoadingWhitelist else {
            showToast("Wait for the current task before changing protection.")
            return
        }
        whitelistEntries.removeAll { $0.id == entry.id }
        persistWhitelist()
    }

    @discardableResult
    private func persistWhitelist() -> Bool {
        let protected = whitelistEntries.filter(\.isProtected).map(\.pattern)
        do {
            try ConfigManager.saveCleanWhitelistPatterns(protected)
            if cleanPreview != nil { resetCleanup() }
            return true
        } catch {
            showToast("Couldn’t save protection settings. Reloading the saved list.")
            Task { await refreshWhitelist() }
            return false
        }
    }

    func refreshTouchIDStatus() async {
        guard envInfo.isInstalled else { return }
        let res = await MoleService.fetchTouchIDStatus(binaryPath: envInfo.binaryPath)
        touchIDEnabled = res.enabled
        touchIDMessage = res.message
    }

    func setTouchID(enabled: Bool) async {
        guard envInfo.isInstalled, !isUpdatingTouchID else { return }
        isUpdatingTouchID = true
        let res = await MoleService.toggleTouchID(binaryPath: envInfo.binaryPath, enable: enabled)
        await refreshTouchIDStatus()
        showToast(res.success ? (enabled ? "Touch ID for sudo enabled" : "Touch ID for sudo disabled") : res.output)
        isUpdatingTouchID = false
    }

    func updateMoleCLI() async {
        guard !isUpdatingMole else { return }
        if !envInfo.isInstalled {
            await autoInstallMole(triggeredAutomatically: false)
            return
        }
        isUpdatingMole = true
        moleUpdateMessage = "Checking for Mole updates..."
        let previousPath = envInfo.binaryPath
        let res = await MoleService.updateMole(
            binaryPath: envInfo.binaryPath,
            installMethod: envInfo.installMethod,
            isBundled: envInfo.isBundled
        )
        envInfo = await MoleService.detectEnvironment()
        if envInfo.isInstalled && envInfo.binaryPath != previousPath {
            startStatusWatcher()
        }
        let lastLine = res.output.components(separatedBy: .newlines).last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        moleUpdateMessage = lastLine ?? (res.success ? "Up to date" : "Update failed")
        showToast(res.success ? "Mole engine is ready (v\(envInfo.version))" : "Could not update Mole")
        isUpdatingMole = false
    }

    func revealInFinder(_ path: String) {
        let expanded = ConfigManager.expandTilde(path)
        let url = URL(fileURLWithPath: expanded)
        if FileManager.default.fileExists(atPath: expanded) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: url.deletingLastPathComponent().path)
        }
    }

    func openFullDiskAccessSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles") {
            NSWorkspace.shared.open(url)
        }
    }
}
