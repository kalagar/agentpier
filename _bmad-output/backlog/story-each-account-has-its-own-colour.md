---
id: 11
type: story
title: "Each account has its own colour"
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md"]
after: []
refined: true
hitl: true
risk: low
---

# Each account has its own colour

## Description

Mansour tells accounts apart by colour and a clear name instead of "5X" and "10X". Today both Claude accounts have the same orange logo, and only those names differ.

- **Names:** "Claude 5X" becomes "Claude Personal", and "Claude 10X" becomes "Claude Work".
- **Icon:** each account keeps the logo of its provider, drawn in the colour of the account.
- **Where:** the account's colour replaces the provider's colour everywhere in the app: account menu, tabs, glow, message box, effort and send.
- **Settings:** each account has a button with its colour and the colour's name. It opens a menu of seven colours.
- **By hand:** Mansour compares the result with the approved design.

## Requirements

- **REQ-01 — Names:** AgentPier shall name its two built-in Claude accounts "Claude Personal" and "Claude Work".
- **REQ-02 — Installer names:** The installer shall suggest "Claude Personal" and "Claude Work" for new Claude accounts.
- **REQ-03 — Different from the start:** WHILE Mansour has not chosen any colour, AgentPier shall show each account in a different colour.
- **REQ-04 — Logo:** AgentPier shall show each account with the logo of its provider in the colour of the account.
- **REQ-05 — Everywhere:** AgentPier shall use the account's colour in every place that shows the provider's colour today.
- **REQ-06 — Choose:** Settings shall offer a fixed set of colours for each listed account.
- **REQ-13 — The set:** The set shall be Orange #E88952, Yellow #E0B83F, Green #10B981, Blue #38BDF8, Purple #9B7BFF, Pink #F07AB8 and Silver #C3C9D4.
- **REQ-14 — Starting colours:** WHILE Mansour has not chosen any colour, AgentPier shall show Claude Personal in Orange, Claude Work in Blue, Codex in Green, Codex Work in Yellow and the Copilot preview in Purple.
- **REQ-15 — Same colour allowed:** WHEN Mansour chooses a colour that another account has, AgentPier shall apply it without changing the other account.
- **REQ-07 — At once:** WHEN Mansour chooses a colour, AgentPier shall show it in all open windows without a restart.
- **REQ-08 — Kept:** WHEN AgentPier opens again, AgentPier shall show each account in its chosen colour.
- **REQ-09 — Readable:** Each colour of the set shall have a contrast of at least 4.5 to 1 with the send arrow drawn on it.
- **REQ-10 — Readable effort:** The effort text in each colour of the set shall have a contrast of at least 4.5 to 1 with its background.
- **REQ-11 — Not colour alone:** Settings shall give each colour of the set a name that VoiceOver reads.
- **REQ-12 — Unknown colour:** IF a saved colour is not in the set, THEN AgentPier shall show the account in its starting colour.

## Invariants & Boundaries

