import AppKit

extension SessionHistory {
    /// Terminals beside chats: old saved tabs, the row, running commands, and a whole restore.
    @MainActor
    static func checkSidePanel() {
        checkMovedTerminals()
        checkShellJobs()
        checkSideTabs()
    }

    private static func checkMovedTerminals() {
        /// Letters are chats, digits terminals. The result has the terminals behind
        /// their chat, "*" at the one in front, and the main tab in front.
        func moved(_ row: String, front: Character?) -> String {
            let ids = Dictionary(uniqueKeysWithValues: row.map { ($0, UUID()) })
            func name(_ id: UUID?) -> String { ids.first { $0.value == id }.map { String($0.key) } ?? "new" }
            var saved = SavedSessions()
            saved.projects = [.init(path: "/other"), .init(path: "/p", front: front.flatMap { ids[$0] })]
            saved.tabs = row.map { SavedTab(id: ids[$0]!, project: "/p", agent: $0.isNumber ? nil : .fallback) }
            saved.moveTerminals(with: [])
            precondition(!saved.tabs!.contains(where: \.isTerminal) && saved.tabs!.allSatisfy { $0.project == "/p" })
            let tabs = saved.tabs!.map { tab in
                name(tab.id) + (tab.side ?? []).map { name($0.id) + ($0.id == tab.sideFront ? "*" : "") }.joined()
            }
            let selected = saved.projects![1].front
            return tabs.joined(separator: " ") + (saved.tabs!.contains { $0.id == selected } ? ", \(name(selected))" : "")
        }
        precondition(moved("a1b2", front: "a") == "a12* b, a") // Both go to the selected chat.
        precondition(moved("a1b2", front: "b") == "a b12*, b")
        precondition(moved("a1b2c", front: "2") == "a b12* c, b") // The nearest chat before the one in front.
        precondition(moved("a1b2c", front: "1") == "a1*2 b c, a")
        precondition(moved("12ab", front: "1") == "a1*2 b, a") // None before it, so the next.
        precondition(moved("12", front: "1") == "new1*2, new" && moved("12", front: nil) == "new12*")
        precondition(moved("a1b2", front: nil) == "a1* b2*") // Each to the nearest.
        precondition(moved("ab", front: "b") == "a b, b")

        // A project's terminals stay in it.
        var two = SavedSessions(tabs: [SavedTab(id: UUID(), project: "/a", agent: .fallback), SavedTab(id: UUID(), project: "/b")])
        two.moveTerminals(with: [])
        precondition(two.tabs!.map(\.project) == ["/a", "/b"] && two.tabs![0].side == nil && two.tabs![1].side?.count == 1)
        let once = two
        two.moveTerminals(with: [])
        precondition(two == once)
    }

    @MainActor
    private static func wait(_ what: String, until done: () -> Bool) {
        let end = Date().addingTimeInterval(10)
        while !done() {
            precondition(Date() < end, "timed out: \(what)")
            RunLoop.main.run(mode: .default, before: Date().addingTimeInterval(0.02))
        }
    }

    @MainActor
    private static func checkShellJobs() {
        for (arguments, name) in [
            (["sleep", "60"], "sleep"), (["-zsh"], "zsh"), (["/opt/My Tools/run it", "x"], "run it"),
            (["npm run dev", ""], "npm"), (["node", "/opt/homebrew/bin/npm", "run", "dev"], "npm"), (["node", "server.js"], "node"),
            (["/bin/sh", "./build.sh"], "build.sh"), (["bash", "-c", "secret"], "bash"), (["nginx: master process"], "nginx"), ([], nil), ([""], nil),
        ] as [([String], String?)] {
            precondition(ShellJob.name(of: arguments) == name, "\(arguments)")
        }
        precondition(WorkspaceController.commandText([]) == nil && WorkspaceController.commandText(["npm"]) == "npm is still running and will stop.")
        precondition(WorkspaceController.commandText(["npm", "vim"]) == "2 terminal commands are still running and will stop.")
        // ⌘Q warns, a second press quits, a held key is one press, the menu quits at once.
        precondition(WorkspaceController.quitPress(keyboard: true, held: false, warned: false) == .warn)
        precondition(WorkspaceController.quitPress(keyboard: true, held: false, warned: true) == .quit)
        precondition(WorkspaceController.quitPress(keyboard: true, held: true, warned: false) == .ignore)
        precondition(WorkspaceController.quitPress(keyboard: true, held: true, warned: true) == .ignore)
        precondition(WorkspaceController.quitPress(keyboard: false, held: false, warned: false) == .quit)

        // A real shell without the user's profile, so nothing reaches their history.
        let shell = TerminalProcess(executable: "/bin/zsh", args: ["-f", "-i"], directory: NSTemporaryDirectory())
        func names(_ inFront: Bool) -> [String] { shell.jobs.filter { $0.inFront == inFront }.map(\.name) }
        precondition(shell.jobs.isEmpty)
        shell.view.send(txt: "sleep 61 &\n")
        wait("background") { names(false) == ["sleep"] && names(true).isEmpty }
        shell.view.send(txt: "sleep 62 | cat\n")
        wait("front") { names(true) == ["sleep"] && shell.jobs.count == 2 && shell.jobs[0].inFront }
        shell.view.send(txt: "\u{3}")
        wait("stopped") { names(true).isEmpty }
        shell.stop()
        wait("end") { shell.ended }
        precondition(shell.jobs.isEmpty)
    }

