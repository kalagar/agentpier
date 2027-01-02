import AppKit
import CoreGraphics

/// Talks to ZenTerm only through its `zen` CLI. Unlike cmux's socket, `zen`
/// works from any process, so the composer need not run inside a terminal.
enum ZenTerm {
    static var bundleIdentifier: String { "com.drucial.ZenTerm" }

    static var cliPath: String? {
        let candidates = ["/Applications/ZenTerm.app/Contents/MacOS/zen",
                          NSHomeDirectory() + "/Applications/ZenTerm.app/Contents/MacOS/zen",
                          "/usr/local/bin/zen", "/opt/homebrew/bin/zen"]
        return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
    }

    /// True when started from a ZenTerm pane.
    static var isInsideZenTerm: Bool {
        ProcessInfo.processInfo.environment["HC_TERMINAL_ID"] != nil
    }

    static var runningApp: NSRunningApplication? {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first
    }

    static func activate() {
        runningApp?.activate()
    }

    /// The screen showing ZenTerm's frontmost window (public CoreGraphics
    /// window bounds; no screen-recording permission is involved).
    @MainActor static func screenOfFrontWindow() -> NSScreen? {
        guard let pid = runningApp?.processIdentifier,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else { return nil }
        for info in list {
            guard (info[kCGWindowOwnerPID as String] as? pid_t) == pid,
                  (info[kCGWindowLayer as String] as? Int) == 0,
                  let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                  let bounds = CGRect(dictionaryRepresentation: boundsDict),
                  bounds.width > 200 else { continue }
            let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
            let center = CGPoint(x: bounds.midX, y: primaryHeight - bounds.midY)
            return NSScreen.screens.first { $0.frame.contains(center) }
        }
        return nil
    }

    struct WorkspaceResult { var reference: String }

    /// Opens a tab in the workspace holding `cwd` (or a new workspace there) and runs `command`.
    static func newSession(name: String, cwd: String, command: [String]) async throws -> WorkspaceResult {
        guard let cli = cliPath else { throw ProcessError.notFound("zen") }
        let output = try await ProcessRunner.run(cli,
            ["pane", "run", "--cwd", cwd, "--tab", "--focus", "--outlive-parent", "--name", name, "--"] + command,
            timeout: 15)
        guard output.status == 0 else {
            let message = [output.stderr, output.stdout]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty } ?? "zen exited with status \(output.status)."
            throw ProcessError.failed(message)
        }
        return WorkspaceResult(reference: output.stdout.trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