- Binding invariants: `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: names that a user gave accounts in the installer, account ids, config folders, sign-ins and shortcuts.
- Must not change: the colours of tab states, warnings and errors, and the neutral look of terminal tabs.
- Must not change: the colours of the cmux toolbar.
- Out: renaming accounts, own symbols and free colours in Settings.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open the account menu without an accounts file | "Claude Personal" and "Claude Work"; no "5X" or "10X" | By hand in the app |
| REQ-01, own names | Start with an accounts file that names an account "Claude 5X" | The name from the file | Self-check |
| REQ-02 | Run `./install.sh --yes --home "$(mktemp -d)"`, then read the new accounts file | The new names | By hand |
| REQ-03 | Ask for the colour of every account in fresh preferences, with two Claude and two Codex accounts and the Copilot preview | Five different colours | Self-check |
| REQ-04 | Look at both Claude accounts in the menu and in Settings | The Claude logo twice, in two colours | By hand in the app |
| REQ-05 | Open a tab for each Claude account and switch between them | Tab dot, tint, underline, logo, glow, box border, effort and send take the colour of the account in front | By hand in the app |
| REQ-05, lists | Look at past conversations, the ⌘K search and an approval card of each account | The account's colour | By hand in the app |
| REQ-06, REQ-07 | Choose another colour in Settings while a tab of that account is open | The open tab and the menu change at once; other accounts keep theirs | By hand in the app |
| REQ-06, design | Open the colour menu of "Claude Work" beside the approved design | Button, menu, order of the colours and checkmark match | Mansour compares by eye |
| REQ-13, REQ-14 | Read the set, and the colour of each account in fresh preferences | The names and values of the requirements | Self-check |
| REQ-15 | Give "Claude Work" the colour of "Claude Personal" | Both have that colour; no warning appears | By hand in the app |
| REQ-06, keyboard | Choose a colour without the mouse | It works | By hand in the app |
| REQ-08 | Quit and open AgentPier | The chosen colour is still there | By hand in the app |
| REQ-09, REQ-10 | Calculate the contrast for each colour of the set | At least 4.5 to 1 | Self-check |
| REQ-11 | Move through the colours with VoiceOver | It reads the account, the name of the colour, and which one is chosen | By hand in the app |
| REQ-12 | Start with a saved colour that is not in the set | The starting colour | Self-check |
| INV-3 | Compare the agents' settings files before and after choosing a colour | Unchanged | By hand |
| INV-5 | Open the launcher and choose each account | It opens, with the new names and colours | By hand in the scratch app |
| INV-6 | Ask for `$CLAUDE_CONFIG_DIR` in a tab of "Claude Work" after changing its colour | Still the folder of the work account | By hand in the app |

Self-check means `cd composer && swift run AgentPier --self-check`, with these cases added.

Verify: Give "Claude Work" another colour in Settings, see its open tab change, restart AgentPier, and see the same colour.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- replaces in part — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements (E01-REQ-35, E01-REQ-37, E01-REQ-38)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=41-1724 (08d Accounts Settings / Colour Choice)
- draft of the design — https://stitch.withgoogle.com/projects/8417505198568377442, screen "AgentPier — Accounts Settings with Colour Choice" (id 40f76bcc1c344c2d93c0fa0a2e8200ba)
- related — _bmad-output/backlog/story-add-an-account-in-settings.md
- related — _bmad-output/backlog/story-light-look.md

## Notes

- Source: Mansour, in chat, 2026-12-27: icons and different colours instead of "5x" and "10x", with a colour for every account that can be changed in Settings.
- Decision: 2026-12-27 — The names are "Claude Personal" and "Claude Work".
- Decision: 2026-12-27 — The icon is the provider's logo in the account's colour, not a separate symbol.
- Decision: 2026-12-27 — The account's colour counts everywhere in the app. This replaces the decision of 2026-12-26 that accounts of one provider share its colour.
- Decision: 2026-12-27 — Settings offers a fixed set of colours, no free choice.
- Decision: 2026-12-27 — Mansour approved the Stitch design, the seven colours and the starting colours.
- Decision: 2026-12-27 — The approved design is in Figma as frame 08d. It decides the account colours; older frames and the `account/…` variables still show other colours and the names "5X" and "10X".
- For the builder: frame 08d counts, not the Stitch draft. The app keeps its real logos.
- For the builder: frames 08 and 08a also show an "Accounts" tab and each account's folder. Frame 08d has neither; this story does not add them.
- Checked: all seven colours meet REQ-09 and REQ-10 by calculation. Purple is the closest, with 4.57 to 1 for the effort text.
- Decision: 2026-12-27 — Two accounts may have the same colour if Mansour chooses it. The menu neither blocks it nor warns.
- Decision: 2026-12-27 — The Copilot preview keeps its purple. It gets a colour choice once Copilot accounts can run, because Settings does not list it today.
- Decision: 2026-12-27 — The cmux toolbar keeps its own colours, because the installer draws its icons.
- Decision: 2026-12-27 — Mansour approved the ticket as ready to build.
- Checked in Figma: no other frame has a colour choice.
- Checked in the code: the accounts file has a colour per account, but the app ignores it on purpose. In it, Claude Work is #CBA6F7, close to Copilot's purple #9B7BFF.
- For the builder: the self-check asserts today that two Claude accounts have the same colour. That case changes with this story.
- For the builder: "The light look" says the pairing of provider and colour must not change. After this story, that means the colour of each account.
