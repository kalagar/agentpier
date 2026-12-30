import Foundation
import Observation
import os

/// A conversation in the agent's own files. Its title is never saved.
struct PastConversation: Identifiable, Equatable, Sendable {
    /// The agent's id for it.
    var id: String
    var agent: AgentID
    var title: String
    /// When the last message was written.
    var last: Date
    /// What it last ran with, if the agent reports it.
    var model: String?
    var effort: String?
    /// The worktree it last worked in; nil for the project folder.
    var folder: String?
    var key: String { Self.key(agent, id) }

    /// The key only decides a tie, as it takes time to build.
    static func isNewer(_ a: Self, _ b: Self) -> Bool { a.last == b.last ? a.key > b.key : a.last > b.last }

    /// Two accounts can hold the same conversation, for example in a copied home.
    static func key(_ agent: AgentID, _ id: String) -> String { "\(agent.rawValue) \(id)" }
}

/// The past conversations of each project, by account. In memory only.
@MainActor
@Observable
final class PastConversations {
    typealias Reader = @Sendable (_ agent: AgentID, _ folders: [String],
                                  _ first: @escaping @Sendable ([PastConversation]) -> Void) async throws -> [PastConversation]
    private struct Lists: Equatable {
        var found: [AgentID: [PastConversation]] = [:]
        var failures: [AgentID: String] = [:]
        /// The accounts that were read to the end, or failed.
        var read: Set<AgentID> = []
    }
    private struct Key: Hashable { var path: String, agent: AgentID }

    private var lists: [String: Lists] = [:]
    /// True: something changed meanwhile, so read once more.
    @ObservationIgnored private var running: [Key: Bool] = [:]
    @ObservationIgnored private var tasks: [Key: Task<Void, Never>] = [:]
    /// Accounts whose conversations are being read for all projects.
    private var sweeping: Set<AgentID> = []
    /// What they still have to read.
    @ObservationIgnored private var queues: [AgentID: [Project]] = [:]
    @ObservationIgnored private let read: Reader
    /// The project folder first, then its worktrees.
    @ObservationIgnored var folders: @MainActor (String) async -> [String] = { [$0] }

    init(read: @escaping Reader = PastReader.read) { self.read = read }

    /// For the self-check.
    var isIdle: Bool { running.isEmpty }

    /// Newest first, without the keys in `open`.
    func conversations(in project: Project, except open: Set<String>) -> [PastConversation] {
        (lists[project.path]?.found.values.flatMap { $0 } ?? []).filter { !open.contains($0.key) }
            .sorted(by: PastConversation.isNewer)
    }

    /// The accounts that could not be read, each once and with the reason.
    func failures(in projects: [Project]) -> [String] {
        AgentID.accountRows.compactMap { agent in
            projects.lazy.compactMap { self.lists[$0.path]?.failures[agent] }.first
                .map { "Can't read the conversations of \(agent.label). \($0)" }
        }
    }

    func failures(in project: Project) -> [String] { failures(in: [project]) }

    /// True while some of the projects' conversations were never read.
    func isReading(_ projects: [Project]) -> Bool {
        sweeping.contains { agent in projects.contains { lists[$0.path]?.read.contains(agent) != true } }
    }

    /// Reads one project after the other, so each account has one process.
    /// Copilot's projects share one, so they are read together.
    func refresh(all projects: [Project]) {
        for agent in AgentID.accountRows {
            queues[agent] = projects + (queues[agent] ?? []).filter { !projects.contains($0) }
            guard sweeping.insert(agent).inserted else { continue }
            Task {
                while let queue = queues[agent], !queue.isEmpty {
                    let batch = queue.prefix(agent == .copilot ? queue.count : 1)
                    queues[agent]?.removeFirst(batch.count)
                    let keys = batch.map { Key(path: $0.path, agent: agent) }
                    for key in keys where running[key] == nil { start(key) }
                    for key in keys { await tasks[key]?.value }
                }
                sweeping.remove(agent)
            }
        }
    }

