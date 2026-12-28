import Foundation

/// One finished edit call of a chat's agent or of its subagents.
struct AgentEdit: Equatable, Sendable {
    /// The agent's id for the call, the same live and in its records.
    let id: String
    let files: [FileEdit]
}

/// Collects the edits that were made, by the rules of the edit cards. Failed,
/// refused and stopped ones are left out.
struct EditLog {
    private(set) var edits: [AgentEdit] = []
    /// Calls of Claude without a result so far.
    private var open: [ChatItem] = []
    private var known = Set<String>()

    /// A message of Claude, from the stream or a saved conversation.
    mutating func add(claude message: [String: Any], nested: Bool) {
        switch message["type"] as? String {
        case "assistant":
            var calls: [ChatItem] = []
            ClaudeChat.appendAssistant(message["message"] as? [String: Any], text: false, to: &calls)
            open += calls.filter { if case .edits = $0.activity { true } else { false } }
        case "user" where !open.isEmpty:
            ClaudeChat.applyToolResults(message, to: &open)
            for call in open where call.state != .running {
                guard nested, case .edits(var files) = call.activity, files[0].diff == nil else { add(call); continue }
                // Claude Code keeps no details of a subagent's edits, only the call and its result.
                files[0].created = call.toolName == "Write" && call.output?.hasPrefix("File created") == true
                files[0].diff = FileEdit.claudeDiff(call.toolName, call.input, created: files[0].created)
                var call = call
                call.activity = .edits(files)
                add(call)
            }
            open.removeAll { $0.state != .running }
        default:
            break
        }
    }

    /// An item that Codex has completed.
    mutating func add(codex item: [String: Any]) {
        guard item["type"] as? String == "fileChange", let call = SessionHistory.codexItem(item, done: true) else { return }
        add(call)
    }

    /// Records can hold a call twice.
    private mutating func add(_ call: ChatItem) {
        guard call.state == .done, case .edits(let files) = call.activity else { return }
        let id = call.toolID ?? UUID().uuidString
        if known.insert(id).inserted { edits.append(AgentEdit(id: id, files: files)) }
    }
}

/// A file in a changes tab, with all its edits.
struct ChangedFile: Identifiable, Equatable {
    enum Kind: String { case modified = "M", added = "A", deleted = "D" }

    /// Stays while the list grows, also when the file is renamed.
    let id: String
    /// Ids of files whose place it took.
    private(set) var replaced = Set<String>()
    /// From the project folder.
    private(set) var path: String
    /// Its name before the agent renamed it.
    private(set) var oldPath: String?
    private(set) var diffs: [FileDiff] = []
    /// The agent made it.
    private var created: Bool
    private var deleted = false

    var kind: Kind { deleted ? .deleted : created ? .added : .modified }
    var added: Int { diffs.reduce(0) { $0 + $1.added } }
    var removed: Int { diffs.reduce(0) { $0 + $1.removed } }

    /// In the order of their first edits.
    static func list(_ edits: [AgentEdit], in folder: String) -> [ChangedFile] {
        var files: [ChangedFile] = [], ids = Set<String>()
        for edit in edits.flatMap(\.files) {
            let path = edit.path.path(in: folder)
            let index = files.firstIndex { $0.path == path } ?? files.endIndex
            if index == files.endIndex {
                var id = path
                while !ids.insert(id).inserted { id += "\n" } // The first one has another name now.
                files.append(ChangedFile(id: id, path: path, created: edit.created))
            }
            files[index].deleted = edit.deleted
            if let diff = edit.diff { files[index].diffs.append(diff) }
            guard let target = edit.movedTo?.path(in: folder), target != path else { continue }
            files[index].path = target
            if !files[index].created {
                let first = files[index].oldPath ?? path
                files[index].oldPath = first == target ? nil : first
            }
            // It took the place of a file that has edits of its own.
            if let other = files.indices.first(where: { $0 != index && files[$0].path == target }) {
                files[index].diffs = files[other].diffs + files[index].diffs
                files[index].created = files[index].created && files[other].created
                files[index].replaced.formUnion(files[other].replaced.union([files[other].id]))
                files.remove(at: other)
            }
        }
        return files
    }

