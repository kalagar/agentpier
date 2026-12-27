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
    /// Returns why that failed, or nil.
    static func signOut(_ agent: AgentID) async -> String? {
        let binary = agent.provider == .claude ? "claude" : "codex"
        do {
            guard let path = ExecutableLocator.find(binary) else { throw ProcessError.notFound(binary) }
            let out = try await ProcessRunner.run(path, agent.provider == .claude ? ["auth", "logout"] : ["logout"],
                                                  environment: environment(agent), timeout: 15)
            guard out.status != 0 else { return nil }
            let text = [out.stderr, out.stdout].map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
            return text ?? "`\(binary)` ended with error \(out.status)."
        } catch {
            return error.localizedDescription
        }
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
    struct Failure: Equatable {
        var title: String
        var reason: String
    }

    private(set) var statuses: [AgentID: AuthStatus] = [:]
    /// Why the last sign-in or sign-out failed, until the user has read it.
    var failure: Failure?
    var checking: Bool { running > 0 }
    private var running = 0
    /// Counts the checks of each account: only the newest answer is shown.
    @ObservationIgnored private var newest: [AgentID: Int] = [:]
    @ObservationIgnored private var signingOut: Set<AgentID> = []

    func signOut(_ agent: AgentID) {
        guard signingOut.insert(agent).inserted else { return }
        newest[agent, default: 0] += 1 // A check that already runs may still say "signed in".
        statuses[agent] = nil
        Task {
            var reason = await AuthChecker.signOut(agent)
            signingOut.remove(agent)
            await check(agent).value
            if reason == nil, statuses[agent]?.loggedIn == true { reason = "The account is still signed in." }
            if let reason { failure = Failure(title: "Could not sign out of \(agent.label)", reason: reason) }
        }
    }

    func refresh() {
        for agent in AgentID.allCases where !signingOut.contains(agent) { check(agent) }
    }

    @discardableResult
    private func check(_ agent: AgentID) -> Task<Void, Never> {
        newest[agent, default: 0] += 1
        let number = newest[agent]
        running += 1
        return Task {
            let status = await AuthChecker.check(agent)
            running -= 1
            if newest[agent] == number { statuses[agent] = status }
        }
    }
}
