---
id: 16
type: story
title: "Command-Q asks before quitting"
invariants: ["INV-4", "INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: false
risk: low
---

# Command-Q asks before quitting

## Description

One accidental Command-Q no longer quits AgentPier. The first press shows a warning, and a second press quits, similar to the quit warning in Google Chrome.

- **Today:** AgentPier asks only when something would be lost: an agent is working, a card is open, or the tabs could not be saved. Otherwise Command-Q quits at once.
- **When:** this is for the future. It is not part of the current build order.

## Requirements

- **REQ-01 — Warn first:** WHEN Mansour presses Command-Q once in the workspace, AgentPier shall show a warning that a second Command-Q quits.
- **REQ-02 — Stay open:** IF no second Command-Q follows while the warning shows, THEN AgentPier shall stay open.
- **REQ-03 — Press again:** WHEN Mansour presses Command-Q again while the warning shows, AgentPier shall start quitting.
- **REQ-04 — Held key:** IF Mansour holds Command-Q down, THEN AgentPier shall count it as one press.

## Invariants & Boundaries

- Binding invariants: `INV-4` (Close is safe), `INV-5` (Launcher keeps working)
- Must not change: closing the window, and quitting by itself after the last agent finishes behind a closed window.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| REQ-01, REQ-02 | With no agent working, press Command-Q once and wait | The warning shows, and AgentPier stays open | By hand in the app |
| REQ-03 | With no agent working, press Command-Q twice | AgentPier quits | By hand in the app |
| REQ-04 | Hold Command-Q for five seconds | AgentPier stays open | By hand in the app |
| INV-4 | Quit with two presses, then reopen | The same tabs are back | By hand in the app |
| INV-5 | Open the launcher and press Command-Q once | The launcher closes as before | By hand in the app |
| Unchanged | Close the window with no agent working | AgentPier quits as before | By hand in the app |

Verify: Press Command-Q once and see that AgentPier stays open, then press it twice and see that it quits.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants

## Notes

- Source: Mansour, by voice, 2026-12-28: Command-Q should ask first, like Google Chrome, and a double press should really quit.
- Decision: 2026-12-28 — Backlog only, for later. Stated by Mansour.
- Assumption: This covers the workspace only. The launcher closes on one Command-Q, as today.
- Open question: Is the warning a short message that disappears by itself, or a dialog with buttons? If it disappears, after how long? Owner: Mansour.
- Open question: When an agent is working or a card is open, does the second Command-Q quit, or does today's question about lost work still follow? Owner: Mansour.
- Open question: Does "Quit AgentPier" chosen with the mouse in the menu also warn? Owner: Mansour.
