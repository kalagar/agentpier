---
title: 'Suggested replies'
type: feature
ticket: '4'
created: '2026-12-26'
status: built
baseline_revision: '5d86cfd8d2e3289ce16b161ad3a783efdf2eae5a'
route: 'oneshot'
route_source: 'auto'
risk: 'low'
review: quick
review_source: pinned
lenses_ran: ['quick']
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-suggested-replies.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/prd-epic-projects-and-tabs/prd-epic-projects-and-tabs.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E01-REQ-14, E01-REQ-15, E01-REQ-16, INV-5, INV-7, OKR-1

**Problem:** After Claude answers, Mansour has to type every next message, although Claude Code can suggest one.

**Approach:** Start Claude chats with `--prompt-suggestions` and show the suggestion as grey text in the tab's empty input, with the "tab" key and "to accept" from Figma. Tab puts it in the input; any text removes it for good. Late suggestions are dropped, as the story describes. The launcher's command does not change.

</frozen-after-approval>

## Implementation Notes

- Small change in one flow (chat process, tab, input), so it is implemented directly.
- Tried with Claude Code 2.1.358 (Opus and Haiku): the suggestion follows the `result` by 1 to 3 seconds. The first turn of a new chat had none. A stopped turn can have one.
- A queued message starts its turn right after the `result`. Two queued messages can become one turn, or join the running one, so the chat keeps a flag and does not count messages.
- Tried the input in a small test window with simulated keys: Tab types the full text with the cursor at its end, Return sends nothing, Shift-Tab takes nothing, an unfinished accent removes the suggestion.
- A suggestion that is wider than the input is cut on screen; Tab gives the full text.
- 2026-12-26: Mansour tested the installed build by hand and reported that it all works.

## Plan Change Log

## Review Triage Log

Quick review: 0 high, 0 medium, 4 low.

- low, rejected: a message that joins the running turn hides that turn's suggestion. In the trial with Claude Code 2.1.358 none came after such a turn. At most one hint is lost, and the next message resets the flag; the chat cannot tell a joined message from a following turn.
- low, patched: a suggestion that arrived during an unfinished accent was drawn over it. It is now dropped.
- low, patched: Tab did not take the suggestion with Caps Lock on, because the check counted it as a modifier key.
- low, patched: the suggestion stayed up to 2 seconds after Claude ended when a child process kept running. It now goes with Claude's output; the self-check covers it.

## Verification

**Commands:**
- `cd composer && swift build` -- expected: no errors or new warnings
- `cd composer && swift run AgentPier --self-check` -- expected: passes
- `./composer/scripts/build.sh --no-install` -- expected: builds the app bundle
- `./install.sh --yes --home "$(mktemp -d)"` -- expected: finishes

**Manual checks (if no CLI):**
- The cases marked "by hand" in the story's Verification table.
