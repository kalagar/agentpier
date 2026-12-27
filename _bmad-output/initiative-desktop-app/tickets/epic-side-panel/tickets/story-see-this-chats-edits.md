---
id: 2
type: story
title: "See this chat's edits"
parent: epic-side-panel
covers: ["E07-REQ-17"]
okrs: ["OKR-1"]
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [1, "5.2"]
refined: true
hitl: false
risk: medium
---

# See this chat's edits

## Description

A new type of side panel tab, "Changes", lists each file that the agent of its chat edited, with the diff. Mansour sees all edits of a chat in one place instead of scrolling through the conversation.

- **Only this chat:** files changed by a command, by Mansour or by another chat do not show. Edits by the agent's subagents do.
- **View only:** nothing can be changed or reverted there.
- **Same source as the chat:** the edits are those of the edit cards, plus those of subagents, which the chat hides.

## Requirements

- **E07-REQ-17 — This chat's edits:** A changes tab shall show each file that the agent of its chat edited, with the diff.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working)
- Must not change: the edit cards in the chat.
- IF an edit failed or was refused, THEN it must not show as a change.
- IF the earlier messages of the chat cannot be read, THEN the tab says so and not that there are no edits.
- Out: changing, reverting or committing files.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E07-REQ-17 | Ask Claude, then Codex, to change one file and create another; open a changes tab in each chat | Two files, each with its path, its added and removed lines and its diff, as in Figma | By hand in the app |
| E07-REQ-17, open tab | Leave the tab open while the agent edits a third file | The file appears without a click | By hand in the app |
| E07-REQ-17, only this chat | Change a file by hand, one with `sed` through the agent, and one in a second chat | None of the three shows | By hand in the app |
| E07-REQ-17, several edits | Recorded: two edits of the same file | One entry for the file with both edits | Self-check |
| E07-REQ-17, subagent | A recorded edit by a subagent | It shows with its path and diff | Self-check |
| E07-REQ-17, failed edit | A recorded edit that the agent reports as refused | It does not show | Self-check |
| E07-REQ-17, no diff | A recorded edit without a diff | The path shows alone | Self-check |
| E07-REQ-17, no edits | Open a changes tab in a chat without edits | The tab says that this chat has made no edits | By hand in the app |
| E07-REQ-17, unreadable | A restored chat whose saved conversation is missing | The tab says that it cannot read the edits | Self-check |
| E07-REQ-17, after a restart | Quit and reopen AgentPier | The tab is back with the same files | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher from a `--no-install` build | Both work as before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Ask Claude and Codex to change two files, open a changes tab, and see both diffs and nothing that you changed by hand.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md, section Rules, edge cases and failure modes
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, sections Changes and State patterns
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-2946 (04h Changes)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765 (12 Side Panel States: no edits, cannot be read)
- related — _bmad-output/initiative-desktop-app/tickets/epic-readable-transcript/epic-readable-transcript.md, section Requirements

## Notes

- Decision: 2026-12-27 — Only the edits of this chat's agent show, not all uncommitted changes. Stated by Mansour.
- Assumption: Several edits of one file show under one entry, in the order in which they happened.
- Assumption: The tab is view only.
- Decision: 2026-12-27 — Edits by the agent's subagents count and show like its own edits. The chat hides them today, so the tab needs them from the records. Approved by Mansour.
- Decision: 2026-12-27 — The design is final: frames 04h and 12. Approved by Mansour.
