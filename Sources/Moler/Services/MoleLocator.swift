import Foundation

struct MoleEnvironmentInfo: Equatable {
    let binaryPath: String
    let libexecPath: String
    let version: String
    let installMethod: String
    let isInstalled: Bool
    let isBundled: Bool
}

enum MoleLocator {
    static let userLocalBinDir = "\(NSHomeDirectory())/.local/bin"
    static let userLocalMoleBinary = "\(NSHomeDirectory())/.local/bin/mo"

    static let systemSearchPaths = [
        "/opt/homebrew/bin/mo",
        "/usr/local/bin/mo",
        "\(NSHomeDirectory())/.local/bin/mo",
        "/opt/homebrew/bin/mole",
        "/usr/local/bin/mole",
        "\(NSHomeDirectory())/.local/bin/mole"
    ]

    static func bundledMoleDirectory() -> String? {
        guard let resURL = Bundle.main.resourceURL else { return nil }
        let dir = resURL.appendingPathComponent("mole").path
        return FileManager.default.fileExists(atPath: dir) ? dir : nil
    }

    static func bundledMoleBinary() -> String? {
        guard let dir = bundledMoleDirectory() else { return nil }
        let bin = (dir as NSString).appendingPathComponent("mole")
        return FileManager.default.isExecutableFile(atPath: bin) ? bin : nil
    }

    static func isBundledBinary(_ path: String) -> Bool {
        guard let bundled = bundledMoleBinary() else { return false }
        return URL(fileURLWithPath: path).standardizedFileURL.path == URL(fileURLWithPath: bundled).standardizedFileURL.path
    }

    static func findSystemMoleBinary() -> String? {
        let fm = FileManager.default
        for path in systemSearchPaths {
            if fm.isExecutableFile(atPath: path) {
                return path
            }
        }
        return nil
    }

    static func findMoleBinary() -> String? {
        if let system = findSystemMoleBinary() {
            return system
        }
        return bundledMoleBinary()
    }

    static func findLibexecPath(from binaryPath: String) -> String {
        let fm = FileManager.default
        let resolved = URL(fileURLWithPath: binaryPath).resolvingSymlinksInPath()

        // 1. Self-contained layout (e.g., Moler.app/Contents/Resources/mole/mole with sibling lib/)
        let siblingDir = resolved.deletingLastPathComponent()
        if fm.fileExists(atPath: siblingDir.appendingPathComponent("lib/core/common.sh").path) {
            return siblingDir.path
        }

        // 2. Homebrew Cellar layout: .../Cellar/mole/<ver>/bin/mo -> .../Cellar/mole/<ver>/libexec
        let cellarCandidate = siblingDir
            .deletingLastPathComponent()
            .appendingPathComponent("libexec")
        if fm.fileExists(atPath: cellarCandidate.appendingPathComponent("lib/core/common.sh").path) {
            return cellarCandidate.path
        }

        // 3. Manual / user-local install layout (~/.config/mole) or Homebrew opt symlink
        let fallbackCandidates = [
            "\(NSHomeDirectory())/.config/mole",
            "/opt/homebrew/opt/mole/libexec",
            "/usr/local/opt/mole/libexec"
        ]
        for path in fallbackCandidates {
            if fm.fileExists(atPath: "\(path)/lib/core/common.sh") {
                return path
            }
        }

        // 4. Built-in bundled engine directory as final safety net
        if let bundledDir = bundledMoleDirectory() {
            return bundledDir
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
