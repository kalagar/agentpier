import Foundation

/// Text-mode composer: `AgentPier --cli [agent] [--agent A] [--project P]
/// [--model M] [--effort E] [--prompt T] [--tab] [--yes]`.
///
/// Works in any terminal. By default the agent replaces this process, so the
/// session runs right here; `w` (or `--tab`) opens it in a new cmux workspace
/// or ZenTerm tab instead. Uses the same accounts, projects, preferences and
/// model catalogues as the desktop app.
@MainActor
enum TerminalComposer {
    private static let tty = isatty(1) == 1
    private static func style(_ code: String, _ text: String) -> String { tty ? "\u{1B}[\(code)m\(text)\u{1B}[0m" : text }
    private static func bold(_ t: String) -> String { style("1", t) }
    private static func dim(_ t: String) -> String { style("2", t) }
    private static func accent(_ t: String) -> String { style("38;5;183", t) }
    private static func warn(_ t: String) -> String { style("33", t) }

    private static var store = PreferencesStore()
    private static var agent = AgentID.fallback
    private static var project: String?
    private static var model: String?
    private static var effort: String?
    private static var prompt = ""
    private static var catalogs: [AgentID: ModelCatalog] = [:]

    // MARK: Entry

    static func run(_ args: [String]) async -> Never {
        var options = parse(args)
        let savedAgent = AgentID.configured(store.data.lastAgent)
        agent = options.agent ?? (savedAgent?.provider.speaksACP == true ? nil : savedAgent) ?? .fallback
        project = options.project ?? defaultProject()
        applyPreferences()
        if let m = options.model { model = m }
        if let p = options.prompt { prompt = p }
        await loadCatalog()
        if let e = options.effort { effort = e }

        if options.yes { await start(newTab: options.tab) }
        guard isatty(0) == 1 else { fail("agentpier needs an interactive terminal (or pass --yes with --agent/--project).") }

        print(accent(bold("AgentPier")) + dim("  new session"))
        while true {
            summary()
            let hint = "↩ start here" + (Terminal.current.map { " · w \($0.newSessionNoun)" } ?? "")
            print(dim("\n a account · p project · m model · e effort · t prompt · \(hint) · q quit"))
            guard let line = ask("› ")?.trimmingCharacters(in: .whitespaces).lowercased() else { quit() }
            switch line {
            case "": await start(newTab: options.tab)
            case "w": options.tab = true; await start(newTab: true)
            case "a": await chooseAccount()
            case "p": chooseProject()
            case "m": await chooseModel()
            case "e": await chooseEffort()
            case "t": readPrompt()
            case "q", "quit", "exit": quit()
            default: print(warn("Unknown key '\(line)'."))
            }
        }
    }

    // MARK: Arguments

    private struct Options { var agent: AgentID?; var project: String?; var model: String?
        var effort: String?; var prompt: String?; var tab = false; var yes = false }

    private static func parse(_ args: [String]) -> Options {
        var o = Options()
        var i = 0
        func value() -> String { i += 1; guard i < args.count else { fail("Missing value for \(args[i - 1]).") }; return args[i] }
        while i < args.count {
            switch args[i] {
            case "--cli": break
            case "--agent", "-a":
                let v = value()
                guard let id = AgentID(argument: v) else { fail("Unknown account '\(v)'. Known: \(AgentID.allCases.map(\.rawValue).joined(separator: ", "))") }
                o.agent = id
            case "--project", "-p": o.project = Project.normalizedPath(URL(fileURLWithPath: expand(value())))
            case "--model", "-m": o.model = value()
            case "--effort", "-e": o.effort = value()
            case "--prompt": o.prompt = value()
            case "--tab": o.tab = true
            case "--yes", "-y": o.yes = true
            case let other where !other.hasPrefix("-"):
                guard let id = AgentID(argument: other) else { fail("Unknown account '\(other)'.") }
                o.agent = id
            case let other: fail("Unknown option \(other).")
            }
            i += 1
        }
        return o
    }

    // MARK: State

