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
}

struct SavedTab: Codable, Equatable {
    var id: UUID
    var project: String
    /// Nil for a terminal.
    var agent: AgentID?
    var model: String?
    var effort: String?
    /// The agent's id for the conversation; nil until it can be reopened.
    var conversation: String?
    /// When the agent was last known to work, if the app closed meanwhile.
    var stopped: Date?
}

/// A tab with its unsent text and attachments.
struct SavedDraft: Codable, Equatable {
    var tab: SavedTab
    var text: String
    /// Nil also in files of older versions.
    var attachments: [Attachment]?

    init(tab: SavedTab, text: String, attachments: [Attachment] = []) {
        self.tab = tab
        self.text = text
        self.attachments = attachments.isEmpty ? nil : attachments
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
