import Foundation

struct AnalyzeResponse: Codable, Equatable {
    let scanStatus: String?
    let path: String?
    let overview: Bool?
    let entries: [AnalyzeEntry]?
    let largeFiles: [AnalyzeLargeFile]?
    let totalSize: Int64?
    let totalFiles: Int64?

    enum CodingKeys: String, CodingKey {
        case path, overview, entries
        case scanStatus = "scan_status"
        case largeFiles = "large_files"
        case totalSize = "total_size"
        case totalFiles = "total_files"
    }
}

struct AnalyzeEntry: Codable, Equatable, Identifiable {
    let scanStatus: String?
    let name: String
    let path: String
    let size: Int64
    let isDir: Bool
    let lastAccess: String?

    var id: String { path }

    enum CodingKeys: String, CodingKey {
        case name, path, size
        case scanStatus = "scan_status"
        case isDir = "is_dir"
        case lastAccess = "last_access"
    }
}

struct AnalyzeLargeFile: Codable, Equatable, Identifiable {
    let name: String
    let path: String
    let size: Int64

    var id: String { path }
}
