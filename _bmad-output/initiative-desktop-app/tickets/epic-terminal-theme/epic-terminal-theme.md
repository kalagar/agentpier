---
type: epic
title: "Switch between Default and Terminal"
parent: initiative-desktop-app
covers: ["CAP-10"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
sources: ["https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=0-1"]
after: []
refined: true
risk: medium
---

# Switch between Default and Terminal

## Description

Choose Terminal for a compact desktop and return to the current Default look at any time. This decision replaces the hybrid proposal. Keep Swift, SwiftUI, AppKit and SwiftTerm. The current app decides where each element sits and how it works. The [Figma Terminal frames](https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag/AgentPier-for-Mac--full-app-redesign?node-id=0-1) replace Stitch for visual checks. Use the exact frame links in stories 10.3 to 10.6.

## Outcome

Use either theme for daily Claude and Codex work (OKR-1) with zero lost tabs or conversations (OKR-2). Use the initiative’s daily tally and forced quit check.

## Requirements

- **E10-REQ-01:** With no saved choice or an unknown value, the app shall use Default with today’s fonts, colors, spacing and shapes.
- **E10-REQ-02:** When the user selects Default or Terminal in Settings, the app shall update all open windows immediately and save only the theme ID for this choice.
- **E10-REQ-03:** On restart the app shall restore the choice. Keep style values in Theme so another style can reuse the same views. Use no raw hex in views.
- **E10-REQ-04 (OKR-1) — Daily work:** In Terminal the workspace shall use the existing dark palette with orange and green accents, JetBrains Mono with the system mono fallback, square corners, thin rules and compact gaps.
- **E10-REQ-05:** The left project tree shall show guide lines and the same folders in the same order. Tabs shall show numbers in display order and status symbols with accessible names. Keep tab titles, actions and shortcuts.
- **E10-REQ-06 (OKR-2) — Keep work:** When switching, the workspace shall keep the same session, tab order, panel sizes, draft, selection and focus on return from Settings.

- **E10-REQ-07 (OKR-1) — Daily work:** In new and active chats the center chat and composer shall keep their positions and actions. Apply Terminal styling to existing controls, search and model and effort choices.
- **E10-REQ-08:** At normal and increased zoom the transcript shall keep readable line spacing, wrapped prose, selectable code and reachable approval buttons. Keep existing code scrolling.
- **E10-REQ-09:** With keyboard or VoiceOver the user shall be able to find focus, read selection and status without color, choose an option and dismiss each existing picker as before.
- **E10-REQ-10 (OKR-2) — Keep work:** When the theme changes during a reply the chat shall keep streaming once, preserve the visible message and draft attachments and send nothing extra.

- **E10-REQ-11 (OKR-1) — Daily work:** In Terminal the right panel shall use the shared style for its tabs, separators, focus and status. Keep native controls and existing content renderers.
- **E10-REQ-12:** When switching themes the panel shall keep its width, visibility, active tab and running shell. No process may restart or receive input from the switch.
- **E10-REQ-13 (OKR-2) — Keep work:** After switching back to Default the app shall keep its existing close and resume behavior without sending a prompt or running a command on resume.

- **E10-REQ-14 (OKR-1):** In Terminal the project tree shall show branches for earlier chats, a clear selected row and distinct status marks for working, finished and needs you. Keep tab numbers and status names available to VoiceOver.
- **E10-REQ-15:** Settings shall show account names, sign-in state, color, usage and reset times with the compact labels and thin rules shown in Figma. Keep the existing theme picker and handle missing usage without made-up values.
- **E10-REQ-16:** New and active chats shall use the Figma prompt mark, compact control labels and square borders for existing actions. Keep the current send shortcut and button positions.
- **E10-REQ-17:** Tool rows, code edits and approvals shall show a clear action, result and focus using text as well as color. Keep code selectable and long answers readable.
- **E10-REQ-18 (OKR-2):** Search, model and effort menus shall show their existing groups, active choice and keyboard focus clearly. Keep separate pickers and existing keyboard actions.

- **E10-REQ-19 (OKR-1):** When no project is open, Terminal shall show a clear empty state and the existing Add Project action with ⌘O. An open inspector shall show its existing empty state without data from the last project.
- **E10-REQ-20:** If a session fails to start, Terminal shall show the account, available reason and existing recovery actions. Distinguish a failed start from a session that already ran. Only say a message was not sent when the app knows this.
- **E10-REQ-21 (OKR-2):** On a failed start the app shall preserve the unsent draft and attachments across a theme change. Never retry, sign in or send on a theme change. Keep ended sessions disabled and show the empty Changes state when applicable.

- **E10-REQ-22 (OKR-1):** In Terminal the current suggestions menu shall show the skill name, available description and source when known. Distinguish duplicate names, highlight the keyboard selection and keep the typed filter visible.
- **E10-REQ-23:** When discovery is running, empty or failed, the menu shall distinguish these states using accessible text. Show stale results as outdated only for the same account and project. Expose existing retry actions when supported.
- **E10-REQ-24 (OKR-2):** When a user selects a skill, the composer shall keep the existing provider syntax and selection behavior. A refresh or theme switch shall never send the draft or replace the selection with a different skill.
- **E10-REQ-25 (OKR-1):** In both themes the app shall show the git branch of the chat's folder and its count of changed files, on the new chat screen and in a chat. Terminal shows them in the composer path; Default shows them as a quiet label below the composer. Where there is no repository or git cannot answer, leave them out. Reading shall not change the repository.
- **E10-REQ-26 (OKR-1):** In Terminal a status bar shall show the project, branch, context use, 5-hour limit and time, as in Figma. It shall follow the selected chat's account and folder. Leave out a value the app does not know; never make one up.

## Invariants

Keep INV-1 through INV-7 from the desktop initiative. Never save prompt text in preferences, touch credentials or change agent settings. Keep the launcher, account and folder links, safe close and user-led resume.

## Boundaries

No web migration, Electron, second layout, theme editor or new commands. Map Command Palette to existing search. Leave web page content alone. No other epic must finish first. Work in order because the stories share Theme and workspace state. Use only existing features. The sample account file, data, commands and key hints do not change the app contract. The status bar and branch are in scope (E10-REQ-25, E10-REQ-26) and show real values only.

## Story Coverage Matrix

| Story | Requirements | Outcome |
| --- | --- | --- |
| 10.1 | E10-REQ-01, E10-REQ-02, E10-REQ-03, E10-REQ-04, E10-REQ-05, E10-REQ-06 | Choose and keep a workspace theme |
| 10.2 | E10-REQ-07, E10-REQ-08, E10-REQ-09, E10-REQ-10 | Read and write long chats in Terminal |
| 10.3 | E10-REQ-11, E10-REQ-12, E10-REQ-13 | Keep side panel work running in Terminal |
| 10.4 | E10-REQ-14, E10-REQ-15, E10-REQ-16, E10-REQ-17, E10-REQ-18 | Match the Terminal workspace and chat to Figma |
| 10.5 | E10-REQ-19, E10-REQ-20, E10-REQ-21 | Start with no projects and recover from a failed session |
| 10.6 | E10-REQ-22, E10-REQ-23, E10-REQ-24 | Choose skills and follow refresh in Terminal |
| 10.7 | E10-REQ-25, E10-REQ-26 | See the git branch, and the status bar in Terminal |

## Done when

Compare all 13 Terminal frames with the native app. Record differences kept to preserve behavior. Default matches the old app apart from the branch label (E10-REQ-25). Terminal passes the story checks with keyboard, VoiceOver, increased zoom and missing JetBrains Mono. Switching loses no work.

## Notes

- Decision: 2026-12-28 — Use the 13 selected Figma frames for Terminal. Keep the original 10.1 and 10.2 records. Check their visual gaps in 10.4. Story 10.3 covers all five panel types. Stories 10.5 and 10.6 cover empty and failed sessions and skill discovery.
- Decision: 2026-12-29 — Build the status bar and the git branch and context readings in a new story, 10.7. This ends the exclusion of the status bar. The full-width tab bar and Settings as a tab are not part of this. Stated by Mansour.
- Decision: 2026-12-29 — Show the git branch and changed count in both themes (E10-REQ-25). The status bar stays Terminal only. This changes Default, which the epic otherwise keeps as it was. Stated by Mansour.
