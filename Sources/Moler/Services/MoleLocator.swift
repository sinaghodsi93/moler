import Foundation

struct MoleEnvironmentInfo: Equatable {
    let binaryPath: String
    let libexecPath: String
    let version: String
    let installMethod: String
    let isInstalled: Bool
}

enum MoleLocator {
    static let standardSearchPaths = [
        "/opt/homebrew/bin/mo",
        "/usr/local/bin/mo",
        "\(NSHomeDirectory())/.local/bin/mo",
        "/opt/homebrew/bin/mole",
        "/usr/local/bin/mole"
    ]

    static func findMoleBinary() -> String? {
        let fm = FileManager.default
        for path in standardSearchPaths {
            if fm.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    static func findLibexecPath(from binaryPath: String) -> String {
        let resolved = URL(fileURLWithPath: binaryPath).resolvingSymlinksInPath()
        // Homebrew Cellar layout: .../Cellar/mole/<ver>/bin/mo -> .../Cellar/mole/<ver>/libexec
        let cellarCandidate = resolved
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("libexec")
        if FileManager.default.fileExists(atPath: cellarCandidate.path) {
            return cellarCandidate.path
        }

        // Fallback Homebrew opt symlink
        let optCandidates = [
            "/opt/homebrew/opt/mole/libexec",
            "/usr/local/opt/mole/libexec",
            "\(NSHomeDirectory())/.config/mole"
        ]
        for path in optCandidates {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
        }
        return cellarCandidate.path
    }

    static func standardEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        let extraPaths = [
            "/opt/homebrew/bin",
            "/opt/homebrew/sbin",
            "/usr/local/bin",
            "/usr/local/sbin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin",
            "\(NSHomeDirectory())/.local/bin"
        ]
        let existing = env["PATH"] ?? ""
        let merged = (extraPaths + existing.split(separator: ":").map(String.init))
            .reduce(into: [String]()) { acc, item in
                if !item.isEmpty && !acc.contains(item) { acc.append(item) }
            }
            .joined(separator: ":")
        env["PATH"] = merged
        env["TERM"] = "xterm-256color"
        env["NO_COLOR"] = "1"
        env["CLICOLOR"] = "0"
        return env
    }
}
