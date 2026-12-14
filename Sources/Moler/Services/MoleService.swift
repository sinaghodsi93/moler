import Foundation
import AppKit

/// One decoder per process. A stopped stream can never append to a new stream.
final class StatusLineDecoder: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()
    private let decoder = JSONDecoder()

    func consume(_ data: Data) -> [MoleStatusSnapshot] {
        lock.lock()
        defer { lock.unlock() }
        buffer.append(data)
        var results: [MoleStatusSnapshot] = []
        while let end = buffer.firstIndex(of: 10) {
            if let value = try? decoder.decode(MoleStatusSnapshot.self, from: buffer[..<end]) {
                results.append(value)
            }
            buffer.removeSubrange(...end)
        }
        if buffer.count > 4 * 1024 * 1024 { buffer.removeAll() }
        return results
    }
}

final class StatusStreamWatcher {
    private var process: Process?
    private var outPipe: Pipe?
    private var currentInterval: Int = 0
    private var currentExecutable: String = ""

    var isRunning: Bool {
        process?.isRunning ?? false
    }

    func start(
        binaryPath: String,
        libexecPath: String,
        intervalSeconds: Int = 2,
        onSnapshot: @escaping @MainActor @Sendable (MoleStatusSnapshot) -> Void
    ) {
        // Direct status-go invocation skips bash startup & saves a whole shell process
        let directStatusGo = (libexecPath as NSString).appendingPathComponent("bin/status-go")
        let useDirect = FileManager.default.isExecutableFile(atPath: directStatusGo)
        let executable = useDirect ? directStatusGo : binaryPath
        let args = useDirect
            ? ["--watch", "--interval", "\(intervalSeconds)s"]
            : ["status", "--watch", "--interval", "\(intervalSeconds)s"]

        if isRunning && currentInterval == intervalSeconds && currentExecutable == executable {
            return
        }

        stop()

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: executable)
        proc.arguments = args
        proc.environment = MoleLocator.standardEnvironment()

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        proc.standardInput = FileHandle.nullDevice

        let decoder = StatusLineDecoder()
        pipe.fileHandleForReading.readabilityHandler = { [weak self, weak proc] handle in
            let chunk = handle.availableData
            guard !chunk.isEmpty else {
                handle.readabilityHandler = nil
                return
            }
            let snapshots = decoder.consume(chunk)
            guard !snapshots.isEmpty else { return }
            Task { @MainActor [weak self, weak proc] in
                guard let proc, self?.process === proc else { return }
                for value in snapshots { onSnapshot(value) }
            }
        }

        do {
            try proc.run()
            self.process = proc
            self.outPipe = pipe
            self.currentInterval = intervalSeconds
            self.currentExecutable = executable
        } catch {
            pipe.fileHandleForReading.readabilityHandler = nil
            self.process = nil
            self.outPipe = nil
        }
    }

    func stop() {
        outPipe?.fileHandleForReading.readabilityHandler = nil
        outPipe = nil
        if let proc = process {
            if proc.isRunning {
                proc.terminate()
            }
            process = nil
        }
        currentInterval = 0
        currentExecutable = ""
    }

    deinit {
        stop()
    }
}

enum MoleService {
    // MARK: - Environment & Version

    static func detectEnvironment() async -> MoleEnvironmentInfo {
        guard let binary = MoleLocator.findMoleBinary() else {
            return MoleEnvironmentInfo(
                binaryPath: "",
                libexecPath: "",
                version: "Not Installed",
                installMethod: "None",
                isInstalled: false,
                isBundled: false
            )
        }
        let bundled = MoleLocator.isBundledBinary(binary)
        let libexec = MoleLocator.findLibexecPath(from: binary)

        // Fast-path (<0.2ms, zero subprocess): read VERSION directly from the Mole script header
        if let fastVersion = readVersionFast(binaryPath: binary, libexecPath: libexec) {
            let method: String = {
                if bundled { return "Built-in Universal" }
                if binary.contains("/.local/bin/") { return "Auto-Installed" }
                if binary.contains("/homebrew/") || libexec.contains("/Cellar/mole/") { return "Homebrew" }
                return "Manual"
            }()
            return MoleEnvironmentInfo(
                binaryPath: binary,
                libexecPath: libexec,
                version: fastVersion,
                installMethod: method,
                isInstalled: true,
                isBundled: bundled
            )
        }

        let res = try? await ShellRunner.run(executable: binary, arguments: ["--version"])
        let out = res?.stdout ?? ""
        var version = "1.76.0"
        var installMethod = bundled ? "Built-in Universal" : "Homebrew"

        for line in out.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("Mole version ") {
                version = trimmed.replacingOccurrences(of: "Mole version ", with: "").trimmingCharacters(in: .whitespaces)
            } else if !bundled && trimmed.hasPrefix("Install:") {
                let parsed = trimmed.replacingOccurrences(of: "Install:", with: "").trimmingCharacters(in: .whitespaces)
                if binary.contains("/.local/bin/") {
                    installMethod = "Auto-Installed"
                } else if !parsed.isEmpty {
                    installMethod = parsed
                }
            }
        }

