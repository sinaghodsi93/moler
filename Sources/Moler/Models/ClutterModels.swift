import Foundation

struct InstallerFileItem: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let sizeBytes: Int64
    let source: String

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var fileExtension: String {
        URL(fileURLWithPath: path).pathExtension.uppercased()
    }
}

struct PurgeArtifactItem: Identifiable, Hashable {
    let id: String
    let path: String
    let artifactName: String
    let projectName: String
    let sizeBytes: Int64
    /// Days since the project root was last touched (newest of the root folder,
    /// its direct source files, and git HEAD/index). Build artifact folders are ignored.
    let ageDays: Int?

    /// A project is "active" when it was touched within `protectDays`.
    /// Unknown age counts as active so we never pre-select something we could not date.
    func isActive(protectDays: Int) -> Bool {
        guard let ageDays else { return true }
        return ageDays < protectDays
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: sizeBytes, countStyle: .file)
    }

    var tildePath: String {
        let home = NSHomeDirectory()
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
