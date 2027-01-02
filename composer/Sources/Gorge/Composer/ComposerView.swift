import SwiftUI
import UniformTypeIdentifiers

struct ComposerView: View {
    @Bindable var model: ComposerModel
    /// Desktop tabs only.
    var past: PastList?
    @State private var dropTargeted = false

    var body: some View {
        GeometryReader { geo in
            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    Color.clear.frame(minHeight: Theme.isTerminal ? Theme.Space.md : Theme.Space.xl,
                                      maxHeight: Theme.isTerminal ? Theme.Space.md : .infinity)
                    WelcomeHeader(agent: model.agent)
                        .padding(.bottom, (Theme.isTerminal ? 12 : 27).zoomed)
                    ComposerCard(model: model, dropTargeted: dropTargeted)
                    // As high as the space above, so a note does not move the message box.
                    VStack(spacing: 0) {
                        if !Theme.isTerminal, model.permission != nil || FolderStatus.shared.git[model.folder ?? ""] != nil {
                            HStack {
                                if let mode = model.permission {
                                    PermissionButton(mode: mode, isOpen: model.popover == .permission) { model.toggle(.permission) }
                                }
                                Spacer(minLength: Theme.Space.md)
                                BranchLabel(folder: model.folder ?? "", actions: model.folderActions)
                                WorktreeSwitch(model: model)
                            }
                            .padding(.top, Theme.Space.xs)
                        }
                        if model.startsInNewWorktree, let branch = FolderStatus.shared.git[model.folder ?? ""]?.branch {
                            Text("Works in its own copy, from \(branch).")
                                .font(Theme.Typeface.secondary)
                                .foregroundStyle(Theme.Palette.textMuted)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                                .padding(.top, Theme.Space.xs)
                        }
                        StatusLine(model: model)
                        past
                        if !model.hasFixedProject {
                            RecentProjectsView(model: model).padding(.top, Theme.isTerminal ? Theme.Space.xs : Theme.Space.lg)
                        }
                        Spacer(minLength: Theme.Space.lg)
                    }
                    .frame(maxHeight: .infinity)
                    if !Theme.isTerminal {
                        KeyboardHints(showsProjects: !model.hasFixedProject)
                            .padding(.top, Theme.Space.xs)
                            .padding(.bottom, 21.zoomed)
                    }
                }
                .frame(maxWidth: Theme.isTerminal ? .infinity : model.hasFixedProject ? Theme.contentWidth : Theme.launcherWidth)
                .padding(.horizontal, Theme.isTerminal ? Theme.Space.md : geo.size.width < 720.zoomed ? Theme.Space.lg : Theme.Space.xxl)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollIndicators(.automatic)
        }
        .background {
            Theme.Palette.windowBackground
                .overlay {
                    if Theme.isFoobar {
                        FooPattern()
                    } else if !Theme.isTerminal {
                        ProviderGlow(color: model.agent.accent)
                    }
                }
                .clipped()
                .ignoresSafeArea()
                .allowsHitTesting(false) // It reaches under the tabs, and would take their clicks.
        }
        .overlayPreferenceValue(PopoverAnchorKey.self) { anchors in
            DropdownHost(model: model, anchors: anchors)
        }
        .modifier(FolderDrop(model: model, targeted: $dropTargeted))
        // The launcher has no workspace around it to read the branch.
        .onChange(of: model.folder, initial: true) { readBranch() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in readBranch() }
        .zoomedDefaults()
    }

    private func readBranch() {
        if let path = model.folder { FolderStatus.shared.readGit(path) }
    }
}

/// In a new chat of a tab, in a Git repository. Not for Copilot.
private struct WorktreeSwitch: View {
    @Bindable var model: ComposerModel

    var body: some View {
        if model.folderActions != nil, !model.agent.provider.speaksACP, FolderStatus.shared.git[model.folder ?? ""] != nil {
            Toggle("Worktree", isOn: Binding(get: { model.startsInNewWorktree }, set: { model.newWorktree = $0 }))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .tint(model.agent.accent)
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Theme.Palette.textSecondary)
                .fixedSize()
                .disabled(model.pickedWorktree || model.isLaunching)
                .help(model.pickedWorktree ? "This chat runs in the picked worktree." : "Run this chat in a new worktree")
        }
    }
}

/// Only in the launcher: in a tab, even a drop for no types would refuse files for the tab in front.
private struct FolderDrop: ViewModifier {
    let model: ComposerModel
    @Binding var targeted: Bool

