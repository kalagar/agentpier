---
id: 3
type: story
title: "Combine skills and files anywhere in a draft"
parent: epic-native-agent-integration-and-universal-composer
covers: [E09-REQ-07, E09-REQ-08, E09-REQ-09]
okrs: [OKR-1]
invariants: [INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7]
after: [1, 2]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md"]
refined: true
hitl: false
risk: medium
---

# Combine skills and files anywhere in a draft

## Description

In a Codex chat, Mansour can type `$` anywhere in a message, choose several skills, mention files with `@`, and send it all as one message.

- **Today.** `$` opens the list only while the message is that single word. Choosing replaces the whole text, and a message carries at most one skill, at its start.
- **After.** Choosing replaces only the word at the cursor. Each chosen skill stays with its name in the text and is sent once.
- **Unchanged.** Claude's `/` stays at the start of a message. `@` already works anywhere.

## Requirements

- **E09-REQ-07 — Anywhere:** WHEN the cursor is at the end of a `$` word that follows a space, a line break, `(`, `[`, `{` or the start of the text, AgentPier shall list the Codex skills that match that word.
- **E09-REQ-07 — Both editors:** AgentPier shall apply the same `$` rule to the first message of a new Codex tab and to later messages.
- **E09-REQ-07 — Claude:** AgentPier shall open the Claude command list only for a `/` word that is the whole message.
- **E09-REQ-08 — Replace one word:** WHEN Mansour chooses a skill with Return, Tab or a click, AgentPier shall replace only the `$` word at the cursor.
- **E09-REQ-08 — Cursor:** WHEN AgentPier inserts a chosen name, AgentPier shall place the cursor after that name and one space.
- **E09-REQ-08 — Keep the rest:** WHEN Mansour chooses a skill, AgentPier shall keep the other text, the chosen skills of other names and the attachments.
- **E09-REQ-08 — Same name:** WHEN Mansour chooses a skill that has the name of an earlier chosen skill, AgentPier shall keep only the later choice.
- **E09-REQ-08 — Undo:** WHEN Mansour presses Undo after choosing, AgentPier shall bring back the word that he typed.
- **E09-REQ-08 — Undo same name:** WHEN Mansour presses Undo after a choice replaced an earlier one of the same name, AgentPier shall keep the earlier choice again.
- **E09-REQ-08 — Keys:** WHILE the list is open, AgentPier shall move through it with the arrow keys and close it with Escape.
- **E09-REQ-08 — Reopened list:** WHEN the list opens on a `$` word whose name has a chosen skill, AgentPier shall select the row of that skill.
- **E09-REQ-08 — No send:** WHEN Mansour chooses a skill, AgentPier shall send no message.
- **E09-REQ-09 (OKR-1) — Send each once:** WHEN Mansour sends a message, AgentPier shall send one skill reference for each distinct chosen name that the text still holds.
- **E09-REQ-09 — Visible text:** WHEN AgentPier sends that message, AgentPier shall send all of its visible text.
- **E09-REQ-09 — Removed:** IF the text no longer holds a chosen name as a whole word, THEN AgentPier shall send no reference to that skill.
- **E09-REQ-09 — Name returns:** WHEN a chosen name that was removed is in the text again as a whole word at send time, AgentPier shall send the reference for that skill.
- **E09-REQ-09 — Whole word:** AgentPier shall count a chosen name as a whole word when it follows the start of the text, a space, a line break, `(`, `[` or `{`, and is followed by the end of the text or by a space or line break, with any of `.,;:!?)]}` allowed between.
- **E09-REQ-09 — Typed only:** IF no skill of a `$` word's name was chosen from the list for this message, THEN AgentPier shall send no skill reference for that word.
- **E09-REQ-09 — Not a skill:** AgentPier shall send no skill reference for an amount of money, a web address or an email address.
- **E09-REQ-09 — Comes back:** IF a message, or several messages, return unsent, THEN AgentPier shall restore their text, attachments and chosen skills.
- **E09-REQ-09 — Merged names:** IF messages that return together hold different skills of one name, THEN AgentPier shall keep the skill of the message further down the combined text.
- **E09-REQ-09 — Account or folder:** IF the account or folder of the tab changes, THEN AgentPier shall send none of the skills chosen before the change.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: the `@` file list, Claude's commands, and the launcher's `$` list and plain text.
- Out, in "Keep suggestions current across accounts and projects": reloading, retry, late replies, changed skills, and keeping chosen skills across a restart.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E09-REQ-07 | `$` in the middle of a text, then after `(` and on a new line | The list opens each time | Self-check |
| E09-REQ-07, Claude | `/` in the middle of a Claude message | No command list | Self-check |
| E09-REQ-08 | "Use $bu then $rev on @File.swift now", choose each with Return, Tab or a click | Only that word changes; the cursor follows the name; no turn starts | Self-check with key events |
| E09-REQ-08, cancel | Close the list with Escape, then type on | The text is unchanged; the list returns | Self-check with key events |
| E09-REQ-08, Undo | Choose, then Undo | The typed word is back | By hand in the scratch app |
| E09-REQ-08, Undo same name | Choose one `review`, then the other, Undo and send | One reference, with the path of the first choice | By hand in the scratch app |
| E09-REQ-09 | Send two chosen skills, a file and an image; one skill is named twice | One turn: all text, two skill paths, the file, the image | Self-check |
| E09-REQ-08, same name | Choose one `review`, then the other later in the text, and send | One reference, with the path of the later choice | Self-check |
| E09-REQ-08, reopened list | Choose the second `review`, put the cursor after it and press Return | The second `review` stays chosen | Self-check with key events |
| E09-REQ-09, removed | Delete one name and send | Only the other path | Self-check |
| E09-REQ-09, name returns | Choose `build`, delete it, then type or paste `$build` and send | One reference, with the chosen path | Self-check |
| E09-REQ-09, whole word | Send with `($review)`, then with `$review.md` | A reference for the first only | Self-check |
| E09-REQ-09, not a skill | "$5, a@b.com, https://x.dev/$build" and a pasted `$build`, with no skill chosen | No skill reference | Self-check |
| E09-REQ-09, emoji | Emoji before and between the names | The right words are replaced | Self-check |
| E09-REQ-09, returns | Codex refuses the message; two waiting messages return together | Text, attachments and every skill are back | Self-check |
| E09-REQ-09, merged names | Two returned messages, each with a different `review` | One reference, with the path of the lower message | Self-check |
| E09-REQ-09, account or folder | Choose two skills on a new tab, change the account; repeat with the folder | No skill reference | Self-check |
| INV-1 | Choose two skills and quit | Their paths are in no saved file | Self-check |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and build with `--no-install` | Both finish; the launcher's list is as before | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Compose “Use $build then $review on @File.swift” with a suffix and an image. Insert in the middle, cancel once, then select both. Check two skill paths and the file. Delete one mention and check only the remaining path. Repeat with a pasted prompt, emoji and keyboard-only input.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md, section 9.3
- T3 Code editor — https://github.com/pingdotgg/t3code/blob/ec58ee7c3785c2831f1346747f923f7217ee3d36/apps/web/src/components/ChatView.tsx
- Codex — https://developers.openai.com/codex/app-server/
- Figma, Skills List — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=88-7490
- Figma, Skills List Refreshing — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=88-7728

