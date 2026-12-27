---
id: 14
type: story
title: "Control MCP servers from a chat"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md", "_bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md"]
after: []
refined: true
hitl: false
risk: medium
---

# Control MCP servers from a chat

## Description

Mansour types `/mcp` in a chat and controls the MCP servers of that chat, as in Claude Code's own terminal. MCP servers give an agent extra tools, such as Figma or Slack.

- **See:** every server with its state, for example connected, failed or sign-in needed.
- **Control:** turn a server on or off, connect it again, and sign in to it.
- **Providers:** Claude and Codex now. Copilot follows with its own epic, so the view must not assume one provider.

Risk is medium because turning a server off changes what the agent can do, and may change a file that AgentPier must leave alone.

## Requirements

- **REQ-01 — Open:** WHEN Mansour sends `/mcp` in a Claude or Codex chat after its first message, AgentPier shall select the MCP tab of that chat in the side panel, or open one.
- **REQ-02 — In the menu:** The command menu shall list `/mcp` in Claude and Codex chats.
- **REQ-03 — State:** AgentPier shall show for each server the state that the provider reports.
- **REQ-04 — Turn off:** WHEN Mansour turns a server off, AgentPier shall make its tools unavailable to the agent of that chat.
- **REQ-05 — Turn on:** WHEN Mansour turns a server on, AgentPier shall make its tools available to the agent of that chat.
- **REQ-06 — Connect again:** WHEN Mansour chooses to reconnect a server, AgentPier shall ask the provider to connect to it again.
- **REQ-07 — Sign in:** WHEN Mansour signs in to a server, AgentPier shall start the sign-in through the provider's CLI.
- **REQ-08 — Failure:** IF an action on a server fails, THEN AgentPier shall show the reason on that server.
- **REQ-09 — No servers:** IF the provider reports no server, THEN AgentPier shall say so.
- **REQ-10 — Not a message:** AgentPier shall not send `/mcp` to the agent as a message.
- **REQ-11 — Remembered:** WHEN Mansour turns a server on or off, AgentPier shall have the provider's CLI save that choice.
- **REQ-12 — No direct write:** AgentPier shall not write the choice into `.claude.json` or `config.toml` itself.
- **REQ-13 — Follows the chat:** WHEN Mansour selects another chat while the MCP tab is open, AgentPier shall show only the side panel tabs of the selected chat (E07-REQ-08).
- **REQ-14 — In progress:** WHILE a change on a server is running, AgentPier shall disable the switch of that server.
- **REQ-15 — Switch goes back:** IF turning a server on or off fails, THEN AgentPier shall return its switch to the earlier position.
- **REQ-16 — No answer:** IF the provider does not answer the request for its servers, THEN AgentPier shall show "Cannot read the MCP servers" with a Try Again button.
- **REQ-17 — Project's own Codex server:** WHILE a Codex server is defined in the project's own `.codex/config.toml`, AgentPier shall show its switch as unavailable with the reason.
- **REQ-18 — New chat:** IF Mansour sends `/mcp` before the first message of a chat, THEN AgentPier shall say in the MCP tab that the list appears after the first message.
- **REQ-19 — On, not started:** WHILE Codex reports a server as on but not started, AgentPier shall show the state "On".
- **REQ-20 — In the "+" menu:** The "+" menu of the side panel shall list MCP as a tab type (E07-REQ-01).
- **REQ-21 — List:** The MCP tab shall list the MCP servers of its chat.
- **REQ-22 — No early start:** WHEN Mansour sends `/mcp` before the first message of a chat, AgentPier shall start no agent process.
- **REQ-23 — Other Codex chats:** WHEN Mansour turns a Codex server on or off, AgentPier shall apply the choice at once to every other open Codex chat of that account that has a running agent process.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the approval cards for MCP tools.
- Out: adding, editing or removing servers.
- Out: how side panel tabs open, close and come back; owner: epic-side-panel.
- Out: MCP in Copilot chats. They come with epic-copilot-accounts, which has no requirement for it yet.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-03, REQ-21 | Send `/mcp` twice in a Claude and in a Codex chat, beside the same account and folder in the CLI | One MCP tab, with the same servers and states as the CLI | By hand in the app |
| REQ-02 | Type `/m` in both chats | `/mcp` is listed once | By hand in the app |
| REQ-04, REQ-05 | Turn a server off and ask for one of its tools, then turn it on and ask again | The tool is missing, then available | By hand, in both providers |
| REQ-06 | Stop a local test server, start it again and reconnect | Failed, then connected | By hand, in both providers |
| REQ-07 | Sign in to a server that needs it | The browser opens, then the server shows as connected | By hand, in both providers |
| REQ-07, REQ-08 | Cancel a sign-in in the browser | The reason shows on that server, and Sign In is offered again | By hand, in both providers |
| REQ-07, INV-2 | Read the code for the sign-in | The CLI starts it and keeps the tokens; AgentPier only opens the address | Code read |
| REQ-08 | Reconnect a server whose command does not exist | The reason shows on that server | Self-check with a stub, and by hand |
| REQ-09 | Open `/mcp` with a test account folder without servers | The tab says that there are none, with the text for Claude or for Codex | By hand in the scratch app, in both providers |
| REQ-10 | Send `/mcp` and look at the conversation | No new message and no new turn | By hand in the app |
| REQ-11 | Turn a server off, restart AgentPier and open a new chat in the same project and account | The server is still off | By hand, in both providers |
| REQ-11, reach | Turn a server off in one project, then open a new chat of the same account in another project | Claude: still on. Codex: off | By hand, in both providers |
| REQ-23 | With two open Codex chats of one account, turn a server off in one, then on again | The other shows Off and cannot use its tools, then can again; its other servers stay connected | By hand in the app |
| REQ-12, INV-2, INV-3 | Read the code for the switch, and compare the account's files before and after | Only the CLI writes, and only the choice for that server changed | Code read, and by hand |
| REQ-13 | Open an MCP tab in a Claude and in a Codex chat, then switch between them | Each shows its own tab and servers | By hand in the app |
| REQ-14, REQ-15 | Let a stub delay a change, then refuse it | The switch is disabled, then back in its earlier position with the reason below the name | Self-check with a stub, and by hand |
| REQ-16 | Let a stub leave the request unanswered | The text and Try Again show | Self-check with a stub |
| REQ-17 | Open `/mcp` in a Codex chat of a trusted test project whose `.codex/config.toml` defines a server | The switch is unavailable, the reason shows, and the file is unchanged | By hand in a test project |
| REQ-20 | Open the "+" menu of the side panel and choose MCP | An MCP tab opens | By hand in the app |
| REQ-06, other servers | Reconnect a failed Codex server while another is connected | The other stays connected | By hand in the app |
| REQ-18, REQ-22 | Send `/mcp` in a new Claude and a new Codex chat, then send a message | First the text and no agent process, then the list | By hand in the app |
| REQ-19 | Turn a Codex server on, then let the agent use one of its tools | "On", then "Connected" | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher | Both work as before | By hand |
| INV-6 | Open `/mcp` in chats of two accounts with different servers | Each shows only its own | By hand in the app |

