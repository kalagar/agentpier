import Observation
import SwiftUI

private typealias Palette = Theme.Palette

/// The branch of a folder and how many of its files differ from the last commit.
struct GitState: Equatable, Sendable {
    /// The short commit id where HEAD is detached.
    var branch: String
    var changed: Int
    /// The local ones.
    var branches: [String] = []
    var worktrees: [GitRepo.Worktree] = []
    /// The name of the folder's worktree, unless it is the main one.
    var worktree: String?
    /// The root of the folder's worktree.
    var root: String?

    /// Of `git status --porcelain=v2 --branch -z`.
    init?(status: String) {
        var head: String?, commit = "", changed = 0
        var entries = status.split(separator: "\0").makeIterator()
        while let entry = entries.next() {
            if entry.hasPrefix("# branch.head ") { head = String(entry.dropFirst(14)) }
            else if entry.hasPrefix("# branch.oid ") { commit = String(entry.dropFirst(13)) }
            else if !entry.hasPrefix("#") {
                changed += 1
                if entry.hasPrefix("2 ") { _ = entries.next() } // The name before a rename.
            }
        }
        guard let head else { return nil }
        branch = head == "(detached)" ? String(commit.prefix(7)) : head
        self.changed = changed
    }

    /// Nil without a repository, or when git cannot answer. Writes nothing:
    /// without optional locks, git does not refresh the index.
    static func read(_ folder: String) async -> GitState? {
        guard let out = await GitRepo.run(folder, ["status", "--porcelain=v2", "--branch", "--untracked-files=all", "-z"]),
              out.status == 0, var state = GitState(status: out.stdout) else { return nil }
        state.branches = await GitRepo.branches(folder)
        state.worktrees = await GitRepo.worktrees(folder)
        if let top = await GitRepo.run(folder, ["rev-parse", "--show-toplevel"]), top.status == 0 {
            let root = top.stdout.trimmingCharacters(in: .newlines)
            state.root = root
            state.worktree = state.worktrees.first { $0.linked && $0.root == root }?.name
        }
        return state
    }
}

/// What the views show about folders and accounts. Each value is kept under the
/// folder or account it was read for, so none carries over to another chat.
@MainActor
@Observable
final class FolderStatus {
    static let shared = FolderStatus()

    private(set) var git: [String: GitState] = [:]
    private var usage: [AgentID: UsageModel] = [:]
    /// Only the newest read of a folder counts.
    @ObservationIgnored private var reads: [String: Int] = [:]
    @ObservationIgnored private var pending: Set<String> = []

    /// `poll`: not while a read runs, or a slow one would never count.
    func readGit(_ folder: String, poll: Bool = false) {
        if poll, pending.contains(folder) { return }
        pending.insert(folder)
        reads[folder, default: 0] += 1
        let number = reads[folder]
        Task {
            let state = await GitState.read(folder)
            if reads[folder] == number {
                pending.remove(folder)
                if git[folder] != state { git[folder] = state }
            }
        }
    }

    /// Asks the account's CLI, so not more than once a minute.
    func readUsage(_ agent: AgentID) {
        guard !agent.provider.speaksACP, usage[agent]?.isOlder(than: 60) != false else { return }
        let model = usage[agent] ?? UsageModel(agent: agent)
        usage[agent] = model
        Task { await model.refresh() }
    }

    func fiveHourPercent(_ agent: AgentID) -> Int? {
        usage[agent]?.usage?.limits.first { $0.title == "5-hour limit" }?.percent
    }
}

/// What the switchers of a chat in the workspace do.
struct FolderActions {
    var switchBranch: @MainActor (String) -> Void
    /// Nil where the chat cannot change its folder.
    var switchWorktree: @MainActor (GitRepo.Worktree) -> Void
    /// False for Copilot, which a new chat can still change to or from.
    var allowsWorktree: @MainActor () -> Bool
}

/// The label as a menu of branches and worktrees; the label alone in the launcher.
private struct Switcher<Content: View>: View {
    let git: GitState
    let actions: FolderActions?
    @ViewBuilder let label: Content

    var body: some View {
        if let actions {
            Menu {
                Section("Branch") {
                    ForEach(git.branches, id: \.self) { branch in
                        Toggle(branch, isOn: Binding(get: { branch == git.branch },
                                                     set: { _ in if branch != git.branch { actions.switchBranch(branch) } }))
                    }
                }
                if actions.allowsWorktree(), git.worktrees.count > 1 {
                    Section("Worktree") {
                        ForEach(git.worktrees, id: \.root) { tree in
                            let current = tree.root == git.root
                            Toggle("\(tree.name) · \(tree.branch ?? "no branch")",
                                   isOn: Binding(get: { current }, set: { _ in if !current { actions.switchWorktree(tree) } }))
                        }
                    }
                }
            } label: { label }
            .menuStyle(.button)
            .buttonStyle(.plain)
            .fixedSize(horizontal: false, vertical: true)
            .help("Switch branch or worktree. \(git.spoken)")
            .accessibilityLabel(git.spoken)
        } else {
            label
                .help(git.spoken)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(git.spoken)
        }
    }
}

