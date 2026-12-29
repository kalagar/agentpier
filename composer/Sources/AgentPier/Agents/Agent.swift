import SwiftUI

enum ProviderKind: String, Codable, Sendable {
    case claude, codex, copilot

    /// The agent itself, whatever the account is called.
    var name: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        case .copilot: "Copilot"
        }
    }

    var mark: BrandMark {
        switch self {
        case .claude: .claude
        case .codex: .codex
        case .copilot: .copilot
        }
    }
}

/// One account as written by AgentPier's installer to
/// `~/.config/cmux-kit/accounts.json`. Only `id` and `provider` are required.
struct AccountConfig: Codable, Sendable, Equatable {
    var id: String
    var provider: ProviderKind
    var label: String?
    var descriptor: String?
    var title: String?
    /// "#RRGGBB", for the cmux toolbar only. The app shows its `AccountColour`.
    var accent: String?
    /// Config home: CLAUDE_CONFIG_DIR for Claude, CODEX_HOME for Codex.
    /// "~/" is allowed. Missing means the CLI's own default.
    var home: String?
}

/// Loads the account list once per launch. Falls back to the original three
/// accounts when the file is missing or unreadable, so the app always works.
enum AccountRegistry {
    static let configURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent(".config/cmux-kit/accounts.json")

    /// Changed only by the self-check.
    nonisolated(unsafe) static var accounts: [AccountConfig] = {
        struct File: Codable { var accounts: [AccountConfig] }
        if let data = try? Data(contentsOf: configURL),
           let file = try? JSONDecoder().decode(File.self, from: data) {
            let valid = usable(file.accounts)
            if !valid.isEmpty { return valid }
        }
        return builtIn
    }()

    /// Copilot uses the CLI's single local sign-in and has no cmux entry.
    static func usable(_ accounts: [AccountConfig]) -> [AccountConfig] {
        var seen: Set = ["", AgentID.copilot.rawValue]
        return Array(accounts.filter { $0.provider != .copilot && seen.insert($0.id).inserted }.prefix(9))
    }

    /// Accounts of saved tabs. Used only to name one that is no longer
    /// configured and to read its chats. Set once, before the tabs are restored.
    nonisolated(unsafe) static var remembered: [AccountConfig] = []

    static let builtIn: [AccountConfig] = [
        AccountConfig(id: "claude-personal", provider: .claude, label: "Claude Personal", descriptor: "Personal account",
                      title: "Claude Personal", accent: "#D97757", home: "~/.claude"),
        AccountConfig(id: "claude-work", provider: .claude, label: "Claude Work", descriptor: "Work account",
                      title: "Claude Work", accent: "#CBA6F7", home: "~/.claude-work"),
        AccountConfig(id: "codex", provider: .codex, label: "Codex", descriptor: "OpenAI · signed-in account",
                      title: "Codex", accent: "#E5E7EB", home: "~/.codex"),
    ]
}

/// One launchable agent identity, identified by its account id. The list of
/// accounts is data (see `AccountRegistry`); the UI is fully data-driven.
struct AgentID: Hashable, Codable, Identifiable, Sendable {
    let rawValue: String
    var id: String { rawValue }

    init(rawValue: String) { self.rawValue = rawValue }
    init(from decoder: Decoder) throws { rawValue = try decoder.singleValueContainer().decode(String.self) }
    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    /// Keep the old preview ID so its saved tabs and drafts still open.
    static let copilot = AgentID(rawValue: "copilot-preview")

    static var allCases: [AgentID] { AccountRegistry.accounts.map { AgentID(rawValue: $0.id) } }
    static var fallback: AgentID { allCases[0] }
    /// The accounts in Settings.
    static var accountRows: [AgentID] { allCases + [.copilot] }

    /// Nil when the id is not a configured account (e.g. a stale preference).
    static func configured(_ id: AgentID?) -> AgentID? {
        guard let id, id == .copilot || allCases.contains(id) else { return nil }
        return id
    }

    private var known: AccountConfig? {
        (AccountRegistry.accounts + AccountRegistry.remembered + AccountRegistry.builtIn).first { $0.id == rawValue }
    }

    /// An unknown account must not pass for another one, so it only has its id.
    var config: AccountConfig {
        if self == .copilot {
            return AccountConfig(id: rawValue, provider: .copilot, label: "Copilot", descriptor: "GitHub Copilot CLI")
        }
        return known ?? AccountConfig(id: rawValue, provider: rawValue.contains("codex") ? .codex : .claude, label: rawValue)
    }

    /// False when nothing but the id is left of a removed account.
    var isKnown: Bool { self == .copilot || known != nil }

