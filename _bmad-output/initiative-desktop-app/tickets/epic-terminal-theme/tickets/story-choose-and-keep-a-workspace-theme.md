---
id: 1
type: story
title: "Choose and keep a workspace theme"
parent: epic-terminal-theme
covers: ["E10-REQ-01","E10-REQ-02","E10-REQ-03","E10-REQ-04","E10-REQ-05","E10-REQ-06"]
okrs: ["OKR-1", "OKR-2"]
invariants: ["INV-1","INV-2","INV-3","INV-4","INV-5","INV-6","INV-7"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-terminal-theme/epic-terminal-theme.md","composer/Sources/AgentPier/DesignSystem/Theme.swift","composer/Sources/AgentPier/Preferences/PreferencesStore.swift","composer/Sources/AgentPier/Workspace/SettingsView.swift","composer/Sources/AgentPier/Workspace/WorkspaceView.swift"]
after: []
refined: true
hitl: false
risk: medium
---

# Choose and keep a workspace theme

## Description

Switch the open workspace from Settings. Keep the choice across launches. Use [Settings Accounts and Terminal Workspace](https://stitch.google.com/projects/13054764483836434486) for style only.

## Requirements

- **E10-REQ-01:** With no saved choice or an unknown value, the app shall use Default with today’s fonts, colors, spacing and shapes.
- **E10-REQ-02:** When the user selects Default or Terminal in Settings, the app shall update all open windows immediately and save only the theme ID for this choice.
- **E10-REQ-03:** On restart the app shall restore the choice. Keep style values in Theme so another style can reuse the same views. Use no raw hex in views.
- **E10-REQ-04 (OKR-1) — Daily work:** In Terminal the workspace shall use the existing dark palette with orange and green accents, JetBrains Mono with the system mono fallback, square corners, thin rules and compact gaps.
- **E10-REQ-05:** The left project tree shall show guide lines and the same folders in the same order. Tabs shall show numbers in display order and status symbols with accessible names. Keep tab titles, actions and shortcuts.
- **E10-REQ-06 (OKR-2) — Keep work:** When switching, the workspace shall keep the same session, tab order, panel sizes, draft, selection and focus on return from Settings.

## Invariants & Boundaries

Keep INV-1 through INV-7. Use the same native views and layout in both themes. Only style existing features.

## Verification

- Compare a fresh profile and an unknown ID with the current app. Both match Default. Add a self-check for fallback and saved ID round trips.
- Open two projects, reorder tabs, select draft text and switch by keyboard. Check both windows, tab numbers, tree, account controls and VoiceOver labels. Restart in each theme and compare Default before and after.
- Run the app self-check and compare both themes in the scratch app. Record any break in daily work (OKR-1) and count lost tabs or conversations (OKR-2, target zero).
