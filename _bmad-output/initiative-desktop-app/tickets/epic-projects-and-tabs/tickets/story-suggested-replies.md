---
id: 4
type: story
title: "Suggested replies"
parent: epic-projects-and-tabs
covers: ["E01-REQ-14", "E01-REQ-15", "E01-REQ-16"]
okrs: ["OKR-1"]
invariants: ["INV-5", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
after: [3]
refined: false
hitl: false
risk: low
---

# Suggested replies

## Description

Claude proposes the next message, so Mansour types less.

- **Showing:** the suggestion is grey text in the empty input.
- **Taking it:** Tab places the text in the input, where it can be edited. Only Return sends it.
- **Ignoring it:** typing anything else removes it.
- **Limits:** Claude Code creates the suggestions (`--prompt-suggestions`). Some turns get none, and each one uses a little of the plan.
- **Codex:** not included; it follows in the smart input epic.

## Requirements

- **E01-REQ-14 — Show:** WHEN Claude sends a suggestion and the input is empty, AgentPier shall show the suggestion as grey text in the input.
- **E01-REQ-15 — Accept:** WHEN Mansour presses Tab on a shown suggestion, AgentPier shall place the text in the input without sending it.
- **E01-REQ-16 — Dismiss:** WHEN Mansour types another character, AgentPier shall remove the suggestion.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-7` (Resume waits for you)
- Must not change: Tab and Return in the slash command menu; the normal placeholder when there is no suggestion.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-14 | Hold several turns with Claude | Grey text appears in the empty input after an answer | By hand in the app |
| E01-REQ-15 | Press Tab on a suggestion | The text is in the input and nothing was sent | By hand in the app |
| E01-REQ-16 | Type a letter while a suggestion shows | The suggestion disappears and the letter stays | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-7 | Look at the conversation before pressing Return | No message was sent and no turn started | By hand |

Verify: Hold a few turns with Claude until a grey suggestion appears, press Tab, edit it, and press Return.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes
