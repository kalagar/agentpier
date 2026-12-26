---
id: 2
type: story
title: "See what changed and what ran"
parent: epic-readable-transcript
covers: ["E05-REQ-12", "E05-REQ-13", "E05-REQ-14", "E05-REQ-15", "E05-REQ-16", "E05-REQ-17", "E05-REQ-18", "E05-REQ-19", "E05-REQ-20"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-3", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md"]
after: [1, "2.1"]
refined: true
hitl: false
risk: medium
---

# See what changed and what ran

## Description

Every edit, command and file read of an agent shows in the chat as a card that Mansour can read at a glance. Today an edit shows old and new text without line numbers, and every file read takes its own row.

- **Edits:** a card for each file, with its path, the number of added and removed lines, and the changed lines with their numbers.
- **Long diffs:** the first 20 lines show; a click shows the rest.
- **Commands:** the command and one state: running, done, failed or stopped. A failed command shows its output at once; a click opens the output of the others.
- **Reads and searches:** several in a row take one line, such as "Read 6 files, searched 2 patterns". A click lists them.
- **Time taken:** "Finished in 1m 12s" shows when a turn ends.
- **After a restart:** the same cards show, without the time taken.

## Requirements

- **E05-REQ-12 — Edit card:** WHEN an agent edits a file, AgentPier shall show its path and the number of added and removed lines.
- **E05-REQ-13 — Real diff:** The edit card shall show the changed lines with line numbers and some unchanged lines around them.
- **E05-REQ-14 — Long diffs:** IF a diff has more than 20 lines, THEN the edit card shall show the first 20 and a control for the rest.
- **E05-REQ-15 — No diff:** IF the agent sends no diff, THEN the edit card shall show the path alone.
- **E05-REQ-16 — Command card:** Each command shall show its text and one state: running, done, failed or stopped.
- **E05-REQ-17 — Failed command:** IF a command fails, THEN its card shall show the output without a click.
- **E05-REQ-18 — Grouped reads:** AgentPier shall combine consecutive file reads and searches in one row that opens on a click.
- **E05-REQ-19 — Time taken:** WHEN a turn finishes in an open chat, AgentPier shall show how long it took.
- **E05-REQ-20 — Restored chats:** AgentPier shall show restored messages, edits and commands in the same form as live ones.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working)
- Must not change: approval and question cards, and the formatting of answers.
- Must not change: cards of other tools, such as a web search or a connected tool.
- Diffs come from the agents. AgentPier does not read the changed files or run Git to make one.
- IF an edit failed or was refused, THEN its card must not look as if the file changed.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E05-REQ-12 | Ask Claude, then Codex, to replace one line of a file with two | Each chat shows one card with the path from the project folder, "+2" in green and "-1" in red, as in Figma | By hand in the app |
| E05-REQ-12, several files | A recorded Codex change that touches three files | Three cards, each with its own path and numbers | Self-check |
| E05-REQ-12, new file | Ask each agent to create a file with five lines | The card shows "+5" and all five lines as added, numbered 1 to 5 | Self-check; look by hand |
| E05-REQ-12, deleted and renamed | A recorded Codex deletion of a file with four lines, and a rename without other changes | The first shows "-4" and the removed lines; the second shows the old and the new path | Self-check |
| E05-REQ-12, failed edit | A recorded edit that the agent reports as failed or refused | The card shows the path and "Failed", without numbers of added and removed lines | Self-check |
| E05-REQ-13 | Ask each agent to change line 40 of a 100-line file | The card shows the old and new line 40 and the unchanged lines that the agent sent around it; the numbers match the file | By hand in the app |
| E05-REQ-13, two places | A recorded edit that changes lines 10 and 80, and adds a line at 10 | Both places show, with a visible gap between them, and the numbers after the added line are right for old and new lines | Self-check |
| E05-REQ-13, look | Compare the card with Figma in both appearances, with a line wider than the card | Same rows, signs and colours; the long line wraps inside the card, and all text is readable | By hand in the app |
| E05-REQ-14, limit | Recorded edits with diffs of 20 and of 21 lines | The first shows all lines and no control; the second shows 20 lines and a control that names 1 more line | Self-check |
| E05-REQ-14, open | Click the control, then click it again | All lines show, then the first 20 again | By hand in the app |
| E05-REQ-14, very long | Ask Claude to create a file with 5,000 lines, open the full diff, and type a message | The card opens, and letters appear as fast as in an idle chat | By hand in the app |
| E05-REQ-15 | A recorded edit without a diff, and one whose diff cannot be read | The card shows the path alone, without "+0 -0" | Self-check |
| E05-REQ-16, running | Ask each agent to run `sleep 20 && echo ready` | The card shows the command and "Running", then "Done" | By hand in the app |
| E05-REQ-16, output | Click the finished card | It opens and shows "ready"; a second click closes it | By hand in the app |
| E05-REQ-16, stopped | Press Stop while `sleep 60` runs, in a Claude and a Codex tab | The card says "Stopped", not "Failed" or "Running" | By hand in the app |
| E05-REQ-16, crash | Force-quit AgentPier while `sleep 60` runs, then reopen | The card says "Stopped" | By hand in the app |
| E05-REQ-16, long command | A command of 30 lines | The card shows its start; opening the card shows all of it | By hand in the app |
| E05-REQ-17 | Ask each agent to run `ls /no-such-folder` | The card says "Failed" and shows the error without a click | By hand in the app |
| E05-REQ-17, long output | Ask each agent to run `seq 1 500; exit 3` | The card says "Failed" and shows the last 20 lines that the agent sent, with a control for the earlier ones | By hand in the app |
| E05-REQ-17, no output | A recorded command that failed without output | The card says "Failed" and shows no empty box | Self-check |
| E05-REQ-18 | Recorded messages: three file reads and two searches in a row, for each agent | One row says "Read 3 files, searched 2 patterns" | Self-check |
| E05-REQ-18, open | Click a grouped row | It lists each file and search pattern; a second click closes it | By hand in the app |
| E05-REQ-18, order | Recorded: two reads, a command, one read, a line of answer text, one read | Three separate rows of reads, in the order in which they happened | Self-check |
| E05-REQ-18, one read | A single read, and the same file read twice in a row | "Read 1 file" both times | Self-check |
| E05-REQ-18, failed read | Recorded: a read of a missing file between two good reads | The failed read has its own card with the error; it is not counted as a file read | Self-check |
| E05-REQ-18, lean-ctx | Ask each agent to read three files, on this Mac with lean-ctx switched on | One row says "Read 3 files" | Self-check; by hand in the app |
| E05-REQ-18, not a read | A recorded `lean-ctx` command that runs a build, and `cat a.txt && rm a.txt` | Each has its own command card | Self-check |
| E05-REQ-19 | Ask each agent something that takes over a minute | "Finished in 1m 12s", with the real time, shows below the answer | By hand in the app |
| E05-REQ-19, format | Recorded times of 800 ms, 59.6 s, 72 s and 3,725 s | "1s", "1m 0s", "1m 12s" and "1h 2m" | Self-check |
| E05-REQ-19, no time | Press Stop during a turn, and end one with an error | No "Finished in" line | By hand in the app |
| E05-REQ-20 | In a Claude and a Codex tab: edit a file, run a command that works and one that fails, read three files. Take a screenshot, quit and reopen | The same cards with the same paths, numbers, diffs, states and grouped row; only the time taken is missing | By hand in the app |
| E05-REQ-20, same source | The same turn as live messages and as a saved conversation, for each agent | Both give the same cards | Self-check |
| E05-REQ-20, old chats | Open a saved chat from before this change, for each agent | Edits, commands and reads show as cards; an edit without a diff shows its path alone | By hand in the app |
| Both agents | Compare a Claude and a Codex chat after the same request | The same kinds of cards, words and colours | By hand in the app |
| INV-1 | Have an agent write a made-up word to a file, quit, then search `~/.config/session-composer/` for the word | No match | By hand |
| INV-3 | Compare checksums of the agents' settings files before and after a session with edits and commands | The files are the same | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added from recorded messages of both agents. The recordings hold made-up text only.

