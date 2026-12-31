import Foundation

/// How much an agent may do before it asks. The raw values of Claude's modes
/// are Claude Code's own.
enum PermissionMode: String {
    case manual = "default", acceptEdits, plan, auto, bypass = "bypassPermissions"
    /// Can come from the account's settings, but is not offered.
    case dontAsk
    /// Reported by a newer Claude Code. Never sent to it.
    case unknown

    // Codex: a combination of approval policy, reviewer and sandbox.
    case readOnly, askForApproval, approveForMe, fullAccess
    // Copilot: `manual` and these two.
    case assisted, allowAll
    /// The account's own combination, unlike the four.
    case custom
    /// Whatever the account's setting is; Codex has not said it yet.
    case account

    static func offered(for provider: ProviderKind) -> [PermissionMode] {
        switch provider {
        case .claude: [.manual, .acceptEdits, .plan, .auto, .bypass]
        case .codex: [.readOnly, .askForApproval, .approveForMe, .fullAccess]
        case .copilot: [.manual, .assisted, .allowAll]
        case .gemini: [.manual, .acceptEdits, .plan, .auto]
        }
    }

    init(reported name: String) { self = Self.claude(name) ?? .unknown }

    private static func claude(_ name: String) -> PermissionMode? {
        PermissionMode(rawValue: name).flatMap { (offered(for: .claude) + [.dontAsk]).contains($0) ? $0 : nil }
    }

    /// The name to save, for one that can be chosen again. Nil means the account's setting.
    func saved(for provider: ProviderKind) -> String? { Self.offered(for: provider).contains(self) ? rawValue : nil }
    init?(saved name: String?, for provider: ProviderKind) {
        guard let mode = name.flatMap(PermissionMode.init(rawValue:)), Self.offered(for: provider).contains(mode) else { return nil }
        self = mode
    }

    /// Removes the limits.
    var isDangerous: Bool { self == .bypass || self == .fullAccess || self == .allowAll }

    /// The value of Copilot's `allow_all` option, or of Gemini's `mode`.
    func acpValue(for provider: ProviderKind) -> String {
        if provider == .gemini { return self == .acceptEdits ? "accept-edits" : rawValue }
        return switch self {
        case .assisted: "auto"
        case .allowAll: "on"
        default: "off"
        }
    }

    var title: String {
        switch self {
        case .manual: "Manual"
        case .assisted: "Assisted"
        case .allowAll: "Allow All"
        case .acceptEdits: "Accept edits"
        case .plan: "Plan"
        case .auto: "Auto"
        case .bypass: "Bypass permissions"
        case .dontAsk: "Don't ask"
        case .unknown: "Unknown mode"
        case .readOnly: "Read only"
        case .askForApproval: "Ask for approval"
        case .approveForMe: "Approve for me"
        case .fullAccess: "Full access"
        case .custom: "Custom"
        case .account: "Account setting"
        }
    }

    var detail: String {
        switch self {
        case .manual: "Asks before edits and most commands"
        case .assisted: "A reviewer model approves what it judges safe"
        case .allowAll: "Runs every tool without asking"
        case .acceptEdits: "Edits and deletes project files without asking"
        case .plan: "Explores and presents a plan before editing"
        case .auto: "Runs what it judges lower-risk, blocks the rest, rarely asks"
        case .bypass: "Runs even dangerous commands without asking"
        case .readOnly: "Reads files, asks before any change"
        case .askForApproval: "Edits project files, asks before anything beyond"
        case .approveForMe: "A reviewer agent answers most requests for you"
        case .fullAccess: "Runs everything without limits and without asking"
        case .custom: "The account's own setting"
        case .dontAsk, .unknown, .account: ""
        }
    }

    var symbol: String {
        switch self {
        case .manual, .askForApproval: "hand.raised"
        case .acceptEdits: "chevron.left.forwardslash.chevron.right"
        case .plan: "doc.text"
        case .auto: "a.circle"
        case .bypass, .fullAccess, .allowAll: "shield.slash"
        case .dontAsk: "nosign"
        case .unknown: "questionmark.circle"
        case .readOnly: "eye"
        case .approveForMe, .assisted: "checkmark.shield"
        case .custom, .account: "slider.horizontal.3"
        }
    }

    /// The mode in the account's own settings, which are only read. Codex must
    /// be asked: until `askCodex` has the answer, this is `account`. Nil for an
    /// agent that has no such modes.
    @MainActor
    static func accountSetting(for agent: AgentID, in directory: String) -> PermissionMode? {
        guard agent.isConfigured else { return nil }
        if agent.provider == .codex { return codexSettings[key(agent, directory)] ?? .account }
        return agent.claudeConfigDirectory.map { setting(in: $0.appendingPathComponent("settings.json")) }
    }

