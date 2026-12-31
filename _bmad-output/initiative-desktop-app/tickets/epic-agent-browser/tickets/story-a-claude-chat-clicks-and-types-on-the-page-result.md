---
title: "A Claude chat clicks and types on the page"
ticket: 2
status: done
interactive: true
review: "medium"
baseline_revision: "90afddda7135d15dd868694ff4fc470a591c3507"
---

# A Claude chat clicks and types on the page: result

A Claude chat now has `browser_click` and `browser_type` in its own browser tab. `browser_read` numbers each
element, and a number is never used twice in a tab. The code is in
`composer/Sources/AgentPier/Workspace/AgentBrowser.swift`.

## Verification & AC Proof

"Live" is a real Claude Code chat (Haiku, manual mode) on a local demo form, driven by a temporary harness
that was removed afterwards. Nobody clicked in the app's window by hand. "Self-check" is
`swift run AgentPier --self-check`. Paths are under `composer/Sources/AgentPier/Workspace`.

| ID | Implementation | Check | Observed result |
| --- | --- | --- | --- |
| Verify line | `AgentBrowser.swift` `act` | Live | Filled, sent, and reported "Thanks, Ada. Code 1003" |
| E08-REQ-08 | `ClaudeChat.swift`, `AgentBrowser.question` and `detail` | Live | A card before each click and type names the element and the text |
| E08-REQ-09 | Existing deny path | Live | Click denied; the page still read "Clicks: 0"; the agent said it was denied |
| E08-REQ-10 (OKR-1) | `AgentBrowser` `click` | Live, self-check | Count went to 1 |
| E08-REQ-11 | `AgentBrowser` `type` | Live, self-check | The page showed the typed name; a list option is chosen by its text |
| E08-REQ-12 | `AgentBrowser` `find`, `BrowserPage.nextElement` | Live, self-check | After a reload: "no longer on the page", count stayed 0 |
| E08-REQ-13 | `browser_read` reads no field value | Live, self-check | The password value is in no answer |
| INV-2 | No login code added | Live with `claude-personal` and `claude-work` | Each filled the form in its own tab |
| INV-6 | `browserElement` and `onBrowser` bound to the session | Live, self-check | Each chat saw only its own tab |
| High-risk note | Claude Code asks before the call | Live | No tool call reached AgentPier before its card was allowed |

## Checks

- `swift build`: passed.
- `swift run AgentPier --self-check`: passed.
- `./install.sh --yes --home "$(mktemp -d)"`: exit 0.
- `~/.claude/settings.json`: same SHA-1 before and after the live run.
- Not verified: the "A dialog is open in AgentPier" answer (needs a visible window), typing in a rich
  editor that keeps its own model, and the cards in the app's window.

## Review

Medium: one fresh two-pass reviewer. Five findings, all fixed:

- A dialog after a click or on page load could leave a later call waiting.
- A list (`select`) could not be set, and a click on it reported success.
- An extra `url` argument replaced the element on the click card.
- Typing into a link inside an editor replaced the whole editor.
- A slow page after a click was not reported as still loading.

## Rulings

- Dialogs: while an agent call runs, AgentPier cancels them and tells the agent. It never presses OK.
  Cost if wrong: a flow with a confirm question cannot be finished by the agent.
- A dialog that comes between two calls waits for the user, and the next call says so.
- Typing replaces the field's text. There is no Enter key; the agent clicks the button.
- `browser_read` still gives no field values. Cost if wrong: add values for fields that are not passwords.
- Frames and shadow roots are not covered, as in story 1.

## Closing

Marked done by Mansour on 2026-12-31. The hand checks listed as not verified have no record.