    /// Reads all accounts in the background. The old list stays until then.
    func refresh(_ project: Project?) {
        guard let path = project?.path else { return }
        for agent in AgentID.accountRows { start(Key(path: path, agent: agent)) }
    }

    /// If it runs already, it runs once more.
    private func start(_ key: Key) {
        guard running[key] == nil else { running[key] = true; return }
        running[key] = false
        tasks[key] = Task {
            repeat {
                running[key] = false
                await update(key)
            } while running[key] == true
            running[key] = nil
            tasks[key] = nil
        }
    }

    private func update(_ key: Key) async {
        do {
            let all = try await read(key.agent, await folders(key.path)) { first in
                Task { @MainActor in self.merge(first, key) }
            }
            change(key.path) { $0.found[key.agent] = all; $0.failures[key.agent] = nil; $0.read.insert(key.agent) }
        } catch {
            change(key.path) { $0.failures[key.agent] = error.localizedDescription; $0.read.insert(key.agent) }
        }
    }

    /// The quick first list may lack some, so nothing is removed for it.
    private func merge(_ first: [PastConversation], _ key: Key) {
        guard running[key] != nil else { return } // The full list was faster.
        change(key.path) { lists in
            let new = Set(first.map(\.id))
            lists.found[key.agent] = first + (lists.found[key.agent] ?? []).filter { !new.contains($0.id) }
        }
    }

    /// An unchanged list is not written, so nothing is drawn again.
    private func change(_ path: String, _ body: (inout Lists) -> Void) {
        let old = lists[path] ?? Lists()
        var new = old
        body(&new)
        if new != old { lists[path] = new }
    }
}

/// Lists the conversations that began in a folder. Read-only.
enum PastReader {
    @Sendable
    static func read(_ agent: AgentID, _ folders: [String],
                     _ first: @escaping @Sendable ([PastConversation]) -> Void) async throws -> [PastConversation] {
        if agent.provider == .copilot {
            var here = Folders(folders)
            return try await copilotList.read().compactMap { here.place($0.conversation, in: $0.folder) }
        }
        return try await Task.detached(priority: .userInitiated) {
            if let home = agent.claudeConfigDirectory { return try claude(agent, home: home, folders: folders, archived: archivedInClaudeApp()) }
            // An account that was never used is no failure, also without Codex.
            guard FileManager.default.fileExists(atPath: agent.codexHome.appendingPathComponent("sessions").path) else { return [] }
            guard let codex = ExecutableLocator.find("codex") else { throw ProcessError.notFound("codex") }
            return try self.codex(agent, path: codex, folders: folders, first)
        }.value
    }

    /// The same for each spelling of a folder: links and upper case resolved.
    static func canonical(_ path: String) -> String {
        guard let real = realpath(path, nil) else { return URL(fileURLWithPath: path).standardizedFileURL.path }
        defer { free(real) }
        return String(cString: real)
    }

    /// The project folder and its worktrees. Remembers the answers, as most repeat.
    private struct Folders {
        let paths: [String]
        private var known: [String: String?] = [:]
        init(_ folders: [String]) { paths = folders.map(PastReader.canonical) }

        /// Which of them a path is.
        mutating func matching(_ other: String) -> String? {
            if let answer = known[other] { return answer }
            let real = PastReader.canonical(other)
            let answer = paths.first { $0 == real }
            known[other] = .some(answer)
            return answer
        }

        /// The one a path is in: an agent may have changed to a subfolder.
        func containing(_ other: String) -> String? {
            let real = PastReader.canonical(other)
            if let found = paths.filter({ real == $0 || real.hasPrefix($0 + "/") }).max(by: { $0.count < $1.count }) { return found }
            // A project in a subfolder, and an agent that went up to its worktree's root.
            let below = paths.filter { $0.hasPrefix(real + "/") }
            return below.count == 1 ? below[0] : nil
        }

        /// The conversation with its worktree, if `folder` is one of these.
        mutating func place(_ conversation: PastConversation, in folder: String) -> PastConversation? {
            guard let match = matching(folder) else { return nil }
            var result = conversation
            result.folder = match == paths.first ? nil : match
            return result
        }
    }


