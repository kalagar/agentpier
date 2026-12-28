---
type: epic
title: "Switch between Default and Terminal"
parent: initiative-desktop-app
covers: ["CAP-10"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
sources: ["https://stitch.google.com/projects/13054764483836434486"]
after: []
refined: true
risk: medium
---

# Switch between Default and Terminal

## Description

Choose Terminal for a compact desktop and return to the current Default look at any time. This decision replaces the hybrid proposal. Keep Swift, SwiftUI, AppKit and SwiftTerm. The current app decides where each element sits and how it works. [Stitch](https://stitch.google.com/projects/13054764483836434486) guides style only.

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

## Invariants

Keep INV-1 through INV-7 from the desktop initiative. Never save prompt text in preferences, touch credentials or change agent settings. Keep the launcher, account and folder links, safe close and user-led resume.

## Boundaries

No web migration, Electron, second layout, theme editor or new commands. Map Command Palette to existing search. Leave web page content alone. No other epic must finish first. Work in order because all three stories share Theme and workspace state.

## Story Coverage Matrix

| Story | Requirements | Outcome |
| --- | --- | --- |
| 10.1 | E10-REQ-01, E10-REQ-02, E10-REQ-03, E10-REQ-04, E10-REQ-05, E10-REQ-06 | Choose and keep a workspace theme |
| 10.2 | E10-REQ-07, E10-REQ-08, E10-REQ-09, E10-REQ-10 | Read and write long chats in Terminal |
| 10.3 | E10-REQ-11, E10-REQ-12, E10-REQ-13 | Keep side panel work running in Terminal |

## Done when

All six reference views have been compared in both themes. Default matches the old app. Terminal passes the story checks with keyboard, VoiceOver, increased zoom and missing JetBrains Mono. Switching loses no work.
