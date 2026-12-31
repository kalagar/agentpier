import AppKit
import Observation

struct McpServer: Identifiable, Equatable {
    enum State: Equatable {
        case connected(tools: Int)
        case signInNeeded, connecting, off
        /// Codex starts it when a tool of it is first used.
        case on
        case failed(String)
    }
    let name: String
    var state: State
    /// Codex only: the plugin that brought it, which changes where the switch is saved.
    var plugin: String?
    /// Why the switch cannot be used.
    var locked: String?
    var id: String { name }
}

/// Something that answers requests about MCP servers: a chat's running agent,
/// or a short-lived process of its own. Claude's `method` is a control request.
@MainActor
protocol McpLine: AnyObject {
    /// False when no agent runs that could be asked.
    var mcpReady: Bool { get }
    /// Codex only: the conversation that the states are asked for.
    var mcpThread: String? { get }
    func mcp(_ method: String, _ params: [String: Any]) async throws -> [String: Any]
}

/// The MCP servers of one chat, the same in each of its MCP tabs. Only the
/// provider's CLI reads and saves anything.
@MainActor
@Observable
final class McpList {
    /// Changed only by the self-check.
    static var timeout: Duration = .seconds(40)
    static var signInTimeout: Duration = .seconds(300)
    static var poll: Duration = .seconds(1)

    private(set) var servers: [McpServer]?
    private(set) var unreadable = false
    /// Why the last action on a server failed.
    private(set) var errors: [String: String] = [:]
    /// Switches on their way, with the new position.
    private(set) var switching: [String: Bool] = [:]
    private(set) var reconnecting: Set<String> = []
    private(set) var signingIn: Set<String> = []

    @ObservationIgnored private unowned let session: Session
    @ObservationIgnored private var reads = 0
    /// Whose servers show.
    @ObservationIgnored private var shownAgent: AgentID?

    init(_ session: Session) { self.session = session }

    private var agent: AgentID { session.agent }
    private var claude: Bool { agent.provider == .claude }

    /// The chat's running agent.
    private var live: McpLine? {
        guard let line = session.chat.mcpLine, line.mcpReady else { return nil }
        return line
    }

    /// Of the same account, and for Claude also of the same project: they keep
    /// their old state until they are told.
    private func peers(of sessions: [Session], allProjects: Bool) -> [Session] {
        sessions.filter {
            $0 !== session && $0.agent == agent && (allProjects || $0.folder == session.folder)
        }
    }

    /// The chat's running agent, or else a process that lives as long as `body`.
    private func ask<T>(own: Bool = false, _ body: (McpLine) async throws -> T) async throws -> T {
        if !own, let live { return try await body(live) }
        guard agent.isConfigured else { throw ProcessError.failed(agent.missingText) }
        let process = try McpProcess(agent, in: session.folder, tab: session.id)
        defer { process.end() }
        try await process.open()
        return try await body(process)
    }

    // MARK: Reading

    func load() async {
        if shownAgent != agent { (servers, errors, shownAgent) = (nil, [:], agent) }
        reads += 1
        let read = reads
        unreadable = false
        do {
            try await ask { line in
                for _ in 0..<30 {
                    let found = try await list(line)
                    guard read == reads else { return }
                    servers = found
                    // A server that is still starting.
                    guard found.contains(where: { $0.state == .connecting }) else { return }
                    try await Task.sleep(for: Self.poll)
                }
            }
        } catch {
            if read == reads, !(error is CancellationError) { unreadable = true }
        }
    }

    private func list(_ line: McpLine) async throws -> [McpServer] {
        if claude {
            return Self.claudeServers(try await line.mcp("mcp_status", [:]))
        }
        var entries: [[String: Any]] = []
        var cursor: String?
        repeat {
            var params: [String: Any] = ["detail": "toolsAndAuthOnly"]
            params["threadId"] = line.mcpThread
            params["cursor"] = cursor
            let reply = try await line.mcp("mcpServerStatus/list", params)
            entries += reply["data"] as? [[String: Any]] ?? []
            cursor = reply["nextCursor"] as? String
        } while cursor != nil && entries.count < 500
        let config = try await line.mcp("config/read", ["cwd": session.folder, "includeLayers": true])
        return Self.codexServers(entries, config: config)
    }

    static func claudeServers(_ reply: [String: Any]) -> [McpServer] {
        (reply["mcpServers"] as? [[String: Any]] ?? []).compactMap { entry in
            // The app's own tool is not a server to control.
            guard let name = entry["name"] as? String, name != OpenChat.server else { return nil }
            let state: McpServer.State = switch entry["status"] as? String {
            case "connected": .connected(tools: (entry["tools"] as? [Any])?.count ?? 0)
            case "needs-auth": .signInNeeded
            case "pending": .connecting
            case "disabled": .off
            default: .failed(entry["error"] as? String ?? "Claude gave no reason.")
            }
            return McpServer(name: name, state: state)
        }
    }