    // MARK: Copilot

    struct CopilotConversation: Sendable {
        var folder: String
        var conversation: PastConversation
    }

    /// Copilot lists all folders at once, so who asks meanwhile gets the same answer.
    private actor CopilotList {
        private var running: Task<[CopilotConversation], Error>?

        func read() async throws -> [CopilotConversation] {
            if let running { return try await running.value }
            let task = Task.detached(priority: .userInitiated) { try PastReader.copilot() }
            running = task
            defer { running = nil }
            return try await task.value
        }
    }
    private static let copilotList = CopilotList()
    /// Changed only by the self-check.
    nonisolated(unsafe) static var copilotTimeout: TimeInterval = 20

    /// Asks Copilot. It leaves out empty conversations and those on GitHub's servers.
    static func copilot(executable: String? = ExecutableLocator.find("copilot")) throws -> [CopilotConversation] {
        guard executable != nil else { throw ProcessError.failed("Copilot is not installed.") }
        return try CopilotACP.run(timeout: copilotTimeout) { call, _ in
            var found: [String: CopilotConversation] = [:]
            var cursor: String?, seen: Set<String> = []
            repeat {
                var params: [String: Any] = [:]
                params["cursor"] = cursor
                let result = try call("session/list", params)
                for entry in result["sessions"] as? [[String: Any]] ?? [] {
                    guard let id = entry["sessionId"] as? String, let folder = entry["cwd"] as? String,
                          let last = (entry["updatedAt"] as? String).flatMap(date) else { continue }
                    let title = (entry["title"] as? String)?.firstLine ?? "Copilot conversation"
                    found[id] = CopilotConversation(folder: folder, conversation: PastConversation(id: id, agent: .copilot, title: title, last: last))
                }
                cursor = (result["nextCursor"] as? String).flatMap { seen.insert($0).inserted ? $0 : nil }
            } while cursor != nil
            return Array(found.values)
        }
    }

