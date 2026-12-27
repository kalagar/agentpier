import Foundation

/// Model + effort choice. `nil` means "Default" (no override passed to the CLI).
struct LaunchPreference: Codable, Equatable, Sendable {
    var model: String?
    var effort: String?
}

struct RecentProject: Codable, Equatable, Sendable {
    var path: String
    var lastOpened: Date
}

struct PreferencesData: Codable {
    var version = 1
    var lastAgent: AgentID?
    var lastProjectPath: String?
    var recents: [RecentProject] = []
    var favorites: [String] = []
    /// Last successful choice per agent.
    var agentPreferences: [String: LaunchPreference] = [:]
    /// Last successful choice per (agent, project).
    var projectPreferences: [String: LaunchPreference] = [:]
    /// Last account used per project. Optional, so files from before it still decode.
    var projectAgents: [String: AgentID]?
    /// Size of the whole app. Optional, so files from before it still decode.
    var zoom: SavedZoom?
}

/// Percent. Anything but a number is read as nil instead of failing, which
/// would lose the rest of the file.
struct SavedZoom: Codable {
    var percent: Double?

    init(percent: Double) { self.percent = percent }
    init(from decoder: Decoder) { percent = try? decoder.singleValueContainer().decode(Double.self) }
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(percent)
    }
}

/// Launcher-only state, stored in its own file. Never touches agent settings
/// and never stores prompt text.
final class PreferencesStore {
    static let maxRecents = 10

    static var fileURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/session-composer/preferences.json")
    }

    private(set) var data: PreferencesData

    init() { data = Self.read() ?? PreferencesData() }

    private static func read() -> PreferencesData? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let raw = try? Data(contentsOf: fileURL) else { return nil }
        return try? decoder.decode(PreferencesData.self, from: raw)
    }

    /// Changes the newest file, not this copy: every open tab has its own store.
    private func update(_ change: (inout PreferencesData) -> Void) {
        data = Self.read() ?? data
        change(&data)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let raw = try? encoder.encode(data) else { return }
        try? FileManager.default.createDirectory(at: Self.fileURL.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        try? raw.write(to: Self.fileURL, options: .atomic)
    }

    // MARK: Model / effort resolution

    private static func projectKey(_ agent: AgentID, _ path: String) -> String { "\(agent.rawValue)|\(path)" }

    /// Resolution order: project-specific → last-used for agent → nil (agent default).
    func preference(for agent: AgentID, project: String?) -> LaunchPreference? {
        if let project, let pref = data.projectPreferences[Self.projectKey(agent, project)] { return pref }
        return data.agentPreferences[agent.rawValue]
    }

    func recordLaunch(agent: AgentID, project: String, preference: LaunchPreference) {
        update { data in
            data.agentPreferences[agent.rawValue] = preference
            data.projectPreferences[Self.projectKey(agent, project)] = preference
            data.projectAgents = (data.projectAgents ?? [:]).merging([project: agent]) { $1 }
            data.lastAgent = agent
            data.lastProjectPath = project
            Self.touchRecent(project, in: &data)
        }
    }

    func recordZoom(_ percent: Int) {
        update { $0.zoom = SavedZoom(percent: Double(percent)) }
    }

    // MARK: Projects

    func rememberSelection(_ path: String) {
        update { $0.lastProjectPath = path }
    }

    private static func touchRecent(_ path: String, in data: inout PreferencesData) {
        data.recents.removeAll { $0.path == path }
        data.recents.insert(RecentProject(path: path, lastOpened: Date()), at: 0)
        if data.recents.count > maxRecents { data.recents.removeLast(data.recents.count - maxRecents) }
    }

    func addRecent(_ path: String) {
        update { Self.touchRecent(path, in: &$0) }
    }

    func removeRecent(_ path: String) {
        update { data in
            data.recents.removeAll { $0.path == path }
            if data.lastProjectPath == path { data.lastProjectPath = nil }
        }
    }

    func isFavorite(_ path: String) -> Bool { data.favorites.contains(path) }

    func toggleFavorite(_ path: String) {
        update { data in
            if let index = data.favorites.firstIndex(of: path) {
                data.favorites.remove(at: index)
            } else {
                data.favorites.append(path)
            }
        }
    }
}
