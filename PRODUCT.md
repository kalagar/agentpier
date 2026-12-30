# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

Closest supported value, not a fact about the product: AgentPier is a native macOS 15+ app (SwiftUI and AppKit). Impeccable has no macOS value. Follow Mac conventions, not browser or iOS ones. `docs/index.html` is the only web page.

## Users
One user: the owner, on their own Mac, running Claude Code and Codex sessions across several accounts and projects. The README and website address a wider audience, but design decisions follow the owner's daily use.

## Product Purpose
A native Mac workspace for chatting with Claude Code and Codex and using terminals in one window. The aim is to come as close as possible to the official Claude and Codex desktop apps. It succeeds when the owner can run Claude and Codex across all their accounts here without switching to the official apps.

## Positioning
Both agents and several accounts of each, in one native window.

## Operating Context
- The Mac app is the main product. The cmux installer, launcher and Claude Code status line are secondary.
- Sessions run through the locally installed Claude Code and Codex command-line tools.
- Work is organised by project folder.

## Capabilities and Constraints
- Exists today: agent chat, terminals, a side panel, and a launcher for project, account, model, effort and first prompt.
- In scope, not all built: suggested replies, past-session history, and project folders with several tabs. A main tab is a chat; terminals open in the side panel of their chat.
- Version 1 is Mac only. Version 2 is a terminal app for macOS, Linux and Windows; version 3 is an Electron app. The Mac app is kept until version 3.
- Never: users other than the owner.
- Never store prompt text in preferences.
- The launcher must not write to agent settings. Never touch logins, tokens, Keychain items or `.claude.json`.
- In views, colours come from `Theme` in `composer/Sources/AgentPier/DesignSystem/Theme.swift`; no raw hex values.

## Brand Commitments
- Name: AgentPier.

## Evidence on Hand
- Screenshots of the launcher, cmux and status line: `docs/screenshots/`.
- Draft requirements and research: `_bmad-output/prd-desktop-app/prd-desktop-app.md`, `_bmad-output/research-desktop-ux.md`.
- No testimonials, usage numbers or customers. Do not invent any.

## Product Principles
1. Claude and Codex are equal: neither gets a better or more prominent experience.
2. The owner's daily use decides, not a general audience.
3. The Mac app leads; the cmux setup supports it.
