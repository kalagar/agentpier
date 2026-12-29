---
title: "See the git branch, and the status bar in Terminal"
ticket: 7
status: built
interactive: true
review: "medium"
baseline_revision: "f48cf36ec1ee277c7b2e098107a71aba80873846"
---

# Result

Both themes show the git branch and changed count of the chat's folder. Terminal also has the status bar. Claude reports context use through `get_context_usage` (`percentage`). Codex reports it through `thread/tokenUsage/updated`.

## Verification & AC Proof

`B` = `cd composer && swift build` (passed). `S` = `swift run AgentPier --self-check` (passed, also on the committed tree alone). `G` = temporary `GitState.read` on real dirty, clean, detached and non-git folders. `R` = temporary offscreen renders at 900 and 220 points. `C` = live `claude -p` control request, no prompt sent. `X` = `codex app-server generate-json-schema`.

| ID | Implementation | Command | Observed |
|----|----------------|---------|----------|
| E10-REQ-25 | `GitState`, `TerminalBranch`, `BranchLabel` (FolderStatus.swift) | B, S, G, R | `main` with 4 changes, `main` clean, short commit when detached, nothing without git. The index did not change. |
| E10-REQ-26 | `StatusBar` (FolderStatus.swift), `contextUsed` (ClaudeChat.swift, CodexChat.swift) | B, S, C, X, R | Project, branch and time rendered. Claude answered `percentage`. Codex fields match the schema. Context meter and 5-hour limit not rendered. |
| INV-1 to INV-7 | No new preference, credential or agent-setting write | diff read | No change to those paths. |
| OKR-1 | | | Interruptions to daily use: NOT MEASURED (not installed). |
| OKR-2 | | S | Lost tabs or conversations: none seen in the self-check. |
| Verification: live window, switching chats and accounts, a real Claude and Codex turn, VoiceOver, zoomed window, Figma comparison in the app | | | NOT VERIFIED. |

## Rulings

- Context use is left out until the first turn of a chat ends (Codex: until it reports). Why: nothing is known before. Cost if wrong: a resumed chat shows no `ctx` until a turn.
- The 5-hour limit is read at most once a minute, only in Terminal. Why: each read starts the CLI. Cost if wrong: up to a minute old.
- A detached HEAD shows the 7-character commit. Why: there is no branch name. Cost if wrong: one line.
- The launcher also shows the branch. Why: it is a new chat screen. Cost if wrong: remove one modifier in ComposerView.swift.
- One self-check stub now blocks on `cat` instead of `read`. Why: Claude now gets a context question after each turn. Cost if wrong: none in the app.

## Differences from Figma

- Default shows "main · 3 changed" in the chat too. The Worktree switch is not part of this story.

## Review

- Level: medium, one independent reviewer. Two findings, both fixed: the launcher never read git; a turn ending in a tab behind did not refresh the count. The reviewer did not see the fixes. The self-check passed after them.