    func body(content: Content) -> some View {
        if model.hasFixedProject { content } else {
            content.onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
                guard let provider = providers.first else { return false }
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    guard let url else { return }
                    Task { @MainActor in model.selectFolder(url) }
                }
                return true
            }
        }
    }
}

// MARK: Dropdown panels

/// Hosts the open dropdown inside the window (Claude Desktop style: no arrow,
/// solid surface), below its control when there is room, otherwise above.
private struct DropdownHost: View {
    @Bindable var model: ComposerModel
    let anchors: [PopoverKind: Anchor<CGRect>]

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                if let kind = model.popover, let anchor = anchors[kind] {
                    DropdownPanel(anchor: anchor, geo: geo, width: width(kind), onClose: { model.popover = nil }) {
                        content(kind).id(kind)
                    }
                }
            }
            .motion(Theme.Motion.quick, value: model.popover)
        }
    }

    private func width(_ kind: PopoverKind) -> CGFloat {
        switch kind {
        case .project: return 380.zoomed
        case .agent: return 290.zoomed
        case .model: return 340.zoomed
        case .effort: return 340.zoomed
        case .permission: return PermissionPicker.width(for: model.agent).zoomed
        }
    }

    @ViewBuilder private func content(_ kind: PopoverKind) -> some View {
        switch kind {
        case .project: ProjectPicker(model: model)
        case .agent: AgentPicker(model: model)
        case .model: ModelPicker(model: model)
        case .effort: EffortPicker(model: model)
        case .permission:
            if let mode = model.permission {
                PermissionPicker(account: model.agent, directory: model.folder ?? "", current: mode, onSelect: model.selectPermission) { model.popover = nil }
            }
        }
    }
}

/// One open dropdown over its window. A click beside it closes it.
struct DropdownPanel<Content: View>: View {
    let anchor: Anchor<CGRect>
    let geo: GeometryProxy
    let width: CGFloat
    let onClose: () -> Void
    @ViewBuilder let content: () -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.black.opacity(0.001)
            .contentShape(Rectangle())
            .onTapGesture(perform: onClose)
            .accessibilityHidden(true)
        // The control itself may be scrolled out of view.
        panel(rect: geo[anchor].clamped(to: geo.size.height), size: geo.size)
            .transition(reduceMotion ? .opacity
                        : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
    }

    private func panel(rect: CGRect, size: CGSize) -> some View {
        let margin: CGFloat = 10
        let w = min(width, size.width - 2 * margin)
        let x = max(min(rect.minX, size.width - w - margin), margin)
        let below = size.height - rect.maxY - 6 - margin
        let above = rect.minY - 6 - margin
        let placeBelow = below >= 300 || below >= above
        return VStack(spacing: 0) {
            if !placeBelow { Spacer(minLength: 0) }
            content()
            if placeBelow { Spacer(minLength: 0) }
        }
        .frame(width: w, height: max(placeBelow ? below : above, 120))
        .offset(x: x, y: placeBelow ? rect.maxY + 6 : rect.minY - 6 - max(above, 120))
    }
}

private extension CGRect {
    func clamped(to height: CGFloat) -> CGRect {
        let top = min(max(minY, 0), height), bottom = min(max(maxY, 0), height)
        return CGRect(x: minX, y: top, width: width, height: bottom - top)
    }
}

// MARK: Welcome

/// The soft light behind a new chat, a little above its middle.
private struct ProviderGlow: View {
    let color: Color

    var body: some View {
        EllipticalGradient(colors: [color.opacity(Theme.Tint.glow), color.opacity(0)])
            .frame(width: 950.zoomed, height: 800.zoomed)
            .offset(y: -20.zoomed)
            .accessibilityHidden(true)
    }
}

private struct WelcomeHeader: View {
    let agent: AgentID