    @MainActor
    private static func checkSideTabs() {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let work = folder.appendingPathComponent("work")
        try! FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
        let log = RestoreLog.fileURL, remembered = AccountRegistry.remembered
        RestoreLog.fileURL = folder.appendingPathComponent("restores.txt")
        defer {
            (RestoreLog.fileURL, AccountRegistry.remembered) = (log, remembered)
            try? FileManager.default.removeItem(at: folder)
        }
        let here = Project(path: Project.normalizedPath(work), lastOpened: nil, isFavorite: false)
        let gone = Project(path: "/nonexistent/side", lastOpened: nil, isFavorite: false)

        // The row of one chat.
        let chat = unstarted(in: gone), tabs = (0..<4).map { _ in SideTab(in: gone) }
        tabs.forEach(chat.add)
        precondition(tabs[0].shell == nil && chat.sideTab === tabs[3])

        // ⌘W means the tab with the ring, also when another one is in front.
        let panel = SidePanel()
        precondition(panel.keyboardTab(of: chat) == nil)
        (panel.shown, panel.rowFocused, panel.ringed) = (true, true, tabs[1].id)
        precondition(panel.keyboardTab(of: chat) === tabs[1])
        panel.ringed = nil // The menu.
        precondition(panel.keyboardTab(of: chat) === tabs[3])
        panel.focus(tabs[3]) // No shell: it must not take the cursor later.
        precondition(!panel.takesFocus(tabs[3]))

        chat.select(tabs[1])
        chat.close(tabs[1]) // The one to its right, or else to its left.
        precondition(chat.sideTab === tabs[2])
        chat.close(tabs[0])
        precondition(chat.sideTab === tabs[2])
        chat.select(tabs[3])
        chat.close(tabs[3])
        precondition(chat.sideTab === tabs[2] && chat.sideTabs.count == 1)
        chat.close(tabs[2])
        precondition(chat.sideTab == nil && chat.saved.side == nil)

        // The file of the version before: a terminal in front, one in a missing
        // folder. A later version's type counts as failed.
        let first = UUID(), front = UUID(), lost = UUID()
        try! Data("""
        {"version":1,"sessions":[],"selectedProject":"\(here.path)",
         "projects":[{"path":"\(here.path)","front":"\(front)"},{"path":"\(gone.path)"}],
         "tabs":[{"id":"\(first)","project":"\(here.path)","agent":"\(AgentID.fallback.rawValue)","side":[{"id":"\(UUID())","type":"later"}]},
                 {"id":"\(front)","project":"\(here.path)"},{"id":"\(lost)","project":"\(gone.path)"}]}
        """.utf8).write(to: folder.appendingPathComponent("sessions.json"))
        let store = SessionStore(folder: folder), controller = WorkspaceController(store: store)
        var logged = false
        let restoring = controller.restore()
        Task { await restoring.value; logged = true }
        wait("restore") { logged }
        precondition(try! String(contentsOf: RestoreLog.fileURL, encoding: .utf8).hasSuffix("side panel tabs restored 1, failed 2\n"))
        let restored = store.selected!
        precondition(store.sessions.count == 2 && restored.id == first && restored.sideTabs.map(\.id) == [front] && restored.sideTab?.shell != nil)
        precondition(store.tabs(of: gone)[0].sideTabs.map(\.id) == [lost] && store.tabs(of: gone)[0].sideTab!.shell == nil)

        // Saved again, it has no main terminal, and the version before can read it.
        store.save()
        let saved = SessionStore(folder: folder).load().saved
        precondition(saved.tabs!.allSatisfy { $0.agent != nil } && saved.tabs![0].side == [SavedSideTab(id: front)] && saved.version == 1)

        // A chat with a terminal is not unused: neither Esc nor a past chat takes it.
        restored.setup!.cancel()
        let past = PastConversation(id: "c1", agent: .fallback, title: "past", last: Date())
        controller.open(past, in: here)
        precondition(store.tabs(of: here).count == 2 && store.selected !== restored)

        // Another chat is selected; a shell that ends still closes its own tab.
        controller.newTerminal()
        let other = store.selected!
        precondition(other.sideTabs.count == 1 && other.sideTab!.project == here)
        restored.sideTab!.shell!.stop()
        wait("exit") { restored.sideTabs.isEmpty }
        precondition(other.sideTabs.count == 1)
        restored.setup!.cancel()
        precondition(store.tabs(of: here).count == 1)

        // Closing the chat ends its shell, and it comes back with a fresh one.
        controller.newTerminal()
        let shells = other.sideTabs.map { $0.shell! }, ids = other.sideTabs.map(\.id)
        other.select(other.sideTabs[0])
        store.close(other)
        wait("closed") { shells.allSatisfy(\.ended) }
        controller.reopenTab()
        let back = store.selected!
        precondition(back !== other && back.sideTabs.map(\.id) == ids && back.sideTab?.id == ids[0])
        precondition(back.sideTabs.allSatisfy { $0.shell?.ended == false })

        // Without an open chat, a terminal brings a new one.
        store.close(back)
        precondition(store.selected == nil)
        controller.newTerminal()
        precondition(store.selected!.isNew && store.selected!.sideTabs.count == 1)
        let last = back.sideTabs + store.selected!.sideTabs
        store.remove(here)
        wait("removed") { last.allSatisfy { $0.shell!.ended } }
    }
}
