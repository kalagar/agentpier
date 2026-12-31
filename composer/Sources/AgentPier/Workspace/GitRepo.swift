import Foundation

/// What the switchers need from git. `switchBranch` and the calls under "New
/// worktrees" change something.
enum GitRepo {
    struct Worktree: Equatable, Sendable {
        /// The worktree's root, as git reports it.
        var root: String
        /// Where a chat of the project works in it: the same subfolder as the
        /// project has in its own worktree, if that is there.
        var folder: String
        /// Nil where no branch is checked out.
        var branch: String?
        /// The folder's name, with the parent's where it equals the main one's.
        var name: String
        var linked: Bool
    }

    static func run(_ folder: String, _ arguments: [String], hooks: Bool = false,
                    timeout: TimeInterval = 10) async -> ProcessRunner.Output? {
        let environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        let quiet = hooks ? [] : ["-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false"]
        return try? await ProcessRunner.run(ExecutableLocator.find("git") ?? "/usr/bin/git",
                                            ["--no-optional-locks"] + quiet + ["-C", folder] + arguments,
                                            environment: environment, timeout: timeout)
    }

    private static func output(_ folder: String, _ arguments: [String]) async -> String? {
        guard let out = await run(folder, arguments), out.status == 0 else { return nil }
        return out.stdout
    }

    static func branches(_ folder: String) async -> [String] {
        let listed = await output(folder, ["for-each-ref", "--format=%(refname:lstrip=2)", "refs/heads"])
        return listed?.split(separator: "\n").map(String.init) ?? []
    }

    /// The main one first. Empty without a repository.
    static func worktrees(_ folder: String) async -> [Worktree] {
        guard let listed = await output(folder, ["worktree", "list", "--porcelain", "-z"]),
              let prefix = await output(folder, ["rev-parse", "--show-prefix"]) else { return [] }
        return parse(listed, prefix: prefix.trimmingCharacters(in: .newlines))
    }

    /// Of `git worktree list --porcelain -z`. Bare and removed ones are left out.
    static func parse(_ listed: String, prefix: String,
                      exists: (String) -> Bool = { FileManager.default.fileExists(atPath: $0) }) -> [Worktree] {
        let records = listed.components(separatedBy: "\0\0").map { $0.split(separator: "\0").map(String.init) }
        var result: [Worktree] = []
        var main: String?
        for record in records {
            guard let first = record.first, first.hasPrefix("worktree ") else { continue }
            let root = String(first.dropFirst(9))
            let url = URL(fileURLWithPath: root)
            let isMain = main == nil
            if isMain { main = url.lastPathComponent }
            guard !record.contains("bare"), !record.contains(where: { $0.hasPrefix("prunable") }) else { continue }
            var name = url.lastPathComponent
            if !isMain, name == main { name = url.deletingLastPathComponent().lastPathComponent + "/" + name }
            let inner = prefix.isEmpty ? root : (root as NSString).appendingPathComponent(prefix)
            result.append(Worktree(root: root, folder: exists(inner) ? (inner as NSString).standardizingPath : root,
                                   branch: record.first { $0.hasPrefix("branch refs/heads/") }.map { String($0.dropFirst(18)) },
                                   name: name, linked: !isMain))
        }
        return result
    }

