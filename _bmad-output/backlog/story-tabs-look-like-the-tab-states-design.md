---
id: 13
type: story
title: "Tabs look like the tab states design"
invariants: ["INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md"]
after: []
refined: true
hitl: true
risk: low
---

# Tabs look like the tab states design

## Description

Mansour sees in the tab strip which chat works, waits for an answer or is finished. Each tab becomes a rounded box on one line, as in the "Tab states" design. The states themselves already exist and do not change.

- **Today:** a coloured dot, the title, and a second line with state and account name. The selected tab has a tint and an underline in the account's colour.
- **New, every tab:** the agent's logo in the account's colour, the title, then the state's icon and word, in a filled box.
- **New, border:** every tab has a border in its account's colour, full when selected and softer otherwise. It replaces tint and underline.
- **New, selected:** the box is also lighter.
- **New, width:** all tabs have the same width. They shrink as tabs are added; at the smallest width the strip scrolls.
- **New, by state:** "Needs you" makes the title semibold. "Stopped" dims logo and title.
- **New, closing:** a click with the middle mouse button closes a tab.
- **Account name:** it leaves the tab and stays in the tooltip.
- **By hand:** Mansour compares the result with Figma.

## Requirements

- **REQ-01 — One line:** Each started chat tab shall show the agent's logo, the title and the state on one line.
- **REQ-02 — Logo:** Each chat tab shall show the logo of its provider in the colour of its account.
- **REQ-03 — Box:** Each tab shall have the size, corner radius, padding and fill of the Figma component "Tab".
- **REQ-04 — Selected:** The selected tab shall have the fill of the variant "Selected".
- **REQ-16 — Border:** Each chat tab shall have a border in the colour of its account.
- **REQ-17 — Border strength:** The border shall have the full colour on the selected tab and 55% of it on every other chat tab.
- **REQ-18 — Terminal border:** A terminal tab shall have a neutral border.
- **REQ-19 — No tint or underline:** The selected tab shall have neither a tint nor an underline in the account's colour.
- **REQ-20 — Same width:** All tabs of a project shall have the same width and, WHILE they fit, together fill the strip.
- **REQ-21 — Shrink:** WHEN Mansour opens another tab, all tabs shall become narrower, down to 140 points at 100% zoom.
- **REQ-22 — Scroll:** IF the tabs do not fit at their smallest width, THEN the strip shall scroll sideways.
- **REQ-23 — Selected in view:** WHEN Mansour selects a tab outside the visible part, the strip shall scroll to it.
- **REQ-24 — Middle click:** WHEN Mansour clicks a tab with the middle mouse button, AgentPier shall close that tab without selecting it first.
- **REQ-25 — Warn while working:** IF an agent is working in the tab, THEN the middle click shall ask for the same confirmation as the close button.
- **REQ-05 — Pointer:** WHILE the pointer is over a tab that is not selected, the tab shall have the fill of the variant "Hover".
- **REQ-06 — Working:** WHILE an agent works, its tab shall show the progress icon with the word "Working".
- **REQ-07 — Needs you:** WHILE an agent waits for an answer, its tab shall show a semibold title with "Needs you" in the warning colour.
- **REQ-08 — Finished:** WHILE a finished turn is unread, its tab shall show the green check icon with the word "Finished".
- **REQ-09 — Idle:** WHILE a chat is idle, its tab shall show no state.
- **REQ-10 — Stopped:** WHILE a chat is stopped, its tab shall show the stop icon with the word "Stopped".
- **REQ-11 — Stopped, not selected:** WHILE a stopped tab is not selected, its logo and title shall be dimmed.
- **REQ-12 — Terminal:** A terminal tab shall show the terminal icon, its title and the word for its shell's state.
- **REQ-13 — Narrow:** IF a tab is too narrow for title and state word, THEN the tab shall hide the word and keep the state's icon.
- **REQ-14 — Account still named:** The tooltip and the VoiceOver label of a chat tab shall name its account.
- **REQ-15 — State read aloud:** VoiceOver shall read the state of each chat tab, also when its word is hidden or the chat is idle.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder)
- Must not change: when a tab gets which state.
- Must not change: how the sidebar and the ⌘K search show states.
- Must not change: opening, selecting and restoring tabs, the other ways to close a tab, the shortcuts, and the height of the strip.
- Must not change: the account's colour in the message box, glow, effort and send.
- Out: the light look; owner: "AgentPier has a light look".

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 to REQ-04 | Open a Claude, a Codex and a terminal tab at 100% zoom, beside Figma | Boxes, logos, colours, border and spacing match; no dot, tint or underline | Mansour compares by eye |
| REQ-02, REQ-16 | Open a tab for each Claude account | The Claude logo and the border in two colours | By hand in the app |
| REQ-02, colour change | Change an account's colour in Settings while its tab is open | Logo and border change at once | By hand in the app |
| REQ-17 to REQ-19 | Change between two chat tabs and a terminal tab | The selected chat has the stronger border; the terminal's is neutral; no tint or underline | By hand in the app |
| REQ-20, REQ-21 | Open one tab, then add tabs one by one | One tab fills the strip; all tabs stay equally wide and get narrower | By hand in the app |
| REQ-22, REQ-23 | Open more tabs than fit, then select the first with ⌘K | The strip scrolls to it; no tab is narrower than the others | By hand in the app |
| REQ-24 | Middle-click a chat tab and a terminal tab in the background, then the selected tab | Each one closes; the first two leave the selected tab in front | By hand in the app |
| REQ-24, reopen | Press ⇧⌘T after a middle click | The tab comes back | By hand in the app |
| REQ-24, elsewhere | Middle-click the empty part of the strip and the "+" | Nothing closes | By hand in the app |
| REQ-25 | Middle-click a tab whose agent is working, then cancel | The confirmation appears; the tab stays and the agent goes on | By hand in the app |
| REQ-05 | Move the pointer over a tab in the background, then away | The fill changes and returns | By hand in the app |
| REQ-06, REQ-08 | Send a message, change to another tab, wait for the end | "Working", then "Finished" | By hand in the app |
| REQ-07 | Let a chat in the background ask for a permission | Semibold title and "Needs you" | By hand in the app |
| REQ-09 | Select the finished tab, then leave it | No state | By hand in the app |
| REQ-10, REQ-11 | Press Stop, then change to another tab | "Stopped" with a normal title; dimmed once in the background | By hand in the app |
| REQ-12 | Open a terminal tab, then type `exit` | "Running", then "Ended" | By hand in the app |
| REQ-13 | Open eight tabs with long titles in a narrow window, at 100% and at the largest zoom | Titles are cut with "…"; the state's icons stay | By hand in the app |
| REQ-14 | Rest the pointer on a tab of "Claude Work" | The tooltip names the account | By hand in the app |
| REQ-15 | Move through a working, an idle and a narrow tab with VoiceOver | Title, state and account are read | By hand in the app |
| Existing states | Run the self-check | It passes | `cd composer && swift run AgentPier --self-check` |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"`, then open the launcher in the scratch app | Both work as before | By hand |
| INV-6 | Ask for `$CLAUDE_CONFIG_DIR` in a tab of each Claude account | The folder of the account the tooltip names | By hand in the app |

