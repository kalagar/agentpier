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

    func discover(for agent: AgentID) async throws -> ModelCatalog { catalog }
    func fallbackCatalog(for agent: AgentID) -> ModelCatalog? { catalog }
    func defaults(for agent: AgentID, catalog: ModelCatalog?) -> AgentDefaults {
        AgentDefaults(modelID: "auto", modelLabel: "Auto", effortID: nil)
    }
    func launchArguments(model: String?, effort: String?) -> [String] { [] }
}
