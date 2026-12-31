import Foundation

struct LaunchRequest: Sendable {
    var agent: AgentID
    var project: Project
    var model: String?
    var effort: String?
    var prompt: String
    /// Only from the workspace.
    var attachments: [Attachment] = []
    var skills: [Skill] = []
}

enum LaunchError: LocalizedError {
    case projectMissing(String)
    case notInTerminal

    var errorDescription: String? {
        switch self {
        case .projectMissing(let path): return "The folder \(path) no longer exists."
        case .notInTerminal: return "Run this from a cmux or ZenTerm terminal so it can open a new tab."
        }
    }
}

/// Starts a normal interactive agent session in a new cmux workspace or ZenTerm tab.
///
/// Safety: every argument is single-quoted for zsh; the optional prompt is
/// written to a private (0600) file that the one-shot script reads and deletes
/// before starting the agent, so multiline text never touches shell history
/// or a command line.
enum SessionLauncher {
    static var runDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".cache/agentpier/run")
    }

    static func launch(_ request: LaunchRequest) async throws {
        guard let terminal = Terminal.current else { throw LaunchError.notInTerminal }
        let scriptURL = try stage(request)
        let name = "\(request.project.name) · \(request.agent.workspaceTitle)"
        do {
            switch terminal {
            case .cmux:
                _ = try await CMUX.newWorkspace(name: name, cwd: request.project.path,
                                                command: "zsh \(quote(scriptURL.path))")
            case .zenTerm:
                _ = try await ZenTerm.newSession(name: name, cwd: request.project.path,
                                                 command: ["zsh", scriptURL.path])
            }
        } catch {
            try? FileManager.default.removeItem(at: scriptURL)
            try? FileManager.default.removeItem(at: scriptURL.deletingPathExtension().appendingPathExtension("prompt"))
            throw error
        }
    }

    /// Writes the one-shot script (and private prompt file) and returns the script URL.
    /// Run it with `zsh <script>`: it cds into the project and starts the agent.
    static func stage(_ request: LaunchRequest) throws -> URL {
        guard request.project.exists else { throw LaunchError.projectMissing(request.project.abbreviatedPath) }

        let fm = FileManager.default
        try fm.createDirectory(at: runDirectory, withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        let token = UUID().uuidString
        let scriptURL = runDirectory.appendingPathComponent("\(token).zsh")
        let promptURL = runDirectory.appendingPathComponent("\(token).prompt")

        let prompt = request.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        if !prompt.isEmpty {
            guard fm.createFile(atPath: promptURL.path, contents: Data(prompt.utf8),
                                attributes: [.posixPermissions: 0o600]) else {
                throw ProcessError.failed("Could not stage the initial prompt.")
            }
        }
        guard fm.createFile(atPath: scriptURL.path, contents: Data(makeScript(request).utf8),
                            attributes: [.posixPermissions: 0o600]) else {
            try? fm.removeItem(at: promptURL)
            throw ProcessError.failed("Could not stage the launch script.")
        }
        return scriptURL
    }

    /// One-shot script that signs the account in (`claude auth login` / `codex login` /
    /// `copilot login`). With `out`, it opens Copilot itself, where `/logout` signs out.
    static func stageLogin(_ agent: AgentID, out: Bool = false) throws -> URL {
        let fm = FileManager.default
        try fm.createDirectory(at: runDirectory, withIntermediateDirectories: true,
                               attributes: [.posixPermissions: 0o700])
        let url = runDirectory.appendingPathComponent("\(UUID().uuidString).zsh")
        let command: String
        if agent.provider == .copilot {
            guard let copilot = ExecutableLocator.find("copilot") else { throw ProcessError.notFound("copilot") }
            // As in a chat: the login profile must not bring another sign-in.
            command = "unset GH_TOKEN GITHUB_TOKEN COPILOT_GITHUB_TOKEN COPILOT_PROVIDERS_CONFIG\nunset -m 'COPILOT_PROVIDER_*'\n"
                + quote(copilot) + (out ? "" : " login")
        } else if agent.provider == .gemini {
            guard let agy = ExecutableLocator.find("agy") else { throw ProcessError.notFound("agy") }
            command = "unset -m 'GEMINI_*' 'GOOGLE_*'\n" + quote(agy) + (out ? " logout" : " login")
        } else {
            let login = agent.provider == .claude ? "auth login" : "login"
            let mkdir = agent.homeDirectory.map { "mkdir -p -- \(quote($0.path))\n" } ?? ""
            command = "\(mkdir)\(agent.executablePrefix.joined(separator: " ")) \(login)"
        }
        let script = "rm -f -- ${0:A}\n\(command)\n"
        guard fm.createFile(atPath: url.path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o600]) else {
            throw ProcessError.failed("Could not stage the sign-in script.")
        }
        return url
    }

    /// The exact command line that will run (prompt shown as a placeholder).
    static func preview(_ request: LaunchRequest) -> String {
        var parts = executablePrefix(request.agent)
        parts += providerArguments(request)
        return parts.joined(separator: " ")
    }

    private static func providerArguments(_ request: LaunchRequest) -> [String] {
        Providers.provider(for: request.agent.provider)
            .launchArguments(model: request.model, effort: request.effort)
    }

    /// Same command the account's direct toolbar action runs.
    private static func executablePrefix(_ agent: AgentID) -> [String] { agent.executablePrefix }

    private static func makeScript(_ request: LaunchRequest) -> String {
        let args = providerArguments(request).map(quote).joined(separator: " ")
        let prefix = executablePrefix(request.agent).joined(separator: " ")
        let dir = quote(request.project.path)
        return """
        # AgentPier one-shot launcher — deletes itself on start.
        self_path=${0:A}
        prompt_file=${self_path:r}.prompt
        prompt=""
        if [[ -f $prompt_file ]]; then prompt=$(<$prompt_file); rm -f -- $prompt_file; fi
        rm -f -- $self_path
        cd -- \(dir) || { print -u2 -r -- "AgentPier: cannot enter folder" \(dir); exit 1; }
        args=(\(args))
        if [[ -n $prompt ]]; then args+=(-- "$prompt"); fi
        unset prompt prompt_file self_path
        \(prefix) "${args[@]}"

        """
    }

    static func quote(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
