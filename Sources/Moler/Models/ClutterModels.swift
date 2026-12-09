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
    let ageDays: Int?
    let isRecent: Bool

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
