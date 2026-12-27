---
id: 6
type: story
title: "The launcher looks like Figma"
invariants: ["INV-1", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: true
risk: low
---

# The launcher looks like Figma

## Description

The small launcher window looks like the approved "Quick Launcher" frame. It works today, but no ticket has compared it with this frame. Mansour compares the result with Figma before the ticket is done.

## Requirements

- **REQ-01 — Quick Launcher:** The launcher window shall match the Figma frame "09 Quick Launcher".
- **REQ-02 — Recent projects:** The launcher shall list recent projects as rows with name, path and time of last use.
- **REQ-03 — Same behaviour:** The launcher shall start a session with the chosen folder, account, model and effort.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-5` (Launcher keeps working)
- Must not change: shortcuts, dropping a folder, and the command the launcher runs.
- Must not change: the new chat in the workspace, which shares its views with the launcher.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open the launcher beside the frame | Texts, order, sizes and colours match, apart from differences decided in the Notes | Mansour compares by eye |
| REQ-02 | Open it with more than four recent projects, one of them a favourite | Rows as in the frame, with the star and "Show all" | By hand in the app |
| REQ-03 | Start one Claude and one Codex session | Each starts with the choices shown | By hand in the app |
| INV-1 | Search AgentPier's preferences for a word from the message | No match | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` | It finishes | By hand |

Verify: Open the launcher, compare it with the frame, and start a session from a recent project.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2774 (09 Quick Launcher)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (03a New Session / Claude, the newer look)

## Notes

- Source: Mansour, by voice, 2026-12-27: the app does not look like the Figma design. This screen had no ticket.
- Decision: 2026-12-27 — A draft for the future. The build order does not change.
- Open question: Which look counts for the launcher? Frame 09 has no logo and a neutral message box; the launcher shares the newer look of frame 03a, with logo and provider colour. Owner: Mansour.
- For the builder: list the exact differences first; they are not measured yet.
