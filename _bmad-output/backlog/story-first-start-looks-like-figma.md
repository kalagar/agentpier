---
id: 4
type: story
title: "The first start looks like Figma"
invariants: ["INV-2", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: true
risk: low
---

# The first start looks like Figma

## Description

An AgentPier without projects welcomes Mansour with the approved "First Run" screen. Today it shows only "No projects", one sentence and a button. Mansour compares the result with Figma before the ticket is done.

- **Centre:** "Add your first project", the button with its shortcut, and the hint to drop a folder.
- **Accounts:** each account with its sign-in state, and "Sign In" where it is signed out.

## Requirements

- **REQ-01 — First Run:** WHILE AgentPier has no projects, the workspace shall show the screen of the Figma frame "07 First Run".
- **REQ-02 — Add by button:** WHEN Mansour clicks "Add Project", AgentPier shall let him choose a folder.
- **REQ-03 — Add by drop:** WHEN Mansour drops a folder on the window, AgentPier shall add it as a project.
- **REQ-04 — Not a folder:** IF the dropped item is not a folder, THEN AgentPier shall add nothing.
- **REQ-05 — Accounts:** The screen shall show the sign-in state of each account.
- **REQ-06 — Sign in:** WHEN Mansour clicks "Sign In", AgentPier shall start the sign-in of that account.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-6` (Right account, right folder)
- Must not change: the view of a project without open tabs.
- Out: the Search field in the sidebar; owner: "Find anything with ⌘K".

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open AgentPier without projects at 1280 × 1024, beside the frame | Texts, order, sizes and colours match | Mansour compares by eye |
| REQ-02 | Click "Add Project", then try ⌘O | Both open the folder choice; the chosen folder is the first project | By hand in the app |
| REQ-03 | Drop a folder on the sidebar, then in a new try on the centre | It is added both times | By hand in the app |
| REQ-04 | Drop a file | No project is added | By hand in the app |
| REQ-05 | Compare the states with those in Settings | The same | By hand in the app |
| REQ-06 | Click "Sign In" on a signed-out account and finish the login | The row changes to "Signed in" | By hand in the app |

Verify: Start AgentPier without projects, compare it with the frame, and add a project by dropping a folder.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-2944 (07 First Run)

## Notes

- Source: Mansour, by voice, 2026-12-27: the app does not look like the Figma design. This screen had no ticket.
- Decision: 2026-12-27 — A draft for the future. The build order does not change.
- For the builder: sign-in here has the same weak points as "Sign-in and sign-out in Settings do not work as expected".