    static func codexServers(_ entries: [[String: Any]], config reply: [String: Any]) -> [McpServer] {
        // Codex refuses to switch a server of the project's own file.
        let project = Set((reply["layers"] as? [[String: Any]] ?? [])
            .filter { ($0["name"] as? [String: Any])?["type"] as? String == "project" }
            .flatMap { (($0["config"] as? [String: Any])?["mcp_servers"] as? [String: Any])?.keys.map { $0 } ?? [] })
        return entries.compactMap { entry in
            guard let name = entry["name"] as? String else { return nil }
            let state: McpServer.State = switch entry["runtimeStatus"] as? String {
            case "connected": .connected(tools: (entry["tools"] as? [String: Any])?.count ?? (entry["tools"] as? [Any])?.count ?? 0)
            case "authenticationRequired": .signInNeeded
            case "starting": .connecting
            case "notStarted": .on
            case "failed":
                .failed((entry["toolsError"] as? String)?.replacingOccurrences(of: "MCP startup failed: ", with: "") ?? "Codex gave no reason.")
            // "disabled", or nothing for a plugin's server that is off.
            default: .off
            }
            return McpServer(name: name, state: state, plugin: entry["pluginId"] as? String,
                             locked: project.contains(name) ? "Set in this project's .codex/config.toml. Change it there." : nil)
        }
    }

    // MARK: Actions

    private func busy(_ name: String) -> Bool {
        switching[name] != nil || reconnecting.contains(name) || signingIn.contains(name)
    }

    /// `sessions`: all open chats, so that the others follow.
    func set(_ server: McpServer, on: Bool, among sessions: [Session]) async {
        let name = server.name
        guard !busy(name), server.locked == nil else { return }
        switching[name] = on
        errors[name] = nil
        defer { switching[name] = nil }
        do {
            try await ask { line in
                if claude {
                    _ = try await line.mcp("mcp_toggle", ["serverName": name, "enabled": on])
                } else {
                    let path = (server.plugin.map { ["plugins", $0] } ?? []) + ["mcp_servers", name, "enabled"]
                    _ = try await line.mcp("config/value/write",
                                           ["keyPath": Self.keyPath(path), "value": on, "mergeStrategy": "upsert"])
                    _ = try await line.mcp("config/mcpServer/reload", [:])
                }
            }
        } catch {
            errors[name] = error.localizedDescription
            return
        }
        for peer in peers(of: sessions, allProjects: !claude) {
            guard let line = peer.chat.mcpLine, line.mcpReady else { continue }
            do {
                _ = try await line.mcp(claude ? "mcp_toggle" : "config/mcpServer/reload",
                                       claude ? ["serverName": name, "enabled": on] : [:])
            } catch {
                peer.mcp.errors[name] = error.localizedDescription
            }
        }
        await load()
        await refresh(peers(of: sessions, allProjects: !claude))
    }

