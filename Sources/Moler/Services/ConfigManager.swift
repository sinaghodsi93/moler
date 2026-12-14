import Foundation

enum ConfigManager {
    static let configDir = "\(NSHomeDirectory())/.config/mole"
    static let cleanWhitelistPath = "\(configDir)/whitelist"
    static let optimizeWhitelistPath = "\(configDir)/whitelist_optimize"
    static let purgePathsFile = "\(configDir)/purge_paths"
    static let cleanPreviewListPath = "\(configDir)/clean-list.txt"

    static let defaultPurgePaths: [String] = [
        "\(NSHomeDirectory())/www",
        "\(NSHomeDirectory())/dev",
        "\(NSHomeDirectory())/Projects",
        "\(NSHomeDirectory())/GitHub",
        "\(NSHomeDirectory())/Code",
        "\(NSHomeDirectory())/Workspace",
        "\(NSHomeDirectory())/Repos",
        "\(NSHomeDirectory())/Development",
        "\(NSHomeDirectory())/Developer",
        "\(NSHomeDirectory())/Library/CloudStorage",
        "\(NSHomeDirectory())/.codex/worktrees",
        "\(NSHomeDirectory())/.claude/worktrees",
        "\(NSHomeDirectory())/.t3/worktrees"
    ]

    static func ensureConfigDir() {
        try? FileManager.default.createDirectory(atPath: configDir, withIntermediateDirectories: true)
    }

    static func expandTilde(_ path: String) -> String {
        if path.hasPrefix("~/") {
            return NSHomeDirectory() + String(path.dropFirst(1))
        }
        if path == "~" {
            return NSHomeDirectory()
        }
        return path.replacingOccurrences(of: "$HOME", with: NSHomeDirectory())
    }

    static func compactTilde(_ path: String) -> String {
        let home = NSHomeDirectory()
        if path.hasPrefix(home + "/") {
            return "~" + String(path.dropFirst(home.count))
        }
        return path
    }

    // MARK: - Optimize Whitelist

    static func loadOptimizeSkippedIDs() -> Set<String> {
        guard let content = try? String(contentsOfFile: optimizeWhitelistPath, encoding: .utf8) else {
            return []
        }
        let lines = content
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        return Set(lines)
    }

    static func saveOptimizeSkippedIDs(_ ids: Set<String>) throws {
        ensureConfigDir()
        var lines = [
            "# Mole Optimization Whitelist - These checks will be skipped during optimization",
            ""
        ]
        lines.append(contentsOf: ids.sorted())
        let body = lines.joined(separator: "\n") + "\n"
        try body.write(toFile: optimizeWhitelistPath, atomically: true, encoding: .utf8)
    }

    // MARK: - Clean Whitelist

    static func loadCleanWhitelistPatterns() -> [String] {
        guard let content = try? String(contentsOfFile: cleanWhitelistPath, encoding: .utf8) else {
            return []
        }
        return content
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
    }

    static func saveCleanWhitelistPatterns(_ patterns: [String]) throws {
        ensureConfigDir()
        var seen = Set<String>()
        var unique: [String] = []
        for raw in patterns {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let normalized = expandTilde(trimmed)
            if !seen.contains(normalized) {
                seen.insert(normalized)
                unique.append(compactTilde(trimmed))
            }
        }

        var lines = [
            "# Mole Whitelist - Protected paths won't be deleted",
            "# mole-whitelist-format: 2",
            "# Saved selections replace optional defaults; built-in safety protections still apply.",
            "# Add one pattern per line to keep items safe.",
            ""
        ]
        lines.append(contentsOf: unique)
        let body = lines.joined(separator: "\n") + "\n"
        try body.write(toFile: cleanWhitelistPath, atomically: true, encoding: .utf8)
    }