    fileprivate static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))) ?? (try? Date(text, strategy: .iso8601))
    }

    // MARK: Codex

    /// Conversations known to have an answer. They keep it.
    private static let answered = OSAllocatedUnfairLock(initialState: Set<String>())

    /// `first` gets the list from Codex's index, which comes at once.
    static func codex(_ agent: AgentID, path: String, folders: [String], timeout: TimeInterval = 20,
                      _ first: ([PastConversation]) -> Void) throws -> [PastConversation] {
        try AppServerSession.run(codexPath: path, environment: agent.processEnvironment, timeout: timeout) { call in
            func list(_ filter: [String: Any]) throws -> [[String: Any]] {
                var threads: [[String: Any]] = [], cursor: String?
                repeat {
                    // Without these kinds, chats of AgentPier are missing; without
                    // the empty list, those of other model providers.
                    var params: [String: Any] = ["sourceKinds": ["cli", "vscode", "exec", "appServer"], "modelProviders": [String](),
                                                 "sortKey": "recency_at", "limit": 200]
                    params["cursor"] = cursor
                    let result = try call("thread/list", params.merging(filter) { $1 })
                    threads += result["data"] as? [[String: Any]] ?? []
                    let next = result["nextCursor"] as? String
                    cursor = next == cursor ? nil : next
                } while cursor != nil
                return threads
            }
            func isAnswered(_ id: String) throws -> Bool {
                if answered.withLock({ $0.contains(id) }) { return true }
                // The summary is quick, but lacks the tools of a turn without text.
                for view in ["summary", "full"] {
                    var cursor: String?
                    repeat {
                        var params: [String: Any] = ["threadId": id, "limit": 20, "itemsView": view]
                        params["cursor"] = cursor
                        let result: [String: Any]
                        // An older Codex cannot tell, so the conversation is listed.
                        do { result = try call("thread/turns/list", params) } catch ProcessError.failed { return true }
                        let items = (result["data"] as? [[String: Any]] ?? []).flatMap { $0["items"] as? [[String: Any]] ?? [] }
                        if items.contains(where: { $0["type"] as? String != "userMessage" }) {
                            answered.withLock { _ = $0.insert(id) }
                            return true
                        }
                        let next = result["nextCursor"] as? String
                        cursor = next == cursor ? nil : next
                    } while cursor != nil
                }
                return false
            }
            var here = Folders(folders)
            func conversation(_ thread: [String: Any]) throws -> PastConversation? {
                guard let id = thread["id"] as? String, thread["parentThreadId"] as? String == nil,
                      let time = (thread["recencyAt"] ?? thread["updatedAt"]) as? Double ?? thread["updatedAt"] as? Double,
                      let preview = thread["preview"] as? String, try isAnswered(id) else { return nil }
                let found = PastConversation(id: id, agent: agent, title: (thread["name"] as? String)?.firstLine ?? Draft.title(of: preview).firstLine ?? SessionHistory.image,
                                        last: Date(timeIntervalSince1970: time),
                                        model: thread["model"] as? String, effort: thread["reasoningEffort"] as? String)
                return here.place(found, in: thread["cwd"] as? String ?? "")
            }

            // Codex compares paths by letter, so its filter needs each spelling in use.
            let indexed = try list(["useStateDbOnly": true]).filter { here.matching($0["cwd"] as? String ?? "") != nil }
            first(try indexed.compactMap(conversation))
            let spellings = Set(indexed.compactMap { $0["cwd"] as? String } + folders + here.paths)
            return try list(["cwd": Array(spellings)]).compactMap(conversation)
        }
    }

    // MARK: Claude

    private struct File: Sendable {
        var changed: Date?
        var size: Int?
        var cwd: String?
        /// Where it last worked. Read with `conversation`.
        var lastCwd: String?
        /// Nil also for one that is not listed.
        var conversation: PastConversation?
        var parsed = false
    }
    /// By path, so that only new and changed files are read again.
    private static let files = OSAllocatedUnfairLock(initialState: [String: File]())

    static func claude(_ agent: AgentID, home: URL, folders: [String], archived: Set<String>) throws -> [PastConversation] {
        let manager = FileManager.default, projects = home.appendingPathComponent("projects").resolvingSymlinksInPath()
        guard manager.fileExists(atPath: projects.path) else { return [] } // Never used.
        let keys: [URLResourceKey] = [.contentModificationDateKey, .fileSizeKey]
        let urls = try manager.contentsOfDirectory(at: projects, includingPropertiesForKeys: nil)
            .flatMap { (try? manager.contentsOfDirectory(at: $0, includingPropertiesForKeys: keys)) ?? [] }
            // Subagents of older versions have other names.
            .filter { $0.pathExtension == "jsonl" && UUID(uuidString: $0.deletingPathExtension().lastPathComponent) != nil }

        let known = files.withLock { $0 }
        var read: [File] = parallel(urls) { url in
            let values = try? url.resourceValues(forKeys: Set(keys))
            var file = File(changed: values?.contentModificationDate, size: values?.fileSize)
            if let old = known[url.path] {
                if old.changed == file.changed, old.size == file.size { return old }
                file.cwd = old.cwd // It never changes.
            }
            // Claude's own folder names do not tell `a-b` from `a/b`.
            if file.cwd == nil, let data = try? Data(contentsOf: url, options: .alwaysMapped) { file.cwd = Transcript(data).cwd }
            return file
        }
        var here = Folders(folders)
        let matching = read.indices.filter { read[$0].cwd.map { here.matching($0) != nil } ?? false }
        let parsed: [File] = parallel(matching) { index in
            var file = read[index]
            guard !file.parsed, let data = try? Data(contentsOf: urls[index], options: .alwaysMapped) else { return file }
            file.conversation = Transcript(data).conversation(
                id: urls[index].deletingPathExtension().lastPathComponent, agent: agent, changed: file.changed ?? .distantPast)
            file.lastCwd = Transcript(data).lastCwd
            file.parsed = true
            return file
        }
        for (index, file) in zip(matching, parsed) { read[index] = file }
        let result = Dictionary(zip(urls.map(\.path), read)) { $1 }
        files.withLock { $0.merge(result) { $1 } }

        // Claude may keep a conversation in two folders.
        var all = parsed.compactMap { file -> PastConversation? in
            guard var found = file.conversation else { return nil }
            let last = (file.lastCwd ?? file.cwd).flatMap(here.containing) ?? file.cwd.flatMap { here.matching($0) }
            found.folder = last == here.paths.first ? nil : last
            return found
        }.filter { !archived.contains($0.id.lowercased()) }
        for index in all.indices { all[index].agent = agent } // Accounts can share the folder.
        return Array(Dictionary(all.map { ($0.id, $0) }) { $0.last > $1.last ? $0 : $1 }.values)
    }

    private static func parallel<In, Out>(_ input: [In], _ body: (In) -> Out) -> [Out] {
        var output = [Out?](repeating: nil, count: input.count)
        output.withUnsafeMutableBufferPointer { buffer in
            nonisolated(unsafe) let buffer = buffer, body = body
            nonisolated(unsafe) let input = input
            DispatchQueue.concurrentPerform(iterations: input.count) { buffer[$0] = body(input[$0]) }
        }
        return output.map { $0! }
    }

    /// The Claude app keeps its archive marks in files of its own.
    static let claudeAppSessions = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Application Support/Claude/claude-code-sessions")
    private static let marks = OSAllocatedUnfairLock(initialState: [String: (changed: Date?, id: String?, archived: Bool)]())

    /// Empty if the files cannot be read; the conversations are then listed.
    static func archivedInClaudeApp(_ folder: URL = claudeAppSessions) -> Set<String> {
        func contents(_ url: URL) -> [URL] {
            (try? FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        }
        let urls = contents(folder).flatMap(contents).flatMap(contents)
            .filter { $0.lastPathComponent.hasPrefix("local_") && $0.pathExtension == "json" }
        let known = marks.withLock { $0 }
        let read: [(changed: Date?, id: String?, archived: Bool)] = parallel(urls) { url in
            let changed = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if let old = known[url.path], old.changed == changed { return old }
            // Not parsed as a whole: these files are large and hold much else.
            guard let data = try? Data(contentsOf: url, options: .alwaysMapped) else { return (nil, nil, false) }
            return (changed, data.jsonValue(of: "cliSessionId")?.trimmingCharacters(in: ["\""]).lowercased(),
                    data.jsonValue(of: "isArchived") == "true")
        }
        marks.withLock { $0 = Dictionary(zip(urls.map(\.path), read)) { $1 } }
        // One that is also there without the mark is still in use.
        return Set(read.filter(\.archived).compactMap(\.id)).subtracting(read.filter { !$0.archived }.compactMap(\.id))
    }
}

