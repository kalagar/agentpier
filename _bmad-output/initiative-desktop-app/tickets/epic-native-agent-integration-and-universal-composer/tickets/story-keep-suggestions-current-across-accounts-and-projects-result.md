---
title: "Keep suggestions current across accounts and projects"
ticket: 4
status: done
interactive: true
review: "medium"
baseline_revision: "04c3e68d8b33d9d3afa7ce5618616bdf326bd997"
---

# Keep suggestions current across accounts and projects: result

Skill and command lists follow Codex's notice and a refresh button, failures show in both themes, and a message with a stale skill stays in the message box.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier`. "Self-check" is `cd composer && swift run AgentPier --self-check`, which passed with a simulated Codex and Claude. No real turn was sent. The app was not used by hand.

| ID | Implementation | Executed check | Observed result |
| --- | --- | --- | --- |
| E09-REQ-10 change notice | Workspace/CodexChat.swift (`handle`), Workspace/Suggestions.swift (`changed`) | Self-check calls `changed` twice | One lookup per folder. A real `skills/changed` from Codex: NOT VERIFIED |
| E09-REQ-10 refresh button | Workspace/Suggestions.swift (`refreshButton`) | Self-check of the forced load | The button's look, click and focus: NOT VERIFIED |
| E09-REQ-10 Codex refresh | Workspace/Suggestions.swift (`askCodex`) | Self-check, captured request | `forceReload` is sent; no turn |
| E09-REQ-10 Claude refresh | Workspace/Suggestions.swift (`load`) | Code read | A forced load starts a new handshake. NOT VERIFIED by a check |
| E09-REQ-10 new session, keep chat | Workspace/ClaudeChat.swift (`takeBackRefused`) | Self-check | The line shows; the chat stays open |
| E09-REQ-11 own list, late reply | Workspace/Suggestions.swift (`load`, menu `.task`) | Self-check, older reply for one folder | The newer list stays. Switching project with the menu open: NOT VERIFIED |
| E09-REQ-11 one question, typing | Workspace/Suggestions.swift (`load`) | Self-check request counts | One lookup per account and folder |
| E09-REQ-12 failure, empty | Workspace/Suggestions.swift (`status`, `defaultBox`) | Self-check of the catalog | Failure and empty differ. Both themes on screen: NOT VERIFIED |
| E09-REQ-12 unsupported, no stand-in | Workspace/Suggestions.swift (`load`, `status`) | Code read | Copilot gets no lookup. NOT VERIFIED by a check |
| E09-REQ-12 plain chat | Workspace/SessionStore.swift (`send`) | Self-check | Plain text is sent |
| E09-REQ-13 checked, hold, draft, line, way out | Workspace/Suggestions.swift (`hold`), Workspace/SessionStore.swift, Composer/ComposerModel.swift | Self-check, both message boxes | No turn, the draft stays, the line names the skill |
| E09-REQ-13 names, after relaunch, nothing sent | Workspace/SavedState.swift, Workspace/WorkspaceController.swift | Self-check, encode and decode | Names only; the skill must be chosen again. A real quit: NOT VERIFIED |
| E09-REQ-13 waiting message | Workspace/CodexChat.swift (`sendNext`) | Self-check | Back in the message box, unsent |
| E09-REQ-13 cannot check | Workspace/Suggestions.swift (`hold`) | Self-check | Held |
| OKR-1 | as above | Self-check | Supports the outcome; the daily tally measures it |
| INV-1 | Workspace/SavedState.swift | Self-check | No path in the saved draft |
| INV-2, INV-3 | no login or settings code changed | Diff read | No change |
| INV-4, INV-7 | Workspace/WorkspaceController.swift | Self-check | Drafts restore; nothing is sent |
| INV-5 | launcher unchanged, except that Copilot lists nothing | `./install.sh --yes --home "$(mktemp -d)"`, `./composer/scripts/build.sh --no-install`, `./update.sh --no-pull --no-install` | Exit 0 |
| INV-6 | Workspace/Suggestions.swift (`hold`) | Self-check | Checked against the tab's account and folder |

## Rulings

- Ruling: "needs a new session" is a listed command that the running Claude chat refuses - no provider reports it otherwise - a needed line could be missing.
- Ruling: the box, with its button, hides when the typed word matches nothing - a box for every unmatched word is noise - a skill installed in the last 10 seconds needs one more keystroke later, or a Codex notice.
- Ruling: Copilot lists nothing in the launcher too - Codex's skills are not Copilot's - the launcher no longer offers them for Copilot.

## Review

- Level: medium, one fresh reviewer. Fixed: repeated notices started several lookups; a late refresh could blank the next project's list; no check for the new-session line.
- Not changed: the refresh button hides with an unmatched word (see Rulings); the late-reply check does not drive the menu.
- Coverage gaps: the fixes were not reviewed again.

## Hand check

- 2026-12-30: Mansour ran the seven hand checks (refresh in Codex and Claude, held stale skill, quit and reopen, send after deleting the name, both themes, Copilot if used) on a build of the story branch and reported "All passed". This covers the button, lines, click and relaunch items marked NOT VERIFIED above. The load-failure line, a project switch with the list open and a real Codex change notice were not part of the checks.
