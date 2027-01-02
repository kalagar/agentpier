import AppKit
import Observation

enum PopoverKind: Hashable { case project, agent, model, effort, permission }

enum CatalogStatus: Equatable {
    case loading
    case ready
    case refreshing
    /// Discovery failed; `catalog` (if any) is the last valid cache.
    case failed(String)
}

@MainActor
@Observable
final class ComposerModel {
    // Selection
    private(set) var agent: AgentID
    private(set) var project: Project?
    /// In a tab of a worktree chat.
    private var worktree: String?
    /// Where the chat would work.
    var folder: String? { worktree ?? project?.path }
    /// In a tab: the switchers of the chat's folder.
    @ObservationIgnored var folderActions: FolderActions?
    /// Copilot chats run in the project folder.
    @ObservationIgnored var onLeaveWorktree: (() -> Void)?
    /// The switch of a new chat in a tab: off at first, and only for this chat.
    var newWorktree = false
    /// A picked worktree wins over the switch.
    var pickedWorktree: Bool { worktree != nil }
    var startsInNewWorktree: Bool { newWorktree && !pickedWorktree && !agent.provider.speaksACP }
    /// Creates the worktree and starts the chat there.
    @ObservationIgnored var onNewWorktree: (() -> Void)?
    private(set) var model: String?
    private(set) var effort: String?
    /// In the workspace only: the one picked last, or else the account's setting.
    private(set) var permission: PermissionMode?
    var prompt: String = ""
    /// Workspace only.
    var attachments: [Attachment] = []
    /// Workspace only. Chosen from the list for the message, and gone with the
    /// account or the folder.
    var skills: [Skill] = []
    @ObservationIgnored private var attachIssue: String?

    let voice = VoiceChoice()

    /// Dictate into the focused prompt.
    func toggleDictation() {
        Voice.shared.toggle(voice)
    }

    // UI state
    var popover: PopoverKind? {
        didSet { if popover == nil, oldValue != nil { promptFocusToken += 1 } }
    }
    var projectSearch: String = ""
    var showAllRecents = false
    var isLaunching = false
    var errorMessage: String?
    var promptFocusToken = 0

    // Data
    private(set) var catalogs: [AgentID: ModelCatalog] = [:]
    private(set) var catalogStatus: [AgentID: CatalogStatus] = [:]
    private(set) var projectsVersion = 0

    @ObservationIgnored let store = PreferencesStore()
    /// Desktop tabs run in the project that owns them, so it cannot be changed.
    let hasFixedProject: Bool
    @ObservationIgnored var onFinished: ((_ launched: Bool) -> Void)?
    /// Standalone app: start the session in-process instead of via a terminal.
    @ObservationIgnored var onLaunch: ((LaunchRequest) throws -> Void)?
    @ObservationIgnored var onBrowse: (() -> Void)?
    /// In a tab: opens the sign-in window of an account.
    @ObservationIgnored var onSignIn: ((AgentID) -> Void)?
    /// Why the agent did not start, while that is the message shown.
    private(set) var failedStart: String?
    /// In a tab: shows the usage of the chosen account.
    @ObservationIgnored var onUsage: ((AgentID) -> Void)?
    /// `/mcp`, which opens a tab instead of starting a chat. Nil in the launcher.
    @ObservationIgnored var onMcp: (() -> Void)?

    init(agent: AgentID?, project fixed: Project? = nil, worktree: String? = nil) {
        self.worktree = worktree
        hasFixedProject = fixed != nil
        let lastHere = fixed.flatMap { [store] in store.data.projectAgents?[$0.path] }
        let preferred = agent ?? AgentID.configured(lastHere) ?? AgentID.configured(store.data.lastAgent) ?? .fallback
        self.agent = fixed == nil && preferred.provider.speaksACP ? .fallback : preferred
        if let fixed {
            project = fixed
        } else if let last = store.data.lastProjectPath {
            let candidate = Project(path: last, lastOpened: nil, isFavorite: store.isFavorite(last))
            if candidate.exists { project = candidate }
        }
        applyPreferences()
        applyPermission()
        loadCatalog(self.agent)
    }

