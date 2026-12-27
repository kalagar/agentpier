---
title: "MCP list and worktree switch"
template: ux-quick
label: "Quick UX Spec"
version: 1.0.0
category: ux-product
companions: [EXPERIENCE.md]
sources: ["_bmad-output/backlog/story-control-mcp-servers-from-a-chat.md", "_bmad-output/backlog/story-see-the-branch-and-use-worktrees.md", "composer/Sources/AgentPier/DesignSystem/Theme.swift", "https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=45-1749", "https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724"]
status: final
created: "2026-12-27"
updated: "2026-12-27"
---

# MCP list and worktree switch

## Table of Contents

- [Goal and surfaces](#goal-and-surfaces): tickets and screens
- [Key flow](#key-flow): both features in use
- [States and microcopy](#states-and-microcopy): where the exact texts are
- [Visual direction and mockups](#visual-direction-and-mockups): the approved screens
- [Open questions](#open-questions): how they were settled

## Goal and surfaces

Two additions to the Mac app, for the tickets [Control MCP servers from a chat](../story-control-mcp-servers-from-a-chat.md) and [See the branch and turn worktrees on or off](../story-see-the-branch-and-use-worktrees.md). The behaviour is in [EXPERIENCE.md](EXPERIENCE.md), which wins over the sketch and the drafts. Figma wins on the look.

- **MCP list:** a tab of the type MCP in the right side panel, beside the other tabs of the chat. Decided by Mansour, 2026-12-27; it replaces the fixed third tab.
- **Branch and worktree:** the right end of the row under the message box.
- **Closing a worktree chat:** a dialog.

## Key flow

1. Mansour opens a new chat, sees `main`, and turns Worktree on.
2. Mansour sends the task. The row now names the worktree and its branch.
3. The agent cannot reach Linear. Mansour sends `/mcp`, and the side panel opens on MCP.
4. Mansour clicks Sign In on "linear". The browser opens, and the row then says Connected.
5. Mansour closes the chat. AgentPier offers to remove the worktree if no work would be lost.

If the worktree cannot be created, the reason shows and the typed text stays in the message box.

## States and microcopy

All states and exact texts are in [EXPERIENCE.md](EXPERIENCE.md#states-and-texts).

## Visual direction and mockups

Mansour approved these Figma frames on 2026-12-27. Figma is the source of truth.

| Frame | Shows |
|---|---|
| [04b MCP Servers](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=54-1942) | The MCP tab in the side panel |
| [03d New Session / Worktree](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2065) | A new chat with the worktree on |
| [04c Close Worktree Chat](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2147) | Closing with nothing to lose |
| [04d Close Worktree Chat / Work Inside](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2458) | Closing with unsaved work |

Colours come from `Theme`. Earlier steps, for reference only: the [clickable sketch](mockups/mcp-and-worktrees.html), and the Google Stitch drafts of the [MCP list](imports/stitch-mcp-servers.png), [new chat](imports/stitch-new-chat.png) and [closing](imports/stitch-close-worktree.png).

## Open questions

- Settled 2026-12-27: in Codex the saved on/off choice counts for the whole account. Accepted by Mansour.
- The other questions about the MCP list were settled the same day, in the Notes of [its ticket](../story-control-mcp-servers-from-a-chat.md).

Smaller assumptions are in [EXPERIENCE.md](EXPERIENCE.md#assumptions).