Verify: In a Claude and a Codex chat, turn one server off with `/mcp`, see that the agent cannot use it, and turn it on again.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Boundaries
- container — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=54-1942 (04b MCP Servers: the list; the switch above it is replaced by side panel tabs)
- design — _bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md, section MCP list
- docs — https://code.claude.com/docs/en/mcp.md

## Notes

- Source: Mansour, 2026-12-27: control MCP as with `/mcp` in Claude, also in Codex, and keep Copilot in mind for later.
- Decision: 2026-12-27 — Turning a server on or off is remembered. The CLI saves it when AgentPier asks; AgentPier never writes the file itself. Stated by Mansour; the rule is in the initiative's Notes.
- Decision: 2026-12-27 — The list is one tab type of the right side panel, opened and closed like the others. This follows the decision in the initiative's Notes and replaces the fixed third tab. So this story waits for "Terminals move into side panel tabs" (7.1). The backlog cannot name a prerequisite in an epic, so this line does.
- Decision: 2026-12-27 — The look is Figma frame 04b. Approved by Mansour.
- Decision: 2026-12-27 — "Control" means see, turn on or off, reconnect and sign in. Adding and removing servers stays in the CLIs. Confirmed by Mansour.
- Decision: 2026-12-27 — In Codex the saved choice counts for the whole account, so for every project. In Claude it counts for the project. Accepted by Mansour.
- Decision: 2026-12-27 — Codex refuses to switch a server that is defined in the project's own `.codex/config.toml`. Its switch shows as unavailable, with the reason. AgentPier does not have that file changed. Stated by Mansour.
- Decision: 2026-12-27 — In a new chat, `/mcp` says that the list appears after the first message. AgentPier starts no connection for it. Stated by Mansour.
- Decision: 2026-12-27 — A Codex server that is on but starts only when first used shows "On". Stated by Mansour.
- Tried 2026-12-27 with Claude Code 2.1.358 and codex-cli 0.180.0, in temporary account folders with a small local test server, without a login or a message to a model:
  - Claude: `mcp_status`, `mcp_toggle` and `mcp_reconnect` work as control requests on the connection AgentPier uses. Status gives the state, the tools and the reason of a failure.
  - Claude: the switch works at once. Claude saves it for that project, and it was still off after a restart.
  - Codex: `mcpServerStatus/list` with the chat's thread id gives the state, the tools and the reason of a failure.
  - Codex: `config/value/write` on `mcp_servers.<name>.enabled`, then `config/mcpServer/reload`, works in the running chat. Codex saves it in the account's `config.toml`, and it was still off after a restart.
  - Codex: after turning on, the state is `notStarted` until the first use of a tool, then `connected`.
  - Codex: another running chat of the same account then reports no state (null) for that server and can still use its tools. After `config/mcpServer/reload` in that chat too, it follows, and its other server stays connected. Tried without a turn running.
  - Codex: there is no request to reconnect one server. `config/mcpServer/reload` tried the failed server again.
  - Codex: for a server in the project's `.codex/config.toml`, the write fails with "invalid transport" and the server stays on.
- Decision: 2026-12-27 — Other open Codex chats of the account follow a switch at once. Stated by Mansour.
- Not tried: a real sign-in. Claude accepts the request `mcp_authenticate`, but the test server had no sign-in. By its protocol, Codex answers `mcpServer/oauth/login` with an address to open and reports the end with `mcpServer/oauthLogin/completed`.
- Not tried: switching servers that come from plugins, from claude.ai or from a project's `.mcp.json`.
- For the builder: start with these two untried points, because REQ-04, REQ-05 and REQ-07 depend on them.
