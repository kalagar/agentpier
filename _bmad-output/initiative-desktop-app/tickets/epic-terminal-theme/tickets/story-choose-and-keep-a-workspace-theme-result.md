---
title: "Choose and keep a workspace theme"
ticket: 1
status: built
interactive: true
review: medium
baseline_revision: "aa39c279d3eaafbffa856e1eff6e87f8aab0197e"
---

## Verification & AC Proof

Ran swift build and swift run AgentPier --self-check in composer. Both exited 0. The suite logged a sandbox extension warning and passed. Used composer/scripts/scratch-app.sh with a separate home and two test projects.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
| --- | --- | --- | --- |
| E10-REQ-01 | Theme.swift:8 | SelfCheckUtilities.swift:6 | Missing, wrong case, unknown and numeric IDs used Default. Favorites survived. |
| E10-REQ-02 | SettingsView.swift:39 | Scratch menu and preferences file | Both windows updated. The only new field was theme. |
| E10-REQ-03 | PreferencesStore.swift:163 | Restart after each choice | Both choices restored. |
| E10-REQ-04 | Theme.swift:88,100,196 | Scratch comparison | Mono labels, square controls, compact gaps, dark rules and orange and green accents. Missing font NOT VERIFIED. |
| E10-REQ-05 | WorkspaceView.swift:305,360,413,459 | Two and ten tabs, accessibility tree | Same project order, numbered tabs, status names and last close button visible. Manual reorder and VoiceOver audio NOT VERIFIED. |
| E10-REQ-06 | Theme.swift:18 | Select draft, switch, close Settings and type | Selection replaced, Codex stayed selected, splitter positions unchanged. Live session and visible inspector resize NOT VERIFIED. |
| INV-1 | PreferencesStore.swift:163 | Inspect scratch preferences | No draft text. |
| INV-2 | SettingsView.swift:39 | Review picker action | No login changes. |
| INV-3 | PreferencesStore.swift:163 | Review writes | Only app preferences. |
| INV-4 | WorkspaceView.swift:348 | Scratch restart | Tabs and draft returned. Forced quit NOT VERIFIED. |
| INV-5 | Theme.swift:18 | git diff | Launcher and installer unchanged. Installer run NOT VERIFIED. |
| INV-6 | WorkspaceView.swift:348 | Check selected tab and folder | Codex stayed in Alpha. |
| INV-7 | SettingsView.swift:39 | Scratch restart | Draft idle. Live resume NOT VERIFIED. |
| OKR-1 | SettingsView.swift:39 | Scratch switches | No interruption observed. Daily tally NOT VERIFIED. |
| OKR-2 | WorkspaceView.swift:348 | Scratch switches | Zero lost test tabs. Long-term tally NOT VERIFIED. |

## Review

Independent medium review covered the diff, shared callers, tests and story. Fixed the tab scroll trigger to track gap changes. Repeated the full self-check and confirmed tab 10 stayed visible in both themes.
