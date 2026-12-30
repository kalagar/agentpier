import CryptoKit
import Foundation

/// The files of a project between two moments, as names of git trees.
struct SnapshotRange: Codable, Equatable, Sendable {
    var from: String
    var to: String
}

/// Remembers the files of a project with git, so that all changes of a chat's
/// turns can be shown, however they were made. The user's repository is only
/// read: the index and the new objects are in AgentPier's own folder. Without a
/// repository there are no snapshots.
final class ProjectSnapshots: @unchecked Sendable {
    /// Larger files that git does not know yet are left out, such as videos.
    private static let largest = 5_000_000
    /// Changed only by the self-check.
    nonisolated(unsafe) static var storage = StateFile.folder.appendingPathComponent("snapshots")
    @MainActor private static var all: [String: ProjectSnapshots] = [:]

    @MainActor
    static func of(_ project: String) -> ProjectSnapshots {
        if let known = all[project] { return known }
        let new = ProjectSnapshots(project)
        all[project] = new
        return new
    }

    private let project: String
    private let folder: URL
    /// One at a time, in the order of the calls: they share an index.
    private let queue = DispatchQueue(label: "net.kalagar.agentpier.snapshots", qos: .userInitiated)
    private var environment: [String: String]?
    private var index: URL { folder.appendingPathComponent("index-\(getpid())") }

    private init(_ project: String) {
        self.project = project
        let name = SHA256.hash(data: Data(project.utf8)).prefix(12).map { String(format: "%02x", $0) }.joined()
        folder = Self.storage.appendingPathComponent(name)
    }

    /// Its place in the order is taken at once.
    private func queued<T: Sendable>(_ work: @escaping @Sendable () -> T) -> Task<T, Never> {
        let results = AsyncStream<T> { stream in
            queue.async {
                stream.yield(work())
                stream.finish()
            }
        }
        return Task.detached {
            for await result in results { return result }
            return work() // Not reached: the stream always has one.
        }
    }

    /// The tree of the files as they are now. Nil if there is no repository, or git fails.
    func take() -> Task<String?, Never> { queued { self.tree() } }

    /// What changed in the ranges, one entry for each file. Nil if git fails.
    func changes(in ranges: [SnapshotRange]) async -> [ChangedFile]? {
        await queued { self.changes(ranges) }.value
    }

    // MARK: Git

