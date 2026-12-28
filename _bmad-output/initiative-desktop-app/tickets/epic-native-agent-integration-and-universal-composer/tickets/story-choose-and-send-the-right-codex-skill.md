---
id: 1
type: story
title: "Choose and send the right Codex skill"
parent: epic-native-agent-integration-and-universal-composer
covers: [E09-REQ-01, E09-REQ-02, E09-REQ-03]
okrs: [OKR-1]
invariants: [INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md"]
after: ['2.1', '4.2']
refined: true
hitl: false
risk: medium
---

# Choose and send the right Codex skill

## Description

In a Codex chat, Mansour types `$`, picks a skill and sends it, and Codex receives exactly that skill. This works in the first message of a new chat and in later messages.

- **The list comes from Codex.** Today AgentPier searches three folders itself. It misses plugin skills, shows folder names instead of skill names, and shows skills that are turned off.
- **Same names stay apart.** Today only one of two skills with the same name shows. Both must show, with enough detail to choose.
- **The choice is sent, not guessed.** Today only the text `$name` goes to Codex. The message must also carry the name and path of the chosen skill.

## Requirements

- **E09-REQ-01 — List from Codex:** WHEN Mansour types `$` at the start of a Codex message, AgentPier shall list the skills that Codex returns for the account and folder of that tab.
- **E09-REQ-01 — Turned off:** AgentPier shall leave out of the list each skill that Codex reports as disabled.
- **E09-REQ-01 — Plugin skills:** AgentPier shall list each enabled plugin skill that Codex returns.
- **E09-REQ-01 — Names:** AgentPier shall show the name and description that Codex returns for each skill.
- **E09-REQ-01 — First message:** WHEN a new Codex chat has no conversation yet, AgentPier shall offer the same list.
- **E09-REQ-02 — Same name:** WHEN two listed skills have the same name, AgentPier shall show for each a source or path that differs from the other.
- **E09-REQ-02 — Keep the pair:** WHEN Mansour chooses a skill, AgentPier shall keep its name together with its path until the message is sent.
- **E09-REQ-02 — No guess:** IF a typed name matches several skills and none was chosen, THEN AgentPier shall send no skill reference.
- **E09-REQ-02 — Name removed:** IF the text no longer starts with the chosen name as a whole word, THEN AgentPier shall send no skill reference.
- **E09-REQ-02 — Other account or folder:** IF the account or folder of the tab changes after a skill was chosen, THEN AgentPier shall send no reference to that skill.
- **E09-REQ-03 (OKR-1) — Send the skill:** WHEN Mansour sends a message with a chosen skill, AgentPier shall send the visible text and one skill reference with the chosen name and path in the same turn.
- **E09-REQ-03 — Attachments:** WHEN that message has attachments, AgentPier shall send them in the same turn.
- **E09-REQ-03 — Approvals:** WHEN AgentPier sends a skill, AgentPier shall use the permission level that the tab shows.
- **E09-REQ-03 — Looking is free:** WHEN the list opens, AgentPier shall start no turn.
- **E09-REQ-03 — Comes back:** IF a message returns to the message box unsent, THEN AgentPier shall restore its text, its attachments and its chosen skill together.
- **E09-REQ-03 — Several come back:** IF several messages return as one text, THEN AgentPier shall keep only the skill reference of the name at the start of that text.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: Claude's command menu, the `@` file list, and the keys of both.
- Must not change: the cmux launcher, neither its `$` list nor the plain text it passes on.
- Out, in "Combine skills and files anywhere in a draft": several skills, `$` in the middle of a text, and a question for ambiguous typed names.
- Out, in "Keep suggestions current across accounts and projects": reloading, retry, late replies, and skills that changed since they were chosen.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E09-REQ-01 | Codex returns two `review` skills, a disabled skill and an unfamiliar plugin skill | Both `review` skills and the plugin skill are listed; the disabled one is not | Self-check |
| E09-REQ-01, names | A skill whose folder name differs from its name | The name and description from Codex show | Self-check |
| E09-REQ-01, first message | Type `$` on a new Codex tab, before any message | The list opens, and Codex has no new conversation | By hand in the scratch app |
| E09-REQ-01, restored tab | Reopen a Codex tab and type `$` before sending anything | The list opens, and nothing is sent | By hand in the scratch app |
| E09-REQ-01, real plugin | Type `$` in an account with a plugin that brings skills | Its skills are listed and can be chosen | By hand in a `--no-install` build with a real account |
| E09-REQ-02 | Look at the two `review` skills | Each shows a different source or path, also when the path is long | By hand in the scratch app |
| E09-REQ-02, no guess | Type `$review` without choosing, close the list and send | The text is sent without a skill reference | Self-check |
| E09-REQ-02, edited | Choose a skill, delete its name from the text and send | The text is sent without a skill reference | Self-check |
| E09-REQ-02, longer name | Choose `review`, change the text to `$review-agent` and send | The text is sent without a skill reference | Self-check |
| E09-REQ-02, other account or folder | Choose a skill on a new tab, change the account and send; repeat with the folder | The text is sent without a skill reference | Self-check |
| E09-REQ-03 | Choose the second `review`, add text and an image, and send | One turn with the text, the second path and the image | Self-check |
| E09-REQ-03, first message | Do the same in the first message of a chat | The same, once | Self-check |
| E09-REQ-03, approvals | Send a skill at each permission level | The turn has the same permission values as without a skill | Self-check |
| E09-REQ-03, looking | Open and close the list without sending | No turn starts | Self-check |
| E09-REQ-03, refused | Codex answers the message with an error | Text, image and chosen skill are back; sending again sends the same path | Self-check |
| E09-REQ-03, other returns | Stop before Codex takes the message; let Codex end early; let the start fail; resume a conversation that is gone | Each time text, image and chosen skill are back; sending again sends the same path | Self-check |
| E09-REQ-03, several return | Two waiting messages with different skills come back together | One text with both messages; only the skill at its start is sent as a reference | Self-check |
| INV-1 | Choose a skill, write a made-up word and quit; search the preferences for the word | No match | By hand |
| INV-2, INV-3 | Compare the settings files of all accounts before and after | Unchanged | By hand |
| INV-4, INV-7 | Force AgentPier to quit with an unsent skill message, then reopen | The tab and its text are back, and nothing is sent | By hand in the scratch app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher from a build made with `--no-install` | The installer finishes, and a chosen skill still arrives as text | By hand |
| INV-6 | Open tabs for two Codex accounts with different skills | Each tab lists only the skills of its own account and folder | Self-check, and by hand in a `--no-install` build with two real accounts |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added. It uses simulated Codex replies and no real prompts.

Verify: On a new Codex tab, choose the second of two skills with the same name, add text and an image, and send. The captured turn holds that skill's exact path, the text and the image.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md, section 9.1
- Codex — https://developers.openai.com/codex/app-server/
- Codex source — https://github.com/openai/codex/tree/main/codex-rs/app-server
- T3 Code provider — https://github.com/pingdotgg/t3code/blob/ec58ee7c3785c2831f1346747f923f7217ee3d36/apps/server/src/provider/CodexProvider.ts

## Notes

- Decision: 2026-12-28 — Approved by Mansour: until "Combine skills and files anywhere in a draft" is built, a message carries at most one skill, chosen at the start of the text. Deleting its name also drops the reference.
- Decision: 2026-12-28 — Approved by Mansour: keeping a chosen skill across a restart belongs to "Keep suggestions current across accounts and projects". Until then the text comes back, and the skill has to be chosen again.
- Checked with Codex 0.180.0, 2026-12-28, in an empty temporary home folder: `skills/list` answers without a sign-in and without a conversation. It returned three skills named `review` with different paths, and a skill turned off in the settings came back with `enabled: false`. The home folder had no plugins, so plugin skills were not tried.
- Checked: each skill comes with name, description, path, scope, enabled and the plugin it belongs to. No field says whether a user may pick it, so "user-selectable" in the epic can only mean enabled.
- Checked: a turn accepts an input of type `skill` with `name` and `path`, beside text and `localImage`. This comes from the schema that Codex 0.180.0 generates; no turn was sent.
- For the builder: a new tab has no Codex process before its first message, so the list cannot use the chat's connection. The permission menu already asks Codex per account and folder without a chat. The list must run under the account and folder of the tab.
- For the builder: the list identifies entries by name today, so two skills with one name collide. One Mac listed over 100 skills with long descriptions.
- For the builder: the scratch app has an empty home folder, without Mansour's accounts and plugins.
- For the builder: the first-message editor is shared with the cmux launcher.
