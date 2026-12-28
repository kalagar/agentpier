---
title: "Match the Terminal workspace and chat to Figma"
ticket: 4
status: built
interactive: true
review: medium
baseline_revision: "f012d5361d1c1bd09eb4b7a3956698d42d871a22"
---

## Verification & AC Proof

Ran `swift build` and `swift run AgentPier --self-check` in composer after the last edit. Both passed. The self-check logged one sandbox extension warning.

"Render" means an offscreen render in Terminal from a temporary copy of the package. It covered the status labels, two picker rows, card and send buttons, Settings with signed-out accounts, and the new chat composer. The shell has no screen capture or accessibility permission, so the app was not driven. All paths are under `composer/Sources/AgentPier`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
| --- | --- | --- | --- |
| E10-REQ-14 | Workspace/WorkspaceView.swift:309,541; Workspace/PastList.swift:111 | Render, code review | Status words and marks render. Project markers, history branches, selected row and VoiceOver NOT VERIFIED. |
| E10-REQ-15 | Workspace/SettingsView.swift:96,126 | Render | Compact labels and square borders show for signed-out accounts. Usage, reset times and the rule above them NOT VERIFIED. |
| E10-REQ-16 | Workspace/ChatView.swift:354,414; Composer/ComposerView.swift | Render | New chat shows the prompt mark, square borders and text send button. Active chat composer NOT VERIFIED. |
| E10-REQ-17 | Workspace/ChatView.swift:559,643,697; Workspace/ToolCards.swift:319 | Render, code review | Bracketed card buttons render. Tool rows, approval card, code selection and keyboard focus NOT VERIFIED. |
| E10-REQ-18 | DesignSystem/Components.swift:171; Workspace/SearchPalette.swift:251,430,465 | Render, code review | Highlighted and selected picker rows are distinct. Open menus, search palette and keyboard actions NOT VERIFIED. |
| INV-1 | No preference write added | `git diff` | No prompt text saved. |
| INV-2 | No login code changed | `git diff` | Unchanged. |
| INV-3 | No agent settings code changed | `git diff` | Unchanged. |
| INV-4 | No restore code changed | Self-check | Passed. Forced quit NOT VERIFIED. |
| INV-5 | No launcher script or installer changed | `git diff` | The shared composer view changed only in Terminal. cmux run and installer check NOT VERIFIED. |
| INV-6 | No account or folder link code changed | `git diff` | Unchanged. |
| INV-7 | No resume code changed | `git diff` | Live resume NOT VERIFIED. |
| OKR-1 | Views above | None | Daily use and interruptions NOT VERIFIED. |
| OKR-2 | Views above | None | Lost tabs or conversations NOT VERIFIED (target zero). |

Story checks NOT VERIFIED: the five-frame comparison in a scratch app with Claude and Codex, account colors in use, unavailable usage, long title, nested history row, tab states, increased zoom in a narrow window, VoiceOver, switching back during a reply, and a comparison of both themes.

## Differences kept from Figma

- No status bar, account file view, sample commands or new key hints (story and epic boundaries).
- Selected tab fill, pane titles and pane borders are unchanged. No 10.4 requirement names them. Check them against the epic's "Done when".
- Controls keep their positions: picker checkmarks stay at the right, and Settings buttons stay in their row.
- Number and icon hints on a highlighted picker row sit on a dark patch.

## Review

Medium: one independent two-pass reviewer. It found no missed requirement and five defects, all fixed: unreadable icons on a highlighted picker row, a lost warning color on a dangerous permission mode, a send button that shrank during launch, an open history branch above "Show all", and Settings labels that could wrap away from their controls. The renders then showed a cut "Signed out" and an invisible row number; both were fixed. The reviewer did not see the fixes made after its report. No rejected findings.
