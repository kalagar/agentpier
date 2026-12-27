Use only the Stitch MCP tools. Work in the existing Stitch project 8417505198568377442 ("AgentPier for Mac: full app redesign"). Do not change or delete existing screens. Do not edit local files or run other tools.

First look at the project's existing screens and design system (for example "Permission Menu (Codex, running chat)", id cbde92d8705047e28c46b56d2e02e16b) and match them. Then make sure the project has these three new desktop screens. An earlier run already created screen 1, the MCP side panel, and may have created screen 2: call list_screens first, reuse what is there, and generate only what is missing, each at most once. The three screens are, 1280 x 1024, dark native macOS app, calm and compact, no marketing style, no gradients on panels.

Colours: window #15171C, sidebar #111318, raised surface #1D2027, popover #232730, selected #2D323D, borders #2A2E37 and #3A404C, text #ECEEF2, secondary #A4AAB6, muted #7F8694, success #A6DA95, warning #E5C890, error #ED8796, Claude accent #E88952, Codex accent #10B981. Font Inter, JetBrains Mono for branch names. 14 px text, 12-13 px secondary, radius 8 for controls and 14 for the message box.

Shared frame: left sidebar 248 px (Search, Projects: acme-api selected, billing-service, web-dashboard, Settings at the bottom), tab bar 40 px, chat, message box with chips for account, model and effort, a send button, and below it one quiet row with the permission control at the left.

Screen 1, "MCP Servers (side panel, Claude)": running chat "Review order tests". A 340 px right side panel. Segmented control at the top right: Side questions | MCP (selected) | Terminal. Panel title "MCP servers". Rows with a small state dot, name, state in words, an on/off switch, and at most one small button:
- figma, "Connected · 14 tools", on
- linear, "Sign-in needed", on, button "Sign In"
- local-db, "Failed: command not found: db-mcp" in the error colour, on, button "Reconnect"
- slack, "Off", off
Below: "Saved by Claude for this project." Below the message box at the right: branch icon and "main".

Screen 2, "New Chat (worktree on, Claude)": centered heading "What are we building today?" and the message box "Describe a task…". Row below it: left "Ask for approval" with a chevron; right branch icon, "main", then the label "Worktree" with a switch turned on. Below at the right, muted: "Works in its own copy, from main."

Screen 3, "Close Worktree Chat (Codex)": running Codex chat with the row below the message box showing "Worktree bright-fox" and the branch "worktree-bright-fox" at the right. Over it a compact dialog on a scrim: title 'Remove the worktree "bright-fox"?', text "It has no unsaved work. The chat stays under Earlier, but you can only read it once the worktree is removed." Buttons: Cancel, Remove Worktree, Keep Worktree (primary).

Use exactly these texts. Generation can take minutes; if a call times out, look for the new screen in the project before you try again. At the end return for each screen its name, screen id, screenshot URL and HTML download URL. If a call is refused or fails, report the exact error and do not simulate a result.
