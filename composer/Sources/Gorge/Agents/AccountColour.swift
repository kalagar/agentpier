import Observation
import AppKit
import SwiftUI

/// The fixed set of colours for accounts, in the order of the menu in Settings.
enum AccountColour: String, CaseIterable, Identifiable, Sendable {
    case orange, yellow, green, blue, purple, pink, silver

    var id: Self { self }
    var name: String { rawValue.capitalized }

    var color: Color {
        switch self {
        case .orange: Theme.Palette.accountOrange
        case .yellow: Theme.Palette.accountYellow
        case .green: Theme.Palette.accountGreen
        case .blue: Theme.Palette.accountBlue
        case .purple: Theme.Palette.accountPurple
        case .pink: Theme.Palette.accountPink
        case .silver: Theme.Palette.accountSilver
        }
    }

    /// For menus, which draw a symbol in the text's colour.
    var swatch: NSImage {
        let image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(paletteColors: [NSColor(color)])) ?? NSImage()
        image.isTemplate = false
        return image
    }

    /// Of the installer's accounts, also after one was removed.
    private static let fixed: [String: AccountColour] = [
        "claude-personal": .orange, "claude-work": .blue, "codex": .green, "codex-work": .yellow,
    ]

    /// The colours of the listed accounts before any choice, all different.
    /// Copilot's purple is given away last.
    static func starting(for accounts: [AccountConfig]) -> [String: AccountColour] {
        var colours = fixed.filter { id, _ in accounts.contains { $0.id == id } }
        for account in accounts where colours[account.id] == nil {
            let first = usual(account.provider)
            let order = first + allCases.filter { $0 != .purple } + [.purple]
            // ponytail: from the eighth account on, colours repeat; the set has seven.
            colours[account.id] = order.first { !colours.values.contains($0) } ?? first[0]
        }
        return colours
    }

    /// Before any choice.
    static func starting(of agent: AgentID) -> AccountColour {
        starting(for: AccountRegistry.accounts)[agent.rawValue] ?? fixed[agent.rawValue] ?? usual(agent.provider)[0]
    }

    private static func usual(_ provider: ProviderKind) -> [AccountColour] {
        switch provider {
        case .claude: [.orange, .blue]
        case .codex: [.green, .yellow]
        case .copilot: [.purple]
        case .gemini: [.pink]
        }
    }
}

/// The colours chosen in Settings. One value for the whole app: SwiftUI redraws
/// every view that shows an account when it changes.
@Observable
final class AccountColours {
    static let shared = AccountColours(saved: PreferencesStore().data.accountColours) {
        PreferencesStore().recordColour($0, for: $1)
    }

    /// By account id. Set directly only by the self-check.
    var chosen: [String: AccountColour]
    @ObservationIgnored private let save: (AccountColour, AgentID) -> Void

    init(saved: SavedColours?, save: @escaping (AccountColour, AgentID) -> Void = { _, _ in }) {
        chosen = (saved?.names ?? [:]).compactMapValues(AccountColour.init)
        self.save = save
    }

    func colour(of agent: AgentID) -> AccountColour {
        chosen[agent.rawValue] ?? AccountColour.starting(of: agent)
    }

    func choose(_ colour: AccountColour, for agent: AgentID) {
        chosen[agent.rawValue] = colour
        save(colour, agent)
    }
}