Verify: Run `./composer/scripts/scratch-app.sh`, open two chats and a terminal, let one chat ask for a permission, and compare the strip with the "Tab states" row in Figma.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- replaces in part — _bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/epic-projects-and-tabs.md, section Requirements (E01-REQ-38: tab dot, active tint and underline)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=10-295 (component "Tab", all variants)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-3200 (10 Component Sheet, "Tab states")
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=25-1724 (03a New Session / Claude, equal widths)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=1-986 (01 Main Workspace, tabs in the strip)
- draft of the design — https://stitch.withgoogle.com/projects/8417505198568377442, screen "AgentPier — Component Sheet" (id c3f0193219bd4eea8d06290a9145bceb), section "Tab states"

## Notes

- Source: Mansour, in chat, 2026-12-27: Figma shall have the same tab design as the Stitch tab states, and the app shall get it.
- Decision: 2026-12-27 — Tint and underline become a border on each tab. This replaces the tab part of E01-REQ-38. Stated by Mansour.
- Decision: 2026-12-27 — All tabs have the same size, get smaller as tabs are added, and scroll when there are many. Stated by Mansour.
- Decision: 2026-12-27 — The border is in the account's colour, and softer on tabs that are not selected, so the selected one stands out.
- Decision: 2026-12-27 — The smallest width is 140 points. Today it is 170, with two lines of text.
- Decision: 2026-12-27 — A single tab fills the whole strip, as today. There is no largest width.
- Decision: 2026-12-27 — Idle shows no word. Of the three Stitch component sheets, two write "Idle"; the most complete one and Figma do not.
- Decision: 2026-12-27 — Every tab keeps its close button. The sheet draws none, and the screens draw it only on the selected tab.
- Decision: 2026-12-27 — A middle click closes a tab. Stated by Mansour.
- Decision: 2026-12-27 — Mansour approved the ticket as ready to build.
- Changed in Figma, 2026-12-27: the component "Tab" and the "Tab states" row follow Stitch, plus the borders and equal widths decided above. Seven screens and the frames 03a to 03c now use the component. Two saved versions, both starting with "Before:", are the way back.
- For the builder: Figma counts, not the Stitch draft. The app keeps its real logos, its account colours and the system font.
- For the builder: the sidebar and the search use the same state label as the tabs today.
- Checked by calculation: the dimmed title #7F8694 on #1D2027 has a contrast of 4.46 to 1, just below 4.5. "Stopped" is also written out.