    /// A tab from the last run: its own choices win over the project's.
    func restore(_ choice: LaunchPreference, permission saved: PermissionMode? = nil, prompt: String, attachments: [Attachment], skills: [Skill] = []) {
        model = choice.model
        effort = choice.effort
        if let saved { (permission, picked) = (saved, true) }
        self.prompt = prompt
        self.attachments = attachments
        self.skills = skills
    }

    func attach(_ sources: [Attachment.Source]) {
        let issue = Attachment.add(sources, to: &attachments)
        // Another message stays.
        if issue != nil || errorMessage == attachIssue { errorMessage = issue }
        attachIssue = issue
        promptFocusToken += 1
    }

    /// The agent's program did not run, so the tab is a new chat again.
    func startFailed(_ reason: String, _ draft: Draft) {
        isLaunching = false
        errorMessage = reason
        failedStart = reason
        prompt = draft.text
        attachments = draft.attachments
        skills = draft.skills
    }

    // MARK: Derived

    var provider: ModelProvider { Providers.provider(for: agent.provider) }
    var catalog: ModelCatalog? { catalogs[agent] }
    var status: CatalogStatus { catalogStatus[agent] ?? .loading }
    var defaults: AgentDefaults { provider.defaults(for: agent, catalog: catalog) }

    var selectedModel: ModelOption? { catalog?.model(model) }

    var modelLabel: String {
        guard let model else { return "Default" }
        return catalog?.model(model)?.displayName ?? model
    }

    /// Chip text: when no override is chosen, show what will actually run
    /// if the agent's configuration tells us, otherwise "Default model".
    var modelChipLabel: String {
        if model != nil { return modelLabel }
        if let id = defaults.modelID { return catalog?.model(id)?.displayName ?? id }
        return "Default model"
    }

    var effortChipLabel: String {
        if effort != nil { return effortLabel }
        if let configured = defaults.effortID { return EffortCopy.option(configured).label }
        if let modelDefault = (selectedModel ?? catalog?.model(defaults.modelID))?.defaultEffort {
            return EffortCopy.option(modelDefault).label
        }
        return "Default effort"
    }

    var defaultModelDescription: String {
        guard let id = defaults.modelID else {
            if agent.provider == .gemini { return "Gemini's default model" }
            return agent.provider == .claude ? "The account's own model setting" : "Codex's default model"
        }
        let name = catalog?.model(id)?.displayName ?? id
        if agent.provider.speaksACP { return name }
        if !defaults.isConfigured { return "\(name), the account's default" }
        return "\(name), from your \(agent.provider == .claude ? "settings" : "config.toml")"
    }

    var availableEfforts: [EffortOption] {
        guard let catalog else { return [] }
        if let model { return catalog.model(model)?.efforts ?? [] }
        // Default model: efforts of the model the agent will actually use.
        if let resolved = catalog.model(defaults.modelID) { return resolved.efforts }
        return catalog.defaultModelEfforts
    }

    var effortLabel: String {
        guard let effort else { return "Default" }
        return availableEfforts.first { $0.id == effort }?.label ?? EffortCopy.option(effort).label
    }

    var defaultEffortDescription: String {
        let configured = defaults.effortID
        if let configured { return "Uses your configured level (\(EffortCopy.option(configured).label))" }
        if let modelDefault = (selectedModel ?? catalog?.model(defaults.modelID))?.defaultEffort {
            return "Model default (\(EffortCopy.option(modelDefault).label))"
        }
        return agent.provider == .claude ? "Claude Code chooses per model" : "\(agent.provider.name) default"
    }

    /// Non-nil when the current combination cannot be launched.
    var blockingIssue: String? {
        guard let project else { return "Select a project folder" }
        if agent.provider.speaksACP {
            if ExecutableLocator.find(agent.provider.cli) == nil { return agent.provider.installText }
            if !attachments.isEmpty { return "\(agent.provider.name) chats support text messages." }
        }
        if !agent.isConfigured { return "\(agent.missingText). Choose an account." }
        // A fixed project is checked in `start()`: nothing re-renders this when the folder comes back.
        if !hasFixedProject, !project.exists { return "\(project.abbreviatedPath) no longer exists" }
        // Claude also runs models that it does not list, by their full name.
        if let model, let catalog, agent.provider == .codex, catalog.model(model) == nil {
            return "\(model) is not in the current Codex model list"
        }
        // The built-in list only has Auto, so it cannot tell.
        if let model, let catalog, catalog.source != .documented, agent.provider.speaksACP, catalog.model(model) == nil {
            return "\(model) is not in the current \(agent.provider.name) model list"
        }
        if let effort, catalog != nil, !availableEfforts.isEmpty, !availableEfforts.contains(where: { $0.id == effort }) {
            return "\(modelLabel) does not support \(EffortCopy.option(effort).label) effort"
        }
        return nil
    }

