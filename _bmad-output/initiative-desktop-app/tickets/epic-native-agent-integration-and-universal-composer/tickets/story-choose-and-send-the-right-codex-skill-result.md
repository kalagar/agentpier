---
title: "Choose and send the right Codex skill"
ticket: 1
status: built
interactive: true
review: "medium"
baseline_revision: "e2f43d6329ad181fc8656b7ed3ac8ce6d6a3fb18"
---

# Choose and send the right Codex skill: result

A Codex tab lists the skills that `skills/list` returns for its account and folder. The chosen name and path go with the text and the attachments in one `turn/start`. The cmux launcher keeps its own folder scan and plain text.

## Verification & AC Proof

Paths are under `composer/Sources/AgentPier`. "Self-check" is `cd composer && swift run AgentPier --self-check`, which ends with "Self-check passed."; the new cases are in `Workspace/SelfCheck/SelfCheckSkills.swift`. "Real Codex" is codex-cli 0.180.0 in a temporary home folder without a sign-in.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E09-REQ-01, list, turned off, plugin | Workspace/Suggestions.swift:56, Workspace/Suggestions.swift:74 | Self-check | Both `review` skills and the unfamiliar plugin skill are listed; the disabled one is not |
| E09-REQ-01, names | Workspace/Suggestions.swift:74 | Self-check; offscreen picture with real Codex | `real-name` shows for the folder `folder-name`, with its description |
| E09-REQ-01, first message | Workspace/Suggestions.swift:155 | Self-check with key events; offscreen picture with real Codex | The list opens before any message; the chat has not started |
| E09-REQ-01, restored tab | Workspace/Suggestions.swift:155 | Self-check with key events, simulated Codex | The list opens; nothing is sent. By hand in the scratch app: NOT VERIFIED |
| E09-REQ-01, real plugin | Workspace/Suggestions.swift:74 | None | NOT VERIFIED: needs a real account with a plugin |
| E09-REQ-02, same name | Workspace/Suggestions.swift:235 | Offscreen pictures with real Codex, 420 to 1000 points wide | Each `review` shows its whole path, on several lines when it is long |
| E09-REQ-02, no guess | Workspace/Suggestions.swift:280 | Self-check with key events | A typed `$review` has no chosen skill, and a message without one has no reference |
| E09-REQ-02, edited and longer name | Workspace/Attachments.swift:237, Workspace/SessionStore.swift:29 | Self-check | Text only |
| E09-REQ-02, other account or folder | Composer/ComposerModel.swift:245, Composer/ComposerModel.swift:209 | Self-check | Text only |
| E09-REQ-03, send, attachments, first message | Workspace/CodexChat.swift:534 | Self-check | One turn with the text, the second path and the image |
| E09-REQ-03, approvals | Workspace/CodexChat.swift:534 | Self-check, four levels | Apart from the input, the turn equals the one without a skill |
| E09-REQ-03, looking | Workspace/Suggestions.swift:56 | Self-check | No `turn/start` |
| E09-REQ-03, refused and other returns | Workspace/SessionStore.swift:171, Workspace/CodexChat.swift:534 | Self-check: refused, stopped, ended early, not started, conversation gone | Text, image and skill are back; sending again sends the same path |
| E09-REQ-03, several return | Workspace/Attachments.swift:255 | Self-check, at once and one after the other | One text; only the skill at its start is sent |
| OKR-1 | as E09-REQ-03 | Self-check | Supports the outcome; ten working days are for the daily tally |
| INV-1 | Workspace/Attachments.swift:237 (`Skill` is not `Codable`) | Self-check; scratch app | The skill's path is not in `drafts.json`. The scratch app wrote no preferences file. By hand after a choice: NOT VERIFIED |
| INV-2, INV-3 | Workspace/Suggestions.swift:56 | `diff` of `config.toml` in the temporary home | Unchanged. With the real accounts: NOT VERIFIED |
| INV-4, INV-7 | Workspace/SessionStore.swift:29 | Scratch app, ended with `kill -9` and reopened, with an unsent skill message in `drafts.json` | The text is kept; Codex received no `turn/start` and no `skills/list` |
| INV-5 | Workspace/Suggestions.swift:155 | `./install.sh --yes --home "$(mktemp -d)"`; self-check of the launcher's list | Exit 0; the launcher's list still comes from the folders, without skill references. Sending from the launcher: NOT VERIFIED |
| INV-6 | Workspace/Suggestions.swift:56 | Self-check, two accounts and two folders | Each lists only its own. With two real accounts: NOT VERIFIED |

Eight deliberate faults in the code each made the new checks fail.

## Rulings

- Ruling: Codex is asked when a `$` or `/` word is typed, not when a tab opens - restored tabs then start no process - the first list of a run comes a moment later.
- Ruling: punctuation that ends a word may follow the name, as in `$review, please`; `$review.md` and `$review:x` are other names - this is how a sentence goes on - a wrong call drops a reference, never sends another one.
- Ruling: a chat closed and reopened in the same run keeps its skill, in memory only - the approved exception covers only a restart - little to undo.
- Ruling: a message recalled with the up arrow has no skill reference - it counts as typed text - it must be chosen again.

## Review

- Level: medium, one fresh reviewer. Two findings, both confirmed, fixed and covered by checks that failed before the fix:
  1. A returned message with only the name reopened the list at the first row, so Return replaced the skill with another of the same name. The list now opens at the chosen skill (Workspace/Suggestions.swift:171).
  2. A tab closed and reopened in the same run lost its skill.
- Rejected findings: none.
- Coverage gaps: no real turn was sent, so it is not verified that Codex loads exactly the referenced skill.
