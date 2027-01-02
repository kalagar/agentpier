import Foundation

/// The projects and tabs, by reference only. Never holds prompts, replies or
/// names: those are read back from the agents' own files.
struct SavedSessions: Codable, Equatable {
    struct Entry: Codable, Equatable {
        var id: String
        var agent: AgentID
        var project: String
        var model: String?
        var effort: String?
    }

    struct ProjectEntry: Codable, Equatable {
        var path: String
        /// The tab in front.
        var front: UUID?
        /// Worktrees seen so far, so that their conversations stay listed once
        /// they are removed. Nil without any.
        var worktrees: [String]?
        /// The folder's `AccountColour`. Text, so that a colour from a later
        /// version does not make the file unreadable.
        var colour: String?
    }

    struct Pin: Codable, Equatable {
        var id: String
        var agent: AgentID
        var project: String
    }

    var version = 1
    /// `selected` and `sessions` repeat the started chats for app versions from
    /// before `tabs`, which read nothing else and drop the rest when they save.
    var selected: String?
    var sessions: [Entry] = []

    var projects: [ProjectEntry]?
    var selectedProject: String?
    var tabs: [SavedTab]?
    /// Accounts of the tabs, to name one and read its chats after it was removed.
    var accounts: [AccountConfig]?
    /// Pinned chats without a tab.
    var pins: [Pin]?
    /// Fork's conversation key to its original's, for the sidebar's indent.
    var forks: [String: String]?
    /// Tabs that show side by side.
    var pairs: [[UUID]]?

    /// The tabs to reopen. After an older version wrote the file, tabs with
    /// unsent text come back from the drafts.
    func tabs(with drafts: [SavedDraft]) -> [SavedTab] {
        if let tabs { return tabs }
        var result = sessions.map {
            SavedTab(id: UUID(), project: $0.project, agent: $0.agent, model: $0.model, effort: $0.effort, conversation: $0.id)
        }
        for draft in drafts {
            if let id = draft.tab.conversation, let index = result.firstIndex(where: { $0.conversation == id }) {
                result[index].id = draft.tab.id
            } else {
                result.append(draft.tab)
            }
        }
        return result
    }

    /// Terminals were main tabs in earlier versions. Each goes beside the chat
    /// that was selected last in its project, or the nearest one, or a new one.
    mutating func moveTerminals(with drafts: [SavedDraft]) {
        let old = tabs(with: drafts), oldProjects = projects
        var new = old.filter { !$0.isTerminal }
        for terminal in old where terminal.isTerminal {
            let tabs = old.filter { $0.project == terminal.project }
            let entry = oldProjects?.firstIndex { $0.path == terminal.project }
            let front = tabs.first { $0.id == entry.flatMap { oldProjects?[$0].front } }
            let start = tabs.firstIndex(of: front ?? terminal)!
            let nearest = tabs[start].isTerminal
                ? tabs[..<start].last { !$0.isTerminal } ?? tabs[start...].first { !$0.isTerminal } : tabs[start]
            let index = new.firstIndex { nearest.map(\.id) == $0.id || nearest == nil && $0.project == terminal.project } ?? new.endIndex
            if index == new.endIndex { new.append(SavedTab(id: UUID(), project: terminal.project)) }
            new[index].side = (new[index].side ?? []) + [SavedSideTab(id: terminal.id)]
            if new[index].sideFront == nil || new[index].sideFront != front?.id { new[index].sideFront = terminal.id }
            if let entry, terminal.id == front?.id { projects?[entry].front = new[index].id }
        }
        self.tabs = new
    }
}

struct SavedTab: Codable, Equatable {
    var id: UUID
    var project: String
    /// Nil for a terminal of an earlier version, and for the new chat that takes it.
    var agent: AgentID?
    var model: String?
    var effort: String?
    /// A `PermissionMode` that can be chosen. Nil for the account's setting, and in files of older versions.
    var permission: String?
    /// A `VoiceChoice`. Nil for the default in Voice Settings.
    var voice: String?
    /// The agent's id for the conversation; nil until it can be reopened.
    var conversation: String?
    /// When the agent was last known to work, if the app closed meanwhile.
    var stopped: Date?
    /// The tabs in the side panel, and the one in front.
    var side: [SavedSideTab]?
    var sideFront: UUID?
    /// Nil also for one that is not.
    var pinned: Bool?
    /// Where the chat works, if not in the project folder.
    var folder: String?
    /// A fork that has no conversation of its own yet.
    var fork: ForkPoint?
    /// The key of the conversation this one was forked from.
    var forkedFrom: String?

    var isTerminal: Bool { agent == nil && side == nil }
}

struct SavedSideTab: Codable, Equatable {
    var id: UUID
    /// A `SideTab.Kind`. Text, so that a type from a later version does not make the file unreadable.
    var type = SideTab.Kind.terminal.rawValue
    /// The last one of a browser tab.
    var address: String?
    /// The browser tab of the chat's agent.
    var agent: Bool?
}

/// A tab with its unsent text and attachments.
struct SavedDraft: Codable, Equatable {
    var tab: SavedTab
    var text: String
    /// Nil also in files of older versions.
    var attachments: [Attachment]?
    /// Only for a tab that is reopened in the same run; never written to disk.
    var skills: [Skill] = []
    /// Their names are written, so that a relaunch still holds the message.
    var skillNames: [String]?
    private enum CodingKeys: CodingKey { case tab, text, attachments, skillNames }

    /// After a relaunch, without paths: each must be chosen again.
    var restoredSkills: [Skill] { skills.isEmpty ? (skillNames ?? []).map { Skill(name: $0, path: "") } : skills }

    init(tab: SavedTab, text: String, attachments: [Attachment] = [], skills: [Skill] = []) {
        self.tab = tab
        self.text = text
        self.attachments = attachments.isEmpty ? nil : attachments
        self.skills = skills
        skillNames = skills.isEmpty ? nil : skills.map(\.name)
    }
}

/// A JSON file that is never overwritten while it holds something unreadable.
final class StateFile {
    static let folder = PreferencesStore.fileURL.deletingLastPathComponent()

    let url: URL
    /// The damaged file could not be set aside, so nothing is saved.
    private(set) var blocked = false
    /// The last save did not reach the disk.
    private(set) var failed = false

    init(_ name: String, in folder: URL = StateFile.folder) { url = folder.appendingPathComponent(name) }

    /// Nil when there is no file; throws when it cannot be read.
    func load<T: Decodable>() throws -> T? {
        do {
            return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    /// Renames the file. Returns the new name.
    func setAside() -> String? {
        let time = Date().formatted(Date.ISO8601FormatStyle(dateSeparator: .omitted, timeSeparator: .omitted, timeZone: .current)
            .year().month().day().time(includingFractionalSeconds: false))
        let name = "\(url.deletingPathExtension().lastPathComponent).damaged-\(time).json"
        do {
            try FileManager.default.moveItem(at: url, to: url.deletingLastPathComponent().appendingPathComponent(name))
            return name
        } catch {
            blocked = FileManager.default.fileExists(atPath: url.path)
            return nil
        }
    }

    func save(_ value: some Encodable) {
        failed = true
        guard !blocked else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        do { try data.write(to: url, options: .atomic) } catch { return }
        failed = false
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }
}
