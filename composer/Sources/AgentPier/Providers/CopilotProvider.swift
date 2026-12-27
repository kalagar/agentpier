import Foundation

/// The choices of the Copilot preview, as in its Figma frame. Nothing is asked
/// or started: Copilot is not connected yet.
struct CopilotProvider: ModelProvider {
    static let notConnected = "Copilot is not connected yet"
    let kind: ProviderKind = .copilot

    private var catalog: ModelCatalog {
        let auto = ModelOption(id: "auto", displayName: "Auto", detail: "Copilot chooses the model", efforts: [],
                               defaultEffort: "high", isProviderDefault: false)
        return ModelCatalog(provider: kind, models: [auto], fetchedAt: Date(), source: .documented, defaultModelEfforts: [])
    }

    func discover(for agent: AgentID) async throws -> ModelCatalog { catalog }
    func fallbackCatalog(for agent: AgentID) -> ModelCatalog? { catalog }
    func defaults(for agent: AgentID, catalog: ModelCatalog?) -> AgentDefaults {
        AgentDefaults(modelID: "auto", modelLabel: "Auto", effortID: nil)
    }
    func launchArguments(model: String?, effort: String?) -> [String] { [] }
}