    var canStart: Bool { blockingIssue == nil && !isLaunching }

    /// A tab needs a first message; the launcher also starts without one.
    var needsMessage: Bool { hasFixedProject && attachments.isEmpty && prompt.allSatisfy(\.isWhitespace) }

    /// Copilot and Gemini are available in workspace tabs.
    var agentChoices: [AgentID] { AgentID.allCases + (hasFixedProject ? AgentID.builtInACP : []) }

    // MARK: Projects

    var recentProjects: [Project] {
        _ = projectsVersion
        return store.data.recents.map {
            Project(path: $0.path, lastOpened: $0.lastOpened, isFavorite: store.isFavorite($0.path))
        }
    }

    var favoriteProjects: [Project] {
        _ = projectsVersion
        let recents = Dictionary(store.data.recents.map { ($0.path, $0.lastOpened) }, uniquingKeysWith: { a, _ in a })
        return store.data.favorites.map { Project(path: $0, lastOpened: recents[$0], isFavorite: true) }
    }

    func selectProject(_ project: Project) {
        if project.path != self.project?.path { skills = [] }
        withMotion(Theme.Motion.quick) {
            self.project = Project(path: project.path, lastOpened: project.lastOpened,
                                   isFavorite: store.isFavorite(project.path))
        }
        store.rememberSelection(project.path)
        errorMessage = nil
        applyPreferences()
    }

