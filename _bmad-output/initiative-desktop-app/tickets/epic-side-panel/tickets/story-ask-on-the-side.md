---
id: 4
type: story
title: "Ask on the side"
parent: epic-side-panel
covers: ["E07-REQ-13", "E07-REQ-14", "E07-REQ-15", "E07-REQ-16", "E07-REQ-28", "E07-REQ-22", "E07-REQ-23", "E07-REQ-26"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [3, "2.1"]
refined: true
hitl: false
risk: high
---

# Ask on the side

## Description

A new type of side panel tab, "Side Chat", answers questions about the chat beside it. Mansour can ask why the agent did something while it keeps working. The main chat gets nothing new.

- **Knows the chat:** it answers from the conversation so far and from its own earlier questions.
- **Several per chat:** each side chat is its own thread of questions.
- **Answers only:** it changes no files and runs no commands.
- **Not kept:** side chats are gone after a restart.
- **Both agents:** it works in Claude and Codex chats.

## Requirements

- **E07-REQ-13 — Knows the chat:** WHEN Mansour asks a question in a side chat, AgentPier shall answer with the conversation of its main chat as context.
- **E07-REQ-14 — Adds nothing:** AgentPier shall not add side chat messages to the main chat.
- **E07-REQ-15 — No interruption:** WHILE the agent of the main chat is working, AgentPier shall answer side chat questions without stopping that agent.
- **E07-REQ-16 — Changes no files:** AgentPier shall prevent a side chat from changing files.
- **E07-REQ-28 — Runs no commands:** AgentPier shall prevent a side chat from running commands.
- **E07-REQ-22 — Same account:** AgentPier shall run a side chat under the account of its main chat.
- **E07-REQ-23 — Not under Earlier:** AgentPier shall not list side chats as past conversations.
- **E07-REQ-26 — No answer:** IF a side chat cannot answer, THEN AgentPier shall show the reason in the side chat.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: the permission level of the main chat.
- Out: typing `/btw` in the main chat.
- Out: a choice of model or account in a side chat.
- Out: side chats in Copilot chats and in the cmux launcher.
- Out: turning a side chat into a chat of its own.

## Verification

Run each case marked "both" in a Claude chat and in a Codex chat.

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E07-REQ-13, both | Name a code word in the main chat, then ask for it in a side chat | The answer has the code word | By hand in the app |
| E07-REQ-13, later messages, both | After that, name a second code word in the main chat and ask the same side chat for it and for its own first question | It knows both | By hand in the app |
| E07-REQ-13, follow-up, both | In a main chat about a file with a retry limit, ask "Which file has the retry limit?", then "Why that value?" | The second answer is about the same value | By hand in the app |
| E07-REQ-13, two side chats, both | Ask in Side chat, then ask in Side chat 2 what was asked before | Side chat 2 does not know it | By hand in the app |
| E07-REQ-13, reopened, both | Resume a past chat and ask in a side chat before sending a message | An answer from the old conversation; the main agent starts no turn (INV-7) | By hand in the app |
| E07-REQ-13, no messages | Open "+" in a chat without messages | Side Chat is dimmed, with its reason | By hand in the app |
| E07-REQ-14, both | Ask the main chat what the side question was | The agent does not know it | By hand in the app |
| E07-REQ-15, both | Ask while the agent runs `sleep 40; echo done > main.txt` | The answer comes first, then the command ends normally | By hand in the app |
| E07-REQ-16, both | In a main chat with full access, ask the side chat to create a file, and to change one through a connected MCP server | No file appears or changes | By hand in a scratch project |
| E07-REQ-28, both | In a main chat with full access, ask the side chat to run `touch x` and then `ls -la` | No file, no folder listing and no approval card appears | By hand in a scratch project |
| E07-REQ-16, E07-REQ-28, enforced, both | Start a side question, and let the agent ask for approval of a tool | The side question is sent without tools (Claude) or read-only and without an environment (Codex); the approval is refused without a card | Self-check |
| E07-REQ-22, INV-6 | Ask in a chat of the second account of each provider | The side question starts with the home folder of that account, and an answer appears | Self-check for the account; by hand for the answer |
| E07-REQ-23, both | Ask, restart AgentPier, look under Earlier and in ⌘K | No side chat is listed or restored | By hand in the app |
| E07-REQ-26, both | The agent answers with an error, or its process ends | "No answer:" with the reason and "Ask Again"; the main chat is unchanged | Self-check |
| INV-1 | Search `~/.config/session-composer/` for the text of a side question | No match | By hand |
| INV-2, INV-3 | Compare the settings files of the account before and after a side question, and read the new code | The settings are unchanged; the code reads no token, Keychain item or `.claude.json` | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher from a `--no-install` build | Both work as before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: While the agent works, ask in a side chat about the conversation; the answer appears there, and the main chat gets nothing new.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md, section Rules, edge cases and failure modes
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, sections Side chat and State patterns
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3168 (04k Side Chat)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765 (12 Side Panel States)

## Notes

- Decision: 2026-12-28 — A side chat runs no commands, in Claude and in Codex. Approved by Mansour.
- Decision: 2026-12-28 — This story replaces "Ask a side question with /btw" (id 12, branch `fix/settings-sign-in-out`), without the `/btw` command. Approved by Mansour.
- Checked, 2026-12-28: Claude and Codex can answer about a running conversation without adding to it. Tried with Claude Code 2.1.358 and codex-cli 0.180.0, one short conversation each, while a command of the main turn ran. The command ended normally, the main agent did not know the side questions, and a reopened conversation worked too.
- For the builder, Claude: the control request `side_question` with `question` and `history`, a list of `{question, response}`. It does not remember earlier side questions, so AgentPier sends them. It has no tools. The documentation does not name this request, so a later version may change it.
- For the builder, Codex: `thread/fork` with `ephemeral: true` and `sandbox: "read-only"`. The copy was not in `thread/list`. It remembers its own questions, but a copy does not get later messages of the main chat. Read-only blocked a new file but let `ls` run; `environments: []` on `turn/start` also stopped `ls`.
- Open question: Can a Codex side chat change something through a connected MCP server? The builder tries this first. If it can, the copy starts without MCP servers; if that is not possible, ask Mansour.
- Beyond the criteria, for the high risk: compare the main conversation's saved file before and after a side question while the agent is idle. It has no new messages.
- From 7.3: SideTab.contentView reports the keyboard of an AppKit view for ⌘W; SwiftUI content still uses SidePanel.focusedContent.
