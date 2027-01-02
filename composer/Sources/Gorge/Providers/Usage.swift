import Foundation

/// How much of its plan an account has used, as its own CLI reports it.
struct Usage: Equatable, Sendable {
    struct Limit: Equatable, Sendable, Identifiable {
        enum Level: Sendable { case normal, high, critical }
        let title: String
        /// 0 to 100, rounded as the CLI does.
        let percent: Int
        var resets: Date?
        var level = Level.normal
        var id: String { title }
    }

    struct Share: Equatable, Sendable {
        let name: String
        let percent: Int
        var detail: String?
    }

    /// What used the plan in some time, from the sessions on this Mac.
    struct Activity: Equatable, Sendable {
        var requests = 0
        var sessions = 0
        var tips: [Share] = []
        var skills: [Share] = []
        var plugins: [Share] = []
        var servers: [Share] = []
        var subagents: [Share] = []
    }

    /// As in "Team".
    var plan: String?
    var limits: [Limit] = []
    /// Only Claude reports these.
    var day: Activity?
    var week: Activity?

    /// What opens the usage in a chat, for both providers.
    static func isCommand(_ text: String) -> Bool {
        text.trimmingCharacters(in: .whitespacesAndNewlines) == "/usage"
    }

    struct Unavailable: LocalizedError {
        var errorDescription: String? { "Usage is not available right now." }
    }

    /// Asks the CLI with the account's own sign-in. Nothing is sent to a model,
    /// and no token is read.
    static func load(_ agent: AgentID) async throws -> Usage {
        // Without its own home folder, an unknown account would show another one's usage.
        guard agent.isConfigured else { throw ProcessError.failed(agent.missingText) }
        if agent.provider == .gemini { return try await loadGemini() }
        return try await Task.detached(priority: .userInitiated) {
            if agent.provider == .copilot {
                guard let usage = Usage(copilot: try copilotQuota(timeout: 30)) else { throw Unavailable() }
                return usage
            }
            if agent.provider == .claude {
                guard let reply = ClaudeHandshake.run(agent, request: "get_usage", options: ClaudeHandshake.accountOnly,
                                                      directory: NSTemporaryDirectory(), timeout: 30),
                      let usage = Usage(claude: reply) else { throw Unavailable() }
                return usage
            }
            guard let path = ExecutableLocator.find("codex") else { throw ProcessError.notFound("codex") }
            let reply = try AppServerSession.run(codexPath: path, environment: agent.processEnvironment, timeout: 30) { call in
                try call("account/rateLimits/read", [:])
            }
            guard let usage = Usage(codex: reply) else { throw Unavailable() }
            return usage
        }.value
    }

    private static func loadGemini() async throws -> Usage {
        guard let path = ExecutableLocator.find("agy") else { throw ProcessError.notFound("agy") }
        let out = try await ProcessRunner.run(path, ["usage", "--json"], environment: GeminiProvider.environment(), timeout: 30)
        guard out.status == 0,
              let reply = (try? JSONSerialization.jsonObject(with: Data(out.stdout.utf8))) as? [String: Any],
              let usage = Usage(gemini: reply) else { throw Unavailable() }
        return usage
    }

