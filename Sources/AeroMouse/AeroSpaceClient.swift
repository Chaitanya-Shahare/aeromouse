import AeroMouseCore
import AppKit

/// Runs the `aerospace` CLI off the main thread, one switch at a time.
final class AeroSpaceClient {
    static let bundleID = "bobko.aerospace"

    /// GUI apps don't inherit the shell's PATH.
    private static let cliPaths = [
        "/opt/homebrew/bin/aerospace",
        "/usr/local/bin/aerospace",
        "/run/current-system/sw/bin/aerospace",
    ]

    private let queue = DispatchQueue(label: "aerospace-cli", qos: .userInteractive)

    static var cliPath: String? {
        cliPaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    /// Switches the monitor under the pointer. Plain `workspace next` would act on
    /// the focused monitor, which can be the other one until you click.
    /// `completion` gets an error message, or nil on success, on the main thread.
    func switchWorkspace(_ direction: Direction, cli: String, completion: @escaping (String?) -> Void) {
        queue.async {
            let error: String?
            do {
                let list = try Self.run(cli, ["list-workspaces", "--monitor", "mouse", "--format", WorkspaceRing.listFormat])
                if let ring = WorkspaceRing(listOutput: list) {
                    _ = try Self.run(cli, ["workspace", "--", ring.target(direction)])
                    error = nil
                } else {
                    error = "no visible workspace under the pointer"
                }
            } catch let failure {
                error = failure.localizedDescription
            }
            DispatchQueue.main.async { completion(error) }
        }
    }

    private struct CLIError: LocalizedError {
        let errorDescription: String?
    }

    private static func run(_ cli: String, _ arguments: [String]) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: cli)
        process.arguments = arguments
        process.standardInput = FileHandle.nullDevice
        let output = Pipe(), errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        try process.run()

        // Don't let a hung CLI hold up later presses.
        let timeout = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 2, execute: timeout)
        defer { timeout.cancel() }

        let outputData = output.fileHandleForReading.readDataToEndOfFile()
        let errorData = errors.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        if process.terminationReason == .uncaughtSignal {
            throw CLIError(errorDescription: "aerospace did not answer")
        }
        guard process.terminationStatus == 0 else {
            let message = String(decoding: errorData, as: UTF8.self).split(separator: "\n").first.map(String.init)
            throw CLIError(errorDescription: message ?? "aerospace exited with \(process.terminationStatus)")
        }
        return String(decoding: outputData, as: UTF8.self)
    }
}
