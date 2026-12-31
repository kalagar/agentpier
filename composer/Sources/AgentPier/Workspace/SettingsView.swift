import SwiftUI

/// Figma's frame 08d: the accounts, their colours and who is signed in. The usage is from frame 08a.
struct SettingsView: View {
    @Bindable var auth: AuthModel
    @Bindable private var theme = Theme.Choice.shared
    /// Opens a window that runs the account's login command.
    let onSignIn: (AgentID) -> Void
    let onCopilotSignOut: () -> Void
    @State private var confirmSignOut: AgentID?
    /// The account whose colour menu is open.
    @State private var choosing: AgentID?
    @FocusState private var focused: AgentID?
    @State private var tab = Tab.accounts
    @State private var adding = false

    private enum Tab: String, CaseIterable {
        case accounts = "Accounts", voice = "Voice"
        var icon: String { self == .accounts ? "person.2" : "mic" }
    }

    var body: some View {
        VStack(spacing: 0) {
            tabStrip
            Hairline(.horizontal)
            switch tab {
            case .accounts: accountsPage
            case .voice: VoiceSettingsView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Theme.Palette.windowBackground)
        .zoomedDefaults()
        .frame(minWidth: 520, minHeight: 320)
        .onAppear { auth.open() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            auth.refresh()
        }
    }

    private var tabStrip: some View {
        HStack(spacing: Theme.Space.xxs) {
            ForEach(Tab.allCases, id: \.self) { item in
                Button {
                    tab = item
                    NSApp.keyWindow?.title = item.rawValue
                } label: {
                    VStack(spacing: 2.zoomed) {
                        Image(systemName: item.icon).foregroundStyle(Theme.Palette.focus).accessibilityHidden(true)
                        Text(item.rawValue).font(Theme.Typeface.sectionLabel)
                            .foregroundStyle(tab == item ? Theme.Palette.textPrimary : Theme.Palette.textSecondary)
                    }
                    .frame(width: 78.zoomed, height: 45.zoomed)
                    .background(tab == item ? Theme.Palette.selection : .clear,
                                in: RoundedRectangle(cornerRadius: Theme.Radius.control))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(tab == item ? .isSelected : [])
            }
        }
        .padding(.vertical, Theme.Space.xxs)
    }

    private var accountsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: Theme.Space.sm) {
                    Text("Each account keeps its own sign-in and settings.")
                        .font(Theme.Typeface.control)
                        .foregroundStyle(Theme.Palette.textSecondary)
                    Spacer(minLength: 0)
                    if auth.checking || auth.readingUsage { ProgressView().controlSize(.small).zoomedControl() }
                    Button { adding = true } label: {
                        HStack(spacing: 6.zoomed) { Image(systemName: "plus").accessibilityHidden(true); Text("Add Account") }
                    }
                    .buttonStyle(AccountButtonStyle(agent: .fallback, secondary: true, height: 32))
                    .disabled(AgentID.allCases.count >= AccountRegistry.limit)
                    .help(AgentID.allCases.count >= AccountRegistry.limit ? "AgentPier shows at most \(AccountRegistry.limit) accounts." : "")
                    Button { auth.refresh(usage: true) } label: {
                        HStack(spacing: 6.zoomed) { Image(systemName: "arrow.clockwise").accessibilityHidden(true); Text("Refresh") }
                    }
                    .buttonStyle(AccountButtonStyle(agent: .fallback, secondary: true, height: 32))
                    .disabled(auth.checking || auth.readingUsage)
                }
                .padding(.bottom, 20.zoomed)
                accounts
                HStack(spacing: 6.zoomed) {
                    Image(systemName: "paintpalette").accessibilityHidden(true)
                    Text("The colour marks the account in menus, tabs and chats. Changes show at once.")
                }
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Theme.Palette.textMuted)
                .padding(.top, Theme.Space.md)
                HStack(spacing: 6.zoomed) {
                    Image(systemName: "lock").accessibilityHidden(true)
                    Text("AgentPier never reads your passwords or tokens. Sign-in runs through Claude Code, Codex, Copilot and Antigravity.")
                }
                .font(Theme.Typeface.secondary)
                .foregroundStyle(Theme.Palette.textMuted)
                .padding(.top, Theme.Space.xs)

