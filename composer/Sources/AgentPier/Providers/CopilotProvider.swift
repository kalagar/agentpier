import Foundation

/// Copilot uses its own default model unless a model was selected.
struct CopilotProvider: ModelProvider {
    /// Use the saved Copilot sign-in, with no inherited token or gh fallback.
    static func environment(_ parent: [String: String] = ProcessInfo.processInfo.environment) -> [String: String] {
        let overrides: Set<String> = ["COPILOT_GITHUB_TOKEN", "GH_TOKEN", "GITHUB_TOKEN", "COPILOT_PROVIDERS_CONFIG"]
        var environment = parent.filter { !overrides.contains($0.key) && !$0.key.hasPrefix("COPILOT_PROVIDER_") }
        environment["PATH"] = "/usr/bin:/bin"
        return environment
    }
    let kind: ProviderKind = .copilot

    private var catalog: ModelCatalog {
        let auto = ModelOption(id: "auto", displayName: "Auto", detail: "Copilot chooses the model", efforts: [],
                               defaultEffort: nil, isProviderDefault: false)
        return ModelCatalog(provider: kind, models: [auto], fetchedAt: Date(), source: .documented, defaultModelEfforts: [])
    }

    /// Asks Copilot for its models, and each model for its effort levels. Sends no message.
    func discover(for agent: AgentID) async throws -> ModelCatalog {
        try await Task.detached {
            try CopilotACP.run(timeout: 20) { call, _ in
                let chat = try call("session/new", ["cwd": CopilotACP.scratch, "mcpServers": []])
                guard let id = chat["sessionId"] as? String, let listed = Self.option("model", in: chat) else {
                    throw ProcessError.failed("Copilot did not list its models.")
                }
                var models: [ModelOption] = [], seen: Set<String> = []
                for entry in listed.values where seen.insert(entry.value).inserted {
                    // A model that cannot be selected is listed without effort levels.
                    // A timeout or a lost connection fails the whole list, so it is not saved half.
                    var selected: [String: Any]?
                    do {
                        if entry.value != "auto" {
                            selected = try call("session/set_config_option",
                                                ["sessionId": id, "configId": "model", "value": entry.value])
                        }
                    } catch is CopilotError {}
                    let effort = selected.flatMap { Self.option("reasoning_effort", in: $0) }
                    let efforts = (effort?.values ?? []).map {
                        var option = EffortCopy.option($0.value, detail: $0.detail)
                        option.isSpecialMode = false
                        return option
                    }
                    models.append(ModelOption(id: entry.value, displayName: entry.name, detail: entry.detail, efforts: efforts,
                                              defaultEffort: effort?.current, isProviderDefault: false))
                }
                _ = try? call("session/close", ["sessionId": id])
                return ModelCatalog(provider: .copilot, models: models, fetchedAt: Date(), source: .live, defaultModelEfforts: [])
            }
        }.value
    }

    private typealias Choice = (value: String, name: String, detail: String)

    private static func option(_ id: String, in result: [String: Any]) -> (current: String?, values: [Choice])? {
        guard let option = (result["configOptions"] as? [[String: Any]])?.first(where: { $0["id"] as? String == id }) else { return nil }
        let values: [Choice] = (option["options"] as? [[String: Any]] ?? []).compactMap {
            guard let value = $0["value"] as? String else { return nil }
            return (value, $0["name"] as? String ?? value, $0["description"] as? String ?? "")
        }
        return (option["currentValue"] as? String, values)
    }

    func fallbackCatalog(for agent: AgentID) -> ModelCatalog? { catalog }
    func defaults(for agent: AgentID, catalog: ModelCatalog?) -> AgentDefaults {
        AgentDefaults(modelID: "auto", modelLabel: "Auto", effortID: nil)
    }
    func launchArguments(model: String?, effort: String?) -> [String] { [] }
}

struct CopilotError: LocalizedError {
    var code: Int
    var message: String
    var errorDescription: String? { message }
}

/// A short connection for questions that send no message to a model.
enum CopilotACP {
    typealias Call = (_ method: String, _ params: [String: Any]) throws -> [String: Any]

    /// Where a question needs a folder, but no project takes part.
    static var scratch: String { FileManager.default.temporaryDirectory.path }

    /// Starts Copilot, runs `body` and stops it. Blocks, so not for the main thread.
    /// `body` also gets the updates that arrived so far.
    static func run<T>(directory: String? = nil, timeout: TimeInterval,
                       _ body: (Call, _ updates: () -> [[String: Any]]) throws -> T) throws -> T {
        guard let executable = ExecutableLocator.find("copilot") else { throw ProcessError.notFound("copilot") }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = ["--acp", "--stdio", "--no-auto-update"]
        process.currentDirectoryURL = URL(fileURLWithPath: directory ?? scratch)
        process.environment = CopilotProvider.environment()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        defer {
            try? input.fileHandleForWriting.close()
            if process.isRunning { process.terminate() }
        }
        let reader = LineReader(handle: output.fileHandleForReading)
        let deadline = Date().addingTimeInterval(timeout)
        var requestID = 0
        var updates: [[String: Any]] = []

        func send(_ method: String, _ params: [String: Any]) throws -> [String: Any] {
            requestID += 1
            var data = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": requestID, "method": method, "params": params])
            data.append(0x0A)
            try input.fileHandleForWriting.write(contentsOf: data)
            while let line = reader.nextLine(until: deadline) {
                guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
                if object["method"] as? String == "session/update",
                   let update = (object["params"] as? [String: Any])?["update"] as? [String: Any] { updates.append(update) }
                guard object["method"] == nil, object["id"] as? Int == requestID else { continue }
                if let error = object["error"] as? [String: Any] {
                    throw CopilotError(code: error["code"] as? Int ?? 0, message: error["message"] as? String ?? "request failed")
                }
                return object["result"] as? [String: Any] ?? [:]
            }
            if Date() < deadline { throw ProcessError.failed("Copilot stopped before it answered.") }
            throw ProcessError.timedOut("Copilot")
        }

        _ = try send("initialize", ["protocolVersion": 1, "clientCapabilities": [String: Any]()])
        return try body(send, { updates })
    }
}