    var body: some View {
        if Theme.isTerminal {
            Text("What are we building today?")
                .font(Theme.Typeface.body.weight(.bold))
                .foregroundStyle(Theme.Palette.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
        } else {
            standard
        }
    }

    private var standard: some View {
        VStack(spacing: 21.zoomed) {
            if Theme.isFoobar {
                FooBot().frame(width: 96.zoomed)
            } else {
                BrandGlyph(mark: agent.mark, color: agent.accent, size: 40)
                    .id(agent.mark)
                    .transition(.opacity.combined(with: .scale(scale: 0.92)))
            }
            Text("What are we building today?")
                .font(Theme.Typeface.welcome)
                .foregroundStyle(Theme.Palette.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            if Theme.isFoobar {
                // The claim ends in the brand's pink dot.
                (Text("make digital life work") + Text(".").foregroundColor(Theme.neonPink))
                    .font(Theme.Typeface.heading)
                    .foregroundStyle(Theme.Palette.textSecondary)
            }
        }
        .motion(Theme.Motion.standard, value: agent)
    }
}

// MARK: Composer

private struct ComposerCard: View {
    @Bindable var model: ComposerModel
    /// A folder is over the launcher's window.
    let dropTargeted: Bool
    /// Files are over the message box of a tab.
    @State private var filesTargeted = false
    @State private var link = EditorLink()
    @State private var editorHeight: CGFloat = 22
    @State private var focused = false

    private let minEditorHeight: CGFloat = 79
    private let maxEditorHeight: CGFloat = 240

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !model.attachments.isEmpty {
                AttachmentList(attachments: $model.attachments)
                    .padding(.horizontal, 18.zoomed)
                    .padding(.top, 19.zoomed)
            }
            if Theme.isTerminal { ComposerToolbar(model: model).padding(.bottom, Theme.Space.xs) }
            HStack(alignment: .top, spacing: Theme.Space.xs) {
              if Theme.isTerminal { PromptMark() }
              ZStack(alignment: .topLeading) {
                if model.prompt.isEmpty {
                    Text("Describe a task…")
                        .font(Font(Theme.Typeface.prompt))
                        .foregroundStyle(Theme.Palette.textPlaceholder)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                PromptEditor(text: $model.prompt,
                             height: $editorHeight,
                             isFocused: $focused,
                             scale: Zoom.shared.scale,
                             accent: NSColor(model.agent.accent),
                             focusToken: model.promptFocusToken,
                             onSubmit: { model.start() },
                             onCancel: { model.cancel() },
                             files: model.hasFixedProject && !model.agent.provider.speaksACP ? .init(add: model.attach, targeted: $filesTargeted, link: link) : nil)
                    .frame(height: min(max(editorHeight, (Theme.isTerminal ? 32 : minEditorHeight).zoomed), maxEditorHeight.zoomed))
              }
              if Theme.isTerminal { SendButton(model: model) }
            }
            .padding(.horizontal, Theme.isTerminal ? 0 : 18.zoomed)
            .padding(.top, Theme.isTerminal ? 0 : (model.attachments.isEmpty ? 19 : 8).zoomed)

            SuggestionMenu(text: $model.prompt, agent: model.agent,
                           directory: model.folder, focused: focused,
                           link: model.hasFixedProject && !model.agent.provider.speaksACP ? link : nil, skills: model.hasFixedProject ? $model.skills : nil)
                .padding(.horizontal, 10.zoomed)
                .padding(.top, 8.zoomed)

            if !Theme.isTerminal {
                ComposerToolbar(model: model)
                    .padding(.horizontal, Theme.Space.md)
                    .padding(.top, 4.zoomed)
                    .padding(.bottom, Theme.Space.md)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.composer, style: .continuous)
                .fill(Theme.isTerminal ? .clear : Theme.Palette.composerBackground)
                .shadow(color: .black.opacity(Theme.isTerminal ? 0 : focused ? 0.32 : 0.22), radius: focused ? 22 : 16, y: 8)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.Radius.composer, style: .continuous)
                .strokeBorder(
                    borderColor,
                    lineWidth: dropTargeted || filesTargeted ? 1.5 : 1)
        )
        .overlay {
            // The brand's cards end in a pink bar.
            if Theme.isFoobar {
                VStack { Spacer(); Theme.neonPink.frame(height: 6.zoomed) }
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.composer, style: .continuous))
                    .allowsHitTesting(false)
            }
        }
        .overlay {
            if dropTargeted {
                DropHint(text: "Drop a folder to select it", icon: "folder.badge.plus", accent: model.agent.accent)
            } else if filesTargeted {
                DropHint(text: "Drop files to attach them", icon: "paperclip", accent: model.agent.accent)
            }
        }
        .dropsFiles(model.hasFixedProject && !model.agent.provider.speaksACP, targeted: $filesTargeted, model.attach)
        .motion(Theme.Motion.standard, value: focused)
        .motion(Theme.Motion.quick, value: dropTargeted)
        .motion(Theme.Motion.quick, value: editorHeight)
    }

    private var borderColor: Color {
        if dropTargeted || filesTargeted { return model.agent.accent.opacity(0.8) }
        return model.agent.accent.opacity(Theme.isTerminal ? 0 : Theme.Tint.composerBorder)
    }
}

