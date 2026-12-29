---
id: 24
type: story
title: "Switch branch and worktree from a chat"
invariants: ["INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md", "composer/Sources/AgentPier/DesignSystem/Theme.swift"]
after: []
refined: true
hitl: false
risk: high
---

# Switch branch and worktree from a chat

## Description

In both themes, Mansour sees which worktree a chat works in, next to the branch that already shows, and can switch to another branch or worktree. A worktree is a second working folder of the same repository.

- **See:** the worktree's name and its branch.
- **Branch:** switch to another local branch, on the new chat screen and in a chat. A chat with messages can switch only once its changes are merged and pushed.
- **Worktree:** pick an existing worktree before the first message. Later, the chat can move only once its changes are merged and pushed.
- **Later:** creating and removing worktrees is the story "See the branch and turn worktrees on or off".

Risk is high because a chat that changes branch or folder could leave unfinished work behind, or go on working in the wrong place.

## Requirements

- **REQ-01 — Worktree name:** WHILE a chat's folder is a linked worktree, AgentPier shall show the name of that worktree with its branch.
- **REQ-02 — Branch list:** WHEN Mansour opens the branch switcher, AgentPier shall list the local branches of the repository.
- **REQ-03 — Switch branch:** WHEN Mansour picks a branch, AgentPier shall check out that branch in the chat's folder.
- **REQ-04 — Warn first:** IF an agent is working in the folder or the folder has uncommitted files, THEN AgentPier shall say which before a branch switch that is otherwise allowed.
- **REQ-05 — Only on yes:** IF Mansour cancels the warning, THEN AgentPier shall leave the folder unchanged.
- **REQ-06 — Git refuses:** IF Git refuses the switch, THEN AgentPier shall show Git's reason.
- **REQ-07 — Up to date:** WHEN AgentPier switches a branch, AgentPier shall show the new branch in every chat of that folder.
- **REQ-08 — Worktree list:** WHEN Mansour opens the worktree switcher, AgentPier shall list the worktrees of the repository, the project folder included.
- **REQ-09 — Pick worktree:** WHEN Mansour picks a worktree before the first message, AgentPier shall run that chat in that worktree.
- **REQ-10 — Move when done:** WHEN Mansour picks another worktree in a chat whose changes are merged and pushed, AgentPier shall continue that chat in the picked worktree.
- **REQ-15 — Not done yet:** IF the folder of a chat with messages has uncommitted files or commits missing from the main branch on the remote, THEN AgentPier shall neither move the chat nor switch its branch.
- **REQ-16 — Why not:** IF AgentPier refuses to move a chat or switch its branch, THEN AgentPier shall say what is not yet merged or pushed.
- **REQ-17 — Not while working:** WHILE the agent of a chat with messages is working, AgentPier shall neither move that chat nor switch its branch.
- **REQ-11 — After a restart:** WHEN AgentPier opens again, AgentPier shall restore a worktree chat in its worktree.
- **REQ-12 — Worktree gone:** IF the worktree of a chat no longer exists, THEN AgentPier shall say so without continuing in the project folder.
- **REQ-13 — Past conversations:** AgentPier shall list the past conversations of a project's worktrees, removed ones included, under that project.
- **REQ-14 — No repository:** IF the folder is not in a Git repository, THEN AgentPier shall show neither switcher.

- **REQ-18 — Changed elsewhere:** WHEN the branch of a chat's folder changes, AgentPier shall show the new branch.
- **REQ-19 — No branch:** IF no branch is checked out, THEN AgentPier shall show the short commit id.
- **REQ-20 — Continue in place:** WHEN Mansour continues a past conversation, AgentPier shall run it in the folder it last worked in.
- **REQ-21 — Whole chat follows:** WHILE a chat is in a worktree, AgentPier shall use that folder for the chat's side panel, suggestions and branch display.

## Invariants & Boundaries