    func selectFolder(_ url: URL) {
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            errorMessage = "\(url.lastPathComponent) is not a folder."
            return
        }
        let path = Project.normalizedPath(url)
        store.addRecent(path)
        projectsVersion += 1
        selectProject(Project(path: path, lastOpened: Date(), isFavorite: store.isFavorite(path)))
    }

    func toggleFavorite(_ project: Project) {
        store.toggleFavorite(project.path)
        projectsVersion += 1
        if self.project?.path == project.path { self.project?.isFavorite = store.isFavorite(project.path) }
    }

    func removeRecent(_ project: Project) {
        store.removeRecent(project.path)
        projectsVersion += 1
    }

    // MARK: Agent / model / effort

    func selectAgent(_ agent: AgentID) {
        guard agent != self.agent else { return }
        withMotion { self.agent = agent }
        skills = []
        errorMessage = nil
        applyPreferences()
        applyPermission()
        if catalogs[agent] == nil { loadCatalog(agent) }
        if agent.provider.speaksACP, worktree != nil { onLeaveWorktree?() }
    }

    func selectModel(_ id: String?) {
        model = id
        store.recordModel(id, for: agent)
        dropUnsupportedEffort()
    }

    private func dropUnsupportedEffort() {
        let efforts = availableEfforts
        if let effort, selectedModel != nil || !efforts.isEmpty || agent.provider == .copilot, !efforts.contains(where: { $0.id == effort }) {
            // Incompatible: fall back to the model's documented default.
            let documented = selectedModel?.defaultEffort
            self.effort = efforts.contains(where: { $0.id == documented }) ? documented : nil
        }
    }

    func selectEffort(_ id: String?) {
        effort = id
        store.recordEffort(id, for: agent)
    }

    func selectPermission(_ mode: PermissionMode) {
        permission = mode
        picked = true
        store.recordPermission(mode, for: agent)
    }
    @ObservationIgnored private var picked = false

    /// The model and effort picked last for the account.
    private func applyPreferences() {
        let pref = store.preference(for: agent)
        model = pref.model
        effort = pref.effort
        dropLeftoverEffort()
    }

    /// The launcher starts the normal CLI, which has its own way to choose.
    private func applyPermission() {
        picked = false
        guard hasFixedProject, let folder = folder else { return }
        let agent = agent
        if agent.isConfigured, let last = store.permission(for: agent) {
            permission = last
            picked = true
            return
        }
        permission = agent.provider.speaksACP ? .manual : .accountSetting(for: agent, in: folder)
        guard permission != nil, agent.provider == .codex else { return }
        // The last answer may be outdated, so ask again. A pick made meanwhile stays.
        let shown = permission
        Task { [weak self] in
            guard let answer = await PermissionMode.askCodex(agent, in: folder), let self,
                  self.agent == agent, self.permission == shown, !self.picked else { return }
            self.permission = answer
        }
    }

    /// The effort may have been picked with another model, so they may not fit. The built-in list does not know the real efforts.
    private func dropLeftoverEffort() {
        if let catalog, catalog.source != .documented { dropUnsupportedEffort() }
    }

    // MARK: Catalogs

    func loadCatalog(_ agent: AgentID) {
        if catalogs[agent] == nil {
            // The preview of Copilot saved its built-in list, with an effort that does not exist.
            if let cached = CatalogCache.load(agent), !agent.provider.speaksACP || cached.source != .documented {
                catalogs[agent] = cached
                if agent == self.agent { dropLeftoverEffort() }
            } else if let fallback = Providers.provider(for: agent.provider).fallbackCatalog(for: agent) {
                catalogs[agent] = fallback
            }
        }
        refreshCatalog(agent)
    }

    func refreshCatalog(_ agent: AgentID) {
        if [.refreshing, .loading].contains(catalogStatus[agent]) { return }
        catalogStatus[agent] = catalogs[agent] == nil ? .loading : .refreshing
        let provider = Providers.provider(for: agent.provider)
        Task { [weak self] in
            do {
                let fresh = try await provider.discover(for: agent)
                CatalogCache.store(fresh, for: agent)
                guard let self else { return }
                self.store.pinModel(for: agent, in: fresh)
                withMotion(Theme.Motion.quick) {
                    self.catalogs[agent] = fresh
                    self.catalogStatus[agent] = .ready
                    guard agent == self.agent else { return }
                    self.model = self.model.map(fresh.exactID)
                    self.dropLeftoverEffort()
                }
            } catch {
                guard let self else { return }
                self.catalogStatus[agent] = .failed(error.localizedDescription)
            }
        }
    }

    // MARK: Actions

    func start() {
        if Voice.shared.holdSend(prompt) { return }
        if let onUsage, Usage.isCommand(prompt), attachments.isEmpty, agent.isConfigured, !agent.provider.speaksACP {
            (prompt, skills) = ("", [])
            return onUsage(agent)
        }
        if let onMcp, SuggestionCatalog.isMcpCommand(prompt), attachments.isEmpty, agent.isConfigured, !agent.provider.speaksACP {
            (prompt, skills) = ("", [])
            return onMcp()
        }
        if hasFixedProject, let project, !project.exists {
            errorMessage = project.missingText
            return
        }
        guard canStart, let project else { return }
        if let why = SuggestionCatalog.hold(Draft(text: prompt, skills: skills), agent: agent, directory: folder ?? project.path) {
            errorMessage = why
            return
        }
        if startsInNewWorktree, !needsMessage, let onNewWorktree {
            (isLaunching, errorMessage) = (true, nil)
            return onNewWorktree()
        }
        isLaunching = true
        errorMessage = nil
        let request = LaunchRequest(agent: agent, project: project, model: model, effort: effort, prompt: prompt,
                                    attachments: attachments, skills: skills)
        Task { [weak self] in
            do {
                if let onLaunch = self?.onLaunch { try onLaunch(request) }
                else { _ = try await SessionLauncher.launch(request) }
                guard let self else { return }
                self.store.recordLaunch(agent: request.agent, project: request.project.path)
                self.prompt = ""
                self.attachments = []
                self.skills = []
                self.onFinished?(true)
            } catch {
                guard let self else { return }
                self.isLaunching = false
                self.errorMessage = error.localizedDescription
            }
        }
    }

    func launch(_ project: Project) {
        selectProject(project)
        start()
    }

    func cancel() { onFinished?(false) }

    func toggle(_ kind: PopoverKind) {
        popover = popover == kind ? nil : kind
    }

    func browse() {
        popover = nil
        onBrowse?()
    }
}