private struct ComposerToolbar: View {
    @Bindable var model: ComposerModel

    var body: some View {
        WrappingRow(spacing: (Theme.isTerminal ? 4 : 9).zoomed) {
            if Theme.isTerminal, let project = model.project {
                Text(((model.folder ?? project.path) as NSString).abbreviatingWithTildeInPath)
                    .font(Theme.Typeface.secondary.weight(.bold))
                    .foregroundStyle(Theme.Palette.focus)
                    .lineLimit(1).truncationMode(.head)
                    .padding(.horizontal, 4.zoomed)
                    .frame(height: 24.zoomed)
                    .background(Theme.Palette.borderStrong)
                TerminalBranch(folder: model.folder ?? project.path, actions: model.folderActions)
                WorktreeSwitch(model: model)
            }
            if model.hasFixedProject, !model.agent.provider.speaksACP { AttachButton(model: model) }
            if !model.hasFixedProject {
                chip(.project, model.project?.name ?? "Select folder", missing: model.project == nil)
                    .help(model.project?.abbreviatedPath ?? "Choose the project folder (⌘F)")
                    .accessibilityLabel(model.project.map { "Project: \($0.name)" } ?? "Select folder")
            }
            chip(.agent, model.agent.label)
                .help("Agent & account (\(model.hasFixedProject ? "⌘1–\(min(model.agentChoices.count, 9))" : AgentID.shortcutRange))")
                .accessibilityLabel("Agent: \(model.agent.label)")
            chip(.model, model.modelChipLabel,
                 warning: model.blockingIssue != nil && model.selectedModel == nil && model.model != nil)
                .help("Model (⇧⌘M)")
                .accessibilityLabel("Model: \(model.modelChipLabel)")
            effortChip
            if Theme.isTerminal, let mode = model.permission {
                PermissionButton(mode: mode, isOpen: model.popover == .permission) { model.toggle(.permission) }
            }
            HStack(spacing: 6.zoomed) {
                VoiceMenu(model.voice)
                MicButton(model: model)
                if !Theme.isTerminal { SendButton(model: model) }
            }
        }
    }

    private func chip(_ kind: PopoverKind, _ label: String, missing: Bool = false, warning: Bool = false) -> some View {
        Button { model.toggle(kind) } label: {
            HStack(spacing: Theme.Space.xs) {
                Text(Theme.isTerminal ? label.lowercased() : label)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(missing ? model.agent.accent : Theme.Palette.textPrimary)
                if warning {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(Theme.font(9)).foregroundStyle(Theme.Palette.warning)
                }
                if Theme.isTerminal { Text("▾") } else { Image(systemName: "chevron.down").font(Theme.font(9, .semibold)) }
            }
        }
        .buttonStyle(ChipButtonStyle(isActive: model.popover == kind))
        .popoverAnchor(kind)
    }

    private var effortChip: some View {
        Button { model.toggle(.effort) } label: {
            HStack(spacing: Theme.Space.xs) {
                if !Theme.isTerminal { Image(systemName: "bolt").font(Theme.font(11)) }
                let effort = model.effortChipLabel == "Default effort" ? model.effortChipLabel : "\(model.effortChipLabel) effort"
                Text(Theme.isTerminal ? effort.lowercased() : effort)
                    .lineLimit(1)
                if Theme.isTerminal { Text("▾") }
            }
        }
        .buttonStyle(ChipButtonStyle(isActive: model.popover == .effort, accent: model.agent.accent))
        .help("Reasoning effort (⇧⌘E)")
        .accessibilityLabel("Reasoning effort: \(model.effortChipLabel)")
        .popoverAnchor(.effort)
    }
}

private struct AttachButton: View {
    let model: ComposerModel

    var body: some View {
        Button { Attachment.choose(in: model.folder, model.attach) { model.promptFocusToken += 1 } } label: {
            Image(systemName: "paperclip")
                .font(Theme.font(16))
                .foregroundStyle(Theme.Palette.textSecondary)
                .frame(width: (Theme.isTerminal ? 24 : 28).zoomed, height: (Theme.isTerminal ? 24 : 36).zoomed)
                .contentShape(Rectangle())
                .terminalBorder()
        }
        .buttonStyle(PressScaleStyle())
        .help("Attach files")
        .accessibilityLabel("Attach files")
    }
}

