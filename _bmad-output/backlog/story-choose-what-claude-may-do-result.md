---
title: "Choose what Claude may do without asking"
ticket: 9
status: built
interactive: true
review: "low"
baseline_revision: "cb09bcff9f3fed15cdb97cbe5faf91709270e921"
---

# Choose what Claude may do without asking: result

A Claude chat shows its permission mode below the message box. A click opens the menu with the five modes, in a new chat and in a running one.

"App run" means the app's own code in a debug copy with its own home folder and project, connected to the real Claude Code 2.1.358 with Haiku. The first account's settings named Plan, the second account had no settings. "Self-check" means `AgentPier --self-check`: passed on the final code.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `Providers/PermissionMode.swift:11`, `Pickers/PermissionPicker.swift` | App run: menu in a new and in a running chat | Five modes with the texts of the ticket |
| REQ-02 | `Pickers/PermissionPicker.swift:83` | App run | The check mark was on the mode in use: Plan, Manual, Bypass permissions. With Accept edits and Auto, the menu was not opened again: NOT VERIFIED |
| REQ-03 | `Composer/ComposerView.swift:21`, `Workspace/ChatView.swift:108` | App run | The name of each of the five modes was shown while the menu was closed |
| REQ-04 | `Pickers/PermissionPicker.swift:11`, `:80` | App run | Bypass permissions is red in the menu and below the message box |
| REQ-05 | `Workspace/ClaudeChat.swift:150` | App run: new chats in Manual and Bypass permissions; self-check: Plan | Manual asked before Write. Bypass permissions deleted two files without a card. A new chat started in Plan was only checked with a stub; a continued chat in Plan presented a plan |
| REQ-06 | `Workspace/ClaudeChat.swift:265` | App run: Manual to Accept edits to Bypass permissions in one conversation | Switched without a restart. The edit that waited for an answer then ran; the next command deleted a file without a card |
| REQ-07 | `Composer/ComposerModel.swift:278`, `Providers/PermissionMode.swift:57` | App run; self-check of the settings file | Plan for the first account, Manual for the second |
| REQ-08 | `Workspace/ClaudeChat.swift:408` | App run: plan allowed; self-check | Changed from Plan to Manual |
| REQ-09 | `Workspace/ClaudeChat.swift:454` | App run with Bypass permissions turned off in Claude's settings; self-check | Manual stayed |
| REQ-10 | `Workspace/ClaudeChat.swift:462` | The same | "The permissions did not change. Cannot set permission mode to bypassPermissions because it is disabled by settings or configuration" |
| REQ-11 | `Workspace/ClaudeChat.swift:265` | Self-check with two running chats | The other chat kept its mode. In the app, only checked beside an unstarted chat |
| REQ-12 | `Workspace/ChatView.swift:108` | App run, new and running chat | Applied at once |
| REQ-13 | `Workspace/WorkspaceController.swift:371` | App run: chat left in Bypass permissions, app restarted, chat continued | Plan, started with `--permission-mode plan`. After the plan was allowed, Write showed a card |
| INV-2 | none | Reading the code | No login, token, Keychain item or `.claude.json` is opened |
| INV-3 | `Providers/PermissionMode.swift:57` reads only | Checksums of both Claude `settings.json` and Codex `config.toml` before and after | Unchanged |
| INV-4 | none | Reading the code | How chats stop and close was not changed |
| INV-5 | `Composer/ComposerModel.swift:278` | `./install.sh --yes --home "$(mktemp -d)"`, `./composer/scripts/build.sh --no-install`, launcher window opened | Exit 0; the window is without the menu. Starting a session from the launcher: NOT VERIFIED |
| INV-6 | `Workspace/WorkspaceController.swift` | Reading the code | Account and folder are passed as before |

Codex keeps its note and has no menu yet. NOT VERIFIED in the app: the number keys in the menu, the menu below the button in a tall window, and a card that arrives while the menu is open.

## Rulings

- Ruling: AgentPier always tells Claude which mode to use, so that the shown mode is the one that runs - a mode in a project's own Claude settings no longer counts for chats in AgentPier.
- Ruling: every Claude chat starts with `--allow-dangerously-skip-permissions` - without it, Claude refuses a later change to Bypass permissions - the option turns nothing on by itself.
- Ruling: the menu stays open when a card arrives - otherwise a Return meant for the menu could allow the card.

## Known behaviour

- Claude Code answers a waiting card itself when the new mode allows the action. The card then disappears and the action runs.

## Review

Low: two passes by the author, no independent reviewer. The project's default is medium, which needs a separate agent; none was started because Mansour had not asked for one.

- Fixed, medium: when Claude refused a mode while it was writing, the rest of that answer was lost. The self-check failed before the fix and passes after it.
- Fixed, medium: a card that arrived while the menu was open closed it and moved the cursor to the message field.