    private func git(_ arguments: [String], _ environment: [String: String], input: URL? = nil) -> Data? {
        let process = Process(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: ExecutableLocator.find("git") ?? "/usr/bin/git")
        // Neither the hooks nor the file watcher of the repository take part.
        process.arguments = ["-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false", "-c", "core.quotePath=false"] + arguments
        process.currentDirectoryURL = URL(fileURLWithPath: project)
        process.environment = environment
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = input.flatMap { try? FileHandle(forReadingFrom: $0) } ?? FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let stop = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + 60, execute: stop)
        defer { stop.cancel() }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? data : nil
    }

    /// Finds the repository, and begins with a copy of its index: git then reads only files that changed since.
    private func prepare() -> [String: String]? {
        let files = FileManager.default
        if let environment, files.fileExists(atPath: index.path) { return environment }
        var clean = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        guard let found = git(["rev-parse", "--path-format=absolute", "--git-path", "index", "--git-path", "objects"], clean) else { return nil }
        let paths = String(decoding: found, as: UTF8.self).split(separator: "\n").map(String.init)
        guard paths.count == 2 else { return nil }
        let objects = folder.appendingPathComponent("objects")
        do {
            try files.createDirectory(at: Self.storage, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
            try files.createDirectory(at: objects, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        } catch { return nil }
        try? files.removeItem(at: index)
        try? files.copyItem(atPath: paths[0], toPath: index.path) // None before the first `git add`.
        clean["GIT_INDEX_FILE"] = index.path
        clean["GIT_OBJECT_DIRECTORY"] = objects.path
        clean["GIT_ALTERNATE_OBJECT_DIRECTORIES"] = paths[1]
        clean["GIT_LITERAL_PATHSPECS"] = "1"
        environment = clean
        return clean
    }

    private func tree() -> String? {
        guard let environment = prepare() else { return nil }
        let files = FileManager.default
        // For `prune`.
        try? files.setAttributes([.modificationDate: Date()], ofItemAtPath: folder.path)
        guard git(["add", "-u"], environment) != nil,
              let listed = git(["ls-files", "--others", "--exclude-standard", "-z"], environment) else { return nil }
        let new = listed.split(separator: 0).filter { name in
            // A folder is a repository of its own, such as a worktree.
            guard name.last != UInt8(ascii: "/") else { return false }
            let path = (project as NSString).appendingPathComponent(String(decoding: name, as: UTF8.self))
            return ((try? files.attributesOfItem(atPath: path))?[.size] as? Int).map { $0 <= Self.largest } ?? false
        }
        if !new.isEmpty {
            let list = folder.appendingPathComponent("new-\(getpid())")
            defer { try? files.removeItem(at: list) }
            // `--remove`: one that is gone by now is no error.
            guard (try? Data(new.joined(separator: [0])).write(to: list)) != nil,
                  git(["update-index", "--add", "--remove", "-z", "--stdin"], environment, input: list) != nil else { return nil }
        }
        return git(["write-tree"], environment).map { String(decoding: $0, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private func changes(_ ranges: [SnapshotRange]) -> [ChangedFile]? {
        guard !ranges.isEmpty else { return [] }
        guard let environment = prepare() else { return nil }
        func diff(_ range: SnapshotRange, _ paths: [String] = []) -> [ChangedFile]? {
            git(["diff", "--relative", "--no-ext-diff", "--no-textconv", "--no-color", "--find-renames", "--ignore-submodules", "--submodule=short",
                 "--src-prefix=a/", "--dst-prefix=b/", range.from, range.to, "--"] + paths, environment).map(ChangedFile.list(patch:))
        }
        if ranges.count == 1 { return diff(ranges[0]) }

        // The user may have changed files between the turns. Each file is compared
        // from before the first turn that changed it to after the last one.
        var spans: [String: SnapshotRange] = [:], order: [String] = []
        for range in ranges {
            guard let names = git(["diff", "--relative", "--no-ext-diff", "--no-renames", "--ignore-submodules", "--name-only", "-z", range.from, range.to, "--"], environment)
            else { return nil }
            for name in names.split(separator: 0).map({ String(decoding: $0, as: UTF8.self) }) {
                if spans[name] == nil { order.append(name) }
                spans[name] = SnapshotRange(from: spans[name]?.from ?? range.from, to: range.to)
            }
        }
        var groups: [(range: SnapshotRange, paths: [String])] = []
        for name in order {
            guard let span = spans[name] else { continue }
            // Not too many for one command.
            if let place = groups.lastIndex(where: { $0.range == span }), groups[place].paths.count < 1000 {
                groups[place].paths.append(name)
            } else {
                groups.append((span, [name]))
            }
        }
        var all: [ChangedFile] = []
        for group in groups {
            guard let files = diff(group.range, group.paths) else { return nil }
            all += files
        }
        return all
    }

    // MARK: Clean-up

    /// Removes what no chat has used for a month.
    static func prune(in storage: URL = storage, before limit: Date = Date().addingTimeInterval(-30 * 24 * 3600)) {
        let files = FileManager.default
        for item in (try? files.contentsOfDirectory(at: storage, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [] {
            let used = (try? item.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .now
            if used < limit { try? files.removeItem(at: item); continue }
            // Of runs that ended.
            for name in (try? files.contentsOfDirectory(atPath: item.path)) ?? [] {
                guard name.hasPrefix("index-") || name.hasPrefix("new-"), let pid = name.split(separator: "-").last.flatMap({ pid_t($0.prefix { $0.isNumber }) }),
                      pid != getpid(), kill(pid, 0) != 0, errno == ESRCH else { continue }
                try? files.removeItem(at: item.appendingPathComponent(name))
            }
        }
    }
}

/// The files that changed while the agent of one chat worked.
@MainActor
@Observable
final class ChatSnapshots {
    private struct Saved: Codable {
        /// From the first message on.
        var complete: Bool
        var ranges: [SnapshotRange]
        /// Before the turn that was running.
        var open: String?
        /// Whose trees these are. Nil in files of older versions.
        var folder: String?
    }

    /// Nil until they were read, and without a repository.
    private(set) var files: [ChangedFile]?
    /// False for a chat that has turns without a snapshot.
    private(set) var complete: Bool
    /// Counts the turns that ended.
    private(set) var turns = 0
    @ObservationIgnored private var ranges: [SnapshotRange] = []
    @ObservationIgnored private var begin: Task<String?, Never>?
    @ObservationIgnored private let source: ProjectSnapshots
    @ObservationIgnored private let folder: String
    @ObservationIgnored private var conversation: () -> String? = { nil }

    /// `restoring`: the agent's id of a conversation from before a restart.
    init(project: String, restoring id: String? = nil) {
        source = .of(project)
        folder = project
        complete = id == nil
        guard let id, let file = Self.file(id), let saved: Saved = try? file.load() else { return }
        // The chat moved: the other folder's trees are not here, so the agent's
        // records have to do. ponytail: keep ranges per folder if that is missed.
        if let other = saved.folder, other != project { complete = false; return }
        (complete, ranges) = (saved.complete, saved.ranges)
        // The app ended during a turn.
        if let open = saved.open {
            begin = Task { open }
            turn(busy: false)
        }
    }

    private static func file(_ id: String) -> StateFile? {
        // It becomes part of a path.
        UUID(uuidString: id) == nil ? nil : StateFile("\(id).json", in: ProjectSnapshots.storage)
    }

    /// `busy` tells whether the agent works. Follows it from now on.
    func follow(conversation: @escaping () -> String?, busy: @escaping @MainActor () -> Bool) {
        self.conversation = conversation
        watch(busy)
    }

    private func watch(_ busy: @escaping @MainActor () -> Bool) {
        let now = withObservationTracking(busy) { [weak self] in
            // The new value is there a step later.
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.watch(busy) } }
        }
        if now != (begin != nil) { turn(busy: now) }
    }

    private func turn(busy: Bool) {
        if busy {
            let start = source.take()
            begin = start
            Task { if let tree = await start.value, begin == start { save(open: tree) } }
        } else if let start = begin {
            begin = nil
            let end = source.take()
            Task {
                if let from = await start.value, let to = await end.value {
                    ranges = Self.adding(SnapshotRange(from: from, to: to), to: ranges)
                    if begin == nil { save(open: nil) }
                } else {
                    complete = false
                }
                turns += 1
            }
        }
    }

    /// Turns with nothing between them become one.
    static func adding(_ range: SnapshotRange, to ranges: [SnapshotRange]) -> [SnapshotRange] {
        guard range.from != range.to else { return ranges }
        guard let last = ranges.last, last.to == range.from else { return ranges + [range] }
        return ranges.dropLast() + [SnapshotRange(from: last.from, to: range.to)]
    }

    private func save(open: String?) {
        guard let id = conversation(), let file = Self.file(id) else { return }
        file.save(Saved(complete: complete, ranges: ranges, open: open, folder: folder))
    }

    /// For a changes tab. Also shows what the running turn has changed so far.
    func refresh() async {
        var all = ranges
        if let start = begin {
            let now = source.take()
            guard let from = await start.value, let to = await now.value else { return }
            all = Self.adding(SnapshotRange(from: from, to: to), to: all)
        }
        guard !Task.isCancelled, let new = await source.changes(in: all), !Task.isCancelled, new != files else { return }
        files = new
    }
}

// MARK: Patches

extension ChangedFile {
    /// Git's files, and those that only the agent's records know: outside of the
    /// repository, ignored by git, or from before the first snapshot.
    static func list(_ edits: [AgentEdit], and snapshots: [ChangedFile]?, past: [AgentEdit], in folder: String) -> [ChangedFile] {
        var files = list(edits, in: folder)
        guard let snapshots else { return files }
        // Git has seen only the later changes of these.
        let kept = Set(list(past, in: folder).map(\.path))
        for file in snapshots where !kept.contains(file.path) {
            let same = files.indices.filter { files[$0].path == file.path || files[$0].path == file.oldPath }
            if let first = same.first {
                files[first] = file
                for index in same.dropFirst().reversed() { files.remove(at: index) }
            } else {
                files.append(file)
            }
        }
        return files
    }

    /// The files in the output of `git diff`.
    static func list(patch: Data) -> [ChangedFile] {
        let mark = Data("diff --git ".utf8), newline = UInt8(ascii: "\n")
        var starts: [Data.Index] = [], line = patch.startIndex
        while line < patch.endIndex {
            if patch[line...].starts(with: mark) { starts.append(line) }
            guard let end = patch[line...].firstIndex(of: newline) else { break }
            line = patch.index(after: end)
        }
        return starts.enumerated().compactMap { place, start in
            file(patch[start..<(place + 1 < starts.count ? starts[place + 1] : patch.endIndex)])
        }
    }

    private static func file(_ patch: Data) -> ChangedFile? {
        var path: String?, old: String?, created = false, deleted = false, renamed = false, inHunks = false, counts = LineCount()
        for (number, line) in patch.split(separator: UInt8(ascii: "\n"), omittingEmptySubsequences: false).enumerated() {
            if line.starts(with: Data("@@".utf8)) { inHunks = true; continue }
            if inHunks {
                if line.first == UInt8(ascii: "+") { counts.added += 1 }
                if line.first == UInt8(ascii: "-") { counts.removed += 1 }
                continue
            }
            let text = String(decoding: line, as: UTF8.self)
            func rest(_ start: String) -> String? { text.hasPrefix(start) ? unquoted(String(text.dropFirst(start.count))) : nil }
            if number == 0 {
                // The same name twice, for a file without lines to compare.
                let names = text.dropFirst("diff --git ".count)
                path = unquoted(String(names.suffix((names.count - 1) / 2))).map { String($0.dropFirst(2)) }
            } else if text.hasPrefix("new file mode") {
                created = true
            } else if text.hasPrefix("deleted file mode") {
                deleted = true
            } else if let name = rest("rename from ") {
                (old, renamed) = (name, true)
            } else if let name = rest("rename to ") {
                path = name
            } else if !renamed, let name = rest("+++ ") ?? rest("--- "), name != "/dev/null" {
                path = String(name.dropFirst(2))
            }
        }
        return path.map { ChangedFile(path: $0, oldPath: old, created: created, deleted: deleted, counts: counts, patch: inHunks ? String(decoding: patch, as: UTF8.self) : "") }
    }

    /// Git writes a name with a quote, a tab or the like in quotes, and a tab after one with a space.
    private static func unquoted(_ name: String) -> String? {
        let name = name.last == "\t" ? String(name.dropLast()) : name
        guard name.hasPrefix("\""), name.hasSuffix("\""), name.count > 1 else { return name }
        var bytes: [UInt8] = [], rest = Array(name.utf8.dropFirst().dropLast())[...]
        let short: [UInt8: UInt8] = [UInt8(ascii: "n"): 10, UInt8(ascii: "t"): 9, UInt8(ascii: "r"): 13, UInt8(ascii: "a"): 7, UInt8(ascii: "b"): 8, UInt8(ascii: "v"): 11, UInt8(ascii: "f"): 12]
        while let byte = rest.popFirst() {
            guard byte == UInt8(ascii: "\\"), let next = rest.popFirst() else { bytes.append(byte); continue }
            if (48...51).contains(next), rest.count >= 2 {
                let digits = [next, rest.removeFirst(), rest.removeFirst()]
                bytes.append(UInt8(truncatingIfNeeded: digits.reduce(0) { $0 * 8 + Int($1) - 48 }))
            } else {
                bytes.append(short[next] ?? next)
            }
        }
        return String(decoding: bytes, as: UTF8.self)
    }

    /// What the page of a changes tab shows: git's patch, or one for each edit.
    var patches: [String] {
        if let patch { return patch.isEmpty ? [] : [patch] }
        return diffs.map { $0.unified(path: path) }
    }
}

extension FileDiff {
    /// As git writes it. Lines whose place is not known are counted from 1.
    func unified(path: String) -> String {
        var text = "diff --git a/\(path) b/\(path)\n"
        let whole = removed == 0 && lines.allSatisfy { $0.kind == .added } ? "new" : added == 0 && lines.allSatisfy { $0.kind == .removed } ? "deleted" : nil
        if let whole { text += "\(whole) file mode 100644\n" }
        text += "--- \(whole == "new" ? "/dev/null" : "a/\(path)")\n+++ \(whole == "deleted" ? "/dev/null" : "b/\(path)")\n"
        var old = 1, new = 1
        for hunk in lines.split(whereSeparator: { $0.kind == .gap }) {
            guard let first = hunk.first else { continue }
            if first.number > 0 {
                // The lines before it moved by as many as were added.
                let moved = new - old
                (old, new) = first.kind == .removed ? (first.number, first.number + moved) : (first.number - moved, first.number)
            }
            let gone = hunk.count { $0.kind != .added }, came = hunk.count { $0.kind != .removed }
            text += "@@ -\(gone == 0 ? max(old - 1, 0) : max(old, 1)),\(gone) +\(came == 0 ? max(new - 1, 0) : new),\(came) @@\n"
            for line in hunk {
                text += (line.kind == .added ? "+" : line.kind == .removed ? "-" : " ") + line.text + "\n"
            }
            (old, new) = (old + gone, new + came)
        }
        return text
    }
}
