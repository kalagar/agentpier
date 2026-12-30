---
id: 4
type: story
title: "Keep suggestions current across accounts and projects"
parent: epic-native-agent-integration-and-universal-composer
covers: [E09-REQ-10, E09-REQ-11, E09-REQ-12, E09-REQ-13]
okrs: [OKR-1]
invariants: [INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7]
after: [3]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md"]
refined: true
hitl: false
risk: medium
---

# Keep suggestions current across accounts and projects

## Description

Mansour can install or remove a skill, or switch tabs, without restarting AgentPier and without sending a skill that is no longer there.

- **Today.** A list older than 10 seconds is read again when it is opened. Codex's change notice is ignored. Only the Terminal theme shows loading and failure. A chosen skill is not checked before sending.
- **After.** The list follows changes and has a refresh button. Both themes show a failure. A message with a stale skill is held.
- **Unchanged.** The look and keys of the list. The full skills browser in Figma is not part of this story.

## Requirements

- **E09-REQ-10 — Change notice:** WHEN Codex reports `skills/changed`, AgentPier shall read the affected list again.
- **E09-REQ-10 — Refresh button:** The list at the cursor shall have a refresh button, in both themes.
- **E09-REQ-10 — Codex refresh:** WHEN Mansour presses refresh in a Codex chat, AgentPier shall ask Codex with `forceReload`.
- **E09-REQ-10 — Claude refresh:** WHEN Mansour presses refresh in a Claude chat, AgentPier shall discover the commands again.
- **E09-REQ-10 — Say new session:** IF a provider needs a new session to use a change, THEN AgentPier shall say so.
- **E09-REQ-10 — Keep the chat:** IF a provider needs a new session to use a change, THEN AgentPier shall keep the current chat open.
- **E09-REQ-11 — Own list:** AgentPier shall show a tab only the results for its own account and folder.
- **E09-REQ-11 — Late reply:** IF a reply arrives for an older request, THEN AgentPier shall discard it.
- **E09-REQ-11 — One question:** WHILE a lookup runs for an account and folder, AgentPier shall reuse it for the same account and folder.
- **E09-REQ-11 — Typing:** AgentPier shall not send a provider request for each keystroke.
- **E09-REQ-12 — Failure:** IF discovery fails, THEN AgentPier shall show a failure with "try again", in both themes.
- **E09-REQ-12 — Empty:** IF discovery returns no items, THEN AgentPier shall say that none were found, not that it failed.
- **E09-REQ-12 — Unsupported:** IF a provider has no discovery, THEN AgentPier shall say so.
- **E09-REQ-12 — No stand-in:** IF a provider has no discovery, THEN AgentPier shall not ask Codex in its place.
- **E09-REQ-12 — Plain chat:** IF discovery fails, THEN AgentPier shall still send plain messages.
- **E09-REQ-13 — What is checked:** WHEN Mansour presses Return, AgentPier shall check the chosen skills against the last list it read.
- **E09-REQ-13 — Hold:** IF a chosen skill is missing, disabled or changed, THEN AgentPier shall send nothing when Mansour presses Return.
- **E09-REQ-13 — Keep the draft:** WHEN AgentPier holds a message, it shall keep the draft.
- **E09-REQ-13 — Say why:** WHEN AgentPier holds a message, it shall show a line that names the skill.
- **E09-REQ-13 — Way out:** WHEN Mansour chooses the skill again or deletes its name, AgentPier shall let the message be sent.
- **E09-REQ-13 — Remember names:** AgentPier shall save the names of a draft's chosen skills, without their paths, with the draft.
- **E09-REQ-13 — After relaunch:** WHEN Mansour presses Return on a restored draft with a saved skill name, AgentPier shall hold the message until that skill is chosen again or its name is deleted.
- **E09-REQ-13 — Nothing by itself:** WHEN AgentPier restores a tab, it shall send nothing.
- **E09-REQ-13 — Waiting message:** IF a waiting message holds a stale skill, THEN AgentPier shall return it to the draft unsent.
- **E09-REQ-13 — Cannot check:** IF chosen skills cannot be checked, THEN AgentPier shall hold the message and show the failure.

