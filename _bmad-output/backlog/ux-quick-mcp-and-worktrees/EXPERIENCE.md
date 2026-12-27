---
title: "MCP list and worktree switch: behaviour"
status: final
updated: "2026-12-27"
---

# MCP list and worktree switch: behaviour

The look is in Figma: [MCP list](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=54-1942), [new chat](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2065), [closing, nothing to lose](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2147), [closing, unsaved work](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=55-2458).

## MCP list

- `/mcp` selects the chat's MCP tab in the side panel, or opens one. The "+" menu of the side panel opens one too. Each chat has its own side panel tabs.
- Each row has a state dot, the server's name, its state in words, a switch, and at most one action: Sign In or Reconnect.
- The state is always in words, never only in the colour of the dot.
- WHILE a change is running, the row shall show its progress and disable its switch.
- IF a change fails, THEN the switch shall return to its earlier position with the reason below the name.
- The switch uses the account's colour.
- Servers keep the order in which the provider reports them.

## Branch and worktree

- **Start:** a new worktree starts from the branch that the project folder is on. Uncommitted changes in the project folder do not come along.
- **New chat:** the row shows the branch and the Worktree switch, off at first.
- **Running chat:** the switch is gone. The row shows the branch, or the worktree and its branch.
- **Little room:** the worktree's name stays and the branch is shortened in the middle. Hovering shows the full name.
- **No Git:** neither the branch nor the switch shows.

## Closing a worktree chat

- **Nothing to lose:** Keep Worktree is the default button, so Return never removes anything.
- **Unsaved work:** the dialog says what is there and that the worktree stays.
- Cancel, or Esc, keeps the chat open.

## States and texts

| Place | State | Text |
|---|---|---|
| MCP | Loading | Reading MCP servers… |
| MCP | Connected | Connected · 14 tools |
| MCP | Sign-in needed | Sign-in needed, button "Sign In" |
| MCP | Signing in | Finish signing in in your browser… |
| MCP | Connecting | Connecting… |
| MCP | Failed | Failed: {reason}, button "Reconnect" |
| MCP | Off | Off |
| MCP | On, starts when first used (Codex) | On |
| MCP | Server from the project's Codex file | Its state, the switch unavailable, and below the name: Set in this project's .codex/config.toml. Change it there. |
| MCP | New chat, before the first message | The MCP servers appear after your first message. |
| MCP | No servers | No MCP servers. Claude has none for this project. Add them with `claude mcp add`. |
| MCP | No answer | Cannot read the MCP servers. Claude did not answer. Button "Try Again" |
| MCP | Below the list, Claude | Saved by Claude for this project. |
| MCP | Below the list, Codex | Saved by Codex for this account, in all projects. |
| New chat | Worktree on | Works in its own copy, from {branch}. |
| New chat | Not created | Could not create the worktree: {reason} |
| Chat | No branch checked out | The short commit id |
| Chat | Worktree gone | This chat's worktree no longer exists. You can read the chat, but not continue it. |
| Close | Nothing to lose | Remove the worktree "{name}"? It has no unsaved work. The chat stays under Earlier, but you can only read it once the worktree is removed. Buttons: Cancel, Remove Worktree, Keep Worktree |
| Close | Unsaved work | The worktree "{name}" stays. It has 2 uncommitted files and 1 commit of its own. You can continue this chat from Earlier. Buttons: Cancel, Close Chat |

In Codex chats the texts say "Codex" and `codex mcp add`.

## Decisions

- **MCP list, texts:** Mansour approved the line below the Codex list, the text of the unavailable switch and the text in a new chat on 2026-12-27.

## Assumptions

Not drawn in Figma and not confirmed by Mansour one by one:

- **MCP list, running change:** the row shows progress and its switch is disabled.
- **MCP list, failed change:** the switch goes back and the reason shows below the name.
- **MCP list, order:** servers keep the provider's order.
- **Branch and worktree, little room:** the branch is shortened in the middle, and hovering shows the full name.