    /// Git's reason where it refuses.
    static func switchBranch(_ folder: String, to branch: String) async -> String? {
        guard let out = await run(folder, ["switch", "--no-guess", branch], hooks: true, timeout: 600) else { return "Git did not answer." }
        return out.status == 0 ? nil : out.stderr.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Why the work in the folder is not merged and pushed yet; nil if it is.
    static func unfinished(_ folder: String) async -> String? {
        guard let status = await output(folder, ["status", "--porcelain=v2", "--branch", "--untracked-files=all", "-z"]),
              let state = GitState(status: status) else { return "Git cannot read this folder." }
        var missing: [String] = []
        if state.changed > 0 { missing.append(count(state.changed, "uncommitted file")) }
        guard let head = await output(folder, ["symbolic-ref", "--quiet", "refs/remotes/origin/HEAD"]) else {
            return (missing + ["The main branch on the remote is unknown, so AgentPier cannot tell whether the work is merged."])
                .joined(separator: ". ")
        }
        let main = head.trimmingCharacters(in: .newlines)
        guard let ahead = await output(folder, ["rev-list", "--count", "\(main)..HEAD"]),
              let commits = Int(ahead.trimmingCharacters(in: .newlines)) else { return "Git cannot compare with \(main)." }
        if commits > 0 {
            missing.append("\(count(commits, "commit")) not in \(main.replacingOccurrences(of: "refs/remotes/", with: ""))")
        }
        return missing.isEmpty ? nil : missing.joined(separator: " and ") + "."
    }

    // MARK: New worktrees

    /// Where AgentPier creates worktrees: outside the repository, so that the
    /// project folder stays clean. Only these are ever offered for removal.
    static let home = URL.applicationSupportDirectory.appending(path: "AgentPier/Worktrees")

    static func owns(_ root: String) -> Bool {
        PastReader.canonical(root).hasPrefix(PastReader.canonical(home.path) + "/")
    }

    /// A new worktree and branch from where `folder` is. Returns it, or git's reason.
    static func addWorktree(_ folder: String, into parent: URL = home) async -> (tree: Worktree?, why: String) {
        let tag = String(UUID().uuidString.prefix(6)).lowercased()
        let main = await worktrees(folder).first.map { URL(fileURLWithPath: $0.root).lastPathComponent } ?? "project"
        let path = parent.appending(path: "\(main)-\(tag)").path
        try? FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        guard let out = await run(folder, ["worktree", "add", "-b", "worktree-\(tag)", path, "HEAD"], hooks: true, timeout: 600)
        else { return (nil, "Git did not answer.") }
        guard out.status == 0 else { return (nil, out.stderr.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let tree = await worktrees(folder).first { PastReader.canonical($0.root) == PastReader.canonical(path) }
        return (tree, tree == nil ? "Git does not list the new worktree." : "")
    }

    /// What would be lost with the worktree at `root`; empty if nothing. Nil if git cannot tell.
    static func unsaved(_ root: String) async -> [String]? {
        guard let status = await output(root, ["status", "--porcelain=v2", "--branch", "--untracked-files=all", "-z"]),
              let state = GitState(status: status) else { return nil }
        // Commits that no other local or remote branch has.
        let branch = await output(root, ["symbolic-ref", "--quiet", "--short", "HEAD"])?.trimmingCharacters(in: .newlines)
        let others = (branch.map { ["--exclude=\($0)"] } ?? []) + ["--branches", "--remotes"]
        guard let listed = await output(root, ["rev-list", "--count", "HEAD", "--not"] + others),
              let commits = Int(listed.trimmingCharacters(in: .newlines)) else { return nil }
        return [state.changed > 0 ? count(state.changed, "uncommitted file") : nil,
                commits > 0 ? "\(count(commits, "commit")) of its own" : nil].compactMap { $0 }
    }

    /// Without force, so git also refuses where there is work. The branch goes
    /// with it, if it is one of ours and merged.
    static func removeWorktree(_ root: String, of folder: String) async -> String? {
        let branch = await output(root, ["symbolic-ref", "--quiet", "--short", "HEAD"])?.trimmingCharacters(in: .newlines)
        guard let out = await run(folder, ["worktree", "remove", root], timeout: 600) else { return "Git did not answer." }
        guard out.status == 0 else { return out.stderr.trimmingCharacters(in: .whitespacesAndNewlines) }
        if let branch, branch.hasPrefix("worktree-") { _ = await run(folder, ["branch", "-d", branch]) }
        return nil
    }

    static func count(_ number: Int, _ noun: String) -> String { "\(number) \(noun)\(number == 1 ? "" : "s")" }
}
