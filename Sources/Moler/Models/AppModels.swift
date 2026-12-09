import Foundation

struct InstalledAppItem: Codable, Identifiable, Hashable {
    let name: String
    let bundleId: String
    let source: String
    let uninstallName: String
    let path: String
    let size: String
    var computedBytes: Int64?

    var id: String { path }

    enum CodingKeys: String, CodingKey {
        case name, source, path, size
        case bundleId = "bundle_id"
        case uninstallName = "uninstall_name"
    }

    var isHomebrew: Bool {
        source.lowercased() == "homebrew"
    }

    var displaySize: String {
        if let bytes = computedBytes, bytes > 0 {
            return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        }
        if size == "--" || size.isEmpty {
            return "—"
        }
        return size
    }
}

enum UninstallDataMode: String, CaseIterable, Identifiable {
    case appOwn = "App Data (Default)"
    case keepPersonal = "Keep Personal Data"
    case removeAll = "Remove All Data"

    var id: String { rawValue }

    var cliFlag: String? {
        switch self {
        case .appOwn: return nil
        case .keepPersonal: return "--keep-data"
        case .removeAll: return "--with-data"
        }
    }

    var explanation: String {
        switch self {
        case .appOwn: return "Removes app bundle, caches & identifier data while keeping sensitive personal files."
        case .keepPersonal: return "Removes the app bundle only and preserves your settings & data."
        case .removeAll: return "Removes the app bundle plus all associated settings and personal data."
        }
    }
}

struct UninstallPreviewInfo: Equatable {
    let appPath: String
    let relatedPaths: [String]
    let totalSizeText: String
    let rawOutput: String
}

struct SlimAppCandidate: Identifiable, Hashable {
    let id: String
    let name: String
    let path: String
    let intelBytes: Int64
    let isRunning: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: intelBytes, countStyle: .file)
    }
}
