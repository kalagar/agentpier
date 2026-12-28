---
id: 10
type: story
title: "Choose what Codex may do without asking"
invariants: ["INV-2", "INV-3", "INV-4", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: [9]
refined: true
hitl: false
risk: high
---

# Choose what Codex may do without asking

## Description

The Permissions menu also works in Codex chats, with the levels of Codex. Today AgentPier fixes the level: Codex edits project files without asking, and asks for anything beyond.

- **Where:** the same place as in Claude chats, for new and running chats.
- **Start:** a new chat starts with the level that Mansour picked last for that account, or else with the account's own setting.

| Level | Text in the menu |
|---|---|
| Read only | Reads files, asks before any change |
| Ask for approval | Edits project files, asks before anything beyond |
| Approve for me | A reviewer agent answers most requests for you |
| Full access | Runs everything without limits and without asking |

Risk is high because Full access removes the limits around the project folder.

## Requirements

- **REQ-01 — Menu:** WHEN Mansour opens the Permissions menu in a Codex chat, AgentPier shall list the four levels with the names and texts above.
- **REQ-02 — Current level:** The Permissions menu shall mark the level that the chat uses.
- **REQ-03 — Always visible:** The message box of a Codex chat shall show the name of the current level while the menu is closed.
- **REQ-04 — Danger stands out:** The Permissions menu shall show Full access in the warning colour.
- **REQ-05 — Starting level:** WHEN Mansour opens a new chat, AgentPier shall preselect the level picked last for that account, or the level that Codex reports for that account and folder if none was picked.
- **REQ-06 — New chat:** WHEN Mansour sends the first message, AgentPier shall start Codex with the chosen level.
- **REQ-07 — Running chat:** WHEN Mansour picks a level in a running chat, AgentPier shall apply it from the next message on.
- **REQ-08 — Own setting:** IF the account's setting matches none of the four levels, THEN AgentPier shall show it as "Custom".
- **REQ-09 — Refused:** IF Codex reports another level than the chosen one, THEN AgentPier shall show the reported level.
- **REQ-10 — One chat only:** WHEN Mansour picks a level in a running chat, AgentPier shall leave the level of every other open chat unchanged.
- **REQ-11 — No extra question:** WHEN Mansour picks Full access, AgentPier shall apply it without a confirmation.
- **REQ-12 — After a restart:** WHEN Mansour continues a conversation after a restart of AgentPier, AgentPier shall start it with the level that the chat had, Full access included.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: the approval cards of Codex.
- Out: the launcher, the small window that opens from cmux. It stays without the menu.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 to REQ-04 | Open the menu in a new and in a running chat, and pick each level | Four levels with these texts; the box and the mark show the picked one | By hand in the app |
| REQ-05, no pick yet | Open a new chat with an account folder that names a level, and one that names none | The level that Codex reports for each | Scratch app with a test account folder |
| REQ-05, after a pick | Pick a level in a new chat, then open another new chat with that account | The picked level | Self-check |
| REQ-06, Read only | Ask for a file change | A card shows before the change | By hand in a test project |
| REQ-06, Full access | Ask for a file next to the test project | It is written without a card | By hand in a test project |
| REQ-07 | Switch a running chat from Ask for approval to Read only, then ask for a file change | A card shows, in the same conversation | By hand in a test project |
| REQ-08 | Use an account folder with a combination outside the four levels | "Custom" shows, and Codex keeps that setting | Self-check |
| REQ-09 | Let a stub report another level | The reported level shows | Self-check |
| REQ-10 | Change the level in one of two running chats | The other keeps its level | By hand in the app |
| REQ-11 | Pick Full access in a new and in a running chat | It applies with no question | By hand in the app |
| REQ-12 | Leave a chat in Full access, restart AgentPier, and continue it | The box shows Full access | By hand in a test project |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then start a Codex session from the launcher | It works as before, without the menu | By hand |
| INV-3 | Compare the settings files of Codex before and after | Unchanged | By hand |

Verify: Switch a running chat to Read only, and see that the next edit needs a card.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/backlog/story-choose-what-claude-may-do.md
- earlier behaviour — _bmad-output/initiative-desktop-app/tickets/epic-codex-parity/epic-codex-parity.md, E02-REQ-15

## Notes

- Source: Mansour, in chat, 2026-12-27: each provider can have its own permission system, but "I want to be able to select the level of permission".
- Decision: 2026-12-27 — A new chat starts with the account's own setting. Stated by Mansour. Replaced on 2026-12-28, see below.
- Decision: 2026-12-27 — Mansour approved the look of the button and the menu: Google Stitch, project "AgentPier for Mac: full app redesign" (8417505198568377442), screen "Permission Menu (Codex, running chat)" (cbde92d8705047e28c46b56d2e02e16b). The control replaces the line below the message box. It still has to go into Figma; then its frame goes under References.
- Decision: 2026-12-27 — The menu replaces the fixed note of E02-REQ-15, "Codex can edit files in this project without asking". Mansour approved the look that shows this.
- Decision: 2026-12-27 — New Codex chats follow the account's own setting, also when that shows fewer cards than today. Since 2026-12-28 this holds only until a level is picked. For Mansour's account Codex reports "Approve for me", although its settings file names none. Agreed by Mansour, like the next two.
- For the builder: the Stitch screens decide only the permission button and its menu. Everything else on them, such as the tabs, the logo and the other buttons, stays as Figma and the app have it.
- Decision: 2026-12-27 — Full access needs no extra confirmation, and a conversation continued after a restart goes back to the account's own setting. The second part was replaced on 2026-12-28, see below.
- Decision: 2026-12-27 — The launcher stays without the menu for now.
- Decision: 2026-12-28 — Every level comes back after a restart, Full access included. Stated by Mansour; it replaces the decision of 2026-12-27.
- Decision: 2026-12-28 — A new chat starts with the level picked last for the account, also after a restart. Stated by Mansour; it replaces the decision of 2026-12-27.
- Assumption: 2026-12-28 — A pick in a running chat also counts as the last pick for the account.
- Checked: Codex 0.180.0 accepted all four levels at the start of a test conversation and reported each back. No message was sent.
- Known from the protocol of Codex, not tried: a message can carry another level, which then counts for that message and the ones after it.
- For the builder: AgentPier today refuses to start when Codex reports anything but Ask for approval. That check has to follow the chosen level.
- Extra check for the high risk: in a test project, confirm for each level what Codex really asks, not only what the box shows.