/// One of Claude's conversation files, read from both ends, because it can be
/// large. Lines that are damaged or unknown are skipped.
private struct Transcript {
    let data: Data
    init(_ data: Data) { self.data = data }

    /// The folder it began in.
    var cwd: String? {
        forward { $0["cwd"] as? String }
    }

    var lastCwd: String? {
        backward { $0["cwd"] as? String }
    }

    /// Nil without a message from the user or without an answer.
    func conversation(id: String, agent: AgentID, changed: Date) -> PastConversation? {
        let message: String? = forward { entry in
            entry["type"] as? String == "user" && !SessionHistory.isHidden(entry)
                ? SessionHistory.typedTexts(entry["message"] as? [String: Any]).first : nil
        }
        guard let message = message?.firstLine else { return nil }
        var last: Date?
        let answer: [String: Any]? = backward { entry in
            guard !SessionHistory.isHidden(entry), let body = entry["message"] as? [String: Any] else { return nil }
            func time() -> Date? { (entry["timestamp"] as? String).flatMap(PastReader.date) }
            switch entry["type"] as? String {
            case "assistant":
                // Claude Code writes these itself, such as sign-in errors.
                if body["model"] as? String == "<synthetic>" || entry["isApiErrorMessage"] as? Bool == true { return nil }
                last = last ?? time()
                return entry
            case "user":
                let results = (body["content"] as? [[String: Any]] ?? []).contains { $0["type"] as? String == "tool_result" }
                // A command such as `/exit` is no message; if it is answered, the answer counts.
                if results || SessionHistory.typedTexts(body).contains(where: { !$0.hasPrefix("/") }) { last = last ?? time() }
                return nil
            default: return nil
            }
        }
        guard let answer else { return nil }
        let title = title("custom-title", "customTitle") ?? title("ai-title", "aiTitle") ?? message
        return PastConversation(id: id, agent: agent, title: title, last: last ?? changed,
                                model: (answer["message"] as? [String: Any])?["model"] as? String, effort: answer["effort"] as? String)
    }