## Invariants & Boundaries

- Binding invariants: `INV-1` (no stored prompts), `INV-2` (hands off logins), `INV-3` (agent settings read-only), `INV-4` (close is safe), `INV-5` (launcher keeps working), `INV-6` (right account, right folder), `INV-7` (resume waits for you).
- Must not change: how skills are chosen and sent ("Combine skills and files anywhere in a draft").

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E09-REQ-10, notice | Simulated `skills/changed` with one new skill | The open list shows it | Self-check |
| E09-REQ-10, refresh | Press refresh in Codex, then in Claude | Codex gets `forceReload`; Claude is discovered again; no turn starts | Self-check, captured requests |
| E09-REQ-11, late | Delay project A, switch to B, finish A | B's list is unchanged | Self-check |
| E09-REQ-11, requests | Two tabs on one account and folder; type ten letters | One lookup | Self-check, request count |
| E09-REQ-12 | Timeout, empty reply, unsupported provider, then recovery, in both themes | Three different lines; "try again" recovers | Self-check; by hand in the scratch app |
| E09-REQ-12, plain chat | Send plain text after a failure | It is sent | Self-check |
| E09-REQ-13, hold | Choose a skill, remove it, refresh, press Return | No turn; draft kept; the line names it | Self-check |
| E09-REQ-13, way out | Delete the name, press Return | One turn without the skill | Self-check |
| E09-REQ-13, relaunch | Choose a skill, quit, reopen, press Return | Zero turns; the line names it; no path is in `drafts.json` | Self-check |
| E09-REQ-13, changed | Move the skill to another path, refresh, press Return | Zero turns; draft kept | Self-check |
| E09-REQ-13, cannot check | The last read failed; press Return with a chosen skill | Zero turns; the failure shows | Self-check |
| E09-REQ-10, new session | A provider reply that needs a new session | A line says so; the chat stays open | Self-check |
| E09-REQ-13, waiting | Remove the skill of a waiting message | It is back in the draft, unsent | Self-check |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Delay project A, switch to B, then finish A. Check B stays correct. Add a skill, refresh, remove it and try to send the old draft. Simulate timeout, empty results and recovery. Confirm ordinary text works and restoring a tab sends zero turns.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md, section 9.4
- CodexMonitor — https://github.com/Dimillian/CodexMonitor/blob/dd61b9abd37de5ded86e82b9fe8a83fd49d46fa5/src/features/skills/hooks/useSkills.ts
- Codex — https://developers.openai.com/codex/app-server/
- Claude Agent SDK — https://code.claude.com/docs/en/agent-sdk/skills
- Figma, Skills List Refreshing — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=88-7728

## Notes

- Decision: 2026-12-30 — Mansour: the refresh button goes in the list at the cursor. The Figma skills browser is not built here.
- Decision: 2026-12-30 — Mansour: failures show in both themes.
- Decision: 2026-12-30 — Mansour: a stale skill holds the message until it is chosen again or its name is deleted.
- Decision: 2026-12-30 — Mansour approved: a skill is "changed" when its name is no longer at the chosen path. An edited description does not count.
- Decision: 2026-12-30 — Mansour approved: a waiting message with a stale skill returns to the draft.
- Decision: 2026-12-30 — Mansour approved: a message with chosen skills is held when they cannot be checked.
- For the builder: `SuggestionCatalog.load` asks Codex for every provider that is not Claude, Copilot too (composer/Sources/AgentPier/Workspace/Suggestions.swift).
- Decision: 2026-12-30 — Mansour: after a relaunch, a chosen skill holds the message until it is chosen again. Only its name is saved.
- Decision: 2026-12-30 — Mansour: the new button and lines have no design. The builder follows the app's Terminal list wording and existing colours.
- Decision: 2026-12-30 — Mansour: the launcher gets no refresh button.
- For the builder: an open list older than 10 seconds is still read again. Claude sends no change notice.
