import Foundation

/// Asks the installed Claude Code for its models, with the account's own login.
/// Names, versions and efforts come from its reply, so a new model shows up
/// without a change here.
struct ClaudeProvider: ModelProvider {
    let kind: ProviderKind = .claude

    /// Shown only until the first reply. Each alias runs the latest model of
    /// its family, so no version is named. In the order of the reply, so that no
    /// row moves under the pointer.
    static let aliases = [("opus", "Opus"), ("sonnet", "Sonnet"), ("fable", "Fable"), ("haiku", "Haiku")]
    static let documentedEfforts = ["low", "medium", "high", "xhigh", "max"]

    func discover(for agent: AgentID) async throws -> ModelCatalog {
        guard agent.isConfigured else { throw ProcessError.failed(agent.missingText) }
        guard ExecutableLocator.find("claude") != nil else { throw ProcessError.notFound("claude") }
        let catalog = await Task.detached(priority: .userInitiated) {
            ClaudeHandshake.run(agent, options: ClaudeHandshake.accountOnly, directory: NSTemporaryDirectory(), timeout: 20)
                .flatMap(Self.parse)
        }.value
        guard let catalog else { throw ProcessError.failed("Claude Code did not report its models.") }
        return catalog
    }

    func fallbackCatalog(for agent: AgentID) -> ModelCatalog? {
        let efforts = Self.documentedEfforts.map { EffortCopy.option($0) }
        let models = Self.aliases.map {
            ModelOption(id: $0.0, displayName: $0.1, detail: "Latest version", efforts: efforts,
                        defaultEffort: nil, isProviderDefault: false)
        }
        return ModelCatalog(provider: .claude, models: models, fetchedAt: Date(), source: .documented,
                            defaultModelEfforts: efforts, agentVersion: nil)
    }

    /// The models of an `initialize` reply. Its "default" entry is no row of
    /// its own: it tells which model runs when none is chosen.
    static func parse(_ reply: [String: Any]) -> ModelCatalog? {
        let entries = reply["models"] as? [[String: Any]] ?? []
        func efforts(_ entry: [String: Any]) -> [EffortOption] {
            (entry["supportedEffortLevels"] as? [String] ?? []).map { EffortCopy.option($0) }
        }
        let standard = entries.first { $0["value"] as? String == "default" }
        let standardID = standard?["resolvedModel"] as? String
        var models = entries.compactMap { entry -> ModelOption? in
            guard let value = entry["value"] as? String, value != "default" else { return nil }
            var id = entry["resolvedModel"] as? String ?? value
            if value.hasSuffix("[1m]"), !id.hasSuffix("[1m]") { id += "[1m]" }
            return ModelOption(id: id, displayName: entry["displayName"] as? String ?? id,
                               detail: entry["description"] as? String ?? "", efforts: efforts(entry),
                               defaultEffort: nil, isProviderDefault: false,
                               alias: value == id ? nil : value,
                               isOlder: entry["overflow"] as? Bool)
        }
        guard !models.isEmpty else { return nil }
        if let standardID, let index = models.firstIndex(where: { $0.id == standardID }) {
            models[index].isProviderDefault = true
        }
        return ModelCatalog(provider: .claude, models: models, fetchedAt: Date(), source: .live,
                            defaultModelEfforts: efforts(standard ?? entries[0]),
                            agentVersion: reply["claude_code_version"] as? String)
    }

    func defaults(for agent: AgentID, catalog: ModelCatalog?) -> AgentDefaults {
        var modelID: String?
        var effortID: String?
        if let dir = agent.claudeConfigDirectory,
           let data = try? Data(contentsOf: dir.appendingPathComponent("settings.json")),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            modelID = json["model"] as? String
            effortID = json["effortLevel"] as? String
        }
        let configured = modelID != nil
        modelID = modelID ?? catalog?.models.first(where: \.isProviderDefault)?.id
        let label = modelID.map { catalog?.model($0)?.displayName ?? $0 } ?? "Account default"
        return AgentDefaults(modelID: modelID, modelLabel: label, effortID: effortID, isConfigured: configured)
    }

    /// Conversations do not record the long context, so an account that has it
    /// as its default (`opus[1m]`) keeps it for models of that family.
    static func withContext(_ model: String, default standard: String?) -> String {
        guard let standard, standard.hasSuffix("[1m]"), !model.hasSuffix("[1m]"),
              model.contains(standard.dropLast(4)) else { return model }
        return model + "[1m]"
    }

    func launchArguments(model: String?, effort: String?) -> [String] {
        var args: [String] = []
        if let model { args += ["--model", model] }
        if let effort { args += ["--effort", effort] }
        return args
    }
}

/// Claude Code's control requests: `initialize` lists the account's models and
/// the commands of a project, `get_usage` its limits. No model call is made.
enum ClaudeHandshake {
    /// For questions about the account: only the user's settings, and no hooks, MCP servers or saved session.
    static let accountOnly = ["--no-session-persistence", "--strict-mcp-config", "--setting-sources", "user",
                              "--settings", SessionLauncher.quote(#"{"disableAllHooks":true}"#)]

    /// Blocks until the reply; nil when there is none.
    static func run(_ agent: AgentID, request name: String = "initialize", options: [String] = [], directory: String, timeout: TimeInterval) -> [String: Any]? {
        let binary = ExecutableLocator.find("claude") ?? "claude"
        let words = agent.executablePrefix.dropLast() + [SessionLauncher.quote(binary)]
            + ["-p --input-format stream-json --output-format stream-json --verbose"] + options
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", "exec " + words.joined(separator: " ")]
        process.currentDirectoryURL = URL(fileURLWithPath: directory)
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        guard (try? process.run()) != nil else { return nil }
        let stop = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: stop)
        defer { stop.cancel(); process.terminate() }

        // Claude expects `initialize` first.
        let names = name == "initialize" ? [name] : ["initialize", name]
        for (index, kind) in names.enumerated() {
            let request = #"{"type":"control_request","request_id":"\#(index + 1)","request":{"subtype":"\#(kind)"}}"# + "\n"
            try? input.fileHandleForWriting.write(contentsOf: Data(request.utf8))
        }
        var buffer = Data()
        while case let data = output.fileHandleForReading.availableData, !data.isEmpty {
            buffer.append(data)
            while let newline = buffer.firstIndex(of: 0x0A) {
                let line = buffer[buffer.startIndex..<newline]
                if let message = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                   message["type"] as? String == "control_response",
                   let reply = message["response"] as? [String: Any], reply["request_id"] as? String == "\(names.count)" {
                    // An older version refuses a request it does not know.
                    if let response = reply["response"] as? [String: Any] { return response }
                    if reply["subtype"] as? String == "error" { return nil }
                }
                buffer.removeSubrange(buffer.startIndex...newline)
            }
        }
        return nil
    }
}
