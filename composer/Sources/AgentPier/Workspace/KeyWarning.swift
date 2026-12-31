import SwiftUI

private typealias Palette = Theme.Palette

/// Where the API key comes from that Claude reports for an account in a folder.
/// Only the source's name, never the key.
@MainActor
@Observable
final class KeySources {
    static let shared = KeySources()
    private var sources: [String: String] = [:]

    func source(_ agent: AgentID, _ directory: String) -> String? { sources[agent.rawValue + "\n" + directory] }

    /// Of an `initialize` reply. One without `account` says nothing.
    func note(_ reply: [String: Any], agent: AgentID, directory: String) {
        guard let account = reply["account"] as? [String: Any] else { return }
        let source = account["apiKeySource"] as? String
        sources[agent.rawValue + "\n" + directory] = source == "none" ? nil : source
    }
}

/// The line above a message box whose messages are billed to an API key.
struct KeyWarning: View {
    let agent: AgentID
    let directory: String

    var body: some View {
        if let source = KeySources.shared.source(agent, directory) {
            Label("Billed to an API key (\(source)), not your Claude plan.", systemImage: "exclamationmark.triangle")
                .font(Theme.Typeface.caption)
                .foregroundStyle(Palette.warning)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