    /// `account.getQuota` of Copilot's server mode, the one its SDK uses. ACP does not have it.
    private static func copilotQuota(timeout: TimeInterval) throws -> [String: Any] {
        guard let path = ExecutableLocator.find("copilot") else { throw ProcessError.notFound("copilot") }
        let process = Process(), input = Pipe(), output = Pipe()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = ["--headless", "--stdio", "--no-auto-update"]
        process.currentDirectoryURL = URL(fileURLWithPath: ACP.scratch)
        process.environment = CopilotProvider.environment()
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        // Ends the read below, also when Copilot says nothing.
        let stop = DispatchWorkItem { process.terminate() }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: stop)
        defer {
            stop.cancel()
            try? input.fileHandleForWriting.close()
            if process.isRunning { process.terminate() }
        }
        let body = try JSONSerialization.data(withJSONObject: ["jsonrpc": "2.0", "id": 1, "method": "account.getQuota", "params": [String: Any]()])
        try input.fileHandleForWriting.write(contentsOf: Data("Content-Length: \(body.count)\r\n\r\n".utf8) + body)
        var received = Data()
        while true {
            let chunk = output.fileHandleForReading.availableData
            guard !chunk.isEmpty else { throw Unavailable() }
            received.append(chunk)
            if let reply = message(id: 1, in: received) {
                guard let result = reply["result"] as? [String: Any] else { throw Unavailable() }
                return result
            }
        }
    }

    /// The reply with this id among the complete `Content-Length` messages.
    static func message(id: Int, in data: Data) -> [String: Any]? {
        var rest = data[...]
        while let head = rest.range(of: Data("\r\n\r\n".utf8)) {
            let header = String(decoding: rest[..<head.lowerBound], as: UTF8.self)
            guard let length = header.split(separator: ":").last.flatMap({ Int($0.trimmingCharacters(in: .whitespaces)) }),
                  let end = rest.index(head.upperBound, offsetBy: length, limitedBy: rest.endIndex) else { return nil }
            if let object = (try? JSONSerialization.jsonObject(with: Data(rest[head.upperBound..<end]))) as? [String: Any],
               object["id"] as? Int == id, object["method"] == nil { return object }
            rest = rest[end...]
        }
        return nil
    }
}

// MARK: Replies

extension Usage {
    /// The reply to Claude Code's `get_usage`. Nil when it has no limits, which
    /// must not look like an unused plan.
    init?(claude reply: [String: Any]) {
        let rates = reply["rate_limits"] as? [String: Any] ?? [:]
        limits = (rates["limits"] as? [[String: Any]] ?? []).compactMap(Self.claudeLimit)
        if limits.isEmpty { // Reported by every version.
            limits = [("five_hour", "5-hour limit"), ("seven_day", "Weekly limit")].compactMap { key, title in
                guard let window = rates[key] as? [String: Any], let used = Self.percent(window["utilization"]) else { return nil }
                return Limit(title: title, percent: used, resets: Self.date(window["resets_at"]))
            }
        }
        guard !limits.isEmpty else { return nil }
        plan = Self.planName(reply["subscription_type"])
        let behaviors = reply["behaviors"] as? [String: Any]
        day = (behaviors?["day"] as? [String: Any]).map(Activity.init)
        week = (behaviors?["week"] as? [String: Any]).map(Activity.init)
    }

    /// The reply to Codex's `account/rateLimits/read`.
    init?(codex reply: [String: Any]) {
        guard let rates = reply["rateLimits"] as? [String: Any] else { return nil }
        limits = ["primary", "secondary"].compactMap { key in
            guard let window = rates[key] as? [String: Any], let used = Self.percent(window["usedPercent"]) else { return nil }
            return Limit(title: Self.title(minutes: (window["windowDurationMins"] as? NSNumber)?.intValue), percent: used,
                         resets: (window["resetsAt"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) },
                         level: Self.level(used))
        }
        guard !limits.isEmpty else { return nil }
        plan = Self.planName(rates["planType"])
    }

    /// The reply of `agy usage --json`.
    init?(gemini reply: [String: Any]) {
        let data = (reply["command"] as? [String: Any])?["data"] as? [String: Any]
        let groups = data?["groups"] as? [[String: Any]] ?? []
        limits = groups.flatMap { group in
            (group["buckets"] as? [[String: Any]] ?? []).compactMap { bucket -> Limit? in
                guard let left = (bucket["remaining_fraction"] as? NSNumber)?.doubleValue,
                      let used = Self.percent(NSNumber(value: (1 - left) * 100)) else { return nil }
                var title = switch bucket["window"] as? String {
                case "weekly": "Weekly limit"
                case "5h", "five_hour": "5-hour limit"
                case "daily": "Daily limit"
                default: "Limit"
                }
                if groups.count > 1, let name = group["name"] as? String { title += " · " + name }
                return Limit(title: title, percent: used, resets: Self.date(bucket["reset_time"]), level: Self.level(used))
            }
        }
        guard !limits.isEmpty else { return nil }
    }