    /// Nothing may run under an account that is not configured.
    var isConfigured: Bool { Self.configured(self) != nil }

    var missingText: String {
        "Account not configured: \(label == rawValue ? label : "\(label) (\(rawValue))")"
    }

    var provider: ProviderKind { config.provider }

    /// Label shown in the account selector.
    var label: String { config.label ?? (provider == .claude ? "Claude" : "Codex") }

    /// Short descriptor shown under the label.
    var descriptor: String { config.descriptor ?? (provider == .claude ? "Claude account" : "OpenAI account") }

    /// Name used in ZenTerm pane names, e.g. "acme-api · Claude Work".
    var workspaceTitle: String { config.title ?? label }

    var mark: BrandMark { provider.mark }
    /// The account's colour, everywhere in the app.
    var colour: AccountColour { AccountColours.shared.colour(of: self) }
    var accent: Color { colour.color }

    /// Foreground for content drawn on top of the accent (send button arrow).
    var onAccent: Color { Theme.Palette.onAccent }

    /// The account's config home, resolved. Nil means the CLI default.
    var homeDirectory: URL? {
        guard let home = config.home, !home.isEmpty else { return nil }
        let base = FileManager.default.homeDirectoryForCurrentUser.path
        var path = home
        if path == "~" { path = base }
        else if path.hasPrefix("~/") { path = base + path.dropFirst(1) }
        else if path.hasPrefix("$HOME/") { path = base + path.dropFirst(5) }
        return URL(fileURLWithPath: path).standardizedFileURL
    }

    /// True when the home is the CLI's own default (~/.claude or ~/.codex).
    var usesDefaultHome: Bool {
        guard let dir = homeDirectory else { return true }
        let name = provider == .claude ? ".claude" : ".codex"
        let standard = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(name).standardizedFileURL
        return dir.path == standard.path
    }

    /// Read-only use: settings.json for the configured defaults.
    var claudeConfigDirectory: URL? {
        guard provider == .claude else { return nil }
        return homeDirectory ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
    }

    /// Read-only use: config.toml for the configured defaults.
    var codexHome: URL {
        homeDirectory ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".codex")
    }

    /// Environment override for helper processes (model discovery), if any.
    var processEnvironment: [String: String] {
        guard !usesDefaultHome, let dir = homeDirectory else { return [:] }
        return [provider == .claude ? "CLAUDE_CONFIG_DIR" : "CODEX_HOME": dir.path]
    }

    /// Shell words that start this account's CLI. The default Claude account
    /// runs with CLAUDE_CONFIG_DIR unset: naming ~/.claude explicitly selects a
    /// different Keychain login.
    var executablePrefix: [String] {
        let variable = provider == .claude ? "CLAUDE_CONFIG_DIR" : "CODEX_HOME"
        let binary = provider == .claude ? "claude" : "codex"
        if usesDefaultHome {
            return provider == .claude ? ["env", "-u", variable, binary] : [binary]
        }
        return ["env", "\(variable)=\(Self.shellPath(config.home ?? ""))", binary]
    }

    /// "⌘1–4" for four accounts, "⌘1" for one.
    static var shortcutRange: String {
        let n = min(allCases.count, 9)
        return n > 1 ? "⌘1–\(n)" : "⌘1"
    }

    var shortcutDigit: Character {
        let index = (Self.allCases.firstIndex(of: self) ?? 0) + 1
        return Character(String(min(index, 9)))
    }

    /// Accepts an account id, or a provider name ("claude", "codex") for the
    /// first account of that provider. Legacy aliases kept for old actions.
    init?(argument: String) {
        let value = argument.lowercased()
        let all = AccountRegistry.accounts
        if let match = all.first(where: { $0.id.lowercased() == value }) {
            self.init(rawValue: match.id); return
        }
        let aliases = ["personal": "claude-personal", "work": "claude-work"]
        if let alias = aliases[value], all.contains(where: { $0.id == alias }) {
            self.init(rawValue: alias); return
        }
        if let kind = ProviderKind(rawValue: value), let first = all.first(where: { $0.provider == kind }) {
            self.init(rawValue: first.id); return
        }
        return nil
    }

    /// "~/x" → "$HOME"'/x'; anything else single-quoted.
    private static func shellPath(_ path: String) -> String {
        if path.hasPrefix("~/") { return "\"$HOME\"" + SessionLauncher.quote(String(path.dropFirst(1))) }
        if path.hasPrefix("$HOME/") { return "\"$HOME\"" + SessionLauncher.quote(String(path.dropFirst(5))) }
        return SessionLauncher.quote(path)
    }
}
