---
type: epic
title: "Smart input"
parent: initiative-desktop-app
covers: ["CAP-5"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
sources: ["_bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md", "_bmad-output/initiative-desktop-app/research-desktop-ux.md"]
companions: []
after: []
refined: true
risk: medium
---

# Smart input

## Description

Writing the next message takes less typing, in Claude and Codex tabs alike. Codex suggests a reply as Claude does, ↑ brings back an earlier message, images can be pasted or attached, and @ finds a file of the project. Today the input takes plain text only.

## Outcome

Mansour writes messages with images, files and earlier prompts without leaving AgentPier (OKR-1, Good).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
|---|---|---|---|---|---|---|---|
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S1, S2, S3 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-2 — Hands off logins:** AgentPier shall not directly read or change tokens, Keychain items or `.claude.json`. Sign-in and sign-out go through each CLI.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-4 — Close is safe:** IF the app closes while an agent is working, THEN AgentPier shall reopen the same tabs and offer to resume each conversation.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.
- **INV-6 — Right account, right folder:** A chat shall run only under the account and folder its tab shows.
- **INV-7 — Resume waits for you:** Resuming a conversation shall not send a message or run a command until Mansour presses Return.

## Requirements

**Suggestions from Codex**

- **E04-REQ-01 (OKR-1) — Ask Codex:** WHEN a Codex turn finishes, AgentPier shall request a suggested reply from Codex.
- **E04-REQ-02 — Same rules:** AgentPier shall show, accept and remove a Codex suggestion by the same rules as a Claude suggestion.
- **E04-REQ-03 — No suggestion:** IF Codex sends no suggestion, THEN AgentPier shall show the normal placeholder.

**Earlier messages**

- **E04-REQ-04 — Recall:** WHEN Mansour presses ↑ in an empty input, AgentPier shall place their last message of that conversation in the input.
- **E04-REQ-05 — Move through messages:** WHILE a recalled message is unchanged, ↑ and ↓ shall move to the message before or after it.
- **E04-REQ-06 — Back to empty:** WHEN Mansour presses ↓ on the newest recalled message, AgentPier shall empty the input.
- **E04-REQ-07 — Own text is safe:** IF the input holds text that Mansour typed or changed, THEN ↑ and ↓ shall only move the cursor.

**Images and files**

- **E04-REQ-08 — Paste an image:** WHEN Mansour pastes an image, AgentPier shall attach it to the unsent message.
- **E04-REQ-09 — Attach a file:** WHEN Mansour clicks the paperclip, AgentPier shall let them choose files to attach.
- **E04-REQ-10 — Drop a file:** WHEN Mansour drops files on the message box, AgentPier shall attach them.
- **E04-REQ-11 — Show and remove:** The message box shall show each attachment by name with a button that removes it.
- **E04-REQ-12 — Send images:** WHEN Mansour sends a message, AgentPier shall send its images to the agent of that tab.
- **E04-REQ-13 — Other files:** WHEN Mansour attaches a file that is not an image, AgentPier shall send its path to the agent.
- **E04-REQ-14 — Cannot attach:** IF a file cannot be attached, THEN AgentPier shall show the reason and keep the unsent message.
- **E04-REQ-15 — Attachments come back:** WHEN AgentPier opens, AgentPier shall restore the attachments of each unsent message.
- **E04-REQ-16 — Delete after sending:** WHEN a message with a pasted image was sent, AgentPier shall delete its own copy of that image.
- **E04-REQ-17 — Mention a file:** WHEN Mansour types @ and part of a name, AgentPier shall list matching files of the project.
- **E04-REQ-18 — Insert the mention:** WHEN Mansour chooses a file from the list, AgentPier shall insert its path in the message.
- **E04-REQ-19 — Ignored files:** The file list shall leave out files that Git ignores.
- **E04-REQ-20 — First message too:** Images, files and mentions shall also work in the message that starts an agent.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
|---|---|---|---|---|
| **S1** | Less typing in every chat | E04-REQ-04 to E04-REQ-07 | INV-1, INV-5, INV-7 | OKR-1 |
| **S2** | Images and files in a message | E04-REQ-08 to E04-REQ-20 | INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7 | OKR-1 |
| **S3** | Codex suggests a reply | E04-REQ-01 to E04-REQ-03 | INV-1, INV-5, INV-7 | OKR-1 |

## Done when

- Each of the four works in both a Claude tab and a Codex tab.
- Both agents describe a pasted screenshot correctly.
- After a forced quit, an unsent message returns with its text and its image (INV-4).
- No message text or image is in the preferences file (INV-1).
- The cmux launcher and installer still work, and its prompt field behaves as before (INV-5).

## Boundaries

- Non-goal: Claude's own suggestions; built in epic-projects-and-tabs.
- Non-goal: recalling messages from other conversations.
- Non-goal: images, file mentions or recall in the cmux launcher.
- Non-goal: pictures shown inside the chat history; a sent message names its attachments.
- Non-goal: the context meter that Figma draws in the message box.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- prd — _bmad-output/initiative-desktop-app/prd-desktop-app/prd-desktop-app.md, section E04: Smart input
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-1740 (04 Codex Conversation & Terminal, the suggestion)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3664 (message box with an attachment)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3574 (file list)
- research — _bmad-output/initiative-desktop-app/research-desktop-ux.md, section The features you named

## Notes

- Decision: 2026-12-26 — Figma is the source of truth for all UI and UX. Stated by Mansour.
- Decision: 2026-12-26 — ↑ recalls messages of the same conversation only, read from the open chat. AgentPier keeps no list of its own. Confirmed by Mansour, like the next two.
- Decision: 2026-12-26 — An unsent image comes back after a restart. AgentPier keeps a copy in its own local folder, never in preferences, and deletes it once the message is sent or the attachment is removed.
- Decision: 2026-12-26 — The paperclip takes any file. Images go to the agent as images; for other files the agent gets the path and reads the file itself.
- Decision: 2026-12-26 — The file list opens and works with the same keys as the slash command menu.
- Decision: 2026-12-26 — No separate PRD for this epic, because the parent PRD, Figma and the code settle the rest.
- Decision: 2026-12-26 — Two stories in one lane, because both change the message box; the untested Codex request comes first.
- Decision: 2026-12-26 — Suggestions from Codex are a third story, which waits until Codex offers them. Confirmed by Mansour.
- Answer to the parent's question about Codex suggestions: after a turn, AgentPier sends `thread/prediction/request` with the conversation and the turn; the text arrives as `thread/prediction/updated`. Found in the experimental interface of codex-cli 0.180.0, not tried with a real conversation.
- Checked with a real conversation, 2026-12-26: Codex 0.180.0, the newest version, answers that request with "thread/prediction/request is not implemented yet". So S1 ships recall alone, as planned for this case, and the suggestions wait in S3 for a Codex that has them.
- Checked: Codex accepts local image files with a message, by its interface description.
- Checked with real conversations, 2026-12-26: Claude takes images inside the message (PNG, HEIC, and a PNG of 20 MB), alone or with text. Codex takes the same three as local files.
- Story 4.3 kickoff, 2026-12-29. A live test with Codex 0.180.0 confirmed that `thread/prediction/request` still returns “not implemented.” With `experimentalApi` enabled, `thread/sample` returned a relevant next message after a completed turn in a saved chat. The same method rejected a temporary chat. [Codex App Server thread sampling](https://github.com/openai/codex/blob/main/codex-rs/app-server/README.md#thread-sampling)
- Decision: Story 4.3 is on hold until Codex App Server ships a working, dedicated reply suggestion feature. Experimental thread sampling was tested as part of the kickoff.
