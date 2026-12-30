---
id: 2
type: story
title: "Run Claude slash commands with arguments"
parent: epic-native-agent-integration-and-universal-composer
covers: [E09-REQ-04, E09-REQ-05, E09-REQ-06]
okrs: [OKR-1]
invariants: [INV-1, INV-2, INV-3, INV-4, INV-5, INV-6, INV-7]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md"]
after: ['4.1']
refined: true
hitl: false
risk: medium
---

# Run Claude slash commands with arguments

## Description

In a Claude chat in AgentPier, I can choose a project or plugin command, add arguments, send it once and read the reply in the same chat. A command that cannot run there says why, and my text is not lost.

## Requirements

- **E09-REQ-04 (OKR-1) — List:** WHEN I type `/` at the start of a Claude prompt, AgentPier shall list the commands from the initialization reply for the chat's account and folder.
- **E09-REQ-04 — Plugin names:** AgentPier shall show each command name with its plugin namespace.
- **E09-REQ-04 — Terminal-only:** AgentPier shall leave commands known to need the interactive terminal out of the list.
- **E09-REQ-05 (OKR-1) — Send once:** WHEN I submit a supported command, AgentPier shall send the slash expression with all its arguments in one user message.
- **E09-REQ-05 — Command first:** WHEN the message has attachments, AgentPier shall keep the slash expression at the start of the first text block.
- **E09-REQ-05 — Local reply:** WHEN Claude answers without streaming, AgentPier shall show that reply once in the chat.
- **E09-REQ-05 — Streamed reply:** WHEN Claude streams its answer, AgentPier shall show that reply once in the chat.
- **E09-REQ-05 — Rejected:** IF Claude rejects the command, THEN AgentPier shall show Claude's reason.
- **E09-REQ-05 — Text kept:** IF Claude rejects the command, THEN AgentPier shall put the text and attachments back in the message field.
- **E09-REQ-05 — Unknown name:** WHEN I submit a `/name` that is neither listed nor known to be terminal-only, AgentPier shall send the text as typed.
- **E09-REQ-06 — Terminal hint:** IF I submit a command known to be terminal-only, THEN AgentPier shall explain that it runs in Claude Code in a terminal.
- **E09-REQ-06 — No side effects:** IF a command is not run, THEN AgentPier shall not run a shell command, resend the text as a normal prompt or change permissions.
- **E09-REQ-06 — Plain text:** AgentPier shall send paths and dollar amounts as ordinary text.

## Invariants & Boundaries

- Binding invariants: `INV-1` to `INV-7`, as in the initiative.
- Must not change: `/usage` and `/mcp` still open AgentPier's own views; Codex skills; the cmux launcher; approvals.

## Verification

All cases run in the self-check with simulated Claude replies.

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E09-REQ-04 | Reply lists `team:review`; type `/` | `/team:review` is listed; a terminal-only command is not | Self-check |
| E09-REQ-05 local | `/team:review src`, local reply | One user message with that text; one reply | Capture requests |
| E09-REQ-05 streamed | Same, streamed, in a separate run | One user message; one reply | Capture requests |
| E09-REQ-05 attachments | Command with an image and a file | The first text block starts with `/team:review src` | Capture requests |
| E09-REQ-05 rejected | Claude answers `/x isn't available in this environment.` | Reason shown; text back; no second message | Self-check |
| E09-REQ-05 unknown | `/nonexistent-cmd abc` | One user message with that exact text | Capture requests |
| E09-REQ-06 terminal | `/vim` | Terminal explanation; no extra turn | Self-check |
| E09-REQ-06 plain | `/Users/me/a.txt`, `$5` | Sent unchanged | Capture requests |

Verify: in the scratch app, run a project command with an argument and see one reply. Record the Claude Code version.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-native-agent-integration-and-universal-composer/epic-native-agent-integration-and-universal-composer.md, section 9.2
- Claude Code — https://code.claude.com/docs/en/skills
- Claude Agent SDK — https://code.claude.com/docs/en/agent-sdk/skills

## Notes

- From Maestro, a T3 Code fork (https://github.com/kalagar/Maestro/blob/0e3548696be925b9201f890bca3060067983dab9/apps/server/src/provider/Drivers/ClaudeSkillDispatch.ts): Claude expands one command per message, only when /name starts the text block. Everything after the name, a second /name included, becomes its arguments. Not tried in AgentPier yet.
- Observed 2026-12-30, Claude Code 2.1.358, empty home without sign-in: `/vim` and `/resume` are not in the initialization list and answer "/name isn't available in this environment." with no model turn. An unknown name, `/nonexistent-cmd`, goes to the model as a prompt.
- Decision (2026-12-30): a `/name` that is not in the list and not known to be terminal-only is sent as typed. A typo can cost a model turn.
- Decision (2026-12-30): "known to be terminal-only" means a command that Claude answers with "isn't available in this environment", or a name AgentPier has recorded as such.
- Decision (2026-12-30): file paths appended after the text may become part of the command's arguments.