                Picker("Workspace theme", selection: $theme.style) {
                    ForEach(Theme.Style.allCases, id: \.self) { style in
                        Text(style.rawValue.capitalized).tag(style)
                    }
                }
                .pickerStyle(.menu)
                .fixedSize()
                .padding(.top, Theme.Space.lg)

                Picker("Look", selection: $theme.look) {
                    ForEach(Theme.Look.allCases, id: \.self) { look in
                        Text(look.rawValue.capitalized).tag(look)
                    }
                }
                .pickerStyle(.menu)
                .fixedSize()
                .padding(.top, Theme.Space.xs)
            }
            .padding(.horizontal, Theme.Space.xl)
            .padding(.vertical, Theme.Space.lg)
        }
        .sheet(isPresented: $adding) {
            AddAccountSheet { agent in
                auth.refresh()
                onSignIn(agent)
            }
        }
        .overlayPreferenceValue(ColourAnchorKey.self) { anchor in
            GeometryReader { geo in
                if let choosing, let anchor { menu(for: choosing, at: geo[anchor], in: geo.size) }
            }
        }
        .confirmationDialog("Sign out of \(confirmSignOut?.label ?? "")?",
                            isPresented: Binding(get: { confirmSignOut != nil }, set: { if !$0 { confirmSignOut = nil } }),
                            titleVisibility: .visible) {
            Button("Sign out", role: .destructive) {
                if let a = confirmSignOut { if a.provider == .copilot { onCopilotSignOut() } else { auth.signOut(a) } }
            }
        } message: {
            Text((confirmSignOut?.provider == .copilot ? "Copilot opens in a window. Type /logout there, then close it. " : "")
                 + "Running sessions on this account may stop working. You can sign in again later.")
        }
        .alert(auth.failure?.title ?? "", isPresented: Binding(get: { auth.failure != nil }, set: { if !$0 { auth.failure = nil } })) {
        } message: {
            Text(auth.failure?.reason ?? "")
        }
    }

    @ViewBuilder private var accounts: some View {
        if Theme.isTerminal {
            VStack(spacing: 12.zoomed) { ForEach(AgentID.accountRows) { block($0) } }
        } else {
            standardAccounts
        }
    }

    /// Terminal's "[accounts.name]" block.
    private func block(_ agent: AgentID) -> some View {
        let status = auth.statuses[agent]
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Space.xs) {
                Text("\(agent.provider == .codex ? "❯" : "✱")").foregroundStyle(agent.accent).accessibilityHidden(true)
                Text("[\(agent.label)]").fontWeight(.bold).foregroundStyle(Theme.Palette.codeKeyword).lineLimit(1)
                Spacer(minLength: 0)
                if let status {
                    Button(status.loggedIn ? "sign out" : "sign in") {
                        if status.loggedIn { confirmSignOut = agent } else { onSignIn(agent) }
                    }
                    .buttonStyle(AccountButtonStyle(agent: agent, secondary: true, height: 26))
                } else {
                    ProgressView().controlSize(.small).zoomedControl()
                }
            }
            .padding(.horizontal, 12.zoomed)
            .frame(height: 44.zoomed)
            .background(Theme.Palette.elevated)
            Hairline(.horizontal)
            VStack(alignment: .leading, spacing: 10.zoomed) {
                if let status {
                    field("status") {
                        Text(status.loggedIn ? "● signed in" : "○ signed out")
                            .foregroundStyle(status.loggedIn ? Theme.Palette.success : Theme.Palette.textMuted)
                        if !status.detail.isEmpty, status.detail != "Not signed in" {
                            Text(status.detail).foregroundStyle(Theme.Palette.textPrimary).lineLimit(1).help(status.detail)
                        }
                    }
                }
                field("colour") { colourButton(agent) }
                if status?.loggedIn == true, !agent.provider.speaksACP {
                    AccountUsage(state: auth.usage[agent]?.state ?? .loading, accent: agent.accent)
                }
            }
            .padding(12.zoomed)
        }
        .font(Theme.Typeface.control)
        .background(Theme.Palette.sidebarBackground)
        .overlay(Rectangle().strokeBorder(Theme.Palette.border))
    }

    private func field(_ name: String, @ViewBuilder value: () -> some View) -> some View {
        HStack(spacing: Theme.Space.xs) {
            Text(name).foregroundStyle(Theme.Palette.focus).frame(width: 140.zoomed, alignment: .leading)
            Text("=").foregroundStyle(Theme.Palette.textMuted).accessibilityHidden(true)
            value()
            Spacer(minLength: 0)
        }
    }

    private var standardAccounts: some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.corner(10), style: .continuous)
        return VStack(spacing: 0) {
            ForEach(AgentID.accountRows) { agent in
                if agent != AgentID.allCases.first { Theme.Palette.border.frame(height: 1) }
                // Copilot and Gemini report no usage.
                let signedIn = auth.statuses[agent]?.loggedIn == true && !agent.provider.speaksACP
                VStack(alignment: .leading, spacing: signedIn ? 14.zoomed : 0) {
                    // The controls move below the name where one line would be cut.
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 14.zoomed) {
                            name(agent)
                            HStack(spacing: Theme.Space.md) { controls(agent) }.fixedSize()
                        }
                        VStack(alignment: .leading, spacing: Theme.Space.xs) {
                            HStack(spacing: 14.zoomed) { name(agent) }
                            WrappingRow(spacing: Theme.Space.md, lastAtEdge: false) { controls(agent) }
                        }
                        .padding(.vertical, signedIn ? 0 : Theme.Space.sm)
                    }
                    if signedIn {
                        // Below the name, beside the logo.
                        AccountUsage(state: auth.usage[agent]?.state ?? .loading, accent: agent.accent)
                            .padding(.leading, 46.zoomed)
                    }
                }
                .padding(.vertical, signedIn ? Theme.Space.md : 0)
                .padding(.horizontal, Theme.Space.md)
                .frame(maxWidth: .infinity, minHeight: 72.zoomed, alignment: .leading)
            }
        }
        .background(Theme.Palette.elevated, in: shape)
        .overlay(shape.strokeBorder(Theme.Palette.border))
    }

    @ViewBuilder private func name(_ agent: AgentID) -> some View {
        // Who is signed in, or why that is unknown. "Not signed in" is said beside it.
        let detail = auth.statuses[agent].map(\.detail).flatMap { $0.isEmpty || $0 == "Not signed in" ? nil : $0 }
        let text = [agent.descriptor, detail].compactMap { $0 }.joined(separator: " · ")
        AgentTile(agent: agent, size: 32)
        VStack(alignment: .leading, spacing: 2.zoomed) {
            Text(agent.label).font(Theme.font(13, .semibold)).foregroundStyle(Theme.Palette.textPrimary)
            Text(text).font(Theme.Typeface.caption).foregroundStyle(Theme.Palette.textSecondary).help(text)
        }
        .lineLimit(1)
        .frame(minWidth: 150.zoomed, idealWidth: 150.zoomed, maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder private func controls(_ agent: AgentID) -> some View {
        HStack(spacing: 6.zoomed) {
            colourButton(agent)
        }
        .fixedSize()
        if let status = auth.statuses[agent] {
            HStack(spacing: 6.zoomed) {
                HStack(spacing: 6.zoomed) {
                    Image(systemName: status.loggedIn ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(status.loggedIn ? Theme.Palette.success : Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                    Text(status.loggedIn ? "Signed in" : "Signed out")
                        .foregroundStyle(status.loggedIn ? Theme.Palette.textPrimary : Theme.Palette.textMuted)
                }
                .font(Theme.Typeface.secondary.weight(.medium))
                .frame(minWidth: 86.zoomed, alignment: .trailing)
            }
            .fixedSize()
            Button { if status.loggedIn { confirmSignOut = agent } else { onSignIn(agent) } } label: {
                Text(status.loggedIn ? "Sign Out" : "Sign In").frame(minWidth: 52.zoomed)
            }
            .buttonStyle(AccountButtonStyle(agent: agent, secondary: true))
        } else {
            ProgressView().controlSize(.small).zoomedControl().frame(width: 178.zoomed)
        }
    }

    // MARK: Colour

    private func colourButton(_ agent: AgentID) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
        let active = choosing == agent || focused == agent
        return HStack(spacing: 6.zoomed) {
            Circle().fill(agent.accent).frame(width: 12.zoomed, height: 12.zoomed)
            Text(agent.colour.name).foregroundStyle(Theme.Palette.textPrimary)
            Spacer(minLength: 0)
            Image(systemName: "chevron.up.chevron.down").font(Theme.font(9, .medium)).foregroundStyle(Theme.Palette.textSecondary)
        }
        .font(Theme.Typeface.secondary.weight(.medium))
        .padding(.horizontal, 10.zoomed)
        .frame(width: 104.zoomed, height: 28.zoomed)
        .background(Theme.Palette.popoverBackground, in: shape)
        .overlay(shape.strokeBorder(active ? Theme.Palette.focus : Theme.Palette.borderStrong, lineWidth: active ? 2 : 1))
        .contentShape(shape)
        .onTapGesture { choosing = agent }
        // Not a `Button`: that is a second stop for Tab, or none, by the Mac's settings.
        .focusable()
        .focusEffectDisabled()
        .focused($focused, equals: agent)
        .onKeyPress(keys: [.space, .return, .downArrow]) { _ in choosing = agent; return .handled }
        .anchorPreference(key: ColourAnchorKey.self, value: .bounds) { choosing == agent ? $0 : nil }
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel("Colour of \(agent.label)")
        .accessibilityValue(agent.colour.name)
        .accessibilityAction { choosing = agent }
    }

    /// Below the button when there is room, otherwise above.
    @ViewBuilder private func menu(for agent: AgentID, at button: CGRect, in size: CGSize) -> some View {
        let margin: CGFloat = 10, gap = 6.zoomed
        let height = min(ColourMenu.height, size.height - 2 * margin)
        let fits = button.maxY + gap + height + margin <= size.height
        Color.black.opacity(0.001)
            .contentShape(Rectangle())
            .onTapGesture { close(agent) }
            .accessibilityHidden(true)
        ColourMenu(agent: agent) { close(agent) }
            .frame(width: ColourMenu.width, height: height)
            .offset(x: max(min(button.minX, size.width - ColourMenu.width - margin), margin),
                    y: fits ? max(button.maxY + gap, margin) : min(max(button.minY - gap - height, margin), size.height - height - margin))
    }

    private func close(_ agent: AgentID) {
        choosing = nil
        focused = agent
    }
}

/// The bounds of the button whose menu is open.
private struct ColourAnchorKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) { value = value ?? nextValue() }
}

