---
title: "The agent continues in a new chat"
ticket: "18"
status: done
interactive: true
review: medium
baseline_revision: "2ad16edffdc798e73a2926dae6a9132a22017e88"
---

## Decisions

Stated by Mansour, 2026-12-31:

- A card asks before the new chat opens, in every permission level.
- The new tab comes to the front.
- The new chat has the same model and permission level as the first chat.
- The first version covers Claude and Codex.

## Limits

- A Codex chat that began before this build has no `open_chat` tool. Codex takes tools only when a conversation starts.
- Copilot and Gemini chats have no tool.
- Claude in Plan mode asks to leave Plan mode before it calls the tool.
- Codex now runs with `experimentalApi`, which `dynamicTools` needs.
- A new chat that gives no answer and no error in 20 s counts as started.

## Verification & AC Proof

Paths are in `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation | Executed Test / Command | Observed Result |
|---|---|---|---|
| REQ-01 New tab | `WorkspaceController.openChat` | by hand in the app | Mansour, 2026-12-31, scratch app: "It works" |
| REQ-02 Continues there | `WorkspaceController.openChat` | by hand in the app | Mansour, 2026-12-31, scratch app: "It works" |
| REQ-03 Own words | `OpenChat.description` | by hand with other wordings | NOT VERIFIED (one English request with each real CLI called the tool) |
| REQ-04 Only when asked | `OpenChat.description`, card | `--self-check` (nothing opens before Allow) | card verified; agent restraint NOT VERIFIED |
| REQ-05 Same place | `WorkspaceController.openChat` | by hand with the second account | NOT VERIFIED |
| REQ-06 Old chat stays | `WorkspaceController.openChat` | by hand in the app | NOT VERIFIED |
| REQ-07 Failure | `WorkspaceController.openChat` | `--self-check` (the agent gets the reason) | reply verified; real failed start NOT VERIFIED |
| INV-1 No stored prompts | no preference write added | diff read | by hand search NOT VERIFIED |
| INV-3 Settings read-only | tool passed at process start | diff read | file comparison NOT VERIFIED |
| INV-6 Right account, folder | `WorkspaceController.openChat` | by hand in the app | NOT VERIFIED |
| INV-7 Resume waits | no change to restore | by hand after restart | NOT VERIFIED |

`swift build` and `swift run AgentPier --self-check`: passed.
Claude Code 2.1.358 and codex-cli 0.180.0 each called the tool in a protocol probe; Codex also after a resume.

## Review

Level medium, one fresh reviewer.

- Fixed: a refused first turn was reported to the agent as started.
- Fixed: Codex heard "The user declined" for a call without a message.
- Accepted as a limit: older Codex chats have no tool.
- Coverage gap: `openChat` has no automated check.
