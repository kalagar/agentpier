---
type: epic
title: "Readable transcript"
parent: initiative-desktop-app
covers: ["CAP-6"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md", "_bmad-output/initiative-desktop-app/research-desktop-ux.md"]
companions: []
after: []
refined: true
risk: medium
---

# Readable transcript

## Description

A long answer reads like a document, and every edit shows what changed, line by line. This holds for Claude and Codex chats, live and restored. Today headings, lists and tables appear as raw Markdown, and an edit shows the old and new text without line numbers.

## Outcome

Mansour reads long answers and reviews edits in the chat, without opening another app (OKR-1, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements

**Answers**

- **E05-REQ-01 (OKR-1) — Text structure:** AgentPier shall show headings, paragraphs, quotes, bold, italic, links and inline code as formatted text.
- **E05-REQ-02 — Lists:** AgentPier shall show bulleted, numbered and nested lists.
- **E05-REQ-03 — Checked steps:** AgentPier shall show a task list with a mark for each done and open step.
- **E05-REQ-04 — Tables:** AgentPier shall show a Markdown table with aligned columns and a header row.
- **E05-REQ-05 — Wide content:** IF a table or code line is wider than the chat, THEN AgentPier shall let that block scroll sideways.
- **E05-REQ-06 — Code blocks:** AgentPier shall show a code block with its language name, a Copy button and coloured syntax.
- **E05-REQ-07 — Copy code:** WHEN Mansour clicks Copy, AgentPier shall put the full code of that block on the clipboard.
- **E05-REQ-08 — While it is written:** WHILE an answer is being written, AgentPier shall show the part received so far as formatted text.
- **E05-REQ-09 — Links:** WHEN Mansour clicks a web link, AgentPier shall open it in the default browser.
- **E05-REQ-10 — No remote images:** AgentPier shall not load images that an answer links to.
- **E05-REQ-11 — Unknown Markdown:** IF part of an answer cannot be formatted, THEN AgentPier shall show that part as plain text.

**Edits and tools**

- **E05-REQ-12 — Edit card:** WHEN an agent edits a file, AgentPier shall show its path and the number of added and removed lines.
- **E05-REQ-13 — Real diff:** The edit card shall show the changed lines with line numbers and some unchanged lines around them.
- **E05-REQ-14 — Long diffs:** IF a diff has more than 20 lines, THEN the edit card shall show the first 20 and a control for the rest.
- **E05-REQ-15 — No diff:** IF the agent sends no diff, THEN the edit card shall show the path alone.
- **E05-REQ-16 — Command card:** Each command shall show its text and one state: running, done, failed or stopped.
- **E05-REQ-17 — Failed command:** IF a command fails, THEN its card shall show the output without a click.
- **E05-REQ-18 — Grouped reads:** AgentPier shall combine consecutive file reads and searches in one row that opens on a click.
- **E05-REQ-19 — Time taken:** WHEN a turn finishes in an open chat, AgentPier shall show how long it took.
- **E05-REQ-20 — Restored chats:** AgentPier shall show restored messages, edits and commands in the same form as live ones.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Answers read like a document | E05-REQ-01 to E05-REQ-11 | INV-1, INV-5 | OKR-1 |
| **S2** | See what changed and what ran | E05-REQ-12 to E05-REQ-20 | INV-1, INV-3, INV-5 | OKR-1 |

## Done when

- A long answer with a table, a list and an edited file reads without opening another app.
- The same request in a Claude tab and a Codex tab shows the same kinds of cards.
- A restored chat looks like it did before the restart, apart from the time taken.
- Typing stays smooth while a long answer is being written.
- The cmux launcher and installer still work (INV-5).

## Boundaries

- Non-goal: the Changes panel in the right sidebar; owner: epic-side-panel.
- Non-goal: editing, reverting or approving a change from its card.
- Non-goal: formatting of Mansour's own messages; they stay as typed.
- Non-goal: test totals such as "18 passed" on a command card.
- Non-goal: the agents' private reasoning.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E05: Readable transcript
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal: heading, table, code block, grouped reads, time taken)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace: lists, inline code, edit card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2364 (06 Restored Session: checked steps, stopped command)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=14-1792 (Edit Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3629 (Tool cards)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, section Technology

## Notes

- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX. Stated by Mansour.
- Decision: 2026-12-26 — The Changes panel stays out, although Figma draws it. The parent PRD keeps new right sidebar panels for later, until there is a concrete need.
- Decision: 2026-12-27 — Mansour now wants it. It becomes the changes tab of epic-side-panel (7.2), which replaces the decision above. This epic stays as it is.
- Decision: 2026-12-26 — A diff longer than 20 lines starts shortened. Figma draws only short diffs.
- Decision: 2026-12-26 — A command card says "Done" where Figma shows "18 passed", because the agents do not report test totals.
- Decision: 2026-12-26 — S2 waits for "Codex answers live" (2.1), which brings the Codex connection that carries diffs.
- Assumption: S1 may be built beside Conversations continue. Both touch the chat view, but S1 changes only how answer text is drawn.
- Assumption: No separate PRD for this epic, because the parent PRD, Figma and the code settle the rest.
- Checked: Claude's saved conversations hold a line-numbered diff for each edit, and Codex's `app-server` interface has a diff for each file change. `codex exec`, which the app uses today, is read without one, so S2 waits for "Codex answers live".
- For the builder: macOS can parse Markdown, tables included, without a package. Coloured syntax may need one; ask Mansour before adding a dependency.