/// Terminal's "on main !3" after the folder.
struct TerminalBranch: View {
    let folder: String
    var actions: FolderActions?

    var body: some View {
        if let git = FolderStatus.shared.git[folder] {
            Switcher(git: git, actions: actions) {
                HStack(spacing: 4.zoomed) {
                    // The worktree's name stays; the branch gives way.
                    if let worktree = git.worktree { Text(worktree).fixedSize() }
                    Text(git.changed == 0 ? "on \(git.branch)" : "on \(git.branch) !\(git.changed)")
                        .lineLimit(1).truncationMode(.middle)
                    if actions != nil { Image(systemName: "chevron.down").imageScale(.small) }
                }
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Palette.success)
                .padding(.horizontal, 4.zoomed)
                .frame(height: 24.zoomed)
                .background(Palette.borderStrong)
            }
        }
    }
}

/// Default's quiet label below the message box.
struct BranchLabel: View {
    let folder: String
    var actions: FolderActions?

    var body: some View {
        if let git = FolderStatus.shared.git[folder] {
            Switcher(git: git, actions: actions) {
                HStack(spacing: Theme.Space.xxs) {
                    Image(systemName: "arrow.triangle.branch")
                    if let worktree = git.worktree { Text("\(worktree) ·").fixedSize() }
                    Text(git.changed == 0 ? git.branch : "\(git.branch) · \(git.changed) changed")
                        .lineLimit(1).truncationMode(.middle)
                    if actions != nil { Image(systemName: "chevron.down").imageScale(.small) }
                }
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Palette.textMuted)
            }
        }
    }
}

private extension GitState {
    var spoken: String {
        (worktree.map { "Worktree \($0), " } ?? "") + "Branch \(branch), \(changed == 0 ? "no changed files" : "\(changed) changed file\(changed == 1 ? "" : "s")")"
    }
}

/// Figma's status bar, in Terminal only. A value that is not known is left out.
struct StatusBar: View {
    let project: Project?
    let chat: Session?

    var body: some View {
        // A narrow window drops the meter, then the branch.
        ViewThatFits(in: .horizontal) {
            row(meter: true, branch: true)
            row(meter: false, branch: true)
            row(meter: false, branch: false)
        }
        .font(Theme.Typeface.secondary)
        .foregroundStyle(Palette.textSecondary)
        .lineLimit(1)
        .padding(.horizontal, 12.zoomed)
        .frame(height: 24.zoomed)
        .background(Palette.sidebarBackground)
        .overlay(alignment: .top) { Hairline(.horizontal) }
    }

    private func row(meter: Bool, branch: Bool) -> some View {
        HStack(spacing: Theme.Space.md) {
            if let project {
                Text(project.name.directed)
                    .fontWeight(.bold)
                    .foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, Theme.Space.xs)
                    .background(Palette.borderStrong)
                    .accessibilityLabel("Project \(project.name)")
                if branch, let git = FolderStatus.shared.git[chat?.folder ?? project.path] {
                    Text(git.worktree.map { "\($0) · \(git.branch)" } ?? git.branch).foregroundStyle(Palette.success)
                        .accessibilityLabel(git.spoken)
                }
            }
            Spacer(minLength: 0)
            if let used = chat?.chat.contextUsed {
                HStack(spacing: Theme.Space.xs) {
                    Text("ctx")
                    if meter {
                        HStack(spacing: 2.zoomed) {
                            ForEach(0..<10, id: \.self) { index in
                                Rectangle().fill(index < (used + 5) / 10 ? Palette.focus : Palette.borderStrong)
                                    .frame(width: 10.zoomed, height: 4.zoomed)
                            }
                        }
                    }
                    Text("\(used)%")
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Context \(used) percent used")
            }
            if let agent = chat?.agent, let percent = FolderStatus.shared.fiveHourPercent(agent) {
                Text("5h limit \(percent)%")
                    .accessibilityLabel("5-hour limit \(percent) percent used")
            }
            TimelineView(.everyMinute) { time in
                Text(time.date.formatted(date: .omitted, time: .shortened))
                    .fontWeight(.bold)
                    .foregroundStyle(Palette.textPrimary)
            }
        }
    }
}
