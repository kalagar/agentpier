import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// Logos and colours, changing the account of a new tab, and the Copilot
    /// preview, under which nothing may start.
    @MainActor
    static func checkProviders() {
        func rgb(_ color: Color) -> [Double] {
            let color = NSColor(color).usingColorSpace(.sRGB)!
            return [color.redComponent, color.greenComponent, color.blueComponent].map(Double.init)
        }
        func hex(_ color: Color) -> String {
            "#" + rgb(color).map { String(format: "%02X", Int(($0 * 255).rounded())) }.joined()
        }
        func shows(_ agent: AgentID, _ mark: BrandMark, _ colour: String) -> Bool {
            agent.mark == mark && hex(agent.accent) == colour
        }

        let accounts = AccountRegistry.accounts
        let remembered = AccountRegistry.remembered
        let chosen = AccountColours.shared.chosen
        defer {
            (AccountRegistry.accounts, AccountRegistry.remembered, AccountColours.shared.chosen) = (
                accounts, remembered, chosen
            )
        }
        AccountColours.shared.chosen = [:]
        let copilot = AgentID.copilotPreview

        // The set, and the installer's accounts before any choice.
        precondition(
            AccountColour.allCases.map { "\($0.name) \(hex($0.color))" } == [
                "Orange #E88952", "Yellow #E0B83F", "Green #10A37F",
                "Blue #38BDF8", "Purple #9B7BFF", "Pink #F07AB8", "Silver #C3C9D4",
            ])
        precondition(
            AccountRegistry.builtIn.map(\.label) == ["Claude Personal", "Claude Work", "Codex"])
        AccountRegistry.accounts =
            AccountRegistry.builtIn + [AccountConfig(id: "codex-work", provider: .codex)]
        let installed = AgentID.allCases
        precondition(
            (installed + [copilot]).map(\.colour) == [.orange, .blue, .green, .yellow, .purple])
        precondition(installed.map(\.mark) == [.claude, .claude, .codex, .codex])

        // A choice counts for one account, also when another one has that colour.
        var saves: [String] = []
        let colours = AccountColours(saved: nil) { saves.append("\($1.rawValue) \($0.rawValue)") }
        colours.choose(.orange, for: installed[1])
        precondition(
            installed.map(colours.colour) == [.orange, .orange, .green, .yellow]
                && saves == ["claude-work orange"])

        // Saved colours, also edited by hand: a bad one never costs the others or the rest of the file.
        func opened(_ value: String) -> [AccountColour] {
            let file = Data(
                #"{"version":1,"recents":[],"favorites":["/a"],"agentPreferences":{},"projectPreferences":{},"accountColours":\#(value)}"#
                    .utf8)
            let data = try! JSONDecoder().decode(PreferencesData.self, from: file)
            let again = try! JSONDecoder().decode(
                PreferencesData.self, from: JSONEncoder().encode(data))
            precondition(
                data.favorites == ["/a"]
                    && again.accountColours?.names == data.accountColours?.names)
            return installed.map(AccountColours(saved: again.accountColours).colour)
        }
        precondition(
            opened(#"{"claude-work":"pink","codex":"silver"}"#) == [
                .orange, .pink, .silver, .yellow,
            ])
        precondition(
            opened(
                ##"{"claude-work":"teal","claude-personal":"#FF0000","codex":7,"codex-work":"pink"}"##
            ) == [.orange, .blue, .green, .pink])
        precondition(
            ["null", "[]", "\"pink\"", "{}"].allSatisfy {
                opened($0) == [.orange, .blue, .green, .yellow]
            })

        // As read from an accounts file, with names and toolbar colours of its own.
        let file = try! JSONDecoder().decode(
            [AccountConfig].self,
            from: Data(
                """
                [{"id":"one","provider":"claude","label":"Claude 5X","accent":"#CBA6F7"},{"id":"two","provider":"claude","accent":"#000000"},
                 {"id":"three","provider":"codex","accent":"#E5E7EB"},{"id":"one","provider":"codex"},
                 {"id":"four","provider":"copilot"},{"id":"copilot-preview","provider":"claude"}]
                """.utf8))
        AccountRegistry.accounts = AccountRegistry.usable(file)
        let one = AgentID(rawValue: "one")
        let two = AgentID(rawValue: "two")
        let three = AgentID(rawValue: "three")
        precondition(AgentID.allCases == [one, two, three] && one.label == "Claude 5X")
        precondition(
            shows(one, .claude, "#E88952") && shows(two, .claude, "#38BDF8")
                && shows(three, .codex, "#10A37F"))
        precondition(
            shows(copilot, .copilot, "#9B7BFF") && !copilot.isConfigured
                && AgentID(argument: "copilot") == nil)
        for mark in [BrandMark.claude, .codex, .copilot] {
            precondition(mark.image.isValid && mark.image.size.width > 0)
        }

        // Other ids never take the colour of an installer's account, and the first seven differ.
        let many = ["x", "claude-work", "y", "z", "codex", "a", "b", "c", "d"].map {
            AccountConfig(id: $0, provider: .claude)
        }
        let start = AccountColour.starting(for: many)
        precondition(
            start["claude-work"] == .blue && start["codex"] == .green && start["x"] == .orange
                && start["b"] == .purple)
        precondition(Set(many.prefix(7).map { start[$0.id]! }).count == 7 && start.count == 9)

        // A removed account keeps the look of its provider, or its chosen colour.
        AccountRegistry.remembered = [
            AccountConfig(id: "gone", provider: .codex, label: "Old", accent: "#FF0000")
        ]
        let gone = AgentID(rawValue: "gone")
        precondition(
            shows(gone, .codex, "#10A37F")
                && gone.missingText == "Account not configured: Old (gone)")

        AccountRegistry.remembered = AccountRegistry.builtIn
        precondition(shows(AgentID(rawValue: "claude-work"), .claude, "#38BDF8"))
        AccountRegistry.remembered = [AccountConfig(id: "gone", provider: .codex, label: "Old")]
        AccountColours.shared.chosen = ["gone": .pink]
        precondition(shows(gone, .codex, "#F07AB8"))
        AccountColours.shared.chosen = [:]

        // Send arrow on each colour, and effort text on its tint: 4.5 to 1.
        func contrast(_ a: [Double], _ b: [Double]) -> Double {
            func light(_ rgb: [Double]) -> Double {
                zip(
                    rgb.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) },
                    [0.2126, 0.7152, 0.0722]
                ).map(*).reduce(0, +)
            }
            let (x, y) = (light(a), light(b))
            return (max(x, y) + 0.05) / (min(x, y) + 0.05)
        }
        precondition(abs(contrast([0, 0, 0], [1, 1, 1]) - 21) < 0.01)
        for colour in AccountColour.allCases {
            let accent = rgb(colour.color)
            func onBox(_ tint: Double) -> [Double] {
                zip(accent, rgb(Theme.Palette.composerBackground)).map {
                    $0 * tint + $1 * (1 - tint)
                }
            }
            precondition(
                contrast(rgb(one.onAccent), accent) >= 4.5
                    && contrast(accent, onBox(Theme.Tint.effort)) >= 4.5)
            precondition(
                contrast(rgb(Theme.Palette.textPrimary), onBox(Theme.Tint.effortActive)) >= 4.5)
        }

        // Another account changes that tab only, keeps its text and starts nothing.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(
            UUID().uuidString)
        try! FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let project = Project(path: folder.path, lastOpened: nil, isFavorite: false)
        let store = SessionStore(folder: folder)
        store.open(project)
        let controller = WorkspaceController(store: store)
        let tabs = [one, three, one].map { agent in
            let saved = SavedTab(
                id: UUID(), project: project.path, agent: agent, model: "m", effort: "high")
            return controller.session(for: saved, in: project, text: "text of \(agent.rawValue)")
        }
        tabs.forEach(store.add)
        let setup = tabs[2].setup!
        for agent in [three, two, copilot, one, three] { setup.selectAgent(agent) }
        precondition(
            tabs.map(\.agent) == [one, three, three]
                && tabs.map { $0.setup!.prompt } == ["text of one", "text of three", "text of one"])
        precondition(
            tabs[0].saved.model == "m" && tabs[1].saved.model == "m"
                && !tabs.contains { $0.locked || $0.busy })

        // The preview keeps its look with a model that Codex has too, and cannot send.
        setup.selectAgent(copilot)
        precondition(setup.modelChipLabel == "Auto" && setup.effortChipLabel == "High")
        setup.selectModel("gpt-5")
        precondition(shows(tabs[2].agent, .copilot, "#9B7BFF"))
        setup.start()
        precondition(
            setup.blockingIssue == "Copilot is not connected yet" && !setup.canStart
                && !setup.isLaunching)
        do {
            try setup.onLaunch!(
                LaunchRequest(
                    agent: copilot, project: project, model: nil, effort: nil, prompt: "x"))
            preconditionFailure("started the Copilot preview")
        } catch { precondition(error.localizedDescription == "Copilot is not connected yet") }
        precondition(!tabs[2].locked && setup.prompt == "text of one")
        precondition(setup.agentChoices == [one, two, three, copilot])
        setup.selectModel(nil)

        // It comes back with its text. Older versions could not read a Copilot account in the file.
        store.save()
        let (saved, drafts, _) = SessionStore(folder: folder).load()
        precondition(
            saved.accounts?.map(\.id) == ["one", "three"] && saved.tabs![2].agent == copilot)
        let back = controller.session(for: saved.tabs![2], in: project, text: drafts[2].text)
        precondition(
            back.agent == copilot && back.setup!.prompt == "text of one" && back.usable
                && !back.setup!.canStart)
        precondition(back.setup!.modelChipLabel == "Auto" && back.setup!.effortChipLabel == "High")
        back.setup!.selectAgent(one)
        precondition(
            back.setup!.blockingIssue == nil && !back.setup!.needsMessage
                && back.setup!.prompt == "text of one")
        back.setup!.prompt = " \n"
        precondition(back.setup!.needsMessage)
    }

}
