import AppKit

// `AgentPier --cli`: text composer in the current terminal; no window, no app.
if CommandLine.arguments.contains("--cli") {
    Task { @MainActor in await TerminalComposer.run(Array(CommandLine.arguments.dropFirst())) }
    dispatchMain()
}

if CommandLine.arguments.contains("--self-check") {
    SessionHistory.selfCheck()
    exit(0)
}

// Single instance: a second click while the composer is open just focuses it.
let bundleID = Bundle.main.bundleIdentifier ?? "net.kalagar.agentpier"
let me = ProcessInfo.processInfo.processIdentifier
if let existing = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    .first(where: { $0.processIdentifier != me })
{
    existing.activate()
    exit(0)
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
