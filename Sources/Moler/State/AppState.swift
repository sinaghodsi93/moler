import Foundation
import SwiftUI
import AppKit

@MainActor
@Observable
final class AppState {
    // Navigation & User Preferences
    var selectedSection: NavigationSection = .smartCare
    let preferences = UserPreferences()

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

    // Live System Status
    var status: MoleStatusSnapshot?
    var cpuHistory: [Double] = []
    var memoryHistory: [Double] = []
    var rxHistory: [Double] = []
    var txHistory: [Double] = []
    private let statusWatcher = StatusStreamWatcher()

    // Smart Care
    var isSmartScanning: Bool = false
    var smartScanStep: String = ""
    var smartScanCompletedAt: Date?

    // System Junk (`mo clean`)
    var cleanIncludeSystem: Bool = false
    var isCleanScanning: Bool = false
    var isCleanRunning: Bool = false
    var cleanPreview: CleanPreviewReport?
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

    func bootstrap(force: Bool = false) async {
        if didBootstrap && !force { return }
        didBootstrap = true

        envInfo = await MoleService.detectEnvironment()
        hasFullDiskAccess = MoleService.checkFullDiskAccess()
        cleanIncludeSystem = preferences.defaultIncludeSystemCaches
        syncOptimizeSkipState()
        purgePaths = ConfigManager.loadPurgePaths()

        // If no bundled or system Mole binary was found, install Mole automatically (zero Terminal needed)
        if !envInfo.isInstalled {
            await autoInstallMole(triggeredAutomatically: true)
            guard envInfo.isInstalled else { return }
        }

        // Fetch initial status immediately, then start live streaming
        if let snap = try? await MoleService.fetchStatusSnapshot(binaryPath: envInfo.binaryPath) {
            ingestStatusSnapshot(snap)
        }
        startStatusWatcher()

        // Background warmups for lightweight metadata
        async let histTask: () = refreshHistory()
        async let tidTask: () = refreshTouchIDStatus()
        async let wlTask: () = refreshWhitelist()
        _ = await (histTask, tidTask, wlTask)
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

    func startStatusWatcher() {
        guard envInfo.isInstalled else { return }
        statusWatcher.start(binaryPath: envInfo.binaryPath, intervalSeconds: preferences.telemetryIntervalSeconds) { [weak self] snapshot in
            Task { @MainActor [weak self] in
                self?.ingestStatusSnapshot(snapshot)
            }
        }
    }

    private func ingestStatusSnapshot(_ snapshot: MoleStatusSnapshot) {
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
        guard envInfo.isInstalled else { return }
        if let snap = try? await MoleService.fetchStatusSnapshot(binaryPath: envInfo.binaryPath) {
            ingestStatusSnapshot(snap)
        }
    }

    private func performCompletionHaptic() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }

    // MARK: - Smart Care

    func runSmartScan() async {
        guard envInfo.isInstalled, !isSmartScanning else { return }
        isSmartScanning = true
        smartScanStep = "Step 1 of 3 · Scanning system caches & leftovers..."

        await scanSystemJunk(includeSystem: false)

        smartScanStep = "Step 2 of 3 · Checking 19 macOS maintenance routines..."
        await runOptimize(dryRun: true)

        smartScanStep = "Step 3 of 3 · Finding leftover installers & project artifacts..."
        async let instScan: () = scanInstallers()
        async let purgeScan: () = scanPurgeArtifacts()
        _ = await (instScan, purgeScan)

        await refreshStatusNow()
        smartScanCompletedAt = Date()
        smartScanStep = ""
        isSmartScanning = false
        performCompletionHaptic()
        showToast("Smart Care scan complete")
    }

    // MARK: - System Junk

