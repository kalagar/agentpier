import AppKit

/// The terminal app that started us, if any. cmux and ZenTerm are both
/// supported; each is detected by the environment variable its panes set.
enum Terminal {
    case cmux, zenTerm

    static var current: Terminal? {
        if CMUX.isInsideCMUX { return .cmux }
        if ZenTerm.isInsideZenTerm { return .zenTerm }
        return nil
    }

    var newSessionNoun: String { self == .cmux ? "cmux workspace" : "ZenTerm tab" }

    static func activate() {
        switch current {
        case .cmux: CMUX.activate()
        case .zenTerm: ZenTerm.activate()
        case nil: break
        }
    }

    @MainActor static func screenOfFrontWindow() -> NSScreen? {
        switch current {
        case .cmux: return CMUX.screenOfFrontWindow()
        case .zenTerm: return ZenTerm.screenOfFrontWindow()
        case nil: return nil
        }
    }

    /// Closes the pane/tab this process runs in (the temporary helper tab).
    static func closeOwnPane() {
        switch current {
        case .cmux:
            if let id = ProcessInfo.processInfo.environment["CMUX_SURFACE_ID"], let cli = CMUX.cliPath {
                let p = Process(); p.executableURL = URL(fileURLWithPath: cli)
                p.arguments = ["close-surface", "--force", "--surface", id]; try? p.run()
            }
        case .zenTerm:
            if let cli = ZenTerm.cliPath {
                let p = Process(); p.executableURL = URL(fileURLWithPath: cli)
                p.arguments = ["pane", "close", "--force"]; try? p.run()
            }
        case nil: break
        }
    }
}