private struct ColourMenu: View {
    static var width: CGFloat { 200.zoomed }
    static var height: CGFloat { (CGFloat(AccountColour.allCases.count) * 28 + 12).zoomed }

    let agent: AgentID
    let onClose: () -> Void
    @State private var highlighted = 0
    @FocusState private var focused: Bool

    var body: some View {
        ScrollViewReader { proxy in
            list.onChange(of: highlighted) { proxy.scrollTo(AccountColour.allCases[highlighted]) }
        }
    }

    private var list: some View {
        PopoverSurface(width: 200, border: Theme.Palette.borderStrong) {
            ForEach(Array(AccountColour.allCases.enumerated()), id: \.element) { index, colour in
                Button { choose(colour) } label: {
                    HStack(spacing: 10.zoomed) {
                        Circle().fill(colour.color).frame(width: 14.zoomed, height: 14.zoomed)
                        Text(colour.name).font(Theme.Typeface.secondary)
                        Spacer(minLength: 0)
                        if colour == agent.colour { Image(systemName: "checkmark").font(Theme.font(11, .medium)) }
                    }
                    .foregroundStyle(Theme.Palette.textPrimary)
                    .padding(.horizontal, 10.zoomed)
                    .frame(height: 28.zoomed)
                    .background(index == highlighted ? Theme.Palette.selection : .clear,
                                in: RoundedRectangle(cornerRadius: Theme.Radius.corner(6), style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .focusable(false)
                .onHover { if $0 { highlighted = index } }
                .accessibilityLabel(colour.name)
                .accessibilityAddTraits(colour == agent.colour ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Colour of \(agent.label)")
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .listKeyboardNavigation(count: AccountColour.allCases.count, highlighted: $highlighted,
                                onSelect: { choose(AccountColour.allCases[$0]) }, onClose: onClose)
        .onKeyPress(.space) { choose(AccountColour.allCases[highlighted]); return .handled }
        .onKeyPress(.tab) { onClose(); return .handled }
        .onAppear {
            highlighted = AccountColour.allCases.firstIndex(of: agent.colour) ?? 0
            focused = true
        }
    }

    private func choose(_ colour: AccountColour) {
        AccountColours.shared.choose(colour, for: agent)
        onClose()
    }
}