    /// The last title of a kind, which can be anywhere in the file.
    private func title(_ type: String, _ key: String) -> String? {
        for position in data.positions(of: "\"\(type)\"").reversed() {
            guard let entry = entry(line(around: position)), entry["type"] as? String == type else { continue }
            return (entry[key] as? String)?.firstLine
        }
        return nil
    }

    // MARK: Lines

    private func entry(_ range: Range<Int>) -> [String: Any]? {
        range.isEmpty ? nil : try? JSONSerialization.jsonObject(with: data.subdata(in: range)) as? [String: Any]
    }

    private func start(before end: Int) -> Int {
        data.withUnsafeBytes { bytes in
            var index = end
            while index > 0, bytes[index - 1] != 0x0A { index -= 1 }
            return index
        }
    }

    private func end(from start: Int) -> Int {
        data.withUnsafeBytes { bytes in
            guard start < bytes.count, let base = bytes.baseAddress,
                  let found = memchr(base + start, 0x0A, bytes.count - start) else { return bytes.count }
            return UnsafeRawPointer(found) - base
        }
    }

    private func line(around position: Int) -> Range<Int> { start(before: position)..<end(from: position) }

    private func forward<T>(_ body: ([String: Any]) -> T?) -> T? {
        var index = 0
        while index < data.count {
            let end = end(from: index)
            if let result = autoreleasepool(invoking: { entry(index..<end).flatMap(body) }) { return result }
            index = end + 1
        }
        return nil
    }

    private func backward<T>(_ body: ([String: Any]) -> T?) -> T? {
        var end = data.count
        while end > 0 {
            let start = start(before: end)
            if let result = autoreleasepool(invoking: { entry(start..<end).flatMap(body) }) { return result }
            end = start - 1
        }
        return nil
    }
}

private extension Data {
    /// Quotes inside a JSON string are escaped, so a quoted word is a whole key or value.
    func positions(of text: String, first: Bool = false) -> [Int] {
        withUnsafeBytes { bytes in
            guard let base = bytes.baseAddress else { return [] }
            var found: [Int] = [], start = 0
            while start < bytes.count, let match = memmem(base + start, bytes.count - start, text, text.utf8.count) {
                found.append(UnsafeRawPointer(match) - base)
                if first { break }
                start = found[found.count - 1] + 1
            }
            return found
        }
    }

    /// The first simple value of a key, as written.
    func jsonValue(of key: String) -> String? {
        guard let position = positions(of: "\"\(key)\"", first: true).first else { return nil }
        let rest = String(decoding: self[(position + key.utf8.count + 2)...].prefix(200), as: UTF8.self)
        return rest.drop { $0 == ":" || $0.isWhitespace }.split(maxSplits: 1, omittingEmptySubsequences: false) { ",}".contains($0) || $0.isNewline }
            .first.map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

extension String {
    /// The first line with text; nil without any.
    var firstLine: String? {
        split(whereSeparator: \.isNewline).first { !$0.allSatisfy(\.isWhitespace) }?.trimmingCharacters(in: .whitespaces)
    }
}