    /// A part with other characters is quoted.
    static func keyPath(_ parts: [String]) -> String {
        parts.map { $0.wholeMatch(of: #/[A-Za-z0-9_-]+/#) != nil ? $0 : "\"\($0)\"" }.joined(separator: ".")
    }

    private func refresh(_ sessions: [Session]) async {
        for peer in sessions where peer.mcp.servers != nil { await peer.mcp.load() }
    }

    func reconnect(_ name: String) async {
        guard !busy(name) else { return }
        reconnecting.insert(name)
        errors[name] = nil
        defer { reconnecting.remove(name) }
        do {
            try await ask { line in
                _ = try await line.mcp(claude ? "mcp_reconnect" : "config/mcpServer/reload",
                                       claude ? ["serverName": name] : [:])
            }
        } catch {
            errors[name] = error.localizedDescription
        }
        await load()
    }

    /// In a process of its own, which stopping the chat does not cut off. The CLI
    /// gets and keeps the tokens; AgentPier only opens the address.
    func signIn(_ name: String, among sessions: [Session],
                open: (URL) -> Bool = { NSWorkspace.shared.open($0) }) async {
        guard !busy(name) else { return }
        signingIn.insert(name)
        errors[name] = nil
        defer { signingIn.remove(name) }
        do {
            try await ask(own: true) { line in
                let process = line as! McpProcess
                if claude {
                    try await signInClaude(name, process, open)
                } else {
                    var params: [String: Any] = ["name": name]
                    params["threadId"] = process.mcpThread
                    let reply = try await process.mcp("mcpServer/oauth/login", params)
                    try Self.openPage(reply["authorizationUrl"], open)
                    let end = try await process.notification("mcpServer/oauthLogin/completed", within: Self.signInTimeout)
                    guard end["success"] as? Bool == true else {
                        throw ProcessError.failed(end["error"] as? String ?? "The sign-in was not completed.")
                    }
                }
            }
        } catch {
            errors[name] = error.localizedDescription
            return
        }
        // Tokens count for the whole account.
        for chat in [session] + peers(of: sessions, allProjects: true) {
            guard let line = chat.chat.mcpLine, line.mcpReady else { continue }
            _ = try? await line.mcp(claude ? "mcp_reconnect" : "config/mcpServer/reload",
                                    claude ? ["serverName": name] : [:])
        }
        await load()
        await refresh(peers(of: sessions, allProjects: true))
    }

    private func signInClaude(_ name: String, _ line: McpProcess, _ open: (URL) -> Bool) async throws {
        let reply = try await line.mcp("mcp_authenticate", ["serverName": name])
        guard reply["requiresUserAction"] as? Bool != false else { return }
        try Self.openPage(reply["authUrl"], open)
        // Claude does not say how it ended, but it stops listening for the browser.
        // Its state can be from before, so then it connects again.
        let port = reply["callbackPort"] as? Int
        let limit = ContinuousClock.now + Self.signInTimeout
        var quiet = 0
        func connected() async throws -> Bool {
            let found = Self.claudeServers(try await line.mcp("mcp_status", [:]))
            guard case .connected = found.first(where: { $0.name == name })?.state else { return false }
            return true
        }
        while ContinuousClock.now < limit, quiet < 3 {
            try await Task.sleep(for: Self.poll)
            if try await connected() { return }
            if let port, !Self.listens(port) { quiet += 1 }
        }
        _ = try? await line.mcp("mcp_reconnect", ["serverName": name])
        if try await connected() { return }
        throw ProcessError.failed("The sign-in was not completed.")
    }

    private static func openPage(_ address: Any?, _ open: (URL) -> Bool) throws {
        guard let text = address as? String, let url = URL(string: text), ["https", "http"].contains(url.scheme),
              open(url) else { throw ProcessError.failed("The sign-in page could not be opened.") }
    }

    /// Whether something on this Mac takes connections on the port.
    private static func listens(_ port: Int) -> Bool {
        var hints = addrinfo()
        hints.ai_socktype = SOCK_STREAM
        var found: UnsafeMutablePointer<addrinfo>?
        guard getaddrinfo("localhost", String(port), &hints, &found) == 0 else { return false }
        defer { freeaddrinfo(found) }
        for address in sequence(first: found, next: { $0?.pointee.ai_next }) {
            guard let info = address?.pointee else { continue }
            let descriptor = socket(info.ai_family, info.ai_socktype, info.ai_protocol)
            guard descriptor >= 0 else { continue }
            defer { close(descriptor) }
            if connect(descriptor, info.ai_addr, info.ai_addrlen) == 0 { return true }
        }
        return false
    }
}

/// A process that only answers about MCP servers. It sends no message to a
/// model and saves no conversation.
@MainActor
private final class McpProcess: McpLine {
    private let process: CopyProcess
    private let claude: Bool
    private var last = 0
    private(set) var mcpThread: String?
    var mcpReady: Bool { true }

    init(_ agent: AgentID, in directory: String, tab: UUID) throws {
        claude = agent.provider == .claude
        let arguments = claude
            ? ["-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
               "--no-session-persistence", "--settings", #"{"disableAllHooks":true}"#]
            : ["app-server"]
        process = try CopyProcess(agent, arguments, in: directory, tab: tab)
    }

    func open() async throws {
        if claude {
            _ = try await mcp("initialize", [:])
            return
        }
        _ = try await mcp("initialize", ["clientInfo": ["name": "agentpier", "title": "AgentPier", "version": "1.0"]])
        process.write(["method": "initialized"])
        // Without the folder; see `CodexChat.startThread`.
        let reply = try await mcp("thread/start", ["ephemeral": true])
        mcpThread = (reply["thread"] as? [String: Any])?["id"] as? String
    }

    /// The process ends when the time is up, which ends the wait.
    private func within<T>(_ time: Duration, _ pick: ([String: Any]) throws -> T?) async throws -> T {
        let limit = Task { [process] in
            try await Task.sleep(for: time)
            process.terminate()
        }
        defer { limit.cancel() }
        return try await process.first(pick)
    }

    func mcp(_ method: String, _ params: [String: Any]) async throws -> [String: Any] {
        last += 1
        let id = last
        if claude {
            process.write(["type": "control_request", "request_id": "\(id)",
                           "request": params.merging(["subtype": method]) { $1 }])
            return try await within(McpList.timeout) { message in
                guard message["type"] as? String == "control_response", let reply = message["response"] as? [String: Any],
                      reply["request_id"] as? String == "\(id)" else { return nil }
                if reply["subtype"] as? String == "error" {
                    throw ProcessError.failed(reply["error"] as? String ?? "Claude gave no reason.")
                }
                return reply["response"] as? [String: Any] ?? [:]
            }
        }
        process.write(["id": id, "method": method, "params": params])
        return try await within(McpList.timeout) { message in
            guard message["method"] == nil, message["id"] as? Int == id else { return nil }
            if let error = message["error"] as? [String: Any] {
                throw ProcessError.failed(error["message"] as? String ?? "Codex refused the request.")
            }
            return message["result"] as? [String: Any] ?? [:]
        }
    }

    func notification(_ method: String, within time: Duration) async throws -> [String: Any] {
        try await within(time) { message in
            message["method"] as? String == method ? message["params"] as? [String: Any] ?? [:] : nil
        }
    }

    func end() { process.end() }
}
