---
title: "See the branch and turn worktrees on or off"
ticket: 15
status: done
baseline_revision: "3f9dc43"
---

## Verification

`swift build` and `swift run AgentPier --self-check` passed after the last edit.

| ID | Checked by | Result |
|---|---|---|
| REQ-06, REQ-08 | self-check `checkWorktrees` | worktree made on a new branch; no commit gives Git's reason. In the app NOT VERIFIED |
| REQ-11 | self-check | uncommitted file and own commit are reported; Git refuses a dirty removal |
| REQ-05, REQ-07, REQ-12 to REQ-18 | code only | NOT VERIFIED in the app |
| REQ-06, REQ-07 with real Claude and Codex chats | none | NOT VERIFIED |
| INV-5 | none | installer NOT VERIFIED; no installer file changed |

## Rulings

- Worktrees are created in `~/Library/Application Support/AgentPier/Worktrees`; only those are offered for removal.
- Ignored files do not count as unsaved work, so removing a worktree deletes them.

## Done

2026-12-31: Mansour marked the story done. The checks marked NOT VERIFIED above have no recorded result.