private struct MicButton: View {
    @Bindable var model: ComposerModel

    var body: some View {
        MicSlot { idle }
    }

    private var idle: some View {
        Button { model.toggleDictation() } label: {
            Image(systemName: "mic")
                .font(Theme.font(Theme.isTerminal ? 14 : 17))
                .foregroundStyle(Theme.Palette.textSecondary)
                .frame(width: (Theme.isTerminal ? 24 : 36).zoomed, height: (Theme.isTerminal ? 24 : 36).zoomed)
                .contentShape(Rectangle())
                .terminalBorder()
        }
        .buttonStyle(PressScaleStyle())
        .help("Dictate (⇧⌘D)")
        .accessibilityLabel("Dictate")
        .keyboardShortcut("d", modifiers: [.command, .shift])
    }
}

private struct SendButton: View {
    @Bindable var model: ComposerModel
    @State private var hovering = false

    private var ready: Bool { model.canStart && !model.needsMessage }
    private var problem: String? { model.blockingIssue ?? (model.needsMessage ? "Write a first message" : nil) }

    var body: some View {
        Button { model.start() } label: {
            ZStack {
                RoundedRectangle(cornerRadius: Theme.Radius.sendButton, style: .continuous)
                    .fill(ready || Theme.isTerminal ? model.agent.accent : Theme.Palette.popoverBackground)
                    .brightness(hovering && ready ? 0.06 : 0)
                if ready, let brand = Theme.brandFill {
                    RoundedRectangle(cornerRadius: Theme.Radius.sendButton, style: .continuous)
                        .fill(brand).brightness(hovering ? 0.06 : 0)
                }
                if Theme.isTerminal {
                    // Stays while launching, so the button keeps its width.
                    Text("[ send ↩ ]").font(Theme.Typeface.controlSemibold).fixedSize()
                        .padding(.horizontal, Theme.Space.sm)
                        .foregroundStyle(model.agent.onAccent)
                        .opacity(model.isLaunching ? 0 : 1)
                }
                if model.isLaunching {
                    ProgressView().controlSize(.small).tint(model.agent.onAccent).zoomedControl()
                } else if !Theme.isTerminal {
                    Image(systemName: "arrow.up")
                        .font(Theme.font(16, .medium))
                        .foregroundStyle(ready ? Theme.brandFill == nil ? model.agent.onAccent : Theme.onBrand : Theme.Palette.textMuted)
                }
            }
            .frame(width: Theme.isTerminal ? nil : 36.zoomed, height: (Theme.isTerminal ? 32 : 36).zoomed)
            .fixedSize(horizontal: Theme.isTerminal, vertical: false)
            .contentShape(RoundedRectangle(cornerRadius: Theme.Radius.sendButton))
        }
        .buttonStyle(PressScaleStyle())
        .disabled(!ready)
        .onHover { hovering = $0 }
        .help(problem ?? "Start session (↩)")
        .accessibilityLabel("Start session")
        .accessibilityHint(problem ?? "Opens a new \(Terminal.current?.newSessionNoun ?? "terminal tab")")
        .motion(Theme.Motion.quick, value: ready)
        .motion(Theme.Motion.standard, value: model.agent)
    }
}

private struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .motion(Theme.Motion.quick, value: configuration.isPressed)
    }
}

/// A quiet note under the composer: launch errors or why Start is disabled.
private struct StatusLine: View {
    @Bindable var model: ComposerModel

    var body: some View {
        if Theme.isTerminal, let reason = model.failedStart, reason == model.errorMessage {
            StartFailureView(agent: model.agent, reason: reason,
                             notSent: !model.prompt.isEmpty || !model.attachments.isEmpty,
                             onSignIn: { model.onSignIn?(model.agent) })
                .padding(.top, Theme.Space.sm)
        } else {
            line
        }
    }

