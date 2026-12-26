import Darwin
import Foundation

/// An agent process that a chat started. Holds no prompt text.
struct AgentRecord: Codable, Equatable {
    var pid: pid_t
    /// Start times tell a process from a later one with the same number.
    var started: UInt64
    var owner: pid_t
    var ownerStarted: UInt64
    var tab: UUID
}

/// The running agents, one file each, so that the next start can end those a
/// crash left behind. Two copies of the app can share the folder.
enum AgentRecords {
    /// Changed only by the self-check.
    nonisolated(unsafe) static var folder = StateFile.folder.appendingPathComponent("agents")

    /// Starts the process and keeps its record until it ends.
    @MainActor
    static func run(_ process: Process, tab: UUID) throws {
        process.terminationHandler = { ended in
            let pid = ended.processIdentifier
            // On the main queue, so never before the record is written.
            DispatchQueue.main.async { remove(pid, owner: getpid(), in: folder) }
        }
        try process.run()
        if let record = record(of: process.processIdentifier, tab: tab) { save(record, in: folder) }
    }

    /// Nil when the process is gone already.
    static func record(of pid: pid_t, tab: UUID) -> AgentRecord? {
        guard case .running(let started, _) = look(pid), case .running(let ownerStarted, _) = look(getpid()) else { return nil }
        return AgentRecord(pid: pid, started: started, owner: getpid(), ownerStarted: ownerStarted, tab: tab)
    }

    static func save(_ record: AgentRecord, in folder: URL) {
        StateFile("\(record.pid).json", in: folder).save(record)
    }

    private static func load(_ name: String, in folder: URL) -> AgentRecord? {
        try? StateFile(name, in: folder).load()
    }

    /// Leaves the file alone if another copy of the app has replaced it.
    private static func remove(_ pid: pid_t, owner: pid_t, in folder: URL) {
        guard load("\(pid).json", in: folder)?.owner == owner else { return }
        try? FileManager.default.removeItem(at: folder.appendingPathComponent("\(pid).json"))
    }

    // MARK: Leftovers

    /// Ends the agents whose AgentPier is gone, with all their child processes.
    /// Blocks until they are gone. Returns the tabs of those it could not end.
    static func endLeftovers(in folder: URL = folder, grace: TimeInterval = 5, force: TimeInterval = 1,
                             signal: (pid_t, Int32) -> Void = { _ = kill($0, $1) }) -> Set<UUID> {
        var agents: [AgentRecord] = []
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] {
            guard let record = load(name, in: folder), record.pid > 1 else { continue }
            if isGone(record.pid, record.started) {
                remove(record.pid, owner: record.owner, in: folder)
            } else if isRunning(record), isGone(record.owner, record.ownerStarted) {
                agents.append(record)
            }
        }
        guard !agents.isEmpty else { return [] }

        var left = Dictionary(agents.map { ($0.pid, $0) }) { first, _ in first }
        func send(_ number: Int32) {
            // Parents first, so that an agent does not react to its command ending.
            for process in left.values.sorted(by: { $0.started < $1.started }) where isRunning(process) {
                signal(process.pid, number)
            }
        }
        /// Follows the trees, because an agent may start more while it ends.
        func wait(_ seconds: TimeInterval) {
            let end = Date().addingTimeInterval(seconds)
            while true {
                addChildren(to: &left)
                left = left.filter { !isGone($0.key, $0.value.started) }
                if left.isEmpty || Date() >= end { return }
                usleep(50_000)
            }
        }
        addChildren(to: &left)
        send(SIGTERM)
        wait(grace)
        send(SIGKILL)
        wait(force)

        for agent in agents where left[agent.pid] == nil { remove(agent.pid, owner: agent.owner, in: folder) }
        // Children too: their agent may be gone by the next start.
        left.values.forEach { save($0, in: folder) }
        return Set(left.values.map(\.tab))
    }

    /// Commands run in their own process groups, so this follows parent numbers.
    private static func addChildren(to tree: inout [pid_t: AgentRecord]) {
        var pids = [pid_t](repeating: 0, count: Int(proc_listallpids(nil, 0)) + 100)
        let count = proc_listallpids(&pids, Int32(pids.count * MemoryLayout<pid_t>.size))
        var children: [pid_t: [(pid: pid_t, started: UInt64)]] = [:]
        // Never this app, even if a leftover agent started it.
        for pid in pids.prefix(Int(max(count, 0))) where pid > 1 && pid != getpid() {
            if case .running(let started, let parent) = look(pid) { children[parent, default: []].append((pid, started)) }
        }
        var parents = tree.values.filter(isRunning)
        while let parent = parents.popLast() {
            for child in children[parent.pid] ?? [] where child.started >= parent.started && tree[child.pid]?.started != child.started {
                var record = parent
                (record.pid, record.started) = child
                tree[child.pid] = record
                parents.append(record)
            }
        }
    }

    // MARK: Processes

    private enum Found { case running(started: UInt64, parent: pid_t), gone, unknown }

    private static func look(_ pid: pid_t) -> Found {
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        errno = 0
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            // EPERM: another user's process, so neither this app nor its agent.
            return errno == ESRCH || errno == EPERM ? .gone : .unknown
        }
        if info.pbi_status == UInt32(SZOMB) { return .gone }
        return .running(started: info.pbi_start_tvsec * 1_000_000 + info.pbi_start_tvusec, parent: pid_t(info.pbi_ppid))
    }

    /// Neither this nor `isGone` is true when macOS does not tell.
    private static func isRunning(_ record: AgentRecord) -> Bool {
        if case .running(let started, _) = look(record.pid) { return started == record.started }
        return false
    }

    static func isGone(_ pid: pid_t, _ started: UInt64) -> Bool {
        switch look(pid) {
        case .gone: true
        case .running(let now, _): now != started
        case .unknown: false
        }
    }
}