    private static func defaultProject() -> String? {
        let cwd = Project.normalizedPath(URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
        let home = Project.normalizedPath(FileManager.default.homeDirectoryForCurrentUser)
        if cwd != home { return cwd }                 // a terminal user is usually in the project
        return store.data.lastProjectPath.flatMap { Project(path: $0, lastOpened: nil, isFavorite: false).exists ? $0 : nil }
    }

    private static func applyPreferences() {
        let pref = store.preference(for: agent)
        model = pref.model
        effort = pref.effort
    }

    private static func loadCatalog() async {
        guard catalogs[agent] == nil else { return dropUnsupportedEffort() }
        if let known = CatalogCache.load(agent) ?? Providers.provider(for: agent.provider).fallbackCatalog(for: agent) {
            catalogs[agent] = known
            dropUnsupportedEffort()
        } else {
            await refreshCatalog()
        }
    }

    /// The effort may have been picked with another model, so they may not fit.
    private static func dropUnsupportedEffort() {
        guard let effort, let catalog, catalog.source != .documented,
              catalog.model(model) != nil || !availableEfforts.isEmpty,
              !availableEfforts.contains(where: { $0.id == effort }) else { return }
        self.effort = nil
        print(dim("Effort reset: not supported by this model."))
    }

    private static func refreshCatalog() async {
        guard let live = try? await Providers.provider(for: agent.provider).discover(for: agent) else { return }
        CatalogCache.store(live, for: agent)
        catalogs[agent] = live
        store.pinModel(for: agent, in: live)
        model = model.map(live.exactID)
        dropUnsupportedEffort()
    }

    private static var catalog: ModelCatalog? { catalogs[agent] }
    private static var defaults: AgentDefaults { Providers.provider(for: agent.provider).defaults(for: agent, catalog: catalog) }

    private static var availableEfforts: [EffortOption] {
        guard let catalog else { return [] }
        if let model { return catalog.model(model)?.efforts ?? [] }
        return catalog.model(defaults.modelID)?.efforts ?? catalog.defaultModelEfforts
    }

    private static func modelLabel() -> String {
        if let model { return catalog?.model(model)?.displayName ?? model }
        if let id = defaults.modelID { return "Default · " + (catalog?.model(id)?.displayName ?? id) }
        return "Default"
    }

    private static func effortLabel() -> String {
        if let effort { return EffortCopy.option(effort).label }
        if let id = defaults.effortID { return "Default · " + EffortCopy.option(id).label }
        return "Default"
    }

    // MARK: Screens

    private static func summary() {
        let projectText = project.map { Project(path: $0, lastOpened: nil, isFavorite: false).abbreviatedPath } ?? warn("not chosen")
        let promptText = prompt.isEmpty ? dim("none") : String(prompt.replacingOccurrences(of: "\n", with: " ").prefix(60))
        print("""

          \(dim("Account"))  \(accent(agent.label))  \(dim(agent.descriptor))
          \(dim("Project"))  \(projectText)
          \(dim("Model  "))  \(modelLabel())
          \(dim("Effort "))  \(effortLabel())
          \(dim("Prompt "))  \(promptText)
        """)
    }

    /// Numbered menu. Returns the chosen index, or nil to keep the current value.
    private static func menu(_ title: String, _ rows: [(String, String)], current: Int? = nil) -> Int? {
        print("\n" + bold(title))
        for (n, row) in rows.enumerated() {
            let mark = n == current ? accent("●") : " "
            print(" \(mark) \(n + 1)) \(row.0)" + (row.1.isEmpty ? "" : dim("  \(row.1)")))
        }
        guard let line = ask("number (↩ keep) › ")?.trimmingCharacters(in: .whitespaces), let n = Int(line),
              (1...rows.count).contains(n) else { return nil }
        return n - 1
    }

    private static func chooseAccount() async {
        let all = AgentID.allCases
        let rows = all.map { ($0.label, $0.descriptor) }
        guard let i = menu("Account", rows, current: all.firstIndex(of: agent)), all[i] != agent else { return }
        agent = all[i]
        applyPreferences()
        await loadCatalog()
    }

    private static func chooseProject() {
        var paths: [String] = []
        func add(_ p: String) { if !paths.contains(p) { paths.append(p) } }
        if let cwd = defaultProject() { add(cwd) }
        store.data.favorites.forEach(add)
        store.data.recents.forEach { add($0.path) }
        paths = paths.filter { Project(path: $0, lastOpened: nil, isFavorite: false).exists }
        let rows = paths.map { p -> (String, String) in
            let pr = Project(path: p, lastOpened: nil, isFavorite: store.isFavorite(p))
            return ((pr.isFavorite ? "★ " : "") + pr.name, pr.abbreviatedPath)
        }
        print("\n" + bold("Project") + dim("  (number, or type/paste a folder path)"))
        for (n, row) in rows.enumerated() {
            print(" \(paths[n] == project ? accent("●") : " ") \(n + 1)) \(row.0)" + dim("  \(row.1)"))
        }
        guard let line = ask("project (↩ keep) › ")?.trimmingCharacters(in: .whitespaces), !line.isEmpty else { return }
        let chosen: String
        if let n = Int(line), (1...paths.count).contains(n) { chosen = paths[n - 1] }
        else { chosen = Project.normalizedPath(URL(fileURLWithPath: expand(line))) }
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: chosen, isDirectory: &isDir), isDir.boolValue else {
            print(warn("\(chosen) is not a folder.")); return
        }
        project = chosen
        store.addRecent(chosen)
        applyPreferences()
        dropUnsupportedEffort()
    }

