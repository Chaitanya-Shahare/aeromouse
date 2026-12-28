import AeroMouseCore
import AppKit
import os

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
    private let latestRequest = OSAllocatedUnfairLock(initialState: 0)

    static var cliPath: String? {
        cliPaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    static var isRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty
    }

    /// Switches one screen's workspace and leaves the focus there. `screen` is a 1-based
    /// index into `NSScreen.screens`. `completion` gets an error message, or nil on
    /// success, on the main thread.
    func switchWorkspace(_ direction: Direction, onScreen screen: Int, cli: String, completion: @escaping (String?) -> Void) {
        let request = latestRequest.withLock { $0 += 1; return $0 }
        queue.async { [self] in
            var message: String?
            do {
                let before = try Self.layout(cli)
                guard let target = before.target(direction, onScreen: screen) else {
                    throw CLIError(errorDescription: "no workspace on this monitor")
                }
                let anchor = PointerAnchor()
                defer { anchor.release() }
                try Self.focus(target, cli)
                try keepFocus(on: target, onScreen: screen, from: before, request: request, cli)
            } catch {
                message = error.localizedDescription
            }
            DispatchQueue.main.async { completion(message) }
        }
    }

    /// When AeroSpace activates an app that has windows on two monitors, macOS can focus
    /// the app's last-used window instead and take the focus to the other monitor. Once the
    /// app is active, focusing the workspace again works.
    private func keepFocus(on target: String, onScreen screen: Int, from before: WorkspaceLayout, request: Int, _ cli: String) throws {
        var corrections = 0
        var deadline = Date(timeIntervalSinceNow: 0.5)
        while Date() < deadline, corrections < 3, latestRequest.withLock({ $0 }) == request {
            Thread.sleep(forTimeInterval: 0.03)
            guard let fix = try before.correction(now: Self.layout(cli), target: target, onScreen: screen) else { continue }
            for workspace in fix { try Self.focus(workspace, cli) }
            corrections += 1
            deadline = Date(timeIntervalSinceNow: 0.3)
        }
    }

    private static func layout(_ cli: String) throws -> WorkspaceLayout {
        WorkspaceLayout(listOutput: try run(cli, ["list-workspaces", "--monitor", "all", "--format", WorkspaceLayout.listFormat]))
    }

    private static func focus(_ workspace: String, _ cli: String) throws {
        _ = try run(cli, ["workspace", "--", workspace])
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
