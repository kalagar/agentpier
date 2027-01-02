import AppKit
import SwiftUI
import os

extension SessionHistory {
    /// What ⌘K finds, in which order, which row is chosen, and opening it.
    @MainActor
    static func checkSearch() {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let accounts = AccountRegistry.accounts
        defer { AccountRegistry.accounts = accounts }
        AccountRegistry.accounts = [
            AccountConfig(id: "a", provider: .claude, label: "First"),
            AccountConfig(id: "c", provider: .codex, label: "Second"),
        ]
        let first = AgentID.allCases[0]
        func project(_ name: String) -> Project {
            let url = root.appendingPathComponent(name)
            try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            return Project(path: url.path, lastOpened: nil, isFavorite: false)
        }
        let api = project("api")
        let card = project("rate-card")
        let other = project("not-added")
        let titles = [
            api.path: ["Tune rate limits", "Übersicht", "a*b [x] c\\d 🎉", "Open one"]
                + (1...12).map { "Old \($0)" },
            card.path: ["Why so gRATEful?"], other.path: ["rate elsewhere"],
        ]
        let gate = OSAllocatedUnfairLock(initialState: false)
        let past = PastConversations { agent, folders, _ in
            let folder = folders[0]
            if agent.rawValue == "c" { throw ProcessError.timedOut("Codex app-server") }
            if agent == .copilot { throw ProcessError.failed("Copilot is not installed.") }
            while !gate.withLock({ $0 }) { try await Task.sleep(for: .milliseconds(5)) }
            return (titles[folder] ?? []).enumerated().map {
                // The later in the list, the older. The one of the other project is the newest.
                PastConversation(
                    id: $1, agent: agent, title: $1,
                    last: Date(timeIntervalSince1970: folder == api.path ? 1000 - Double($0) : 2000)
                )
            }
        }
        func wait(until done: () -> Bool) {
            let end = Date().addingTimeInterval(10)
            while !done() {
                precondition(Date() < end, "timed out")
                RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.01))
            }
        }
        let store = SessionStore(folder: root)
        let controller = WorkspaceController(store: store, past: past)
        func names(_ palette: SearchPalette, _ title: String?) -> [String]? {
            palette.sections.first { $0.title == title }?.entries.map(\.name)
        }
        func headings(_ palette: SearchPalette) -> [String] {
            palette.sections.map { $0.title ?? $0.note! }
        }
        func search(_ text: String, in scope: Project? = nil) -> SearchPalette {
            let palette = SearchPalette(store: store, past: past, scope: scope)
            palette.query = text
            return palette
        }

        // Without projects, only what works.
        precondition(
            names(search(""), "Actions") == ["Add project"] && headings(search("")) == ["Actions"])

        [card, api].forEach { store.open($0) }
        // The second request comes while the first one runs, and is not lost.
        past.refresh(all: [api])
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
        past.refresh(all: store.projects)
        // Still being read: said once, and the chosen row stays when the rest comes.
        let early = search("rate")
        let none = search("limits")
        let all = search("")
        precondition(
            headings(early) == ["Past conversations", "Projects", "Actions"]
                && early.sections[0].note != nil && early.sections[0].entries.isEmpty)
        precondition(
            early.chosenEntry?.name == "rate-card" && none.chosenEntry == nil
                && all.chosenEntry?.name == "rate-card")
        RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.05))
        precondition(past.isReading(store.projects))  // Also for one that was being read before.
        gate.withLock { $0 = true }
        wait { !past.isReading(store.projects) }
        wait { none.chosenEntry != nil && all.sections.count == 3 }
        precondition(
            early.chosenEntry?.name == "rate-card" && none.chosenEntry?.name == "Tune rate limits"
                && all.chosenEntry?.name == "rate-card")
        // Each account that fails is named once for both projects.
        precondition(
            early.failures == [
                "Can't read the conversations of Second. Codex app-server did not respond in time.",
                "Can't read the conversations of Copilot. Copilot is not installed.",
            ])

        // Any case, inside a word, newest first, from all listed projects and no other.
        for text in ["rate", "RATE", "  rate\n"] {
            precondition(headings(search(text)) == ["Past conversations", "Projects", "Actions"])
            precondition(
                names(search(text), "Past conversations") == [
                    "Why so gRATEful?", "Tune rate limits",
                ] && names(search(text), "Projects") == ["rate-card"])
        }
        precondition(search("rate").chosenEntry?.name == "Why so gRATEful?")
        precondition(search("api").sections.map(\.title) == ["Projects", "Actions"])
        precondition(names(search("uber"), "Past conversations") == ["Übersicht"])
        for sign in ["*", "[", "\\", "🎉", "[x] c\\d"] {
            precondition(names(search(sign), "Past conversations") == ["a*b [x] c\\d 🎉"])
        }
        precondition(names(search("old"), "Past conversations") == (1...12).map { "Old \($0)" })
        let bold = search("RATE")
        let title = "Tune rate limits"
        precondition(title[bold.match(in: title)!] == "rate")

        // Without text, the latest ten.
        precondition(
            names(search(""), "Past conversations")!.count == 10
                && headings(search("")) == ["Past conversations", "Projects", "Actions"])
        // Nothing found: the actions stay, and none is chosen until the user moves there.
        let nothing = search("nowhere")
        precondition(headings(nothing) == ["No results", "Actions"] && nothing.chosenEntry == nil)
        nothing.move(1)
        precondition(nothing.chosenEntry?.name == "New session")
        nothing.move(-1)
        precondition(nothing.chosenEntry?.name == "Add project")
        precondition(
            headings(search("TERMINAL")) == ["Actions"]
                && search("TERMINAL").chosenEntry?.name == "New terminal")

        // One project: all of its conversations and nothing else.
        precondition(
            headings(search("", in: api)) == ["Past conversations"]
                && names(search("", in: api), "Past conversations")!.count == 16)
        precondition(
            names(search("rate", in: api), "Past conversations") == ["Tune rate limits"]
                && headings(search("zzz", in: api)) == ["No results"])

        // An open conversation is a tab and no longer a past one.
        func conversation(_ title: String) -> SearchPalette.Target {
            search(title, in: api).chosenEntry!.target
        }
        let one = conversation("Open one")
        store.select(path: card.path)
        controller.open(one, newTab: false)
        let tab = store.selected!
        tab.chat.restored(Loaded(name: "Open one"))
        precondition(
            store.selectedPath == api.path && tab.saved.conversation == "Open one"
                && tab.agent == first && !tab.chat.started)
        precondition(
            headings(search("open one")) == ["Open tabs", "Actions"]
                && names(search("open one"), "Open tabs") == ["Open one"])
        // The project's own list keeps it in its place, and choosing it again selects its tab.
        precondition(names(search("", in: api), "Past conversations")!.count == 16)
        for _ in 1...3 { controller.open(conversation("Open one"), newTab: false) }
        precondition(store.sessions.count == 1 && store.selected === tab)

        // Return takes an unused tab, also that of another project. ⌘Return does not.
        controller.newSession()
        let unused = store.selected!
        controller.open(conversation("Old 1"), newTab: true)
        precondition(
            store.sessions.count == 3 && store.sessions.contains { $0 === unused }
                && store.selected!.saved.conversation == "Old 1")
        store.select(unused)
        store.select(path: card.path)
        controller.open(conversation("Old 2"), newTab: false)
        precondition(
            store.sessions.count == 3 && !store.sessions.contains { $0 === unused }
                && store.selected!.saved.conversation == "Old 2")

        // A tab with text stays as it is, and does not take the keyboard while it is passed.
        controller.newSession()
        let words = store.selected!
        words.setup!.prompt = "words"
        store.select(path: card.path)
        let token = words.setup!.promptFocusToken
        controller.open(conversation("Old 3"), newTab: false)
        precondition(
            store.selected!.saved.conversation == "Old 3" && words.setup!.prompt == "words"
                && words.setup!.promptFocusToken == token)

        // A project comes with its last tab, and a tab with its project.
        controller.open(.project(card), newTab: false)
        precondition(store.selectedPath == card.path && store.selected == nil)
        controller.open(.tab(tab), newTab: true)
        controller.open(.project(card), newTab: false)
        controller.open(.project(api), newTab: false)
        precondition(
            store.selected === tab && !names(search(""), "Actions")!.contains("Reopen closed tab"))
        store.close(tab)
        precondition(names(search("x"), "Actions") == SearchPalette.Action.allCases.map(\.rawValue))
        controller.open(.action(.reopenTab), newTab: false)
        precondition(
            store.selected!.saved.conversation == "Open one"
                && !store.sessions.contains(where: \.busy))

        let day = 86_400.0
        let now = Calendar.current.startOfDay(for: Date()).addingTimeInterval(day / 2)
        precondition(
            [0.1, 1, 3, 6, 7, 13].map {
                RelativeTime.longAge(now.addingTimeInterval(-$0 * day), now: now)
            }
                == ["2h", "Yesterday", "3 days ago", "6 days ago", "last week", "last week"])
        precondition(
            RelativeTime.longAge(now.addingTimeInterval(-14 * day), now: now)
                == RelativeTime.age(now.addingTimeInterval(-14 * day), now: now))
    }

}
