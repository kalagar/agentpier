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
        return try await Task.detached(priority: .userInitiated) {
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
                         level: used >= 90 ? .critical : used >= 75 ? .high : .normal)
        }
        guard !limits.isEmpty else { return nil }
        plan = Self.planName(rates["planType"])
    }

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
