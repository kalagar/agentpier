/// Whether a turn runs, and how many ran to their end.
struct TurnState {
    var busy = false {
        didSet {
            if busy && !oldValue { stopped = false }
            if !busy && oldValue && !stopped { finished += 1 }
        }
    }
    /// The user pressed Stop in the current or last turn, or it failed, or its process died.
    var stopped = false
    private(set) var finished = 0
}

/// What a session tab shows. Derived when drawn, so a hidden window misses nothing.
enum TabState: String {
    case working = "Working", needsYou = "Needs you", finished = "Finished", idle = "Idle", stopped = "Stopped"

    /// Worth showing on the project in the sidebar, most urgent first.
    static let urgent: [TabState] = [.needsYou, .finished, .working]

    var symbol: String {
        switch self {
        case .working: "▶"
        case .needsYou: "!"
        case .finished: "✓"
        case .idle: "○"
        case .stopped: "■"
        }
    }

    /// `front`: the selected tab of the selected project. `seen`: turns that
    /// had finished when the user last left the tab.
    init(turn: TurnState, asking: Bool, ended: Bool, front: Bool, seen: Int) {
        self = if ended { .stopped }
            else if asking { .needsYou }
            else if turn.busy { .working }
            else if turn.stopped { .stopped }
            else if !front && turn.finished > seen { .finished }
            else { .idle }
    }
}
