import XCTest
@testable import Moler

final class ReliabilityTests: XCTestCase {
    func testExternalScopeNeverIncludesSystemCaches() {
        let scope = CleanupScope(includeSystem: true, externalVolume: "/Volumes/Studio")
        XCTAssertFalse(scope.includeSystem)
        XCTAssertEqual(scope.label, "/Volumes/Studio")
        XCTAssertTrue(CleanupScope(includeSystem: true, externalVolume: nil).includeSystem)
    }

    func testPreviewRejectsFailedStaleMissingAndMalformedReports() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let ok = CommandResult(stdout: "", stderr: "", exitCode: 0)
        let failure = CommandResult(stdout: "", stderr: "", exitCode: 1)
        XCTAssertThrowsError(try MoleService.validatedPreview(result: ok, file: file, previous: nil))
        try "bad".write(to: file, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try MoleService.validatedPreview(result: ok, file: file, previous: nil))
        let contents = """
        # Mole Cleanup Preview - sample
        === Caches ===
        /cache  # 2 MB, 3 items
        /cache/subfolder  # 1 MB, 1 items, counted under /cache
        """
        try contents.write(to: file, atomically: true, encoding: .utf8)
        let date = try XCTUnwrap(file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        XCTAssertThrowsError(try MoleService.validatedPreview(result: failure, file: file, previous: nil))
        XCTAssertThrowsError(try MoleService.validatedPreview(result: ok, file: file, previous: date))
        let report = try MoleService.validatedPreview(result: ok, file: file, previous: nil)
        XCTAssertEqual(report.totalBytes, 2_000_000)
        XCTAssertEqual(report.totalItems, 3)
    }

    func testRepeatedPreviewReadsReplacementDespiteCachedURLMetadata() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        let result = CommandResult(stdout: "", stderr: "", exitCode: 0)
        try "# Mole Cleanup Preview - old".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1000)], ofItemAtPath: file.path)
        let previous = try XCTUnwrap(file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate)
        try "# Mole Cleanup Preview - new\n=== Logs ===\n/log  # 4 MB, 2 items"
            .write(to: file, atomically: true, encoding: .utf8)

        let preview = try MoleService.validatedPreview(result: result, file: file, previous: previous)
        XCTAssertEqual(preview.totalItems, 2)
        XCTAssertEqual(preview.totalBytes, 4_000_000)
        let current = try XCTUnwrap(FileManager.default.attributesOfItem(atPath: file.path)[.modificationDate] as? Date)
        XCTAssertThrowsError(try MoleService.validatedPreview(result: result, file: file, previous: current))
    }

    @MainActor func testBasicScanScopeAndChangingAccess() {
        let state = AppState()
        state.hasFullDiskAccess = false
        XCTAssertTrue(state.basicScan)
        state.expandedScan = true
        XCTAssertFalse(state.basicScan)
        state.cleanIncludeSystem = true
        state.smartScanCompletedAt = Date()
        state.expandedScan = false
        XCTAssertFalse(state.cleanIncludeSystem)
        XCTAssertNil(state.smartScanCompletedAt)
        XCTAssertTrue(CleanupScope(includeSystem: false, externalVolume: nil, basic: true).basic)
        XCTAssertFalse(CleanupScope(includeSystem: false, externalVolume: "/Volumes/Test", basic: true).basic)
        XCTAssertFalse(CleanupScope(includeSystem: true, externalVolume: nil, basic: true).basic)
        for path in ["Desktop", "Documents", "Downloads", "Library/Containers", "Library/CloudStorage", "Projects/../Documents", "ProjectsBackup"] {
            XCTAssertFalse(ConfigManager.isBasicProjectRoot(NSHomeDirectory() + "/" + path))
        }
    }

    func testTelemetryFragmentsAndRestart() {
        let old = StatusLineDecoder()
        XCTAssertTrue(old.consume(Data("{\"health_score\":".utf8)).isEmpty)
        let new = StatusLineDecoder()
        let snapshots = new.consume(Data("bad\n{\"health_score\":94}\n{\"health_score\":89}\n".utf8))
        XCTAssertEqual(snapshots.compactMap(\.healthScore), [94, 89])
        XCTAssertEqual(old.consume(Data("7}\n".utf8)).first?.healthScore, 7)
    }

    func testMalformedSizes() {
        for input in ["NaN GB", "inf MB", "-20 KB", "1e99 TB"] {
            XCTAssertEqual(MoleService.parseHumanSize(input), 0)
        }
        XCTAssertEqual(MoleService.parseHumanSize("1.5 MiB"), 1_572_864)
    }

    @MainActor func testFailedNavigationPreservesPreviousMap() async {
        let state = AppState()
        state.envInfo = MoleEnvironmentInfo(binaryPath: "/usr/bin/false", libexecPath: "", version: "test", installMethod: "", isInstalled: true, isBundled: false)
        state.analyzePathStack = [nil]
        state.analyzeCurrentPath = "/example"
        await state.analyzeNavigateBack()
        XCTAssertNotNil(state.analyzeError)
        XCTAssertEqual(state.analyzeCurrentPath, "/example")
        XCTAssertEqual(state.analyzePathStack.count, 1)
        state.isCleanRunning = true
        XCTAssertFalse(state.canStartSmartScan)
        await state.runSmartScan()
        XCTAssertNil(state.smartScanCompletedAt)
    }

    func testConcurrentPipeDrainAndFinalBytes() async throws {
        let result = try await ShellRunner.runBash(script: """
            for ((i=0;i<4096;i++)); do
                printf 'Moler • check complete\\n'
                printf 'Moler • diagnostic text\\n' >&2
            done
            printf 'final output 🧹'
            printf 'final error' >&2
            exit 7
            """)
        XCTAssertEqual(result.exitCode, 7)
        XCTAssertEqual(result.stdout, String(repeating: "Moler • check complete\n", count: 4096) + "final output 🧹")
        XCTAssertEqual(result.stderr, String(repeating: "Moler • diagnostic text\n", count: 4096) + "final error")
    }

    func testRapidCommandExitsAndClosedPipes() async throws {
        for _ in 0..<20 {
            let result = try await ShellRunner.run(executable: "/usr/bin/true")
            XCTAssertEqual(result.exitCode, 0)
        }
        let result = try await ShellRunner.runBash(script: "exec 1>&- 2>&-; sleep 0.05; exit 13")
        XCTAssertEqual(result.exitCode, 13)
        do {
            _ = try await ShellRunner.run(executable: "/nonexistent-moler-test-command")
            XCTFail("Expected the launch to fail")
        } catch {
            XCTAssertFalse(error.localizedDescription.isEmpty)
        }
    }
}
