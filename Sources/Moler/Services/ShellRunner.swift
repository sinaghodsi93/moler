import Foundation
import Darwin

struct CommandResult {
    let stdout: String
    let stderr: String
    let exitCode: Int32
}

private final class ProcessOutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var stdoutData = Data()
    private var stderrData = Data()
    private var lineBuffer = ""

    func appendStdout(_ chunk: Data, onLine: (@Sendable (String) -> Void)?) {
        var emitted: [String] = []
        lock.lock()
        stdoutData.append(chunk)
        if onLine != nil, let text = String(data: chunk, encoding: .utf8) {
            lineBuffer += text
            let parts = lineBuffer.components(separatedBy: .newlines)
            if parts.count > 1 {
                for line in parts.dropLast() {
                    let clean = ShellRunner.stripANSI(line).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !clean.isEmpty {
                        emitted.append(clean)
                    }
                }
                lineBuffer = parts.last ?? ""
            }
        }
        lock.unlock()
        if let onLine {
            for line in emitted { onLine(line) }
        }
    }

    func appendStderr(_ chunk: Data) {
        lock.lock()
        stderrData.append(chunk)
        lock.unlock()
    }

    func finish(remainingOut: Data, remainingErr: Data, onLine: (@Sendable (String) -> Void)?) -> (String, String) {
        var trailingLine: String?
        lock.lock()
        if !remainingOut.isEmpty {
            stdoutData.append(remainingOut)
            if onLine != nil, let text = String(data: remainingOut, encoding: .utf8) {
                lineBuffer += text
            }
        }
        if !remainingErr.isEmpty {
            stderrData.append(remainingErr)
        }
        if onLine != nil, !lineBuffer.isEmpty {
            let clean = ShellRunner.stripANSI(lineBuffer).trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                trailingLine = clean
            }
        }
        let finalOut = String(data: stdoutData, encoding: .utf8) ?? ""
        let finalErr = String(data: stderrData, encoding: .utf8) ?? ""
        lock.unlock()
        if let onLine, let trailingLine {
            onLine(trailingLine)
        }
        return (finalOut, finalErr)
    }
}

enum ShellRunner {
    private static let ansiRegex = try? NSRegularExpression(
        pattern: #"\x1B(?:[@-Z\\-_]|\[[0-?]*[ -/]*[@-~]|\][^\x07]*(?:\x07|\x1B\\))"#,
        options: []
    )

    static func stripANSI(_ input: String) -> String {
        guard let regex = ansiRegex else { return input }
        let range = NSRange(input.startIndex..<input.endIndex, in: input)
        let stripped = regex.stringByReplacingMatches(in: input, options: [], range: range, withTemplate: "")
        // Clean carriage-return spinner overwrites while keeping final segment on each line
        return stripped
            .components(separatedBy: "\n")
            .map { line -> String in
                if line.contains("\r") {
                    let parts = line.components(separatedBy: "\r").filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
                    return parts.last ?? ""
                }
                return line
            }
            .joined(separator: "\n")
    }

    /// Runs an executable directly without a shell and captures stdout/stderr separately.
    static func run(
        executable: String,
        arguments: [String] = [],
        environment: [String: String]? = nil,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: executable)
            process.arguments = arguments
            process.environment = environment ?? MoleLocator.standardEnvironment()

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            let stdinPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe
            process.standardInput = stdinPipe

            let outputBuffer = ProcessOutputBuffer()

            stdoutPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                outputBuffer.appendStdout(chunk, onLine: onLine)
            }

            stderrPipe.fileHandleForReading.readabilityHandler = { handle in
                let chunk = handle.availableData
                if chunk.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                outputBuffer.appendStderr(chunk)
            }

            process.terminationHandler = { proc in
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil

                let remainingOut = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
                let remainingErr = stderrPipe.fileHandleForReading.readDataToEndOfFile()
                let (finalOut, finalErr) = outputBuffer.finish(
                    remainingOut: remainingOut,
                    remainingErr: remainingErr,
                    onLine: onLine
                )

                continuation.resume(returning: CommandResult(
                    stdout: finalOut,
                    stderr: finalErr,
                    exitCode: proc.terminationStatus
                ))
            }

            do {
                try process.run()
                // Close stdin immediately so non-interactive commands never block on read
                try? stdinPipe.fileHandleForWriting.close()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    /// Runs a bash script string with optional positional arguments ($1, $2, ...) safely.
    static func runBash(
        script: String,
        args: [String] = [],
        environment: [String: String]? = nil,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CommandResult {
        var fullArgs = ["-c", script, "mole-gui"]
        fullArgs.append(contentsOf: args)
        return try await run(
            executable: "/bin/bash",
            arguments: fullArgs,
            environment: environment,
            onLine: onLine
        )
    }

    /// Runs an interactive Mole command attached to a pseudo-terminal (PTY) and automatically sends
    /// confirmation input when a matching prompt appears (used after the user confirms in the GUI).
    static func runInPTY(
        executable: String,
        arguments: [String],
        autoConfirmPatterns: [String] = [],
        environment: [String: String]? = nil,
        onLine: (@Sendable (String) -> Void)? = nil
    ) async throws -> CommandResult {
        try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                var masterFD: Int32 = -1
                var slaveFD: Int32 = -1
                var ws = winsize(ws_row: 36, ws_col: 120, ws_xpixel: 0, ws_ypixel: 0)
                guard openpty(&masterFD, &slaveFD, nil, nil, &ws) == 0 else {
                    continuation.resume(throwing: NSError(
                        domain: "MoleGUI.PTY",
                        code: Int(errno),
                        userInfo: [NSLocalizedDescriptionKey: "Failed to allocate PTY"]
                    ))
                    return
                }

                let masterHandle = FileHandle(fileDescriptor: masterFD, closeOnDealloc: true)
                let slaveHandle = FileHandle(fileDescriptor: slaveFD, closeOnDealloc: true)

                let process = Process()
                process.executableURL = URL(fileURLWithPath: executable)
                process.arguments = arguments
                process.environment = environment ?? MoleLocator.standardEnvironment()
                process.standardInput = slaveHandle
                process.standardOutput = slaveHandle
                process.standardError = slaveHandle

                do {
                    try process.run()
                } catch {
                    try? slaveHandle.close()
                    try? masterHandle.close()
                    continuation.resume(throwing: error)
                    return
                }

                // Close slave side in parent so EOF is detected when child exits
                try? slaveHandle.close()

                var accumulated = ""
                var lineBuffer = ""
                var confirmedPatterns = Set<String>()
                var readBuffer = [UInt8](repeating: 0, count: 4096)

                while true {
                    let bytesRead = Darwin.read(masterFD, &readBuffer, readBuffer.count)
                    if bytesRead <= 0 {
                        break
                    }
                    let chunkData = Data(readBuffer[0..<bytesRead])
                    guard let text = String(data: chunkData, encoding: .utf8) else { continue }
                    accumulated += text
                    let cleanedChunk = stripANSI(text)
                    lineBuffer += cleanedChunk

                    let recentTail = stripANSI(String(accumulated.suffix(600)))
                    for pattern in autoConfirmPatterns where !confirmedPatterns.contains(pattern) {
                        if recentTail.localizedCaseInsensitiveContains(pattern) {
                            confirmedPatterns.insert(pattern)
                            // Slight pause so Mole's drain_pending_input completes before receiving Enter
                            usleep(220_000)
                            let enter: [UInt8] = [0x0D]
                            _ = Darwin.write(masterFD, enter, 1)
                        }
                    }

                    if let onLine {
                        let parts = lineBuffer.components(separatedBy: .newlines)
                        if parts.count > 1 {
                            for line in parts.dropLast() {
                                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                                if !trimmed.isEmpty {
                                    onLine(trimmed)
                                }
                            }
                            lineBuffer = parts.last ?? ""
                        }
                    }
                }

                if let onLine, !lineBuffer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    onLine(lineBuffer.trimmingCharacters(in: .whitespacesAndNewlines))
                }

                process.waitUntilExit()
                try? masterHandle.close()

                let cleanFull = stripANSI(accumulated)
                continuation.resume(returning: CommandResult(
                    stdout: cleanFull,
                    stderr: "",
                    exitCode: process.terminationStatus
                ))
            }
        }
    }

    /// Requests admin privileges via macOS native dialog and primes the user's sudo timestamp.
    static func requestAdminSudoSession(reason: String) async -> Bool {
        // First check if sudo is already cached
        if let check = try? await run(executable: "/usr/bin/sudo", arguments: ["-n", "true"]),
           check.exitCode == 0 {
            return true
        }

        let escaped = reason
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = """
        set pw to text returned of (display dialog "\(escaped)" default answer "" with title "Moler Administrator Access" with icon caution with hidden answer)
        return pw
        """
        guard let result = try? await run(executable: "/usr/bin/osascript", arguments: ["-e", script]),
              result.exitCode == 0 else {
            return false
        }
        let password = result.stdout.trimmingCharacters(in: .newlines)
        guard !password.isEmpty else { return false }

        return await withCheckedContinuation { continuation in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
            proc.arguments = ["-S", "-p", "", "-v"]
            let inPipe = Pipe()
            let errPipe = Pipe()
            proc.standardInput = inPipe
            proc.standardOutput = Pipe()
            proc.standardError = errPipe

            proc.terminationHandler = { p in
                continuation.resume(returning: p.terminationStatus == 0)
            }
            do {
                try proc.run()
                if let data = (password + "\n").data(using: .utf8) {
                    inPipe.fileHandleForWriting.write(data)
                }
                try? inPipe.fileHandleForWriting.close()
            } catch {
                continuation.resume(returning: false)
            }
        }
    }
}
