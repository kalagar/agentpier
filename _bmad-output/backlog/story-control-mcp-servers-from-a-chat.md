---
id: 14
type: story
title: "Control MCP servers from a chat"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md", "_bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md"]
after: []
refined: false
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

- **REQ-01 — Open:** WHEN Mansour sends `/mcp` in a Claude or Codex chat, AgentPier shall show the MCP servers of that chat.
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

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the approval cards for MCP tools.
- Out: adding, editing or removing servers.
- Out: MCP in Copilot chats; owner: epic-copilot-accounts.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-03 | Send `/mcp` in a Claude and in a Codex chat, beside the same account and folder in the CLI | The same servers with the same states | By hand in the app |
| REQ-02 | Type `/m` in both chats | `/mcp` is listed once | By hand in the app |
| REQ-04, REQ-05 | Turn a server off and ask for one of its tools, then turn it on and ask again | The tool is missing, then available | By hand, in both providers |
| REQ-06 | Stop a local test server, start it again and reconnect | Failed, then connected | By hand, in both providers |
| REQ-07 | Sign in to a server that needs it | The browser opens, then the server shows as connected | By hand, in both providers |
| REQ-08 | Reconnect a server whose command does not exist | The reason shows on that server | Self-check with a stub, and by hand |
| REQ-09 | Open `/mcp` with a test account folder without servers | The view says that there are none | By hand in the scratch app |
| REQ-10 | Send `/mcp` and look at the conversation | No new message and no new turn | By hand in the app |
| REQ-11 | Turn a server off, restart AgentPier and open a new chat in the same project and account | The server is still off | By hand, in both providers |
| REQ-12, INV-2, INV-3 | Read the code for the switch, and compare the account's files before and after | Only the CLI writes, and only the choice for that server changed | Code read, and by hand |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher | Both work as before | By hand |
| INV-6 | Open `/mcp` in chats of two accounts with different servers | Each shows only its own | By hand in the app |

Verify: In a Claude and a Codex chat, turn one server off with `/mcp`, see that the agent cannot use it, and turn it on again.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/epic-copilot-accounts.md, section Notes
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=54-1942 (04b MCP Servers)
- design — _bmad-output/backlog/ux-quick-mcp-and-worktrees/EXPERIENCE.md, section MCP list
- docs — https://code.claude.com/docs/en/mcp.md

## Notes

- Source: Mansour, 2026-12-27: control MCP as with `/mcp` in Claude, also in Codex, and keep Copilot in mind for later.
- Decision: 2026-12-27 — Turning a server on or off is remembered. The CLI saves it when AgentPier asks; AgentPier never writes the file itself. Stated by Mansour; the rule is in the initiative's Notes.
- Open question: How far does the saved choice reach? Claude Code saves it per project. `config.toml` of Codex may apply it to the whole account; the trial shows it.
- Decision: 2026-12-27 — The list is a third tab, "MCP", in the right side panel. Stated by Mansour.
- Decision: 2026-12-27 — The look is Figma frame 04b. Approved by Mansour.
- Assumption: "Control" means see, turn on or off, reconnect and sign in. Adding and removing servers stays in the CLIs.
- Checked, not tried: Claude Code 2.1.358 contains the names `mcp_status` and `mcp_toggle`. Whether AgentPier's connection accepts them as requests is open.
- Checked, not tried: codex-cli 0.180.0 has the requests `mcpServerStatus/list`, `mcpServer/oauth/login` and `config/mcpServer/reload`. It has no request of its own to turn a server on or off. Its general request `config/value/write` lets Codex change its own settings file, which may do it.
- For the builder: start with a trial of these requests in both providers, because REQ-04 to REQ-07 depend on them.