    /// The last answers of Codex. They depend on the folder as well.
    @MainActor private static var codexSettings: [String: PermissionMode] = [:]
    /// Tabs of the same project share one question.
    @MainActor private static var questions: [String: Task<PermissionMode?, Never>] = [:]
    private static func key(_ agent: AgentID, _ directory: String) -> String { "\(agent.rawValue) \(directory)" }

    /// The level that Codex itself reports for the account and the folder. Nil
    /// if it does not answer.
    @MainActor
    static func askCodex(_ agent: AgentID, in directory: String) async -> PermissionMode? {
        let key = key(agent, directory)
        if let running = questions[key] { return await running.value }
        let environment = agent.processEnvironment
        let question = Task.detached { () -> PermissionMode? in
            guard let codex = ExecutableLocator.find("codex") else { return nil }
            return try? AppServerSession.run(codexPath: codex, environment: environment, directory: directory, timeout: 20) { call in
                // Never saved, and without the folder; see `CodexChat.startThread`.
                PermissionMode(codex: try call("thread/start", ["ephemeral": true]))
            }
        }
        questions[key] = question
        let answer = await question.value
        questions[key] = nil
        codexSettings[key] = answer
        return answer
    }

    /// Claude Code starts in Manual without a mode, or with one it does not know.
    static func setting(in file: URL) -> PermissionMode {
        guard let data = try? Data(contentsOf: file),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let name = (json["permissions"] as? [String: Any])?["defaultMode"] as? String,
              let mode = claude(name) else { return .manual }
        return mode
    }
}

// MARK: Codex

extension PermissionMode {
    /// From what Codex reports about a conversation.
    init(codex result: [String: Any]) {
        let sandbox = ((result["sandbox"] ?? result["sandboxPolicy"]) as? [String: Any])?["type"] as? String
        switch (result["approvalPolicy"] as? String, result["approvalsReviewer"] as? String, sandbox) {
        case ("on-request", "user", "readOnly"): self = .readOnly
        case ("on-request", "user", "workspaceWrite"): self = .askForApproval
        case ("on-request", "auto_review", "workspaceWrite"): self = .approveForMe
        case ("never", _, "dangerFullAccess"): self = .fullAccess
        default: self = .custom
        }
    }

    /// For the start of a conversation. Nil for a level that only the account has.
    /// The reviewer is named, because Codex may otherwise approve its own requests.
    var codexStart: [String: Any]? {
        switch self {
        case .readOnly: ["approvalPolicy": "on-request", "approvalsReviewer": "user", "sandbox": "read-only"]
        case .askForApproval: ["approvalPolicy": "on-request", "approvalsReviewer": "user", "sandbox": "workspace-write"]
        case .approveForMe: ["approvalPolicy": "on-request", "approvalsReviewer": "auto_review", "sandbox": "workspace-write"]
        case .fullAccess: ["approvalPolicy": "never", "approvalsReviewer": "user", "sandbox": "danger-full-access"]
        default: nil
        }
    }

    /// The same for a message, where Codex wants the sandbox in full.
    func codexTurn(workspace: [String: Any]?) -> [String: Any]? {
        guard var values = codexStart, let sandbox = values.removeValue(forKey: "sandbox") as? String else { return nil }
        switch sandbox {
        case "read-only": values["sandboxPolicy"] = ["type": "readOnly"]
        case "danger-full-access": values["sandboxPolicy"] = ["type": "dangerFullAccess"]
        // ponytail: more folders or network from the account's config are missing if the chat
        // began without them. That only asks more often; `config/read` has them.
        default: values["sandboxPolicy"] = workspace ?? ["type": "workspaceWrite"]
        }
        return values
    }

    /// The reported values again, to continue a conversation with them.
    static func codexStart(like result: [String: Any]) -> [String: Any]? {
        let modes = ["readOnly": "read-only", "workspaceWrite": "workspace-write", "dangerFullAccess": "danger-full-access"]
        guard let policy = result["approvalPolicy"], let reviewer = result["approvalsReviewer"],
              let sandbox = ((result["sandbox"] as? [String: Any])?["type"] as? String).flatMap({ modes[$0] }) else { return nil }
        return ["approvalPolicy": policy, "approvalsReviewer": reviewer, "sandbox": sandbox]
    }
}