## Notes

- Decision: 2026-12-30 — Mansour: a message holds one skill per name. A later choice of the same name replaces the earlier one.
- Decision: 2026-12-30 — Mansour: Undo of that later choice brings the earlier one back.
- Decision: 2026-12-30 — Mansour: the list at the cursor is the choice that E09-REQ-09 asks for with ambiguous typed names. Sending does not stop to ask.
- Decision: 2026-12-30 — Mansour: a typed or pasted name sends no reference, even when only one skill has that name, unless a skill of that name was chosen for this message.
- Decision: 2026-12-30 — Mansour: a removed name that is back before sending carries its chosen skill again, also when retyped or pasted.
- Decision: 2026-12-30 — Advised and left unchanged by Mansour: a reopened list starts on the chosen skill.
- Decision: 2026-12-30 — Advised and left unchanged by Mansour: in merged messages, the skill further down wins.
- Decision: 2026-12-30 — Mansour: the list keeps its current look. The Figma skills frames show neither several choices nor a `$` word in the middle of a text.
- Decision: 2026-12-30 — Mansour: risk is medium, because a wrong reference makes Codex follow a skill that Mansour did not choose.
- For the builder: one chosen skill is stored today, and it must start the text (`Skill.leads`, `Draft.namedSkill`, `Draft.joined`).
- For the builder: choosing a skill replaces the whole text today; `EditorLink.insert` already replaces one `@` word with Undo. Text views count in UTF-16.
