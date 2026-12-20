import Foundation
import Observation

struct AuthStatus: Equatable {
    var loggedIn: Bool
    /// e.g. "me@x.com · team" or "ChatGPT"
    var detail: String
}

/// Asks each CLI who is signed in (`claude auth status`, `codex login status`)
/// with that account's own config home. Read-only; never touches tokens.
enum AuthChecker {
    /// Removes this account's stored credentials via the CLI's own logout command.
    static func signOut(_ agent: AgentID) async {
        guard let path = ExecutableLocator.find(agent.provider == .claude ? "claude" : "codex") else { return }
        _ = try? await ProcessRunner.run(path, agent.provider == .claude ? ["auth", "logout"] : ["logout"],
                                         environment: environment(agent), timeout: 15)
    }

    private static func environment(_ agent: AgentID) -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "CLAUDE_CONFIG_DIR")
        env.removeValue(forKey: "CODEX_HOME")
        return env.merging(agent.processEnvironment) { $1 }
    }

    static func check(_ agent: AgentID) async -> AuthStatus {
        let binary = agent.provider == .claude ? "claude" : "codex"
        guard let path = ExecutableLocator.find(binary) else {
            return AuthStatus(loggedIn: false, detail: "\(binary) is not installed")
        }
        // Codex fails on a CODEX_HOME that does not exist yet: that just means "never signed in".
        if agent.provider == .codex, !agent.usesDefaultHome, let home = agent.homeDirectory,
           !FileManager.default.fileExists(atPath: home.path) {
            return AuthStatus(loggedIn: false, detail: "Not signed in")
        }
        let env = environment(agent)
        let args = agent.provider == .claude ? ["auth", "status"] : ["login", "status"]
        guard let out = try? await ProcessRunner.run(path, args, environment: env, timeout: 15) else {
            return AuthStatus(loggedIn: false, detail: "Could not check")
        }
        if agent.provider == .claude {
            guard let json = (try? JSONSerialization.jsonObject(with: Data(out.stdout.utf8))) as? [String: Any],
                  json["loggedIn"] as? Bool == true else {
                return AuthStatus(loggedIn: false, detail: "Not signed in")
            }
            let parts = [json["email"], json["subscriptionType"]].compactMap { $0 as? String }
            return AuthStatus(loggedIn: true, detail: parts.joined(separator: " · "))
        }
        let text = (out.stdout + out.stderr).trimmingCharacters(in: .whitespacesAndNewlines)
        if out.status == 0, text.lowercased().contains("logged in") {
            return AuthStatus(loggedIn: true, detail: text.replacingOccurrences(of: "Logged in using ", with: ""))
        }
        return AuthStatus(loggedIn: false, detail: "Not signed in")
    }
}

@MainActor
@Observable
final class AuthModel {
    var statuses: [AgentID: AuthStatus] = [:]
    var checking = false

    func signOut(_ agent: AgentID) {
        statuses[agent] = nil
        Task {
            await AuthChecker.signOut(agent)
            checking = false
            refresh()
        }
    }

    func refresh() {
        guard !checking else { return }
        checking = true
        Task {
            await withTaskGroup(of: (AgentID, AuthStatus).self) { group in
                for agent in AgentID.allCases { group.addTask { (agent, await AuthChecker.check(agent)) } }
                for await (agent, status) in group { statuses[agent] = status }
            }
            checking = false
        }
    }
}
