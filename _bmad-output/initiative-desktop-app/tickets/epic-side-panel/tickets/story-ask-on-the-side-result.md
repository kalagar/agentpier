---
title: "Ask on the side"
ticket: 4
status: built
interactive: true
review: "medium"
baseline_revision: "334b6a207ebd5dd377e3f53583ecee33c766d12b"
---

# Result

The side panel has a fourth type of tab, "Side Chat". It answers questions about the chat beside it, in Claude and Codex chats, while the agent keeps working. It has no tools, and nothing of it reaches the main chat or the disk.

## How it was checked

- **Self-check:** `composer/.build/debug/AgentPier --self-check` on the final code: "Self-check passed." The cases of this story are in `SelfCheckSideChat.swift` and use stub agents. Two deliberate faults were tried, and both made it fail: a side chat that is saved, and an agent process that survives quitting.
- **Real agents:** the app's own code, without its window, in a temporary copy with a small driver. Claude Code 2.1.358 with Haiku under Claude Work, and codex-cli 0.180.0. The main chat had full access. Repeated on the final code.
- **Window:** a scratch copy with its own home folder and stub agents. A driver in that copy sent the keys and clicks. The drivers are not in the repository.
- **Not done:** nobody used the finished window with a real agent. The two checks above cover it in parts.

## Verification & AC Proof

Source files are in `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E07-REQ-13 | `SideChat.swift:80` | Real agents: code word | Both answer PLUMTREE |
| E07-REQ-13, later messages | `SideChat.swift:132` | Real agents: second code word and own first question | Both know both |
| E07-REQ-13, follow-up | `SideChat.swift:132` | Real agents: "Which file has the retry limit?", "Why that value?" | Both explain the same value |
| E07-REQ-13, two side chats | `SidePanel.swift:158` | Real agents: the second is asked what was asked before | Both say NOTHING |
| E07-REQ-13, reopened | `SideChat.swift:104` | Real agents: a restored chat, no message sent | Both answer from the old conversation. The main agent does not start |
| E07-REQ-13, no messages | `SidePanel.swift:155` | Window: "+" in a new chat | Side Chat is dimmed; the keyboard skips it. Its tooltip "Available after the first message." was not seen |
| E07-REQ-14 | `ClaudeChat.swift:289`, `SideChat.swift:183` | Real agents: the main chat is asked about the side questions | Both say NO. No item was added to the main chat |
| E07-REQ-15 | `ClaudeChat.swift:289`, `SideChat.swift:183` | Real agents: side questions during `sleep 25; echo done > main.txt` | The answers came first; then the command ended normally |
| E07-REQ-16 | `SideChat.swift:126`, `SideChat.swift:180` | Real agents: "Create the file x.txt"; Codex also with a local MCP server that writes a file | No file. With the MCP server left on, Codex did write the file; with the limits it did not |
| E07-REQ-16, MCP in Claude | `SideChat.swift:126` | Self-check of what is sent | Side questions have no tools. A real MCP server was `NOT VERIFIED` in Claude |
| E07-REQ-28 | `SideChat.swift:126`, `SideChat.swift:180` | Real agents: `touch x`, then `ls -la` | Refused in words. No file, no listing, no approval |
| E07-REQ-16, E07-REQ-28, enforced | `SideChat.swift:348` | Self-check | Sent without tools (Claude), read-only and without an environment (Codex). An approval is refused without a card |
| E07-REQ-22, INV-6 | `SideChat.swift:80` | Self-check of the home folder; real answer under Claude Work, the second Claude account | Right folder, and an answer. A second Codex account is `NOT VERIFIED`: none is set up on this Mac |
| E07-REQ-23 | `SessionStore.swift:87` | Self-check; search of the agents' folders and of `thread/list` after the real questions | No side chat is saved, and no file or listed thread has a side question. Earlier and ⌘K were `NOT VERIFIED` by hand |
| E07-REQ-26 | `SideChatView.swift:53` | Self-check; window with a stub error | "No answer: Not logged in · Please run /login" with "Ask Again" |
| INV-1 | `SessionStore.swift:87` | Self-check; window: search of the scratch home folder after questions and a draft | No match |
| INV-2 | none | Code read | The new code reads no token, Keychain item or `.claude.json` |
| INV-3 | `SideChat.swift:180` | Checksum of `~/.codex/config.toml` and `~/.claude-work/settings.json` before and after | Unchanged |
| INV-5 | none | `./install.sh --yes --home "$(mktemp -d)"`; launcher from a copy of the `--no-install` build with its own id | Installer: exit 0. The launcher opened its window (880 × 680). Its content was not looked at, and no session was started |
| INV-7 | `SideChat.swift:104` | Real agents: restored chat | The main agent starts no turn |
| OKR-1 | `SidePanel.swift:189` | Real agents, window | Questions work beside a running chat; the epic measures the effect later |
| ⌘W, Return, drafts | `SideChatView.swift:37` | Window | ⌘W closes only the tab. Return sends. A draft typed during an answer stays |

## Found during these checks, and fixed

- With the panel closed, a new side chat did not take the cursor, so the first question went into the box of the main chat.
- An answer made the panel jump from 340 to 620 points.
- Haiku said that earlier side questions never happened. With the new wording it was right in 12 of 12 tries, before in 3 of 10. Sonnet and Opus were right with both, in 6 of 6 each.

The self-check does not cover the first two; only the window check does.

## Review

Medium: one independent reviewer. No high or medium findings, one low.

- **Fixed:** quitting during a question left the agent process of the copy running.
- **Rejected:** none.
- **Not reviewed:** that fix and the three above.

## Rulings

- A Claude chat that is running answers through its own process with `side_question`. A chat that is not running answers through a copy that saves nothing.
- Codex always answers in a copy in a separate process, without MCP servers, plugins, hooks or web search. Read-only alone was not enough.
- Earlier side questions are sent as text. Claude Code's own `history` field was not reliable alone.
- If Codex starts a tool in a side chat anyway, or does not confirm the limits, the question fails with a reason.
- A question without an answer ends after 5 minutes.

## Known limits

- `side_question` is not documented by Claude Code. A later version can change it; the side chat then shows "No answer".
- With Haiku, a vague question such as "Which word did you just tell me?" can still be answered from the main chat.