    private var line: some View {
        HStack(spacing: 6.zoomed) {
            if let error = model.errorMessage {
                Image(systemName: "exclamationmark.circle.fill").foregroundStyle(Theme.Palette.error)
                Text(error).foregroundStyle(Theme.Palette.error)
            } else if let issue = model.blockingIssue, model.project != nil {
                Image(systemName: "exclamationmark.triangle").foregroundStyle(Theme.Palette.warning)
                Text(issue).foregroundStyle(Theme.Palette.textSecondary)
            }
            Spacer()
        }
        .font(Theme.Typeface.secondary)
        .foregroundStyle(Theme.Palette.textSecondary)
        .padding(.horizontal, 6.zoomed)
        .padding(.top, 10.zoomed)
        .fixedSize(horizontal: false, vertical: true)
        .textSelection(.enabled)
        .accessibilityElement(children: .combine)
    }
}

// MARK: Recents

private struct RecentProjectsView: View {
    @Bindable var model: ComposerModel
    private let collapsedCount = 4

    var body: some View {
        if Theme.isTerminal { commands } else { standard }
    }

    /// Terminal lists them as "cd path".
    private var commands: some View {
        VStack(alignment: .leading, spacing: 4.zoomed) {
            ForEach(model.recentProjects.prefix(4)) { project in
                Button { model.selectProject(project) } label: {
                    Text("cd \(project.abbreviatedPath)").lineLimit(1).truncationMode(.middle)
                }
                .buttonStyle(.plain)
                .accessibilityAction(named: "Start session here") { model.launch(project) }
            }
        }
        .font(Theme.Typeface.secondary)
        .foregroundStyle(Theme.Palette.textMuted)
        .padding(.leading, Theme.Space.sm)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private var standard: some View {
        let recents = model.recentProjects
        let favorites = model.favoriteProjects.filter { fav in !recents.contains { $0.path == fav.path } }
        let all = recents + favorites
        let visible = model.showAllRecents ? all : Array(all.prefix(collapsedCount))

        VStack(alignment: .leading, spacing: 2.zoomed) {
            HStack {
                Text("Recent projects")
                    .font(Theme.Typeface.secondaryMedium)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Browse…") { model.browse() }
                    .buttonStyle(.plain)
                    .font(Theme.Typeface.secondaryMedium)
                    .foregroundStyle(Theme.Palette.focus)
                .help("Choose any folder (⌘O)")
            }
            .padding(.horizontal, 8.zoomed)
            .padding(.bottom, 4.zoomed)

            if all.isEmpty {
                Text("Projects you open appear here. Browse or drop a folder onto the window.")
                    .font(Theme.Typeface.secondary)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .padding(.horizontal, 10.zoomed)
                    .padding(.vertical, 8.zoomed)
            }

            ForEach(visible) { project in
                ProjectRow(project: project,
                           isSelected: project.path == model.project?.path,
                           onFavorite: { model.toggleFavorite(project) },
                           onRemove: recents.contains(project) ? { model.removeRecent(project) } : nil)
                    .gesture(TapGesture(count: 2).onEnded { model.launch(project) })
                    .simultaneousGesture(TapGesture(count: 1).onEnded { model.selectProject(project) })
                    .accessibilityAction { model.selectProject(project) }
                    .accessibilityAction(named: "Start session here") { model.launch(project) }
                    .help("Click to select · double-click to start")
            }

            if all.count > collapsedCount {
                Button {
                    withMotion { model.showAllRecents.toggle() }
                } label: {
                    Text(model.showAllRecents ? "Show fewer" : "Show all \(all.count)")
                }
                .buttonStyle(QuietButtonStyle())
                .padding(.leading, 2.zoomed)
                .padding(.top, 6.zoomed)
            }
        }
    }
}

private struct KeyboardHints: View {
    let showsProjects: Bool

    var body: some View {
        // Below each other where one line would be cut.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.lg) { hints }
            VStack(spacing: Theme.Space.xs) { hints }
        }
    }

    @ViewBuilder private var hints: some View {
        if showsProjects {
            // The launcher, as Figma's "09 Quick Launcher". Return, not its ⌘⏎: story 22.
            KeyHint(keys: "↩", label: "Start", boxed: true)
            KeyHint(keys: "⌘O", label: "Browse", boxed: true)
            KeyHint(keys: "⌘F", label: "Projects", boxed: true)
            KeyHint(keys: AgentID.shortcutRange, label: "Account", boxed: true)
            KeyHint(keys: "esc", label: "Close", boxed: true)
        } else {
            KeyHint(keys: "↩", label: "Start")
            KeyHint(keys: "⌘ + / ⌘ −", label: "Zoom")
            KeyHint(keys: "esc", label: "Close")
        }
    }
}