    private static func chooseModel() async {
        if catalog?.source != .live {
            print(dim("Getting the current models…"))
            await refreshCatalog()
            switch catalog?.source {
            case .cached: print(warn("Couldn't refresh. This list may be outdated."))
            case .documented: print(warn("Couldn't get the model list, so each name runs the latest version."))
            default: break
            }
        }
        guard let catalog else { print(warn("No model list available; using the agent's default.")); return }
        var rows = [("Default", "the account's own setting")]
        rows += catalog.models.map { ($0.displayName, $0.detail) }
        let current = catalog.model(model).flatMap { chosen in catalog.models.firstIndex { $0.id == chosen.id }.map { $0 + 1 } } ?? 0
        guard let i = menu("Model", rows, current: current) else { return }
        model = i == 0 ? nil : catalog.models[i - 1].id
        store.recordModel(model, for: agent)
        dropUnsupportedEffort()
    }

    private static func chooseEffort() async {
        let efforts = availableEfforts
        guard !efforts.isEmpty else { print(warn("No effort levels known; using the default.")); return }
        var rows = [("Default", "")]
        rows += efforts.map { ($0.label, $0.detail) }
        let current = effort.flatMap { id in efforts.firstIndex { $0.id == id }.map { $0 + 1 } } ?? 0
        guard let i = menu("Effort", rows, current: current) else { return }
        effort = i == 0 ? nil : efforts[i - 1].id
        store.recordEffort(effort, for: agent)
    }

    private static func readPrompt() {
        print(dim("\nFirst prompt. Finish with an empty line (empty now = none)."))
        var lines: [String] = []
        while let line = ask("") { if line.isEmpty { break }; lines.append(line) }
        prompt = lines.joined(separator: "\n")
    }

    // MARK: Start

    private static func start(newTab: Bool) async -> Never {
        guard let project else { fail("Choose a project first (p).") }
        let req = LaunchRequest(agent: agent, project: Project(path: project, lastOpened: nil, isFavorite: false),
                                model: model, effort: effort, prompt: prompt)
        do {
            let script = try SessionLauncher.stage(req)
            store.recordLaunch(agent: agent, project: project)
            if newTab, Terminal.current != nil {
                try? FileManager.default.removeItem(at: script)      // launch() stages its own
                try await SessionLauncher.launch(req)
                print(dim("Started in a new \(Terminal.current!.newSessionNoun)."))
                exit(0)
            }
            // Run here: replace this process with the one-shot script (cd + agent).
            let argv: [UnsafeMutablePointer<CChar>?] = ["zsh", script.path].map { strdup($0) } + [nil]
            execv("/bin/zsh", argv)
            fail("Could not start zsh: \(String(cString: strerror(errno)))")
        } catch {
            fail(error.localizedDescription)
        }
    }

    // MARK: Helpers

    private static func ask(_ prompt: String) -> String? {
        if !prompt.isEmpty { FileHandle.standardOutput.write(Data(prompt.utf8)) }
        return readLine(strippingNewline: true)
    }

    private static func expand(_ path: String) -> String { (path as NSString).expandingTildeInPath }

    private static func quit() -> Never { print(); exit(0) }

    private static func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data(("agentpier: " + message + "\n").utf8))
        exit(1)
    }
}