    func scanSystemJunk(includeSystem: Bool? = nil, externalVolume: String? = nil) async {
        guard envInfo.isInstalled, !isCleanScanning, !isCleanRunning else { return }
        isCleanScanning = true
        cleanError = nil
        cleanLiveLines = []
        let useSystem = includeSystem ?? cleanIncludeSystem

        do {
            let report = try await MoleService.runCleanDryRun(
                binaryPath: envInfo.binaryPath,
                includeSystem: useSystem,
                externalVolume: externalVolume
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.appendCleanLine(line)
                }
            }
            cleanPreview = report
        } catch {
            cleanError = error.localizedDescription
        }
        isCleanScanning = false
    }

    func runSystemClean(externalVolume: String? = nil) async {
        guard envInfo.isInstalled, !isCleanRunning else { return }
        isCleanRunning = true
        cleanError = nil
        cleanLiveLines = []

        do {
            let summary = try await MoleService.runCleanLive(
                binaryPath: envInfo.binaryPath,
                includeSystem: cleanIncludeSystem,
                externalVolume: externalVolume
            ) { [weak self] line in
                Task { @MainActor [weak self] in
                    self?.appendCleanLine(line)
                }
            }
            cleanLastSummary = summary
            cleanPreview = nil
            performCompletionHaptic()
            showToast(summary.succeeded ? "Cleanup complete: \(summary.removedText)" : "Cleanup finished with warnings")
            async let histRefresh: () = refreshHistory()
            async let statusRefresh: () = refreshStatusNow()
            _ = await (histRefresh, statusRefresh)
        } catch {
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
                    generatedAt: preview.generatedAt,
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
        try? ConfigManager.saveOptimizeSkippedIDs(allSkipped)
    }

    func runOptimize(dryRun: Bool) async {
        guard envInfo.isInstalled, !isOptimizeRunning else { return }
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
            if !dryRun {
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
        if !force && !installedApps.isEmpty { return }

        isLoadingApps = true
        do {
            let apps = try await MoleService.listInstalledApps(binaryPath: envInfo.binaryPath)
            installedApps = apps
            // Asynchronously fill missing sizes for cold apps so the table feels instantaneous
            Task { [weak self] in
                await self?.hydrateMissingAppSizes()
            }
        } catch {
            showToast("Failed to load applications: \(error.localizedDescription)")
        }
        isLoadingApps = false
    }

    private func hydrateMissingAppSizes() async {
        let missing = installedApps.filter { $0.computedBytes == nil }
        for app in missing.prefix(80) {
            let bytes = await MoleService.computeDirectorySizeBytes(path: app.path)
            if bytes > 0, let idx = installedApps.firstIndex(where: { $0.id == app.id }) {
                installedApps[idx].computedBytes = bytes
            }
        }
    }

    func previewUninstall(app: InstalledAppItem, dataMode: UninstallDataMode) async {
        guard envInfo.isInstalled else { return }
        isPreviewingUninstall = true
        uninstallPreview = nil
        do {
            uninstallPreview = try await MoleService.previewUninstall(
                binaryPath: envInfo.binaryPath,
                app: app,
                dataMode: dataMode
            )
        } catch {
            uninstallPreview = UninstallPreviewInfo(
                appPath: app.path,
                relatedPaths: [],
                totalSizeText: app.displaySize,
                rawOutput: error.localizedDescription
            )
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

        if pushHistory && analyzeResponse != nil && path != analyzeCurrentPath {
            analyzePathStack.append(analyzeCurrentPath)
        }
        analyzeCurrentPath = path

        do {
            analyzeResponse = try await MoleService.analyzeDisk(binaryPath: envInfo.binaryPath, path: path)
        } catch {
            analyzeError = error.localizedDescription
        }
        isAnalyzing = false
    }

    func analyzeNavigateBack() async {
        guard !analyzePathStack.isEmpty else { return }
        let prev = analyzePathStack.removeLast()
        await analyzePath(prev, pushHistory: false)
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
        installers = await MoleService.scanInstallers()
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
        purgeArtifacts = await MoleService.scanPurgeArtifacts(roots: purgePaths)
        isScanningPurge = false
    }

    func updatePurgePaths(_ newPaths: [String]) async {
        try? ConfigManager.savePurgePaths(newPaths)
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
        guard let idx = whitelistEntries.firstIndex(where: { $0.id == entry.id }) else { return }
        whitelistEntries[idx].isProtected.toggle()
        persistWhitelist()
    }

    func addCustomWhitelistPath(_ path: String) {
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
        persistWhitelist()
        showToast("Added to protection whitelist")
    }

    func removeCustomWhitelistEntry(_ entry: WhitelistEntryItem) {
        whitelistEntries.removeAll { $0.id == entry.id }
        persistWhitelist()
    }

    private func persistWhitelist() {
        let protected = whitelistEntries.filter(\.isProtected).map(\.pattern)
        try? ConfigManager.saveCleanWhitelistPatterns(protected)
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
