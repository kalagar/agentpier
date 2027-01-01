---
tracker_id: ""
id: 0
type: story
title: "Fork a chat from any message"
refined: true
hitl: false
risk: medium # a wrong cut gives the new chat the wrong memory; the old chat is not touched
context:
  - composer/Sources/AgentPier/Workspace/ChatView.swift
  - composer/Sources/AgentPier/Workspace/CodexChat.swift
  - composer/Sources/AgentPier/Workspace/ClaudeChat.swift
  - composer/Sources/AgentPier/Workspace/SessionHistory.swift
---

# Fork a chat from any message

## Description

A user can start a new chat from any message of a chat, as in the Claude, Codex and Copilot desktop apps. The new chat remembers the conversation up to that point. The old chat does not change.

- **How:** the agent forks its own session, so tool calls and their results come along.
- **Source:** Mansour, voice call, 2027-01-01.

## Requirements

- **REQ-01 — Offer:** WHEN the pointer is over a user or agent message, AgentPier shall offer "Fork into New Chat" on that message.
- **REQ-02 — Any message:** The chat shall offer the fork on the first message, the last message and reopened past messages.
- **REQ-03 — Agent message:** WHEN the user forks from an agent message, the new chat shall hold the conversation through the turn of that message.
- **REQ-04 — User message:** WHEN the user forks from a user message, the new chat shall hold the conversation before that message.
- **REQ-05 — User text:** WHEN the user forks from a user message, AgentPier shall put that message's text in the new chat's message box, unsent.
- **REQ-06 — Native memory:** WHEN a Claude or Codex chat is forked, the agent shall continue the new chat from a forked copy of its own session.
- **REQ-07 — Same choices:** The new chat shall keep the agent, account, model, effort, permission and folder of the old chat.
- **REQ-08 — Original:** The fork shall leave the old chat's messages and saved session unchanged.
- **REQ-09 — Tab:** WHEN the fork is made, AgentPier shall show the new chat in a new tab, in front.
- **REQ-10 — Failure:** IF the agent refuses the fork, THEN AgentPier shall show the agent's reason in the new chat.
- **REQ-11 — No native fork:** IF the agent cannot fork a session, THEN AgentPier shall put the conversation as text in the new chat's message box, unsent.

## Invariants & Boundaries

- Must not change: logins, tokens, agent settings. No prompt text in preferences.
- Must not change: files in the project. A fork copies the conversation, not the code.

## Verification

| Case | Input | Expected | Check |
| --- | --- | --- | --- |
| REQ-03, 06 | Claude chat, 3 turns, each naming a word; fork from answer 2 | New chat knows words 1 and 2, not 3 | Live app |
| REQ-03, 06 | Same in Codex | Same | Live app |
| REQ-04, 05 | Fork from message 2 | Only turn 1 remembered; message 2 in the box | Live app |
| REQ-04 | Fork from message 1 | Empty new chat, message 1 in the box | Live app |
| REQ-08 | Reopen the old chat | All 3 turns | Live app |
| REQ-02 | Quit, reopen, fork an old message | Same as above | Live app |

Verify: `cd composer && swift build && swift run AgentPier --self-check`, then the table above in `./composer/scripts/scratch-app.sh`.

## Notes

- Decision 2027-01-01: the control is the hover pair and context menu already built (uncommitted). Figma (pages "AgentPier screens" and "Components") has no layer named for a fork, so the control is not drawn there.
- Decision 2027-01-01: REQ-04 and REQ-05 approved (voice: "I'm agree with the current implementation. Let's go for it").
- Decision 2027-01-01: the new tab keeps the cut point; the agent makes its copy when the first message is sent.
- Limit: a forked own message brings back its text, not its attachments.
- Uncommitted first version: "Copy as Markdown" and a transcript-only fork (`ChatMarkdown.swift`). It becomes the REQ-11 path.
- Checked 2027-01-01: Codex fork with `lastTurnId` live; Claude's cut by the transcript it wrote (the account was out of credits). Background: Claude's hidden `--resume-session-at <message id>` with `--resume` and `--fork-session` in print mode (2.1.358). Codex 0.180.0 `thread/fork` takes `lastTurnId` or `beforeTurnId`.
- Unknown: whether Copilot's ACP offers a session fork. Until shown, REQ-11 applies.