Verify: Ask Claude and Codex to change a file and run its tests. Review both diffs in the chat, restart, and see the same cards.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=14-1792 (Edit Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3629 (Tool cards)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace: grouped reads, edit card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal: grouped reads, time taken)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2364 (06 Restored Session: stopped command)

## Notes

- Decision: 2026-12-26 — Reads and searches that go through lean-ctx count as reads and searches. Without this, the grouped row would rarely appear on Mansour's Mac.
- Decision: 2026-12-26 — A failed command shows the last 20 lines of its output, because the error is usually at the end.
- Decision: 2026-12-26 — Every command keeps its own card. Figma's Codex screen puts "ran 2 commands" into the grouped row, but E05-REQ-16 asks for the text and state of each command.
- Checked: trials on 2026-12-26 with Claude Code and codex-cli 0.180.0. Both send a diff with line numbers for an edit, live and in saved conversations. Claude sent three unchanged lines around a change, Codex one.
- Checked: for a new file Claude sends the content and an empty diff. Codex sends the bare content for a new or deleted file, so those line numbers must be counted.
- Checked: Codex reports one patch with several files as one item. It also reports the time a command and a turn took; Claude reports the time of a turn.
- Checked: with Mansour's lean-ctx hook, Codex reads files with commands such as `lean-ctx read a.txt`, which it labels "unknown". Claude may read through lean-ctx's own tools (`ctx_read`, `ctx_search`, `ctx_tree`).
- Not tried: how each agent reports a refused edit. Record one before building that case.
- Figma draws no control for a long diff, no gap between two places in a file, and no renamed or deleted file. Ask Mansour before adding a new visual element for one.
