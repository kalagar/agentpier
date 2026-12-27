---
id: 15
type: story
title: "See the branch and turn worktrees on or off"
invariants: ["INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md", "_bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md"]
after: []
refined: false
hitl: false
risk: high
---

# See the branch and turn worktrees on or off

## Description

Mansour sees in each chat which Git branch or worktree the agent works in, and decides whether a chat gets its own worktree. A worktree is a second working folder of the same repository on its own branch, so two agents do not change the same files.

- **See:** the chat shows its branch, and whether it runs in a worktree.
- **Switch:** each new chat has a worktree switch, off at first.
- **Afterwards:** closing the chat offers to remove its worktree. Its conversation stays under the main project.
- **Providers:** the same in Claude and Codex chats. Copilot follows later.

Risk is high because a worktree can hold work that is not committed, and removing it would lose that work.

## Requirements

- **REQ-01 — Branch:** WHILE a chat's folder is in a Git repository, AgentPier shall show the current branch of that folder.
- **REQ-02 — Worktree:** WHILE a chat runs in a worktree, AgentPier shall show the name of that worktree.
- **REQ-03 — Up to date:** WHEN the branch of the folder changes, AgentPier shall show the new branch.
- **REQ-04 — No branch:** IF no branch is checked out, THEN AgentPier shall show the short commit id.
- **REQ-05 — No repository:** IF the folder is not in a Git repository, THEN AgentPier shall show neither a branch nor the worktree switch.
- **REQ-06 — On:** WHEN Mansour starts a chat with worktrees on, AgentPier shall run that chat in a new worktree.
- **REQ-07 — Off:** WHEN Mansour starts a chat with worktrees off, AgentPier shall run that chat in the project folder.
- **REQ-08 — Not created:** IF the worktree cannot be created, THEN AgentPier shall show the reason without starting the chat.
- **REQ-09 — After a restart:** WHEN AgentPier opens again, AgentPier shall restore a worktree chat in its worktree.
- **REQ-10 — Worktree gone:** IF the worktree of a chat no longer exists, THEN AgentPier shall say so without continuing in the project folder.
- **REQ-11 — No lost work:** AgentPier shall not remove a worktree that has uncommitted files or commits of its own.
- **REQ-12 — Per chat:** WHEN Mansour changes the worktree switch, AgentPier shall apply it only to that new chat.
- **REQ-13 — Off at first:** WHEN Mansour opens a new chat, AgentPier shall show the worktree switch as off.
- **REQ-14 — Offer to remove:** WHEN Mansour closes a worktree chat whose worktree has no uncommitted files or commits of its own, AgentPier shall offer to remove the worktree.
- **REQ-15 — Only on yes:** IF Mansour declines the offer, THEN AgentPier shall keep the worktree.
- **REQ-16 — Work inside:** WHEN Mansour closes a worktree chat whose worktree has uncommitted files or commits of its own, AgentPier shall say that the worktree stays.
- **REQ-17 — Past conversations:** AgentPier shall list the past conversations of a project's worktrees under that project.

## Invariants & Boundaries

- Binding invariants: `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: chats that run in the project folder.
- Out: switching, merging or deleting branches in AgentPier.
- Out: Copilot chats; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-02 | Open chats in a project folder and in a worktree of it | Each shows its own branch; the second also shows the worktree | By hand, in both providers |
| REQ-03 | Run `git switch -c test` in the side panel's terminal | The chat shows `test` | By hand in a test project |
| REQ-04 | Run `git switch --detach` | The short commit id shows | By hand in a test project |
| REQ-05 | Open a chat in a folder without Git | No branch and no switch | By hand in the app |
| REQ-06 | Start a chat with worktrees on and ask for a new file | The file is in the worktree, not in the project folder | By hand, in both providers |
| REQ-07 | Do the same with worktrees off | The file is in the project folder, and `git worktree list` is unchanged | By hand, in both providers |
| REQ-08 | Turn worktrees on in a repository without a commit | The reason shows, and no agent starts | By hand in a test project |
| REQ-09 | Quit and reopen AgentPier with a worktree chat, then continue it | It works in the same worktree | By hand, in both providers |
| REQ-10 | Delete the worktree of a chat, then open the chat | A notice shows, and no message is sent | By hand in a test project |
| REQ-11 | Leave an uncommitted file in one worktree and a commit in another, close both chats and quit | Both worktrees still exist with their work | By hand in a test project |
| REQ-12, REQ-13 | Turn the switch on in one new chat, then open another | The second is off | By hand in the app |
| REQ-14, REQ-15 | Close two clean worktree chats; accept the offer once and decline it once | The first worktree is gone, the second is still there | By hand in a test project |
| REQ-16 | Close a worktree chat with an uncommitted file | A notice says that the worktree stays, and it does | By hand in a test project |
| REQ-17 | Close a worktree chat, then look under Earlier and in ⌘K, before and after its worktree is removed | The conversation is under the main project each time | By hand, in both providers |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher | Both work as before | By hand |

Verify: In a Claude and a Codex chat with worktrees on, change a file, and see that the project folder stays unchanged and the chat names its worktree.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/initiative-desktop-app/tickets/epic-history-and-resume/epic-history-and-resume.md, section Notes
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2065 (03d New Session / Worktree)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2147 (04c Close Worktree Chat)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2458 (04d Close Worktree Chat / Work Inside)
- design — _bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md, section Branch and worktree
- design — _bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md, section Closing a worktree chat
- docs — https://code.claude.com/docs/en/worktrees.md
- docs — https://code.claude.com/docs/en/desktop.md, section Run a session in its own worktree

## Notes

- Source: Mansour, 2026-12-27: see which branch or worktree we are in, and turn the worktree feature on or off.
- Decision: 2026-12-27 — The switch is per chat and off at first, as in the Claude desktop app. Mansour asked for the recommendation and the default of the current desktop app.
- Decision: 2026-12-27 — The branch and the switch are in the row under the message box. The look is Figma frames 03d, 04c and 04d. Approved by Mansour.
- Decision: 2026-12-27 — A new worktree starts from the current branch of the project folder. Stated by Mansour. `claude --worktree` starts from the default branch unless its settings say otherwise, so the builder needs another way.
- Decision: 2026-12-27 — Closing a worktree chat offers to remove its worktree. Stated by Mansour.
- Decision: 2026-12-27 — The offer shows only when no work would be lost. Quitting AgentPier makes no offer, because the chat comes back. Confirmed by Mansour.
- Decision: 2026-12-27 — Past conversations of worktree chats show under their main project. For worktrees this replaces the decision of 2026-12-26 in epic-history-and-resume, that a conversation belongs only to its exact folder. Subfolders stay as they are. Stated by Mansour.
- Decision: 2026-12-27 — After its worktree is removed, a past conversation can be read but not continued (REQ-10). Confirmed by Mansour.
- Assumption: A running chat keeps its folder. The switch counts only for new chats.
- Known from the documentation, not tried: `claude --worktree` creates the worktree in `.claude/worktrees/` with a branch `worktree-<name>`, from the default branch of the remote and not from the current one. With `-p`, which AgentPier uses, it is never cleaned up.
- Checked, not tried: codex-cli 0.180.0 has `--worktree` in its terminal command, but the connection AgentPier uses shows no worktree request. AgentPier may have to create the worktree itself with Git and start both providers there.
- Extra check for the high risk: force-quit AgentPier while an agent changes files in a worktree, and see that the worktree and its files are still there.
