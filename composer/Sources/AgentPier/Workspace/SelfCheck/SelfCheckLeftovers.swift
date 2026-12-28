import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// With real processes, in a temporary folder.
    static func checkLeftovers() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        func files() -> [String] {
            (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?.sorted() ?? []
        }
        /// A shell with a child in its own process group, as the agents run commands.
        func start(tab: UUID) -> (process: Process, record: AgentRecord, child: AgentRecord) {
            let process = Process()
            let output = Pipe()
            process.executableURL = URL(fileURLWithPath: "/bin/bash")
            process.arguments = ["-c", "set -m; sleep 60 >/dev/null & echo $!; wait"]
            process.standardOutput = output
            try! process.run()
            let child = pid_t(
                String(decoding: output.fileHandleForReading.availableData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines))!
            return (
                process, AgentRecords.record(of: process.processIdentifier, tab: tab)!,
                AgentRecords.record(of: child, tab: tab)!
            )
        }
        func runs(_ record: AgentRecord) -> Bool {
            !AgentRecords.isGone(record.pid, record.started)
        }

        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        let tab = UUID()
        let agent = start(tab: tab)
        precondition(getpgid(agent.child.pid) != getpgid(agent.record.pid))

        // Its AgentPier, this process, still runs.
        AgentRecords.save(agent.record, in: folder)
        precondition(
            AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record)
                && files().count == 1)

        // Another process has the number now.
        var orphan = agent.record
        orphan.ownerStarted -= 1
        var reused = orphan
        reused.started -= 1
        AgentRecords.save(reused, in: folder)
        precondition(
            AgentRecords.endLeftovers(in: folder).isEmpty && runs(agent.record) && files().isEmpty)

        // It does not end: the tab is reported and the records stay.
        AgentRecords.save(orphan, in: folder)
        var sent: [Int32] = []
        let stuck = AgentRecords.endLeftovers(in: folder, grace: 0.1, force: 0.1) {
            sent.append($1)
        }
        precondition(stuck == [tab] && sent == [SIGTERM, SIGTERM, SIGKILL, SIGKILL])
        precondition(files() == [agent.record.pid, agent.child.pid].map { "\($0).json" }.sorted())

        // It ends, with its child. The owner's number now belongs to another user.
        orphan.owner = 1
        AgentRecords.save(orphan, in: folder)
        precondition(AgentRecords.endLeftovers(in: folder).isEmpty)
        precondition(!runs(agent.record) && !runs(agent.child) && files().isEmpty)
    }

}
