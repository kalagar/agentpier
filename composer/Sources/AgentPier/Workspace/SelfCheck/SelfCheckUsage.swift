import Foundation

extension SessionHistory {
    /// The usage replies of both CLIs, and the command that opens them.
    @MainActor
    static func checkUsage() {
        func object(_ text: String) -> [String: Any] {
            try! JSONSerialization.jsonObject(with: Data(text.utf8)) as! [String: Any]
        }
        let claude = Usage(claude: object("""
        {"subscription_type":"team","rate_limits":{"limits":[
          {"kind":"session","group":"session","percent":5,"severity":"normal","resets_at":"2026-12-28T05:10:00+00:00","scope":null},
          {"kind":"weekly_all","group":"weekly","percent":91.6,"severity":"critical","resets_at":"2026-12-30T03:00:00.123+00:00"},
          {"kind":"weekly_scoped","group":"weekly","percent":7,"severity":"normal","resets_at":null,"scope":{"model":{"display_name":"Opus"}}},
          {"kind":"new","group":"other","percent":1}]},
         "behaviors":{"day":{"request_count":3,"session_count":1,"recommendations":[{"pct":85,"title":"Tip","detail":"why"}],
           "skills":[{"name":"figma:use","pct":4}],"plugins":[],"mcp_servers":[{"name":"m","pct":2}],"agents":[{"name":"a","pct":1}]},"week":{}}}
        """))!
        precondition(claude.plan == "Team" && claude.limits.map(\.title) == ["5-hour limit", "Weekly limit", "Weekly limit · Opus"])
        precondition(claude.limits.map(\.percent) == [5, 92, 7] && claude.limits.map(\.level) == [.normal, .critical, .normal])
        precondition(claude.limits[0].resets == Date(timeIntervalSince1970: 1_798_434_600) && claude.limits[1].resets != nil)
        precondition(claude.day == Usage.Activity(requests: 3, sessions: 1, tips: [.init(name: "Tip", percent: 85, detail: "why")],
                                                  skills: [.init(name: "figma:use", percent: 4)], plugins: [],
                                                  servers: [.init(name: "m", percent: 2)], subagents: [.init(name: "a", percent: 1)]))
        precondition(claude.week == Usage.Activity())
        // An older reply, and one without limits, which must not look like 0%.
        precondition(Usage(claude: object(#"{"rate_limits":{"five_hour":{"utilization":12},"seven_day":null}}"#))?.limits.map(\.percent) == [12])
        precondition(Usage(claude: object(#"{"rate_limits_available":false,"rate_limits":null}"#)) == nil)

        let codex = Usage(codex: object("""
        {"rateLimits":{"planType":"plus","primary":{"usedPercent":80,"windowDurationMins":300,"resetsAt":1798435615},
          "secondary":{"usedPercent":0,"windowDurationMins":10080,"resetsAt":null}}}
        """))!
        precondition(codex.plan == "Plus" && codex.day == nil && codex.limits == [
            .init(title: "5-hour limit", percent: 80, resets: Date(timeIntervalSince1970: 1_798_435_615), level: .high),
            .init(title: "Weekly limit", percent: 0)])
        precondition(Usage(codex: [:]) == nil)

        // The time itself follows the Mac's settings.
        let calendar = Calendar.current, noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: .now)!
        func reset(_ days: Int) -> String {
            Usage.Limit(title: "", percent: 0, resets: calendar.date(byAdding: .day, value: days, to: noon)).resetText(now: noon)!
        }
        precondition(reset(0).hasPrefix("Resets today at ") && reset(1).hasPrefix("Resets tomorrow at ") && reset(3) != reset(10))

        precondition(Usage.isCommand(" /usage \n") && !Usage.isCommand("/usage now") && !Usage.isCommand("usage"))
        // In a new chat, the command opens the usage and starts nothing.
        let setup = ComposerModel(agent: .fallback, project: Project(path: NSTemporaryDirectory(), lastOpened: nil, isFavorite: false))
        var shown: AgentID?
        setup.onUsage = { shown = $0 }
        setup.onLaunch = { _ in preconditionFailure("launched") }
        setup.prompt = "/usage "
        setup.start()
        precondition(shown == setup.agent && setup.prompt.isEmpty && !setup.isLaunching)
    }
}
