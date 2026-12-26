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
refined: true
hitl: false
risk: low
---

# Suggested replies

## Description

After Claude answers, AgentPier shows a suggested next message, so Mansour types less.

- **Showing:** the suggestion is grey text in the empty input, in place of the normal placeholder. A small "tab" key and the words "to accept" follow it, as drawn in Figma.
- **Taking it:** Tab places the full text in the input, where it can be edited. Only Return sends it. Return on a suggestion that was not taken sends nothing.
- **Ignoring it:** any text entered in the input, also by paste or dictation, removes it. It does not come back when the input is emptied.
- **Arriving late:** a suggestion that arrives while the input holds text, or after the next message was sent, is dropped. When the session ends, its suggestion is removed.
- **Per tab:** each tab keeps its own suggestion while Mansour looks at another tab. It is never saved, so it is gone after a restart.
- **Limits:** Claude Code creates the suggestions (`--prompt-suggestions`). Some turns get none, and each one uses a little of the plan. They are always on; there is no setting.
- **Codex:** not included; it follows in the smart input epic.

## Requirements

- **E01-REQ-14 — Show:** WHEN Claude sends a suggestion and the input is empty, AgentPier shall show the suggestion as grey text in the input.
- **E01-REQ-15 — Accept:** WHEN Mansour presses Tab on a shown suggestion, AgentPier shall place the text in the input without sending it.
- **E01-REQ-16 — Dismiss:** WHEN Mansour types another character, AgentPier shall remove the suggestion.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-7` (Resume waits for you)
- Must not change: Tab, Return, Esc and the arrow keys in the slash command menu; the normal placeholder when there is no suggestion.
- Tab takes a suggestion only when the cursor is in that tab's own input.
- Must not change: Without a suggestion, Tab does what it does today. Shift-Tab always does.
- Must not change: The command that the cmux launcher starts gets no new option.
- Must not change: With the window closed, the app still quits after the last agent finishes.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E01-REQ-14 | Hold several turns with Claude | Grey text followed by a "tab" key and "to accept" appears in the empty input after an answer, as in Figma | By hand in the app |
| E01-REQ-14 | A suggestion arrives while the input holds text; then clear the text | The text is unchanged when it arrives, and no suggestion shows afterwards | Self-check |
| E01-REQ-14 | A suggestion message arrives after the next message was sent | It does not show, during that turn or after it | Self-check |
| E01-REQ-14 | Send a second message while Claude still works; the first turn's suggestion arrives between the two turns | It does not show; the second turn's own suggestion does | Self-check |
| E01-REQ-14 | The Claude process ends while a suggestion shows | The suggestion is gone, the input shows "Session ended", and Tab adds no text | Self-check |
| E01-REQ-14 | Get a suggestion, open another tab, come back | The other tab does not show it; the first tab still does | By hand in the app |
| E01-REQ-14, none | A turn ends without a suggestion; also look at a Codex tab | The normal placeholder shows, and Tab does what it does today | By hand in the app |
| E01-REQ-15 | Press Tab on a suggestion | The full text is in the input with the cursor at its end, and nothing was sent | By hand in the app |
| E01-REQ-15 | Press Return on a suggestion without pressing Tab | Nothing is sent | By hand in the app |
| E01-REQ-15 | With a suggestion showing, press Tab in the side panel terminal, then in another chat tab | The shell completes as usual, and no input receives the suggestion | By hand in the app |
| E01-REQ-15 | With a suggestion showing, press Shift-Tab | It does what it does today, and the suggestion is not taken | By hand in the app |
| E01-REQ-15 | Type "/" and press Tab in the menu | The menu entry is inserted, as today | By hand in the app |
| E01-REQ-16 | Type a letter while a suggestion shows, then delete it | The suggestion disappears, the letter stays; after deleting it the normal placeholder shows | By hand in the app |
| E01-REQ-16 | Paste text while a suggestion shows | The suggestion disappears and the pasted text stays | By hand in the app |
| Not saved | Get a suggestion, quit, search `~/.config/session-composer/` for its text, reopen | No match, and the normal placeholder shows | By hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`. Quit AgentPier, run `./composer/scripts/build.sh --no-install`, then `composer/.build/bundle/AgentPier.app/Contents/MacOS/AgentPier --agent claude` | The installer finishes and the launcher window of the new build opens | By hand |
| INV-5 | From a cmux terminal, start a Claude session with the launcher of the new build, then look at its process | The session starts, and its command has no `--prompt-suggestions` | By hand |
| INV-7 | Press Tab on a suggestion, then look at the conversation before pressing Return | No message was sent and no turn started | By hand |

Verify: Hold a few turns with Claude until a grey suggestion appears, press Tab, edit it, and press Return.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md, section Rules, edge cases and failure modes
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal, the message box)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, sections The features you named and Target layout

## Notes

- Decision: 2026-12-26 — The hint follows Figma: a "tab" key and "to accept" after the grey text. Mansour made Figma the source of truth for all UI and UX; this replaces the "⇥" approved earlier that day.
- Decision: 2026-12-26 — Suggestions are always on in Claude tabs, without a setting. Confirmed by Mansour, like the next one.
- Decision: 2026-12-26 — A suggestion that was typed over or arrived late does not come back.
- Risk to check early: when the suggestion message arrives after a turn, and how often one comes with the models Mansour uses. Known from Claude Code's help and `research-desktop-ux.md`, not from a run.
- Risk to check early: a Claude Code version without `--prompt-suggestions` may refuse to start. The installed 2.1.358 has it.
