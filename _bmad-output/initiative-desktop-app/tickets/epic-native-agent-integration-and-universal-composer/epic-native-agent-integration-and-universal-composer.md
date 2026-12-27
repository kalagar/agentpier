---
type: epic
title: "Native Agent Integration and Universal Composer"
parent: initiative-desktop-app
covers: ["CAP-3", "CAP-5"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
companions: []
after: []
refined: true
risk: medium
---

# Native Agent Integration and Universal Composer

## Outcome

Mansour can install a supported skill, find it and send it from the correct chat without asking for an app change. This supports OKR-1, ten working days using AgentPier for all Claude and Codex work. Use the initiative’s daily tally.

## Scope

Mansour reported repeated fixes for individual slash commands and dollar mentions. In composer/Sources/AgentPier/Workspace, Suggestions.swift scans three Codex folders, caches results until quit and matches only a single word. CodexChat.swift sends text and images. ClaudeChat.swift already handles local command replies. Reuse the native editor, its @ cursor handling and the existing provider connections.

Keep the current SwiftUI app. The scope covers native Claude and Codex prompts. Preserve the cmux launcher and other providers. Skill installation, a terminal emulator for interactive commands, MCP management, worktrees and chat redesign are separate work.

## Invariants

Apply INV-1 through INV-7 from the [desktop initiative](../../initiative-desktop-app.md). Keep prompts out of preferences. Leave credentials and agent settings alone. Preserve close, restore, launcher and approval behavior. Bind each request to the visible account and folder. Resume never submits a message.

## Requirements

### 9.1 Choose and send the right Codex skill

I can pick a skill before my first message, even when two skills share a name.

- **E09-REQ-01 (OKR-1)** — When I type $ in a Codex chat, list enabled, user-selectable skills returned by skills/list for the active account and project. Include plugin skills the server exposes. Use the provider name and description, even when the folder name differs.
- **E09-REQ-02 (OKR-1)** — When names match, show enough source or path detail to choose. Keep the selected name and path together. Never choose by name alone when it is ambiguous.
- **E09-REQ-03 (OKR-1)** — When I send, include the visible text and an explicit skill input with the selected name and path in turn/start. Preserve attachments and existing approval rules. Opening the list must never start a turn.

**Check** — Return two review skills from different folders, a disabled skill and an unfamiliar plugin skill. Select the second review. Inspect one outgoing turn for its exact path, text and image. Verify the disabled item is absent and the plugin can be selected without a code change.

### 9.2 Run Claude slash commands with arguments

I can choose a project or plugin command and see its reply in the same chat.

- **E09-REQ-04 (OKR-1)** — When I type / at the start of a Claude prompt, use the commands available through the active Claude session or its matching initialization reply. Keep plugin namespaces. Exclude commands known to require the interactive terminal.
- **E09-REQ-05 (OKR-1)** — When I submit a supported command, send the full slash expression and arguments once. Show local replies as well as streamed replies. If Claude rejects it, explain the failure and keep the text available for editing.
- **E09-REQ-06 (OKR-1)** — When a command is known to be terminal-only, explain how to use it there. Never run shell commands, silently retry as a normal prompt or change permissions. Keep ordinary paths and dollar amounts as text.

**Check** — Simulate /team:review src with a local reply, then a streamed reply in a separate run. Check one submission per run. Try a terminal-only action and a rejected command. Check no extra turn and no lost arguments.

### 9.3 Combine skills and files anywhere in a draft

I can add several skills while writing without replacing the rest of my message.

- **E09-REQ-07 (OKR-1)** — When I type a Codex $ mention at a word boundary, match the token at the cursor. Keep Claude / at the start and @ for project files. Use the same rules in the native first-message editor and follow-up chats where the provider is supported.
- **E09-REQ-08 (OKR-1)** — When I choose with Return, Tab or a click, replace only the active token. Keep surrounding text, cursor position, other selections and attachments. Arrow keys move through results and Escape closes the list. Choosing never submits.
- **E09-REQ-09 (OKR-1)** — When I edit or remove a selected mention, remove its old reference. At send time include each distinct selected skill once and preserve all visible text. Offer a choice for ambiguous typed names. Never interpret currency, URLs or email addresses as selected skills.

**Check** — Compose “Use $build then $review on @File.swift” with a suffix and an image. Insert in the middle, cancel once, then select both. Check two skill paths and the file. Delete one mention and check only the remaining path. Repeat with a pasted prompt, emoji and keyboard-only input.

### 9.4 Keep suggestions current across accounts and projects

I can install or remove skills and switch tabs without restarting AgentPier or sending a stale selection.

- **E09-REQ-10 (OKR-1)** — When Codex reports skills/changed, reload the affected list. On explicit refresh use forceReload for Codex and repeat discovery for Claude. If a provider needs a new session, explain that without closing the current chat.
- **E09-REQ-11 (OKR-1)** — When a tab, account or folder changes, use only its own results. Discard late replies from older requests. Reuse an in-flight lookup for the same context and avoid a provider request per keystroke.
- **E09-REQ-12 (OKR-1)** — If discovery fails or is unsupported, distinguish this from an empty list. Offer retry where possible and keep plain chat usable. Never use another account’s list or assume an unknown provider is Codex.
- **E09-REQ-13 (OKR-1)** — If a selected skill is missing, disabled or changed on refresh or resume, require a fresh selection or removal before sending it. Keep the draft and never send automatically.

**Check** — Delay project A, switch to B, then finish A. Check B stays correct. Add a skill, refresh, remove it and try to send the old draft. Simulate timeout, empty results and recovery. Confirm ordinary text works and restoring a tab sends zero turns.

## Verification

Add repeatable checks to AgentPier’s self-check for each story. Use simulated provider replies and capture requests without real prompts or credentials. Run swift build and swift run AgentPier --self-check in composer. Check the keyboard flow in the scratch app. Record provider versions and any live checks skipped. A successful send means the provider received the intended input. It cannot guarantee the model follows every instruction.

## Implementation references

Follow the installed provider’s supported behavior. Use T3 Code for the provider and editor split, and CodexMonitor for workspace refresh. Claude’s public documentation describes supported behavior. No private implementation is assumed.

- [Codex](https://developers.openai.com/codex/app-server/)
- [Codex source](https://github.com/openai/codex/tree/main/codex-rs/app-server)
- [CodexMonitor](https://github.com/Dimillian/CodexMonitor/blob/dd61b9abd37de5ded86e82b9fe8a83fd49d46fa5/src/features/skills/hooks/useSkills.ts)
- [T3 Code provider](https://github.com/pingdotgg/t3code/blob/ec58ee7c3785c2831f1346747f923f7217ee3d36/apps/server/src/provider/CodexProvider.ts)
- [T3 Code editor](https://github.com/pingdotgg/t3code/blob/ec58ee7c3785c2831f1346747f923f7217ee3d36/apps/web/src/components/ChatView.tsx)
- [Claude Code](https://code.claude.com/docs/en/skills)
- [Claude Agent SDK](https://code.claude.com/docs/en/agent-sdk/skills)
