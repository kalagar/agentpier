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
        let binary = agent.provider == .gemini ? "agy" : agent.provider == .claude ? "claude" : "codex"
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
        if agent.provider == .gemini { return GeminiProvider.environment() }
        var env = ProcessInfo.processInfo.environment
        env.removeValue(forKey: "CLAUDE_CONFIG_DIR")
        env.removeValue(forKey: "CODEX_HOME")
        return env.merging(agent.processEnvironment) { $1 }
    }

    /// Changed only by the self-check.
    nonisolated(unsafe) static var copilotTimeout: TimeInterval = 15

    /// Copilot has no status command. Loading a conversation that does not
    /// exist tells "not found" only when it is signed in, and creates nothing.
    private static func checkCopilot() async -> AuthStatus {
        guard ExecutableLocator.find("copilot") != nil else {
            return AuthStatus(loggedIn: false, detail: "copilot is not installed")
        }
        let timeout = copilotTimeout
        return await Task.detached {
            do {
                try ACP.run(timeout: timeout) { call, _ in
                    _ = try call("session/load", ["sessionId": "00000000-0000-0000-0000-000000000000",
                                                  "cwd": ACP.scratch, "mcpServers": []])
                }
            } catch let error as ACPError {
                if error.code == -32002 { return AuthStatus(loggedIn: true, detail: "") }
                if error.code == -32000 { return AuthStatus(loggedIn: false, detail: "Not signed in") }
            } catch {}
            return AuthStatus(loggedIn: false, detail: "Could not check")
        }.value
    }

    /// `agy` ends with 0 when signed in and with 1 otherwise.
    private static func checkGemini() async -> AuthStatus {
        guard let path = ExecutableLocator.find("agy") else {
            return AuthStatus(loggedIn: false, detail: "agy is not installed")
        }
        let out = try? await ProcessRunner.run(path, ["login", "--status"], environment: GeminiProvider.environment(), timeout: 15)
        return switch out?.status {
        case 0: AuthStatus(loggedIn: true, detail: "")
        case 1: AuthStatus(loggedIn: false, detail: "Not signed in")
        default: AuthStatus(loggedIn: false, detail: "Could not check")
        }
    }

    static func check(_ agent: AgentID) async -> AuthStatus {
        if agent.provider == .copilot { return await checkCopilot() }
        if agent.provider == .gemini { return await checkGemini() }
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
    /// Only of accounts that are signed in.
    private(set) var usage: [AgentID: UsageModel] = [:]
    /// Why the last sign-in or sign-out failed, until the user has read it.
    var failure: Failure?
    var checking: Bool { running > 0 }
    var readingUsage: Bool { usage.values.contains(where: \.reading) }
    private var running = 0
    /// Counts the checks of each account: only the newest answer is shown.
    @ObservationIgnored private var newest: [AgentID: Int] = [:]
    @ObservationIgnored private var signingOut: Set<AgentID> = []
    /// Accounts whose usage is read again once their sign-in is known.
    @ObservationIgnored private var usageWanted: Set<AgentID> = []
    /// Usage older than this is read again with the next check. Shorter than the
    /// time between the checks of an open Settings window.
    @ObservationIgnored var usageAge: TimeInterval = 45
    @ObservationIgnored private let loadUsage: (AgentID) async throws -> Usage

    init(loadUsage: @escaping (AgentID) async throws -> Usage = Usage.load) { self.loadUsage = loadUsage }

    func signOut(_ agent: AgentID) {
        guard signingOut.insert(agent).inserted else { return }
        newest[agent, default: 0] += 1 // A check that already runs may still say "signed in".
        statuses[agent] = nil
        usage[agent] = nil
        Task {
            var reason = await AuthChecker.signOut(agent)
            signingOut.remove(agent)
            await check(agent).value
            if reason == nil, statuses[agent]?.loggedIn == true { reason = "The account is still signed in." }
            if let reason { failure = Failure(title: "Could not sign out of \(agent.label)", reason: reason) }
        }
    }

    /// For a Settings window that opens: values from an earlier one must not pass for current.
    func open() {
        usage = [:]
        refresh()
    }

    /// Reads the usage of accounts whose values are missing or old, or of all with `usage`.
    func refresh(usage: Bool = false) {
        if usage { usageWanted.formUnion(AgentID.allCases) }
        for agent in AgentID.accountRows where !signingOut.contains(agent) { check(agent) }
    }

    /// Only who is signed in, for First Run, which shows no usage.
    func checkSignIns() {
        for agent in AgentID.accountRows where !signingOut.contains(agent) { check(agent, readUsage: false) }
    }

    @discardableResult
    private func check(_ agent: AgentID, readUsage: Bool = true) -> Task<Void, Never> {
        newest[agent, default: 0] += 1
        let number = newest[agent]
        running += 1
        return Task {
            let status = await AuthChecker.check(agent)
            running -= 1
            if newest[agent] == number { show(status, of: agent, readUsage: readUsage) }
        }
    }

    private func show(_ status: AuthStatus, of agent: AgentID, readUsage: Bool) {
        // Another person's usage must not stay. Codex names no person, so a switch
        // outside the app shows only after Refresh.
        if !status.loggedIn || statuses[agent].map({ $0 != status }) == true { usage[agent] = nil }
        statuses[agent] = status
        guard readUsage else { return }
        let wanted = usageWanted.remove(agent) != nil
        guard status.loggedIn, !agent.provider.speaksACP, wanted || usage[agent]?.isOlder(than: usageAge) != false else { return }
        let model = usage[agent] ?? UsageModel(agent: agent, load: loadUsage)
        usage[agent] = model
        Task { await model.refresh() }
    }
}
