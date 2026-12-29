import Observation
import SwiftUI

private typealias Palette = Theme.Palette

/// The branch of a folder and how many of its files differ from the last commit.
struct GitState: Equatable, Sendable {
    /// The short commit id where HEAD is detached.
    var branch: String
    var changed: Int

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
        let environment = ProcessInfo.processInfo.environment.filter { !$0.key.hasPrefix("GIT_") }
        guard let out = try? await ProcessRunner.run(
            ExecutableLocator.find("git") ?? "/usr/bin/git",
            ["--no-optional-locks", "-c", "core.hooksPath=/dev/null", "-c", "core.fsmonitor=false",
             "-C", folder, "status", "--porcelain=v2", "--branch", "--untracked-files=all", "-z"],
            environment: environment), out.status == 0 else { return nil }
        return GitState(status: out.stdout)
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

    func readGit(_ folder: String) {
        reads[folder, default: 0] += 1
        let number = reads[folder]
        Task {
            let state = await GitState.read(folder)
            if reads[folder] == number { git[folder] = state }
        }
    }

    /// Asks the account's CLI, so not more than once a minute.
    func readUsage(_ agent: AgentID) {
        guard agent.provider != .copilot, usage[agent]?.isOlder(than: 60) != false else { return }
        let model = usage[agent] ?? UsageModel(agent: agent)
        usage[agent] = model
        Task { await model.refresh() }
    }

    func fiveHourPercent(_ agent: AgentID) -> Int? {
        usage[agent]?.usage?.limits.first { $0.title == "5-hour limit" }?.percent
    }
}

/// Terminal's "on main !3" after the folder.
struct TerminalBranch: View {
    let folder: String

    var body: some View {
        if let git = FolderStatus.shared.git[folder] {
            Text(git.changed == 0 ? "on \(git.branch)" : "on \(git.branch) !\(git.changed)")
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Palette.success)
                .lineLimit(1).truncationMode(.middle)
                .padding(.horizontal, 4.zoomed)
                .frame(height: 24.zoomed)
                .background(Palette.borderStrong)
                .accessibilityLabel(git.spoken)
        }
    }
}

/// Default's quiet label below the message box.
struct BranchLabel: View {
    let folder: String

    var body: some View {
        if let git = FolderStatus.shared.git[folder] {
            HStack(spacing: Theme.Space.xxs) {
                Image(systemName: "arrow.triangle.branch")
                Text(git.changed == 0 ? git.branch : "\(git.branch) · \(git.changed) changed")
                    .lineLimit(1).truncationMode(.middle)
            }
            .font(Theme.Typeface.secondary)
            .foregroundStyle(Palette.textMuted)
            .help(git.spoken)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(git.spoken)
        }
    }
}

private extension GitState {
    var spoken: String {
        "Branch \(branch), \(changed == 0 ? "no changed files" : "\(changed) changed file\(changed == 1 ? "" : "s")")"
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
                Text(project.name)
                    .fontWeight(.bold)
                    .foregroundStyle(Palette.textPrimary)
                    .padding(.horizontal, Theme.Space.xs)
                    .background(Palette.borderStrong)
                    .accessibilityLabel("Project \(project.name)")
                if branch, let git = FolderStatus.shared.git[project.path] {
                    Text(git.branch).foregroundStyle(Palette.success)
                        .accessibilityLabel("Branch \(git.branch)")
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