        return MoleEnvironmentInfo(
            binaryPath: binary,
            libexecPath: libexec,
            version: version,
            installMethod: installMethod,
            isInstalled: true,
            isBundled: bundled
        )
    }

    private static func readVersionFast(binaryPath: String, libexecPath: String) -> String? {
        let candidates = [
            (libexecPath as NSString).appendingPathComponent("mole"),
            binaryPath
        ]
        for path in candidates {
            guard let text = try? String(contentsOfFile: path, encoding: .utf8) else { continue }
            for line in text.components(separatedBy: .newlines).prefix(160) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("readonly VERSION=") || trimmed.hasPrefix("VERSION=") {
                    let val = trimmed
                        .replacingOccurrences(of: "readonly VERSION=", with: "")
                        .replacingOccurrences(of: "VERSION=", with: "")
                        .trimmingCharacters(in: CharacterSet(charactersIn: "\"' "))
                    if !val.isEmpty && val.first?.isNumber == true {
                        return val
                    }
                }
            }
        }
        return nil
    }

    /// Silent Full Disk Access check using POSIX `open` on TCC.db.
    /// Unlike probing ~/Library/Safari or ~/Library/Mail, this NEVER triggers macOS TCC permission popups.
    static func checkFullDiskAccess() -> Bool {
        let fd = Darwin.open("/Library/Application Support/com.apple.TCC/TCC.db", O_RDONLY)
        if fd >= 0 {
            Darwin.close(fd)
            return true
        }
        return false
    }

    // MARK: - Free Up RAM (macOS Native Purge)

    /// Flushes macOS inactive memory & disk caches using Apple's built-in `/usr/sbin/purge`
    /// and returns truthful before/after Mach VM numbers.
    static func freeUpRAM(sampler: NativeTelemetrySampler) async -> (success: Bool, freedBytes: Int64, message: String) {
        let granted = await ShellRunner.requestAdminSudoSession(
            reason: "Enter your Mac password to free inactive memory and flush disk caches."
        )
        guard granted else {
            return (false, 0, "Administrator authentication cancelled.")
        }

        let before = sampler.sample()
        let beforeUsed = before.memory?.used ?? 0

        guard let res = try? await ShellRunner.run(executable: "/usr/bin/sudo", arguments: ["-n", "/usr/sbin/purge"]),
              res.exitCode == 0 else {
            return (false, 0, "Could not run macOS memory purge.")
        }

        // Allow macOS VM counters a brief beat to settle after purge
        try? await Task.sleep(for: .milliseconds(350))

        let after = sampler.sample()
        let afterUsed = after.memory?.used ?? beforeUsed
        let freed = beforeUsed >= afterUsed ? Int64(beforeUsed - afterUsed) : 0

        if freed > 10 * 1024 * 1024 {
            let formatted = ByteCountFormatter.string(fromByteCount: freed, countStyle: .file)
            return (true, freed, "Freed \(formatted) of inactive RAM")
        } else {
            let avail = ByteCountFormatter.string(fromByteCount: Int64(after.memory?.available ?? 0), countStyle: .file)
            return (true, freed, "Memory caches flushed (\(avail) available)")
        }
    }

    // MARK: - Status

    static func fetchStatusSnapshot(binaryPath: String, libexecPath: String = "") async throws -> MoleStatusSnapshot {
        let directStatusGo = libexecPath.isEmpty ? "" : (libexecPath as NSString).appendingPathComponent("bin/status-go")
        let useDirect = !directStatusGo.isEmpty && FileManager.default.isExecutableFile(atPath: directStatusGo)
        let res = try await ShellRunner.run(
            executable: useDirect ? directStatusGo : binaryPath,
            arguments: useDirect ? ["--json"] : ["status", "--json"]
        )
        guard let data = res.stdout.data(using: .utf8) else {
            throw NSError(domain: "MoleService", code: 1, userInfo: [NSLocalizedDescriptionKey: "Invalid status encoding"])
        }
        return try JSONDecoder().decode(MoleStatusSnapshot.self, from: data)
    }

    // MARK: - Clean (Dry Run & Live)

    private static func cleanupCommand(binaryPath: String, basic: Bool, args: [String]) throws -> (String, [String]) {
        guard basic else { return (binaryPath, args) }
        guard let root = MoleLocator.bundledMoleDirectory(),
              args == ["clean"] || args == ["clean", "--dry-run"],
              FileManager.default.isReadableFile(atPath: root + "/bin/basic-clean.sh") else {
            throw NSError(domain: "Moler.Cleanup", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "The built-in cache scanner is unavailable. Reinstall Moler to restore it."
            ])
        }
        return ("/bin/bash", [root + "/bin/basic-clean.sh"] + args.dropFirst())
    }

    static func runCleanDryRun(
        binaryPath: String,
        includeSystem: Bool,
        externalVolume: String? = nil,
        basic: Bool = false,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CleanPreviewReport {
        if includeSystem && externalVolume == nil {
            _ = await ShellRunner.requestAdminSudoSession(reason: "Enter your Mac password to include system caches in the scan preview.")
        }

        var args = ["clean", "--dry-run"]
        if let vol = externalVolume, !vol.isEmpty {
            args.append(contentsOf: ["--external", vol])
        }

        let url = URL(fileURLWithPath: ConfigManager.cleanPreviewListPath)
        let command = try cleanupCommand(binaryPath: binaryPath, basic: basic, args: args)
        let previous = try previewModificationDate(url)
        let res = try await ShellRunner.run(executable: command.0, arguments: command.1, onLine: onLine)
        return try validatedPreview(result: res, file: url, previous: previous)
    }

    // URL.resourceValues can reuse the timestamp cached before the dry run.
    private static func previewModificationDate(_ file: URL) throws -> Date? {
        do {
            let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
            guard let date = attributes[.modificationDate] as? Date else {
                throw CocoaError(.fileReadUnknown)
            }
            return date
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    static func validatedPreview(result: CommandResult, file: URL, previous: Date?) throws -> CleanPreviewReport {
        func failure(_ message: String) -> NSError {
            NSError(domain: "Moler.Cleanup", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
        }
        guard result.exitCode == 0 else {
            throw failure("Mole stopped before the preview finished (exit \(result.exitCode)). Scan again.")
        }
        guard let modified = try previewModificationDate(file), modified != previous else {
            throw failure("Mole didn’t update the cleanup report. Scan again to get a fresh preview.")
        }
        let content = try String(contentsOf: file, encoding: .utf8)
        guard content.hasPrefix("# Mole Cleanup Preview") else {
            throw failure("Moler couldn’t recognize the cleanup report. Scan again.")
        }
        return parseCleanPreview(content: content, rawOutput: ShellRunner.stripANSI(result.stdout))
    }

    static func runCleanLive(
        binaryPath: String,
        includeSystem: Bool,
        externalVolume: String? = nil,
        basic: Bool = false,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CleanRunSummary {
        if includeSystem && externalVolume == nil {
            _ = await ShellRunner.requestAdminSudoSession(reason: "Enter your Mac password to clean system-level caches and logs.")
        }

        var args = ["clean"]
        if let vol = externalVolume, !vol.isEmpty {
            args.append(contentsOf: ["--external", vol])
        }

        let command = try cleanupCommand(binaryPath: binaryPath, basic: basic, args: args)
        let res = try await ShellRunner.run(executable: command.0, arguments: command.1, onLine: onLine)
        let cleanOutput = ShellRunner.stripANSI(res.stdout)

        var heading = res.exitCode == 0 ? "Cleanup Complete" : "Cleanup Incomplete"
        var removed = "0 B"
        var freeSpace = ""

        for line in cleanOutput.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.localizedCaseInsensitiveContains("Cleanup complete") {
                heading = "Cleanup Complete"
            } else if trimmed.hasPrefix("Removed:") {
                removed = trimmed.replacingOccurrences(of: "Removed:", with: "").trimmingCharacters(in: .whitespaces)
            } else if trimmed.hasPrefix("Free space:") {
                freeSpace = trimmed.replacingOccurrences(of: "Free space:", with: "").trimmingCharacters(in: .whitespaces)
            } else if trimmed.localizedCaseInsensitiveContains("already clean") {
                removed = "System already clean"
            }
        }

        return CleanRunSummary(
            completedAt: Date(),
            heading: heading,
            removedText: removed,
            freeSpaceText: freeSpace,
            rawOutput: cleanOutput,
            succeeded: res.exitCode == 0
        )
    }

    static func parseCleanPreview(content: String, rawOutput: String) -> CleanPreviewReport {
        var currentSection = "General"
        var grouped: [String: [CleanCandidateItem]] = [:]
        var sectionOrder: [String] = []
        var potentialLabel = ""
        var summaryItems: Int?

        for rawLine in content.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }

            if line.hasPrefix("# Potential cleanup:") {
                potentialLabel = line.replacingOccurrences(of: "# Potential cleanup:", with: "").trimmingCharacters(in: .whitespaces)
                continue
            }
            if line.hasPrefix("# Items:") {
                let numStr = line.replacingOccurrences(of: "# Items:", with: "").trimmingCharacters(in: .whitespaces)
                summaryItems = Int(numStr)
                continue
            }
            if line.hasPrefix("#") { continue }

            if line.hasPrefix("=== ") && line.hasSuffix(" ===") {
                let sec = String(line.dropFirst(4).dropLast(4)).trimmingCharacters(in: .whitespaces)
                currentSection = sec
                if !sectionOrder.contains(sec) {
                    sectionOrder.append(sec)
                }
                continue
            }

            // Format: "<path>  # <size>, <N> items, counted under <ancestor>"
            let parts = line.components(separatedBy: "  # ")
            let path = parts[0].trimmingCharacters(in: .whitespaces)
            guard !path.isEmpty else { continue }
            let meta = parts.count > 1 ? parts[1] : ""

            var sizeText = "Unknown"
            var itemCount = 1
            var coveredBy: String? = nil

            let metaPieces = meta.components(separatedBy: ", ")
            if let first = metaPieces.first, !first.isEmpty {
                sizeText = first.trimmingCharacters(in: .whitespaces)
            }
            for piece in metaPieces.dropFirst() {
                if piece.hasSuffix(" items"), let n = Int(piece.replacingOccurrences(of: " items", with: "").trimmingCharacters(in: .whitespaces)) {
                    itemCount = n
                } else if piece.hasPrefix("counted under ") {
                    coveredBy = piece.replacingOccurrences(of: "counted under ", with: "").trimmingCharacters(in: .whitespaces)
                }
            }

            let bytes = parseHumanSize(sizeText)
            if !sectionOrder.contains(currentSection) {
                sectionOrder.append(currentSection)
            }
            let item = CleanCandidateItem(
                path: path,
                sizeText: sizeText,
                estimatedBytes: bytes,
                itemCount: itemCount,
                coveredBy: coveredBy,
                section: currentSection
            )
            grouped[currentSection, default: []].append(item)
        }

        let categories = sectionOrder.compactMap { name -> CleanCategoryGroup? in
            guard let items = grouped[name], !items.isEmpty else { return nil }
            let sorted = items.sorted { $0.estimatedBytes > $1.estimatedBytes }
            return CleanCategoryGroup(id: name, name: name, items: sorted)
        }.sorted { $0.nonOverlappingBytes > $1.nonOverlappingBytes }

        let totalBytes = categories.reduce(Int64(0)) { $0 + $1.nonOverlappingBytes }
        let totalItems = summaryItems ?? categories.reduce(0) { $0 + $1.totalItemCount }
        let finalLabel = potentialLabel.isEmpty
            ? ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
            : potentialLabel

        return CleanPreviewReport(
            generatedAt: Date(),
            potentialLabel: finalLabel,
            totalBytes: totalBytes,
            totalItems: totalItems,
            categories: categories,
            rawOutput: rawOutput
        )
    }

    // MARK: - Optimize

    static func runOptimize(
        binaryPath: String,
        dryRun: Bool,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> OptimizeRunSummary {
        if !dryRun {
            _ = await ShellRunner.requestAdminSudoSession(reason: "Enter your Mac password to run system-level optimizations.")
        }

        let args = dryRun ? ["optimize", "--dry-run"] : ["optimize"]
        let res = try await ShellRunner.run(executable: binaryPath, arguments: args, onLine: onLine)
        let clean = ShellRunner.stripANSI(res.stdout)

        var headline = dryRun ? "Dry Run Complete" : "Optimization Complete"
        var details: [String] = []

        for line in clean.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("Applied ") || trimmed.hasPrefix("Would apply ") {
                details.append(trimmed)
            } else if trimmed.contains("unchanged") || trimmed.contains("skipped") || trimmed.contains("need attention") || trimmed.contains("failed") {
                if trimmed.contains("|") && !trimmed.contains("RAM") {
                    details.append(trimmed)
                }
            } else if trimmed.localizedCaseInsensitiveContains("Optimization Complete") {
                headline = "Optimization Complete"
            } else if trimmed.localizedCaseInsensitiveContains("Dry Run Complete") {
                headline = "Dry Run Complete — No Changes Made"
            }
        }

        return OptimizeRunSummary(
            completedAt: Date(),
            isDryRun: dryRun,
            headline: headline,
            details: details,
            rawOutput: clean,
            succeeded: res.exitCode == 0
        )
    }

    // MARK: - Applications (Uninstall & Slim)

    static func listInstalledApps(binaryPath: String) async throws -> [InstalledAppItem] {
        let res = try await ShellRunner.run(executable: binaryPath, arguments: ["uninstall", "--list"])
        let raw = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard res.exitCode == 0, let startIdx = raw.firstIndex(of: "["),
              let endIdx = raw.lastIndex(of: "]") else {
            return []
        }
        let jsonStr = String(raw[startIdx...endIdx])
        guard let data = jsonStr.data(using: .utf8) else { return [] }
        var apps = try JSONDecoder().decode([InstalledAppItem].self, from: data)
        for idx in apps.indices {
            if apps[idx].size != "--" && !apps[idx].size.isEmpty && !apps[idx].size.contains("N/A") {
                apps[idx].computedBytes = parseHumanSize(apps[idx].size)
            }
        }
        return apps.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Fast native allocated-size directory calculation (no `/usr/bin/du` subprocess overhead).
    static func computeDirectorySizeBytes(path: String) async -> Int64 {
        await Task.detached(priority: .utility) {
            fastDirectorySizeBytesSync(path: path)
        }.value
    }

    static func fastDirectorySizeBytesSync(path: String) -> Int64 {
        let url = URL(fileURLWithPath: path)
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.isRegularFileKey, .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey]
        if let vals = try? url.resourceValues(forKeys: Set(keys)), vals.isRegularFile == true {
            return Int64(vals.totalFileAllocatedSize ?? vals.fileAllocatedSize ?? vals.fileSize ?? 0)
        }
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let vals = try? fileURL.resourceValues(forKeys: Set(keys)),
                  vals.isRegularFile == true else { continue }
            total += Int64(vals.totalFileAllocatedSize ?? vals.fileAllocatedSize ?? vals.fileSize ?? 0)
        }
        return total
    }

    static func previewUninstall(
        binaryPath: String,
        app: InstalledAppItem,
        dataMode: UninstallDataMode
    ) async throws -> UninstallPreviewInfo {
        var args = ["uninstall", "--dry-run"]
        if let flag = dataMode.cliFlag {
            args.append(flag)
        }
        args.append(app.uninstallName)

        let res = try await ShellRunner.run(executable: binaryPath, arguments: args)
        guard res.exitCode == 0 else {
            throw NSError(domain: "Moler.Uninstall", code: Int(res.exitCode), userInfo: [
                NSLocalizedDescriptionKey: "Unable to inspect app files."
            ])
        }
        let clean = ShellRunner.stripANSI(res.stdout)

        var related: [String] = []
        var totalSize = app.displaySize

        for line in clean.components(separatedBy: .newlines) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.contains("~/") || trimmed.contains("/Library/") || trimmed.contains("/Applications/") || trimmed.contains("/Users/") {
                // Extract clean path entry
                let cleanedLine = trimmed
                    .replacingOccurrences(of: "• ", with: "")
                    .replacingOccurrences(of: "✓ ", with: "")
                    .replacingOccurrences(of: "○ ", with: "")
                    .replacingOccurrences(of: "▸ ", with: "")
                    .replacingOccurrences(of: "- ", with: "")
                    .trimmingCharacters(in: .whitespaces)
                if !cleanedLine.isEmpty && !cleanedLine.hasPrefix("Matched ") && !cleanedLine.hasPrefix("1. ") {
                    related.append(cleanedLine)
                }
            }
            if trimmed.localizedCaseInsensitiveContains("Total:") || trimmed.localizedCaseInsensitiveContains("Would free") {
                totalSize = trimmed
            }
        }

        return UninstallPreviewInfo(
            appPath: app.path,
            relatedPaths: Array(NSOrderedSet(array: related)) as? [String] ?? related,
            totalSizeText: totalSize,
            rawOutput: clean
        )
    }

    static func uninstallApps(
        binaryPath: String,
        apps: [InstalledAppItem],
        dataMode: UninstallDataMode,
        permanent: Bool,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CommandResult {
        var args = ["uninstall"]
        if let flag = dataMode.cliFlag {
            args.append(flag)
        }
        if permanent {
            args.append("--permanent")
        }
        args.append(contentsOf: apps.map { $0.uninstallName })

        return try await ShellRunner.runInPTY(
            executable: binaryPath,
            arguments: args,
            autoConfirmPatterns: ["Enter confirm", "confirm, ESC cancel", "Press Enter to return"],
            onLine: onLine
        )
    }

    static func scanSlimCandidates(libexecPath: String) async throws -> [SlimAppCandidate] {
        let script = """
        set -euo pipefail
        MOLE_TEST_MODE=1 source "$1/bin/slim.sh" >/dev/null 2>&1
        unset MOLE_TEST_MODE
        slim_preflight >/dev/null 2>&1 || exit 0
        if collect_slim_candidates >/dev/null 2>&1; then
            for ((i = 0; i < ${#SLIM_APP_PATHS[@]}; i++)); do
                running=0
                slim_app_is_running "${SLIM_APP_PATHS[i]}" && running=1
                printf '%s\\t%s\\t%s\\t%s\\n' "${SLIM_APP_PATHS[i]}" "${SLIM_APP_NAMES[i]}" "${SLIM_APP_BYTES[i]}" "$running"
            done
        fi
        """
        let res = try await ShellRunner.runBash(script: script, args: [libexecPath])
        var list: [SlimAppCandidate] = []
        for line in res.stdout.components(separatedBy: .newlines) {
            let parts = line.components(separatedBy: "\t")
            guard parts.count >= 4, let bytes = Int64(parts[2]) else { continue }
            list.append(SlimAppCandidate(
                id: parts[0],
                name: parts[1],
                path: parts[0],
                intelBytes: bytes,
                isRunning: parts[3].trimmingCharacters(in: .whitespaces) == "1"
            ))
        }
        return list.sorted { $0.intelBytes > $1.intelBytes }
    }

    static func slimApps(
        libexecPath: String,
        appPaths: [String],
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CommandResult {
        let script = """
        set -euo pipefail
        MOLE_TEST_MODE=1 source "$1/bin/slim.sh" >/dev/null 2>&1
        unset MOLE_TEST_MODE
        shift
        slim_preflight
        collect_slim_candidates || exit 0
        log_operation_session_start "slim"
        for target in "$@"; do
            for ((i = 0; i < ${#SLIM_APP_PATHS[@]}; i++)); do
                if [[ "${SLIM_APP_PATHS[i]}" == "$target" ]]; then
                    echo "Slimming ${SLIM_APP_NAMES[i]}..."
                    slim_one_app "$i"
                    break
                fi
            done
        done
        log_operation_session_end "slim" "$total_slimmed" "$((total_freed_bytes / 1024))"
        show_slim_summary
        """
        var args = [libexecPath]
        args.append(contentsOf: appPaths)
        return try await ShellRunner.runBash(script: script, args: args, onLine: onLine)
    }

    // MARK: - Disk Space Analyzer

    static func analyzeDisk(binaryPath: String, libexecPath: String = "", path: String?) async throws -> AnalyzeResponse {
        let directAnalyzeGo = libexecPath.isEmpty ? "" : (libexecPath as NSString).appendingPathComponent("bin/analyze-go")
        let useDirect = !directAnalyzeGo.isEmpty && FileManager.default.isExecutableFile(atPath: directAnalyzeGo)
        var args = useDirect ? ["--json"] : ["analyze", "--json"]
        if let path, !path.isEmpty {
            args.append(path)
        }
        let res = try await ShellRunner.run(executable: useDirect ? directAnalyzeGo : binaryPath, arguments: args)
        let raw = res.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        guard res.exitCode == 0, let startIdx = raw.firstIndex(of: "{"),
              let endIdx = raw.lastIndex(of: "}") else {
            throw NSError(domain: "MoleService", code: 2, userInfo: [NSLocalizedDescriptionKey: "Disk analysis returned no data"])
        }
        let jsonData = Data(raw[startIdx...endIdx].utf8)
        return try JSONDecoder().decode(AnalyzeResponse.self, from: jsonData)
    }

    // MARK: - Installers (Resilient per-folder scan matching Mole's 12 roots)

    static func scanInstallers(basic: Bool) async -> [InstallerFileItem] {
        await Task.detached(priority: .userInitiated) {
            scanInstallersSync(basic: basic)
        }.value
    }

    private static func scanInstallersSync(basic: Bool) -> [InstallerFileItem] {
            let home = NSHomeDirectory()
            let hasFDA = checkFullDiskAccess()
            var roots: [(String, String)] = [
                ("\(home)/Downloads", "Downloads"),
                ("\(home)/Desktop", "Desktop"),
                ("\(home)/Documents", "Documents"),
                ("\(home)/Public", "Public"),
                ("\(home)/Library/Downloads", "Library"),
                ("/Users/Shared", "Shared"),
                ("/Users/Shared/Downloads", "Shared"),
                ("\(home)/Library/Caches/Homebrew", "Homebrew"),
                ("\(home)/Downloads/Telegram Desktop", "Telegram")
            ]
            // Only probe protected app containers when Full Disk Access is already granted
            // so macOS never interrupts the user with repeated "access data from other apps" dialogs.
            if basic {
                roots.removeAll { !["Public", "Shared", "Homebrew"].contains($0.1) }
            } else if hasFDA {
                roots.append(("\(home)/Library/Containers/com.apple.mail/Data/Library/Mail Downloads", "Mail"))
                roots.append(("\(home)/Library/Application Support/Telegram Desktop", "Telegram"))
            }

            let directExts: Set<String> = ["dmg", "pkg", "mpkg", "iso", "xip"]
            let fm = FileManager.default
            var found: [InstallerFileItem] = []
            var seenPaths = Set<String>()

            for (rootPath, sourceLabel) in roots {
                guard fm.fileExists(atPath: rootPath) else { continue }
                let rootURL = URL(fileURLWithPath: rootPath)
                let rootDepth = rootURL.pathComponents.count

                guard let enumerator = fm.enumerator(
                    at: rootURL,
                    includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey, .isDirectoryKey],
                    options: [.skipsPackageDescendants]
                ) else { continue }

                for case let url as URL in enumerator {
                    let depth = url.pathComponents.count - rootDepth
                    if depth > 2 {
                        enumerator.skipDescendants()
                        continue
                    }
                    guard let vals = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                          vals.isRegularFile == true,
                          vals.isSymbolicLink != true else { continue }

                    let ext = url.pathExtension.lowercased()
                    var isMatch = directExts.contains(ext)

                    if !isMatch && ext == "zip" {
                        isMatch = zipContainsInstallerSync(path: url.path)
                    }

                    guard isMatch else { continue }
                    let path = url.path
                    guard !seenPaths.contains(path) else { continue }
                    seenPaths.insert(path)

                    var displayName = url.lastPathComponent
                    if sourceLabel == "Homebrew", displayName.count > 66 {
                        let prefix = String(displayName.prefix(64))
                        let rest = displayName.dropFirst(64)
                        if rest.hasPrefix("--"), prefix.allSatisfy({ $0.isHexDigit }) {
                            displayName = String(rest.dropFirst(2))
                        }
                    }

                    found.append(InstallerFileItem(
                        id: path,
                        name: displayName,
                        path: path,
                        sizeBytes: Int64(vals.fileSize ?? 0),
                        source: sourceLabel
                    ))
                }
            }

            return found.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private static func zipContainsInstallerSync(path: String) -> Bool {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
        proc.arguments = ["-1", path]
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            let data = outPipe.fileHandleForReading.readData(ofLength: 8192)
            if proc.isRunning { proc.terminate() }
            if let text = String(data: data, encoding: .utf8) {
                let lines = text.components(separatedBy: .newlines).prefix(50)
                for line in lines {
                    let lower = line.lowercased()
                    if lower.contains(".app/") || lower.hasSuffix(".app") ||
                       lower.hasSuffix(".pkg") || lower.hasSuffix(".dmg") || lower.hasSuffix(".xip") {
                        return true
                    }
                }
            }
        } catch {
            return false
        }
        return false
    }

    // MARK: - Project Artifacts (`mo purge` scanner)

    static func scanPurgeArtifacts(roots: [String]) async -> [PurgeArtifactItem] {
        await Task.detached(priority: .userInitiated) {
            scanPurgeArtifactsSync(roots: roots)
        }.value
    }

    private static func scanPurgeArtifactsSync(roots: [String]) -> [PurgeArtifactItem] {
            let targetNames: Set<String> = [
                "node_modules", "target", ".build", "dist", "build", ".next", ".nuxt",
                ".turbo", ".parcel-cache", ".svelte-kit", ".angular", "Pods",
                "DerivedData", "__pycache__", ".pytest_cache", ".mypy_cache", ".ruff_cache",
                "venv", ".venv", "out", ".gradle", ".dart_tool", "zig-cache", "zig-out"
            ]
            let projectIndicators: Set<String> = [
                "package.json", "Cargo.toml", "Package.swift", "pyproject.toml",
                "requirements.txt", "go.mod", "pom.xml", "build.gradle", "build.gradle.kts",
                "Podfile", "pubspec.yaml", "composer.json", "Gemfile", "CMakeLists.txt",
                "Makefile", ".git", "tsconfig.json", "next.config.js", "next.config.mjs",
                "next.config.ts", "vite.config.ts", "vite.config.js"
            ]
            let protectedWhitelist = Set(ConfigManager.loadCleanWhitelistPatterns().map { ConfigManager.expandTilde($0) })
            let fm = FileManager.default
            var candidates: [URL] = []
            var seen = Set<String>()

            for rootPath in roots {
                let expanded = ConfigManager.expandTilde(rootPath)
                guard fm.fileExists(atPath: expanded) else { continue }
                let rootURL = URL(fileURLWithPath: expanded)
                let rootDepth = rootURL.pathComponents.count

                guard let enumerator = fm.enumerator(
                    at: rootURL,
                    includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                    options: [.skipsPackageDescendants]
                ) else { continue }

                for case let url as URL in enumerator {
                    let depth = url.pathComponents.count - rootDepth
                    if depth > 5 {
                        enumerator.skipDescendants()
                        continue
                    }
                    guard let vals = try? url.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
                          vals.isDirectory == true,
                          vals.isSymbolicLink != true else { continue }

                    let name = url.lastPathComponent
                    if name == ".git" || name == "Library" {
                        enumerator.skipDescendants()
                        continue
                    }

                    if targetNames.contains(name) {
                        enumerator.skipDescendants()
                        let parent = url.deletingLastPathComponent()
                        let parentItems = (try? fm.contentsOfDirectory(atPath: parent.path)) ?? []
                        let isProject = parentItems.contains(where: { projectIndicators.contains($0) })
                        if isProject && !protectedWhitelist.contains(url.path) && !seen.contains(url.path) {
                            seen.insert(url.path)
                            candidates.append(url)
                        }
                    }
                }
            }

            // Compute directory sizes in true parallel via native FileManager (zero subprocess storm)
            let now = Date()
            let resultsLock = NSLock()
            var results: [PurgeArtifactItem] = []

            // Bound concurrent disk walks even when a workspace contains hundreds of projects.
            let workers = min(candidates.count, ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 2)
            DispatchQueue.concurrentPerform(iterations: workers) { worker in
                for idx in stride(from: worker, to: candidates.count, by: workers) {
                    let url = candidates[idx]
                    let bytes = fastDirectorySizeBytesSync(path: url.path)
                    guard bytes > 0 else { continue }

                    let parent = url.deletingLastPathComponent()
                    let modDate = (try? parent.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                        ?? (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
                    let ageDays = modDate.map { Int(now.timeIntervalSince($0) / 86400) }
                    let isRecent = (ageDays ?? 999) < 7

                    let item = PurgeArtifactItem(
                        id: url.path,
                        path: url.path,
                        artifactName: url.lastPathComponent,
                        projectName: parent.lastPathComponent,
                        sizeBytes: bytes,
                        ageDays: ageDays,
                        isRecent: isRecent
                    )
                    resultsLock.lock()
                    results.append(item)
                    resultsLock.unlock()
                }
            }

            return results.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    static func trashPaths(_ paths: [String]) async -> (removedCount: Int, freedBytes: Int64, failures: [String]) {
        await Task.detached(priority: .userInitiated) {
            let fm = FileManager.default
            var removed = 0
            var freed: Int64 = 0
            var failures: [String] = []

            for path in paths {
                let url = URL(fileURLWithPath: path)
                let size = quickItemSizeSync(path: path)
                do {
                    try fm.trashItem(at: url, resultingItemURL: nil)
                    removed += 1
                    freed += size
                } catch {
                    failures.append("\(url.lastPathComponent): \(error.localizedDescription)")
                }
            }
            return (removed, freed, failures)
        }.value
    }

    private static func quickItemSizeSync(path: String) -> Int64 {
        fastDirectorySizeBytesSync(path: path)
    }

    // MARK: - History

    static func fetchHistory(binaryPath: String) async throws -> MoleHistoryResponse {
        let res = try await ShellRunner.run(executable: binaryPath, arguments: ["history", "--json"])
        guard let data = res.stdout.data(using: .utf8) else {
            return MoleHistoryResponse(logs: nil, limit: 20, sessions: [], deletions: [])
        }
        return try JSONDecoder().decode(MoleHistoryResponse.self, from: data)
    }

    // MARK: - Touch ID

    static func fetchTouchIDStatus(binaryPath: String) async -> (enabled: Bool, message: String) {
        guard let res = try? await ShellRunner.run(executable: binaryPath, arguments: ["touchid", "status"]) else {
            return (false, "Unable to check Touch ID status")
        }
        let clean = ShellRunner.stripANSI(res.stdout).trimmingCharacters(in: .whitespacesAndNewlines)
        let enabled = clean.localizedCaseInsensitiveContains("configured") && !clean.localizedCaseInsensitiveContains("not configured")
        return (enabled, clean)
    }

    static func toggleTouchID(binaryPath: String, enable: Bool) async -> (success: Bool, output: String) {
        let granted = await ShellRunner.requestAdminSudoSession(
            reason: enable
                ? "Enter your Mac password to enable Touch ID for sudo commands."
                : "Enter your Mac password to disable Touch ID for sudo commands."
        )
        guard granted else {
            return (false, "Administrator authentication cancelled.")
        }
        let subcmd = enable ? "enable" : "disable"
        guard let res = try? await ShellRunner.run(executable: binaryPath, arguments: ["touchid", subcmd]) else {
            return (false, "Failed to invoke mo touchid \(subcmd)")
        }
        let out = ShellRunner.stripANSI(res.stdout + "\n" + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        return (res.exitCode == 0, out)
    }

    // MARK: - Auto-Install & Update Mole

    /// Automatically installs or updates Mole into ~/.local/bin (no sudo, no Homebrew, no Terminal needed).
    /// If Homebrew already manages Mole, uses Homebrew; otherwise runs the official tw93/mole installer.
    static func autoInstallMole(
        onLine: (@Sendable (String) -> Void)? = nil
    ) async -> (success: Bool, output: String) {
        let fm = FileManager.default
        let brewPath: String? = [
            "/opt/homebrew/bin/brew",
            "/usr/local/bin/brew"
        ].first { fm.isExecutableFile(atPath: $0) }

        // If Homebrew already has mole installed, upgrade it via Homebrew
        if let brew = brewPath,
           let existing = MoleLocator.findSystemMoleBinary(),
           existing.contains("/homebrew/") || existing.contains("/usr/local/bin/mo") {
            if let res = try? await ShellRunner.run(executable: brew, arguments: ["upgrade", "mole"], onLine: onLine) {
                let out = ShellRunner.stripANSI(res.stdout + "\n" + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
                if res.exitCode == 0 {
                    return (true, out.isEmpty ? "Mole is up to date." : out)
                }
            }
        }

        // Zero-friction automatic user-local install (~/.local/bin/mo + ~/.config/mole) — no sudo or Homebrew required
        let script = """
        set -euo pipefail
        mkdir -p "$HOME/.local/bin" "$HOME/.config/mole"
        TMP_INSTALLER="$(mktemp "${TMPDIR:-/tmp}/mole-install.XXXXXX.sh")"
        trap 'rm -f "$TMP_INSTALLER"' EXIT
        curl -fsSL --connect-timeout 15 --max-time 60 "https://raw.githubusercontent.com/tw93/mole/main/install.sh" -o "$TMP_INSTALLER"
        chmod +x "$TMP_INSTALLER"
        bash "$TMP_INSTALLER" --prefix "$HOME/.local/bin" --config "$HOME/.config/mole"
        """

        if let res = try? await ShellRunner.runBash(script: script, onLine: onLine) {
            let out = ShellRunner.stripANSI(res.stdout + "\n" + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
            if res.exitCode == 0 && MoleLocator.findMoleBinary() != nil {
                return (true, out.isEmpty ? "Mole installed automatically." : out)
            }
            return (false, out.isEmpty ? "Could not download the latest Mole release. Check your internet connection." : out)
        }
        return (false, "Automatic installation could not start.")
    }

    static func updateMole(
        binaryPath: String,
        installMethod: String,
        isBundled: Bool,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async -> (success: Bool, output: String) {
        if installMethod.localizedCaseInsensitiveContains("Homebrew") {
            let brewPath = FileManager.default.isExecutableFile(atPath: "/opt/homebrew/bin/brew")
                ? "/opt/homebrew/bin/brew"
                : "/usr/local/bin/brew"
            if FileManager.default.isExecutableFile(atPath: brewPath),
               let res = try? await ShellRunner.run(executable: brewPath, arguments: ["upgrade", "mole"], onLine: onLine) {
                let out = ShellRunner.stripANSI(res.stdout + "\n" + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
                return (res.exitCode == 0, out.isEmpty ? "Mole is already up to date." : out)
            }
        }

        // For Built-in or Auto-Installed engines, install/update via official user-local installer (zero sudo)
        if isBundled || binaryPath.contains("/.local/bin/") {
            return await autoInstallMole(onLine: onLine)
        }

        if let res = try? await ShellRunner.run(executable: binaryPath, arguments: ["update"], onLine: onLine) {
            let out = ShellRunner.stripANSI(res.stdout + "\n" + res.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
            return (res.exitCode == 0, out)
        }
        return (false, "Update failed.")
    }

    // MARK: - Size Parser Utility

    static func parseHumanSize(_ text: String) -> Int64 {
        let cleaned = text
            .replacingOccurrences(of: "+", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .uppercased()
        guard !cleaned.isEmpty, cleaned != "UNKNOWN", cleaned != "N/A", cleaned != "--" else { return 0 }

        let units: [(String, Double)] = [
            ("TB", 1_000_000_000_000),
            ("TIB", 1_099_511_627_776),
            ("GB", 1_000_000_000),
            ("GIB", 1_073_741_824),
            ("MB", 1_000_000),
            ("MIB", 1_048_576),
            ("KB", 1_000),
            ("KIB", 1_024),
            ("B", 1)
        ]

        for (suffix, mult) in units {
            if cleaned.hasSuffix(suffix) {
                let numPart = cleaned.dropLast(suffix.count).trimmingCharacters(in: .whitespaces)
                if let val = Double(numPart), val.isFinite, val >= 0, val * mult < Double(Int64.max) {
                    return Int64(val * mult)
                }
            }
        }
        return 0
    }
}