- Binding invariants: `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: chats that run in the project folder.
- Out: creating or removing worktrees; owner: "See the branch and turn worktrees on or off".
- Out: creating, merging or deleting branches, and remote branches.
- Out: picking a worktree for a Copilot chat; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open a chat in a worktree, in each theme | The worktree's name and branch show | By hand in the app |
| REQ-02, REQ-03, REQ-07 | With two chats on one clean folder, switch branch in one | Only local branches are listed; both chats show the new one | By hand in a test project |
| REQ-04, REQ-05 | On the new chat screen, switch with an uncommitted file, then while another chat's agent works in the folder; cancel both | The warning names what it found; the branch and files are unchanged | By hand in a test project |
| REQ-06 | Pick a branch that another worktree has checked out | Git's reason shows; nothing changes | By hand in a test project |
| REQ-08, REQ-09 | Pick a worktree in a new chat, ask for a new file | The file is in that worktree | By hand, in Claude and Codex |
| REQ-10 | Merge and push a chat's work, pick another worktree, ask for a new file | Same conversation; the file is in the picked worktree | By hand, in Claude and Codex |
| REQ-15, REQ-16 | In a chat with messages, try to move and to switch branch with an uncommitted file, an unpushed commit, and a pushed but unmerged commit | Neither happens, and the chat says why | By hand in a test project with a remote |
| REQ-17 | Try to move and to switch branch while the chat's agent works | Neither happens | By hand in the app |
| REQ-11 | Quit and reopen, then continue that chat | It works in the same worktree | By hand, in Claude and Codex |
| REQ-12 | Delete the chat's worktree, then open the chat | A notice shows, and no message is sent | By hand in a test project |
| REQ-13 | Close the worktree chat, look under Earlier and in ⌘K, before and after its worktree is removed | The conversation is under the main project | By hand, in Claude and Codex |
| REQ-14 | Open a chat in a folder without Git | No branch and no switcher | By hand in the app |
| REQ-18 | Run `git switch -c test` in the side panel's terminal | The chat shows `test` | By hand in a test project |
| REQ-19 | Run `git switch --detach` | The short commit id shows | By hand in a test project |
| REQ-20 | Move a chat, close it, continue it from Earlier and ask for a new file | The file is in the folder it moved to | By hand, in Claude and Codex |
| REQ-21 | In a worktree chat, run `pwd` in the side terminal and open Changes, also after a move | Both show that worktree | By hand in a test project |
| REQ-15 | Try to move in a repository without a remote | The chat stays and says why | By hand in a test project |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher | Both work as before | By hand |

Verify: In a test repository with a second worktree, start a chat in that worktree, see its name, switch its branch, and confirm with `git worktree list` that only that worktree changed.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/backlog/story-see-the-branch-and-use-worktrees.md
- design — _bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md, section Branch and worktree

## Notes

- Source: Mansour, 2026-12-29: in both themes, see the worktree name as well as the branch, and switch to other branches and worktrees.
- Decision: 2026-12-29 — A chat moves to another worktree only after all its changes are merged and pushed. Stated by Mansour. It replaces the same day's answer that a worktree is picked only before the first message.
- Decision: 2026-12-29 — A branch switch warns about a working agent or uncommitted files, and goes ahead on confirmation if Git allows it. Stated by Mansour.
- Decision: 2026-12-29 — In a chat with messages, switching branch follows the same merged-and-pushed rule as moving worktrees. Stated by Mansour. The warning alone applies where there are no messages yet.
- Decision: 2026-12-29 — Only local branches are offered. Stated by Mansour.
- Decision: 2026-12-29 — This is built before creating and removing worktrees. Stated by Mansour. It replaces "no branch switching" for the status bar story of the Terminal theme.
- Decision: 2026-12-29 — Approved by Mansour: The rule holds for every chat with messages, in the project folder too. A new chat with no messages has no changes of its own, so it only gets the warning.
- Decision: 2026-12-29 — Approved by Mansour: "Merged and pushed" means no uncommitted or untracked files, and every commit is in the main branch on the remote, as last fetched.
- Decision: 2026-12-29 — Approved by Mansour: AgentPier only checks this. Mansour or the agent does the merging and pushing.
- Unknown: whether Claude and Codex can each continue a conversation in another folder. Check this first. If either cannot, stop and ask Mansour before building REQ-10.
- Extra check for the high risk: after a move, quit and reopen AgentPier, and see that the chat works in the picked worktree and the old one is unchanged.
- Decision: 2026-12-29 — Approved by Mansour: A worktree's name is its folder name. Where that equals the project folder's name, as in Codex worktrees, the parent folder's name is added.
- Decision: 2026-12-29 — Approved by Mansour: The cmux launcher gets no switchers.
- Open question: How do the two switchers look in each theme? There is no design for them. Without one from Sally, the builder chooses layout and states.
- Decision: 2026-12-29 — The main branch on the remote is the default branch of `origin`. Without a remote, or where the default is unknown, the chat stays and says why.
- Decision: 2026-12-29 — A new Copilot chat shows no worktree switcher and runs in the project folder.
- "The switch is gone" in the design's Running chat line means the on/off switch for new worktrees, not these switchers.