    static func addCleanWhitelistPath(_ path: String) throws {
        var existing = loadCleanWhitelistPatterns()
        let compacted = compactTilde(path)
        let expandedNew = expandTilde(compacted)
        if !existing.contains(where: { expandTilde($0) == expandedNew }) {
            existing.append(compacted)
            try saveCleanWhitelistPatterns(existing)
        }
    }

    static func loadWhitelistCatalog(libexecPath: String) async -> [WhitelistEntryItem] {
        let savedPatterns = loadCleanWhitelistPatterns()
        let savedExpanded = Set(savedPatterns.map { expandTilde($0) })

        var predefined: [(String, String, String)] = []
        let script = """
        set -e
        source "$1/lib/manage/whitelist.sh" >/dev/null 2>&1 || true
        if declare -F get_all_cache_items >/dev/null 2>&1; then
            get_all_cache_items
        fi
        """
        if let res = try? await ShellRunner.runBash(script: script, args: [libexecPath]), res.exitCode == 0 {
            for line in res.stdout.components(separatedBy: .newlines) {
                let parts = line.components(separatedBy: "|")
                if parts.count >= 3 {
                    let name = parts[0].trimmingCharacters(in: .whitespaces)
                    let pattern = compactTilde(expandTilde(parts[1].trimmingCharacters(in: .whitespaces)))
                    let cat = parts[2].trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty && !pattern.isEmpty {
                        predefined.append((name, pattern, cat))
                    }
                }
            }
        }

        var items: [WhitelistEntryItem] = []
        var predefinedExpanded = Set<String>()

        for (name, pattern, cat) in predefined {
            let expanded = expandTilde(pattern)
            predefinedExpanded.insert(expanded)
            items.append(WhitelistEntryItem(
                id: pattern,
                displayName: name,
                pattern: pattern,
                category: cat,
                isProtected: savedExpanded.contains(expanded),
                isCustom: false
            ))
        }

        // Include any user-added custom patterns not in the predefined list
        for pattern in savedPatterns {
            let expanded = expandTilde(pattern)
            if !predefinedExpanded.contains(expanded) {
                let name = URL(fileURLWithPath: expanded).lastPathComponent
                items.append(WhitelistEntryItem(
                    id: pattern,
                    displayName: name.isEmpty ? pattern : name,
                    pattern: compactTilde(pattern),
                    category: "custom",
                    isProtected: true,
                    isCustom: true
                ))
            }
        }

        return items
    }

    // MARK: - Purge Paths

    static func isBasicProjectRoot(_ path: String) -> Bool {
        let url = URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
        let localRoots = defaultPurgePaths.filter { !$0.hasSuffix("/Library/CloudStorage") }
        guard localRoots.contains(where: { url.path == $0 || url.path.hasPrefix($0 + "/") }) else { return false }
        return url.resolvingSymlinksInPath().path == url.path
    }

    static func loadPurgePaths() -> [String] {
        if let content = try? String(contentsOfFile: purgePathsFile, encoding: .utf8) {
            let paths = content
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty && !$0.hasPrefix("#") }
                .map { expandTilde($0) }
            if !paths.isEmpty {
                return Array(NSOrderedSet(array: paths)) as? [String] ?? paths
            }
        }
        return defaultPurgePaths.filter { FileManager.default.fileExists(atPath: $0) }
    }

    static func savePurgePaths(_ paths: [String]) throws {
        ensureConfigDir()
        var lines = [
            "# Mole Purge Paths - Directories to scan for project artifacts",
            "# Add one path per line (supports ~ for home directory)",
            "# Delete all paths to use defaults",
            ""
        ]
        var seen = Set<String>()
        for path in paths {
            let expanded = expandTilde(path.trimmingCharacters(in: .whitespacesAndNewlines))
            guard !expanded.isEmpty, !seen.contains(expanded) else { continue }
            seen.insert(expanded)
            lines.append(compactTilde(expanded))
        }
        let body = lines.joined(separator: "\n") + "\n"
        try body.write(toFile: purgePathsFile, atomically: true, encoding: .utf8)
    }
}
