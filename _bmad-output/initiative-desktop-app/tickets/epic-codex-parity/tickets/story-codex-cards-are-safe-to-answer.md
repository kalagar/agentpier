---
id: 3
type: story
title: "Codex cards are safe to answer"
parent: epic-codex-parity
covers: ["E02-REQ-17", "E02-REQ-18", "E02-REQ-19", "E02-REQ-20", "E02-REQ-21", "E02-REQ-22", "E02-REQ-23", "E02-REQ-24"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-3", "INV-4", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md", "_bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity-retrospective.md"]
after: [2]
refined: true
hitl: false
risk: high
---

# Codex cards are safe to answer

## Description

Only a card that was on screen long enough to read can be allowed, and no waiting card, typed answer or running subagent gets lost unnoticed. This closes the "Fix now" defects from the retrospective of this epic.

- **Card:** an approval or a question that waits for an answer.
- **Subagent:** a helper that Codex starts. It can go on after the main answer has ended.

## Requirements

- **E02-REQ-17 — Pause before Allow:** WHEN an approval card appears or its content changes, AgentPier shall ignore Allow and Always Allow for one second.
- **E02-REQ-18 — Closing the window:** WHEN Mansour closes the window while a Codex card is open, AgentPier shall ask for confirmation.
- **E02-REQ-19 — Closing a tab or quitting:** WHEN Mansour closes a tab or quits while its Codex card is open, AgentPier shall ask for confirmation.
- **E02-REQ-20 — Subagent at work:** WHILE a Codex subagent works, AgentPier shall treat its tab as working.
- **E02-REQ-21 — Stop a subagent:** WHEN Mansour presses Stop, AgentPier shall end every subagent of that tab.
- **E02-REQ-22 — Lost with a card open:** IF the Codex process ends while a card is open, THEN AgentPier shall show the reason in its tab.
- **E02-REQ-23 — Failed turn:** IF a Codex turn fails, THEN AgentPier shall mark its tab as "Stopped".
- **E02-REQ-24 — Typed answer:** WHILE Mansour types an answer, AgentPier shall keep the text exactly as typed.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- The pause and the typed answer also apply in a Claude tab, because both agents share the cards.
- Must not change: Deny and Esc work at once, also during the pause.
- Must not change: what Claude asks, and which reply each button sends.
- Must not change: closing the window while an agent works, with no card open, asks nothing and the agent goes on.
- Out: the retrospective's findings marked "Defer".

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E02-REQ-17, two cards | Two approvals wait. Double-click Allow on the first | The first is allowed; the second stays open | Self-check for the rule; by hand in the app |
| E02-REQ-17, Return | Two approvals wait. Press Return twice within one second | The first is allowed; the second stays open | By hand in the app |
| E02-REQ-17, after the pause | Wait more than one second, then press Allow | The request is allowed | Self-check |
| E02-REQ-17, changed file | A file change is updated on an open card; press Allow within one second | Nothing is allowed, and the card shows the new content | Self-check |
| E02-REQ-17, Deny | Press Deny, or Esc, within the first second | The request is denied | Self-check |
| E02-REQ-17, Claude | Press Allow on a Claude card at once, then again after one second | Only the second press allows it | By hand in the app |
| E02-REQ-18 | Let Codex ask a question and end its turn, then close the window. Choose Cancel, then repeat and confirm | A question names the waiting card. After Cancel the window and card stay; after confirming the window closes | By hand in the app |
| E02-REQ-18, no card | Close the window while Codex works without a card | No question; Codex goes on | By hand in the app |
| E02-REQ-19 | With the turn over and a card open, press ⌘W, then ⌘Q | Each asks first, and Cancel keeps the card | By hand in the app |
| E02-REQ-20 | A subagent works after the main turn has ended | The tab shows "Working" and Stop, and ⌘W and ⌘Q ask first | Self-check; by hand if Codex can be made to do it |
| E02-REQ-20, closed window | The same with the window closed | The app stays until the subagent ends | Self-check for the state |
| E02-REQ-21 | Press Stop while only a subagent works on a command | The command ends, and the tab shows "Stopped" | Self-check; by hand if Codex can be made to do it |
| E02-REQ-22 | With the turn over and a question open, end the tab's `codex app-server` process | The card goes, and the chat says why | Self-check; by hand in the app |
| E02-REQ-23 | A turn fails in a tab that is not selected | The tab shows "Stopped", not "Finished"; the chat shows the reason | Self-check |
| E02-REQ-24 | A question offers "Tea". Type "Tea with milk" and press Answer | The field keeps every letter, and the agent gets "Tea with milk" | By hand, in a Codex and a Claude tab |
| E02-REQ-24, choice | Type an answer, then select a choice, then press Answer | The agent gets the choice | By hand in the app |
| Always Allow rules | Each reason that hides Always Allow, one at a time | The button is hidden each time | Self-check |
| Withdrawn request | Codex withdraws a request, then its button is pressed | AgentPier sends no reply | Self-check |
| Message beside a card | Send a normal message while an approval is open | The message goes to Codex, and the approval stays open | Self-check |
| INV-6, tab to process | Start Codex from a tab with a chosen account, model and saved conversation | The process gets exactly these, and an open card marks the tab "Needs you" | Self-check |
| INV-5 | Run the installer with a temporary home. Start a Codex session from the launcher | The installer finishes, and the session starts | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. A new case counts only if it fails when its rule is removed.

Verify: Let Codex ask for two approvals and double-click Allow: the second card stays. Then let it ask a question, and close the window: AgentPier asks first.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md, section Requirements
- retrospective — _bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity-retrospective.md, section Findings (F5 to F11, F26, F27, F29)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-342 (Approval Card)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=11-367 (Question Card)

## Notes

- Decision: 2026-12-27 — Allow pauses for one second after a card appears or changes. Mansour.
- Decision: 2026-12-27 — Closing the window with a card open asks first. After confirming, the app may quit and the card is lost. Mansour.
- Decision: 2026-12-27 — A failed turn shows as "Stopped", with no new state. Mansour.
- Assumption: Allow looks the same during the pause. Figma draws no such state.
- Assumption: If a question arrives after the window was closed, the app still quits when the turn ends. The question shows as text after reopening, as it does today.
- The self-check moves out of the conversation parser into its own file, with no change to what it checks (F29).
- Checked in the code on 2026-12-27: F5 to F11 are still present. F26 and F27 were reported by a reviewer and not checked again.
- Not known: how Codex reports that a subagent ended. Record real messages before building on it.
- Extra check for the high risk: review with the adversarial, edge-case and verification lenses. The quick lens missed F5 to F10 in "Codex asks first".
- Record hand tests in Mansour's own words, and compare them with the app's `restores.txt` and `days.txt`.
