---
id: 9
type: story
title: "Choose what Claude may do without asking"
invariants: ["INV-2", "INV-3", "INV-4", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: high
---

# Choose what Claude may do without asking

## Description

The message box gets a Permissions menu with the modes of Claude Code. It sets how much Claude may do before it asks. Today AgentPier has no such choice: each chat uses the mode from the account's own settings.

- **Where:** in a new chat, and in a chat that is already running.
- **Start:** a new chat starts in the mode that Mansour picked last for that account, or else in the mode from the account's own settings. Mansour can pick another one, Bypass permissions included.
- **Codex** gets its own levels in the next story, "Choose what Codex may do without asking".

| Mode | Text in the menu |
|---|---|
| Manual | Asks before edits and most commands |
| Accept edits | Edits and deletes project files without asking |
| Plan | Explores and presents a plan before editing |
| Auto | Runs what it judges lower-risk, blocks the rest, rarely asks |
| Bypass permissions | Runs even dangerous commands without asking |

Risk is high because a wrong mode lets Claude run commands that Mansour did not allow.

## Requirements

- **REQ-01 — Menu:** WHEN Mansour opens the Permissions menu in a Claude chat, AgentPier shall list the five modes with the names and texts above.
- **REQ-02 — Current mode:** The Permissions menu shall mark the mode that the chat uses.
- **REQ-03 — Always visible:** The message box of a Claude chat shall show the name of the current mode while the menu is closed.
- **REQ-04 — Danger stands out:** The Permissions menu shall show Bypass permissions in the warning colour.
- **REQ-05 — New chat:** WHEN Mansour sends the first message, AgentPier shall start Claude in the chosen mode.
- **REQ-06 — Running chat:** WHEN Mansour picks a mode in a running chat, AgentPier shall switch that conversation to it without a restart.
- **REQ-07 — Starting mode:** WHEN Mansour opens a new chat, AgentPier shall preselect the mode picked last for that account, or the mode from its settings if none was picked.
- **REQ-08 — Claude changes it:** WHEN Claude Code reports another mode, AgentPier shall show the reported mode.
- **REQ-09 — Refused:** IF Claude Code refuses a mode, THEN AgentPier shall keep showing the mode that is in force.
- **REQ-10 — Reason:** IF Claude Code refuses a mode, THEN AgentPier shall show the reason in the chat.
- **REQ-11 — One chat only:** WHEN Mansour picks a mode in a running chat, AgentPier shall leave the mode of every other open chat unchanged.
- **REQ-12 — No extra question:** WHEN Mansour picks Bypass permissions, AgentPier shall apply it without a confirmation.
- **REQ-13 — After a restart:** WHEN Mansour continues a conversation after a restart of AgentPier, AgentPier shall start it in the mode that the chat had, Bypass permissions included.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the permission cards, Tab taking a suggested reply, and what Shift+Tab does.
- Out: the launcher, the small window that opens from cmux. It stays without the menu.
- Out: Codex; owner: story-choose-what-codex-may-do.
- Out: Copilot; owner: epic-copilot-accounts, E06-REQ-20.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01, REQ-04 | Open the menu in a new chat and in a running chat | Five modes with these texts; Bypass permissions in the warning colour | By hand in the app |
| REQ-02, REQ-03 | Pick each mode, then close and open the menu | The box and the mark show the picked mode | By hand in the app |
| REQ-05 | Start a chat in Plan and ask for a file change | Claude presents a plan; the file is unchanged | By hand in a test project |
| REQ-06 | In a Manual chat, switch to Accept edits and ask for a file change | The file changes without a card, in the same conversation | By hand in a test project |
| REQ-05, Bypass permissions | Start a chat in Bypass permissions and ask for a command that needs a card in Manual | It runs without a card | By hand in a test project |
| REQ-06, Bypass permissions | Switch a chat that started in Manual to Bypass permissions | It switches, in the same conversation | By hand in a test project |
| REQ-07, no pick yet | Open a new chat with an account whose settings name Plan, then with one that names nothing | Plan, then Manual | Scratch app with a test account folder |
| REQ-07, after a pick | Pick a mode in a new chat, then open another new chat with that account | The picked mode | Self-check |
| REQ-08 | Accept a plan | The box shows the mode that Claude Code reports | By hand in a test project |
| REQ-09, REQ-10 | Let a stub refuse a mode | The earlier mode stays shown, with the reason | Scratch app with a stub |
| REQ-11 | Change the mode in one of two running chats | The other keeps its mode | By hand in the app |
| REQ-12 | Pick Bypass permissions in a new and in a running chat | It applies at once, with no question | By hand in the app |
| REQ-13 | Leave a chat in Bypass permissions, restart AgentPier, and continue it | The box shows Bypass permissions, and a command that needs a card in Manual runs without one | By hand in a test project |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then start a session from the launcher | It works as before, without the menu | By hand |
| INV-3 | Compare the agents' settings files before and after | Unchanged | By hand |

Verify: Switch a running chat from Manual to Accept edits, and see that the next edit needs no card.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- earlier behaviour — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-suggested-replies.md, section Invariants & Boundaries

## Notes

- Source: Mansour, in chat, 2026-12-27, with a screenshot of the Mode menu: "we need this menu in composer as well".
- Decision: 2026-12-27 — Each provider has its own permission levels, and Mansour can select the level for each of them. Stated by Mansour, like the next four.
- Decision: 2026-12-27 — A new chat starts with the account's own setting, not with the last pick. Replaced on 2026-12-28, see below.
- Decision: 2026-12-27 — Bypass permissions can be selected in AgentPier.
- Decision: 2026-12-27 — No Shift+Tab for this menu.
- Decision: 2026-12-27 — The design comes from Google Stitch and then goes into Figma.
- Decision: 2026-12-27 — Mansour approved the look of the button and the menu on the Codex screen in Google Stitch, named in the Codex story. Claude chats use the same look. The Claude screen is "Permission Menu (Claude, new chat)" (dcfcfcac450d40f1a2dfc13cc5e2f9bb) in the same project. Both still have to go into Figma; then their frames go under References.
- For the builder: the Stitch screens decide only the permission button and its menu. Everything else on them, such as the tabs, the logo and the other buttons, stays as Figma and the app have it.
- Decision: 2026-12-27 — Bypass permissions needs no extra confirmation. Agreed by Mansour, like the next two.
- Decision: 2026-12-27 — A conversation that is continued after a restart goes back to the account's own setting. Replaced on 2026-12-28, see below.
- Decision: 2026-12-27 — The launcher stays without the menu for now.
- Decision: 2026-12-28 — Every mode comes back after a restart, Bypass permissions included. Stated by Mansour; it replaces the decision of 2026-12-27.
- Decision: 2026-12-28 — A new chat starts with the mode picked last for the account, also after a restart. Stated by Mansour; it replaces the decision of 2026-12-27.
- Assumption: 2026-12-28 — A pick in a running chat also counts as the last pick for the account.
- Checked: Claude Code 2.1.358 switched a running session to Manual, Accept edits, Plan and Auto on request, and reported its mode at the start. No message was sent.
- Checked: it refused Bypass permissions in a session started without a flag that allows it, and accepted it in a session started with `--allow-dangerously-skip-permissions`.
- For the builder: that flag has to be set at the start of every Claude chat, or a running chat cannot switch to Bypass permissions. It does not turn the mode on.
- For the builder: Claude Code calls Manual `default` in its replies. The model list says for each model if it supports Auto.
- Extra check for the high risk: in a test project, confirm for each mode what Claude Code really asks, not only what the box shows.
