import Foundation

/// Slash commands in a message to Claude.
extension ClaudeChat {
    /// Built-in commands that Claude Code 2.1.358 refused outside its terminal.
    /// A project or plugin command of the same name takes its place.
    nonisolated static let terminalOnly: Set<String> = [
        "add-dir", "branch", "copy", "diff", "exit", "export", "help", "hooks", "ide", "keybindings", "memory",
        "permissions", "plugin", "privacy-settings", "release-notes", "resume", "rewind", "sandbox", "skills",
        "status", "statusline", "tasks", "terminal-setup", "theme", "vim",
    ]

    /// The name in a message that starts with `/name`. A path is not a command.
    nonisolated static func commandName(in text: String) -> String? {
        let first = text.trimmingCharacters(in: .whitespacesAndNewlines).prefix { !$0.isWhitespace }
        let name = first.dropFirst()
        guard first.first == "/", !name.isEmpty, !name.contains("/") else { return nil }
        return String(name)
    }

    /// The name in the answer with which Claude refuses a command.
    nonisolated static func refusedCommand(in result: String) -> String? {
        let end = " isn't available in this environment."
        return result.hasSuffix(end) ? commandName(in: String(result.dropLast(end.count))) : nil
    }

    nonisolated static func terminalHint(_ name: String) -> String {
        "/\(name) runs only in Claude Code in a terminal. Run it there."
    }

    /// Why a message must not be sent: a terminal-only command that Claude's
    /// list for this account and folder does not have. Without a list, Claude
    /// is left to answer.
    static func unsendable(_ text: String, agent: AgentID, directory: String) -> String? {
        guard let name = commandName(in: text), terminalOnly.contains(name),
              let listed = SuggestionCatalog.known(agent: agent, directory: directory, inLauncher: false),
              !listed.contains(where: { $0.name == "/" + name }) else { return nil }
        return terminalHint(name)
    }
}