    private init(id: String, path: String, created: Bool) {
        (self.id, self.path, self.created) = (id, path, created)
    }
}

// MARK: Saved conversations

extension SessionHistory {
    /// All finished edits of a saved conversation and its subagents, in order.
    /// Nil if they cannot be read.
    static func edits(id: String, agent: AgentID) async -> [AgentEdit]? {
        guard agent.isKnown else { return nil }
        let codex = ExecutableLocator.find("codex")
        return await Task.detached(priority: .userInitiated) {
            if agent.provider == .claude { return claudeEdits(id: id, home: agent.claudeConfigDirectory) }
            guard let codex else { return nil }
            return try? AppServerSession.run(codexPath: codex, environment: agent.processEnvironment, timeout: 40) { call in
                try codexEdits(id: id) { try call("thread/read", ["threadId": $0, "includeTurns": true])["thread"] as? [String: Any] }
            }
        }.value
    }

    /// Edits of several records, sorted by when they were made.
    private struct Timeline {
        private var edits: [(time: String, edit: AgentEdit)] = []
        private var known = Set<String>()
        mutating func add(_ edit: AgentEdit, at time: String) {
            if known.insert(edit.id).inserted { edits.append((time, edit)) }
        }
        var sorted: [AgentEdit] {
            edits.enumerated().sorted { ($0.element.time, $0.offset) < ($1.element.time, $1.offset) }.map(\.element.edit)
        }
    }

    static func claudeEdits(id: String, home: URL?) -> [AgentEdit]? {
        guard let home, case .found(let file) = claudeFile(id: id, home: home), let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
        var timeline = Timeline()
        guard read(data, nested: false, into: &timeline) else { return nil }
        let folder = file.deletingPathExtension().appendingPathComponent("subagents")
        for case let file as URL in FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil) ?? .init()
        where file.pathExtension == "jsonl" && file.lastPathComponent.hasPrefix("agent-") {
            guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return nil }
            read(data, nested: true, into: &timeline)
        }
        return timeline.sorted
    }

    /// False if there is no message in it, as for the messages of the chat.
    @discardableResult
    private static func read(_ data: Data, nested: Bool, into timeline: inout Timeline) -> Bool {
        var log = EditLog(), time = "", hasMessages = false
        for line in data.split(separator: 0x0A) {
            guard let entry = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { continue }
            if ["assistant", "user"].contains(entry["type"] as? String) { hasMessages = true }
            time = entry["timestamp"] as? String ?? time
            let count = log.edits.count
            // Earlier versions kept subagents in the same file.
            log.add(claude: entry, nested: nested || entry["isSidechain"] as? Bool == true)
            log.edits[count...].forEach { timeline.add($0, at: time) }
        }
        return hasMessages
    }

    /// `read` returns a thread. A subagent's own thread is named in the one that started it.
    static func codexEdits(id: String, read: (String) throws -> [String: Any]?) throws -> [AgentEdit]? {
        guard let main = try read(id) else { return nil }
        var timeline = Timeline(), threads = [main], known: Set = [id]
        while let thread = threads.popLast() {
            var log = EditLog(), time = ""
            for item in (thread["turns"] as? [[String: Any]] ?? []).flatMap({ $0["items"] as? [[String: Any]] ?? [] }) {
                if let end = item["completedAtMs"] as? Int { time = String(format: "%020ld", end) }
                let count = log.edits.count
                if item["status"] as? String != "inProgress" { log.add(codex: item) }
                log.edits[count...].forEach { timeline.add($0, at: time) }
                let children = [item["agentThreadId"] as? String].compactMap { $0 } + (item["receiverThreadIds"] as? [String] ?? [])
                for child in children where known.insert(child).inserted {
                    // One that Codex no longer has must not hide the other edits.
                    do { if let thread = try read(child) { threads.append(thread) } } catch where isMissing(error.localizedDescription) {}
                }
            }
        }
        return timeline.sorted
    }
}