    /// The reply to Copilot's `account.getQuota`. Unlimited quotas are left out.
    init?(copilot reply: [String: Any]) {
        let quotas = reply["quotaSnapshots"] as? [String: [String: Any]] ?? [:]
        limits = quotas.sorted { $0.key < $1.key }.compactMap { key, quota in
            guard quota["isUnlimitedEntitlement"] as? Bool != true,
                  let left = (quota["remainingPercentage"] as? NSNumber)?.doubleValue,
                  let used = Self.percent(NSNumber(value: 100 - left)) else { return nil }
            let title = switch key {
            case "premium_interactions": quota["tokenBasedBilling"] as? Bool == true ? "AI credits" : "Premium requests"
            case "chat": "Chat"
            case "completions": "Completions"
            default: key.replacingOccurrences(of: "_", with: " ").capitalized
            }
            return Limit(title: title, percent: used, resets: Self.date(quota["resetDate"]), level: Self.level(used))
        }
        guard !limits.isEmpty else { return nil }
    }

    /// For the CLIs that report no severity.
    private static func level(_ used: Int) -> Limit.Level { used >= 90 ? .critical : used >= 75 ? .high : .normal }

    private static func claudeLimit(_ entry: [String: Any]) -> Limit? {
        guard let used = percent(entry["percent"]) else { return nil }
        var title: String
        switch entry["group"] as? String {
        case "session": title = "5-hour limit"
        case "weekly": title = "Weekly limit"
        default: return nil
        }
        // A limit for one model only.
        if let scope = entry["scope"] as? [String: Any] {
            let model = scope["model"] as? [String: Any] ?? scope
            title += " · " + (model["display_name"] as? String ?? "some models")
        }
        let level: Limit.Level = switch entry["severity"] as? String {
        case nil, "normal": .normal
        case "critical": .critical
        default: .high
        }
        return Limit(title: title, percent: used, resets: date(entry["resets_at"]), level: level)
    }

    private static func title(minutes: Int?) -> String {
        switch minutes {
        case nil: "Limit"
        case 10080: "Weekly limit"
        case let minutes? where minutes % 1440 == 0: "\(minutes / 1440)-day limit"
        case let minutes?: "\(max(1, minutes / 60))-hour limit"
        }
    }

    private static func planName(_ value: Any?) -> String? {
        (value as? String).flatMap { $0.isEmpty || $0 == "unknown" ? nil : $0.replacingOccurrences(of: "_", with: " ").capitalized }
    }

    fileprivate static func percent(_ value: Any?) -> Int? {
        (value as? NSNumber).map { min(100, max(0, Int($0.doubleValue.rounded()))) }
    }

    private static func date(_ value: Any?) -> Date? {
        guard let text = value as? String else { return nil }
        let parser = ISO8601DateFormatter()
        if let date = parser.date(from: text) { return date }
        parser.formatOptions.insert(.withFractionalSeconds)
        return parser.date(from: text)
    }
}

extension Usage.Activity {
    init(_ entry: [String: Any]) {
        func shares(_ key: String, name: String = "name") -> [Usage.Share] {
            (entry[key] as? [[String: Any]] ?? []).compactMap { row in
                guard let title = row[name] as? String, let percent = Usage.percent(row["pct"]) else { return nil }
                return Usage.Share(name: title, percent: percent, detail: row["detail"] as? String)
            }
        }
        requests = (entry["request_count"] as? NSNumber)?.intValue ?? 0
        sessions = (entry["session_count"] as? NSNumber)?.intValue ?? 0
        tips = shares("recommendations", name: "title")
        skills = shares("skills")
        plugins = shares("plugins")
        servers = shares("mcp_servers")
        subagents = shares("agents")
    }
}

extension Usage.Limit {
    /// "Resets today at 06:10", in the Mac's time zone and style.
    func resetText(now: Date = .now, calendar: Calendar = .current) -> String? {
        guard let resets else { return nil }
        let time = resets.formatted(date: .omitted, time: .shortened)
        if calendar.isDate(resets, inSameDayAs: now) { return "Resets today at \(time)" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(resets, inSameDayAs: tomorrow) {
            return "Resets tomorrow at \(time)"
        }
        let near = resets.timeIntervalSince(now) < 6 * 86_400
        let day = near ? resets.formatted(.dateTime.weekday(.abbreviated)) : resets.formatted(.dateTime.day().month(.abbreviated))
        return "Resets \(day) at \(time)"
    }
}
