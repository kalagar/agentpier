---
id: 5
type: story
title: "AgentPier has a light look"
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: false
hitl: true
risk: low
---

# AgentPier has a light look

## Description

AgentPier can be light, as Figma draws the main workspace. Today the app is always dark. Mansour compares the result with Figma before the ticket is done.

## Requirements

- **REQ-01 — Light colours:** WHILE the light look is on, the workspace shall use the Light colours of the Figma file.
- **REQ-02 — Whole app:** WHILE the light look is on, every AgentPier window shall be light.
- **REQ-03 — Dark stays:** WHILE the dark look is on, AgentPier shall look as it did before this change.
- **REQ-04 — Readable:** Text shall have a contrast of at least 4.5 to 1 in both looks.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working)
- Must not change: layout, sizes and the pairing of provider and colour.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Show a chat in the light look at 1280 × 1024, beside the frame | The colours of the parts the app has match | Mansour compares by eye |
| REQ-02 | Open a chat, a terminal, each menu, Settings, the sign-in window and the launcher | No dark area is left over | By hand in the app |
| REQ-03 | Compare the dark look before and after | No difference | By hand in the app |
| REQ-04 | Calculate the contrast of each text colour on its backgrounds | At least 4.5 to 1 | Self-check |

Verify: Switch to the light look, go through all windows, and compare a chat with the frame.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-494 (02 Main Workspace, light)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=35-1873 (08c Accounts Settings / Usage, light)

## Notes

- Source: Mansour, by voice, 2026-12-27: the app does not look like the Figma design. This screen had no ticket.
- Decision: 2026-12-27 — A draft for the future. The build order does not change.
- Open question: How is the look chosen: does it follow the Mac, or is there a setting? Figma draws no control. Owner: Mansour.
- Open question: Which light colours do the other screens and the terminal have? Figma draws only the main workspace and Settings in light. Owner: Mansour, in Figma.
- For the builder: `AppDelegate`, `ComposerView` and `Components` fix the dark look; `Theme` holds only the dark colours.
