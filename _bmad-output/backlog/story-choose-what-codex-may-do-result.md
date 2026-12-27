---
title: "Choose what Codex may do without asking"
ticket: 10
status: built
interactive: true
review: "low"
baseline_revision: "c3a3c988f77a624982cb64337ab5602bfd25df9c"
---

# Choose what Codex may do without asking: result

A Codex chat shows its permission level below the message box. A click opens the menu with the four levels, in a new chat and in a running one. The fixed note "Codex can edit files in this project without asking" is gone.

How it was checked:

- "App run": the app's own code in a debug copy with its own home folder, connected to the real Codex 0.180.0 and its real sandbox. The answers of the model came from a local stand-in that ran given commands, because Mansour's Codex account had reached its usage limit.
- "Real Codex": scripts that sent real messages to Codex 0.180.0 with Mansour's account, in conversations that are not saved, before the limit was reached.
- "Self-check": `AgentPier --self-check`, with a stub for Codex. It passed on the final code.

## Verification & AC Proof

Paths are below `composer/Sources/AgentPier/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 | `Providers/PermissionMode.swift:19`, `Pickers/PermissionPicker.swift` | App run: menu in a new and in a running chat | Four levels with the texts of the ticket |
| REQ-02 | `Pickers/PermissionPicker.swift:84` | App run | The check mark was on Approve for me, Ask for approval and Read only while in use. On Full access: NOT VERIFIED |
| REQ-03 | `Composer/ComposerView.swift:21`, `Workspace/ChatView.swift:108` | App run | The name of each of the four levels was shown while the menu was closed |
| REQ-04 | `Pickers/PermissionPicker.swift:11`, `:81` | App run | Full access is red in the menu and below the message box |
| REQ-05 | `Composer/ComposerModel.swift:275`, `Providers/PermissionMode.swift:100` | App run: Mansour's account in a trusted project; a test account that names no level, in a trusted and in an untrusted project | Approve for me; Ask for approval; Read only |
| REQ-06 | `Workspace/CodexChat.swift:488` | App run in Read only; Real Codex, each level | See "What Codex really asks" |
| REQ-07 | `Workspace/CodexChat.swift:516` | App run: Ask for approval to Read only in one conversation; Read only, Full access, Read only, Full access in another; self-check | Each level counted from the next message. After Ask for approval had written a file, Read only showed a card and wrote nothing. In Full access a network command ran without a card. Back in Read only, the sandbox blocked a write |
| REQ-08 | `Providers/PermissionMode.swift:132`, `Workspace/CodexChat.swift:649` | Self-check, new and continued chat | "Custom"; Codex keeps the setting. Not seen in the app |
| REQ-09 | `Workspace/CodexChat.swift:631`, `:710` | Self-check | The reported level shows |
| REQ-10 | `Workspace/CodexChat.swift:185` | App run with two running chats in two projects; self-check | The other chat kept Ask for approval |
| REQ-11 | `Workspace/ChatView.swift:108` | App run, new and running chat | Applied with no question |
| REQ-12 | `Workspace/WorkspaceController.swift:371`, `Workspace/CodexChat.swift:502` | App run: chat left in Full access, app restarted, chat continued | Ask for approval, the account's level. The next request beyond the sandbox showed a card |
| INV-2 | none | Reading the code | No login, token, Keychain item or `.claude.json` is opened |
| INV-3 | Codex is only asked, with a conversation that is not saved | Checksums of Codex `config.toml` and both Claude `settings.json` before and after | Unchanged |
| INV-4 | none | Reading the code | How chats stop and close was not changed |
| INV-5 | `Composer/ComposerModel.swift:275` | `./install.sh --yes --home "$(mktemp -d)"`, `./composer/scripts/build.sh --no-install` | Exit 0 for both. Starting a Codex session from the launcher: NOT VERIFIED |
| INV-6 | `Workspace/WorkspaceController.swift` | Reading the code; self-check | Account and folder are passed as before |

### What Codex really asks

| Level | Seen |
|---|---|
| Read only | Asked before it wrote a file (real Codex). In the app, a card showed and nothing was written before Allow |
| Ask for approval | Wrote in the project without asking; asked before a network command |
| Approve for me | A reviewer agent approved the network command; no card |
| Full access | The network command ran without asking |

NOT VERIFIED:

- Full access writing next to the project. The test projects were in the temporary folder, where Codex may always write, so this would have proved nothing.
- A message sent in the app while Codex works, after another level was picked. Only the self-check covers it.
- The number keys in the menu.

## Rulings

- Ruling: a message with a newly picked level waits until the running answer ends - a message that joins a running answer gets the old level; in a test, a Read only message wrote a file that way.
- Ruling: AgentPier asks Codex for the account's level with a conversation that is not saved - only Codex knows the result of its settings and the folder.
- Ruling: a continued conversation is always given the account's level by name - without it, Codex goes on with the last one, even Full access.
- Ruling: if Codex starts with another level than the chosen one, nothing is sent and the reported level shows - the next message goes with the level that shows.

## Known behaviour

- In a project that Codex does not trust yet, new chats start in Read only. Before this change they could edit files at once.
- The level shows "Account setting" until Codex answers, about 2 seconds with Mansour's account. If Codex does not answer, it stays; the chat still starts with the account's setting.
- After a switch in a running chat, Codex confirms only that it accepted the message, not the level.
- Extra folders or network access from the account's settings are missing after a switch to Ask for approval or Approve for me, if the chat began in another sandbox. Codex then asks more often.
- "Custom" cannot be picked again after a change to one of the four levels.

## Review

Low: two passes by the author, no independent reviewer. The project's default is medium, which needs a separate agent; none was started because Mansour had not asked for one.

- Fixed, medium: a level that Codex reported before its reply to the message was overwritten by the chosen one.
- Fixed, high: a message with a stricter level could join a running answer and run with the old level. The self-check fails without the fix and passes with it.
