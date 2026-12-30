---
title: "AgentPier UI migration plan"
template: migration-plan
version: 1.0.0
status: final
created: 2026-12-28
updated: 2026-12-28
sources:
  - ../initiative-desktop-app.md
  - ../tickets/tickets.toml
  - ../tickets/epic-native-agent-integration-and-universal-composer/tickets/tickets.toml
  - ../../../composer/Sources/AgentPier/DesignSystem/Theme.swift
  - ../../../composer/Sources/AgentPier/Workspace/ChangesView.swift
  - ../../../composer/Sources/AgentPier/Workspace/DiffPage.swift
  - ../../../composer/diff-viewer/viewer.js
  - ../../../composer/diff-viewer/package.json
  - ../../../composer/scripts/build.sh
---

# AgentPier UI migration plan

## Table of Contents

[Decision](#summary) · [Scope and tickets](#scope-and-blast-radius) · [Checks](#parity-and-verification-proof) · [Rollback](#rollback-and-point-of-no-return) · [Swift and web](#coexistence-and-backfill) · [Steps](#cutover-sequence) · [Retirement](#communication-and-decommission) · [Decision status](#open-questions) · [Assumptions](#assumptions)

## Summary

**Try HTML, Tailwind CSS and TypeScript in Changes. Keep Swift in charge of the Mac app.** Do not commit to a full rewrite. Mansour wants more freedom to design screens, switch themes and use browser libraries. A better diff alone cannot prove that the rest of the app should move.

| Choice | What it buys | Cost and decision |
| --- | --- | --- |
| Extend Swift themes | One place to change colours, type and spacing | Cheapest if themes solve the problem. Keep the current web diff. |
| Local web panels inside Swift | Flexible layouts and browser libraries where they help most | Two ways to draw the UI. Test the cost of matching focus, zoom and themes. First choice for the trial. |
| One local web workspace inside Swift | One set of web components across most screens | Requires new work on keyboard control, native panels and recovery. Consider only after two different screens prove the value. |

No Electron. A theme can change colours and spacing cheaply. A new layout still needs design work. Tailwind alone will not make the app easier to use.

## Scope and blast radius

At revision `0065e65` with local edits, [Theme.swift](../../../composer/Sources/AgentPier/Workspace/../DesignSystem/Theme.swift) defines named dark colours. [ChangesView](../../../composer/Sources/AgentPier/Workspace/ChangesView.swift) draws the list, counts and retry button in Swift. [DiffPage](../../../composer/Sources/AgentPier/Workspace/DiffPage.swift) sends file and patch data to a local WKWebView, blocks navigation and reloads after a crash. The [viewer](../../../composer/diff-viewer/viewer.js) uses a fixed dark theme and @pierre/diffs. The [build](../../../composer/scripts/build.sh) copies the bundled viewer into the app. This proves local display works as a design pattern. It gives no evidence about typing speed or whole-app memory use.

Keep the [daily use and recovery goals](../initiative-desktop-app.md#okrs) and [all seven rules](../initiative-desktop-app.md#invariants). Plan for zero lost tabs, conversations or drafts during a view switch. No data move or planned downtime. Keep main tabs for chats and side tabs for tools.

| [Roadmap](../tickets/tickets.toml) | Effect on work |
| --- | --- |
| Side panel 7.2, chat edits | Use the completed story as the pilot checklist. Keep terminal, browser and side chat working beside it. |
| Readable transcript 5.1 and 5.2 | Repeat the completed reading and edit checks on the second screen. Keep approvals native. |
| Projects 1, Codex 2 and history 3 | Recheck tab restore, live replies and search before changing navigation. |
| Smart input 4 and [universal composer 9](../tickets/epic-native-agent-integration-and-universal-composer/tickets/tickets.toml) | Keep the finished Codex skill choice. Let Claude commands, mixed drafts and fresh suggestions continue in Swift. Avoid building two editors. |
| Copilot accounts 6 and agent browser 8 | Keep their order and scope unchanged. Never give a visited site or browser automation access to app controls. |

Keep existing tickets intact. If approved, track the pilot separately. Plan later work only after each test passes.

## Parity and verification proof

Before changing a screen, save its current results on the same Mac with fake data. Repeat each check on both versions. These are proposed tests.

| Check | Pass rule |
| --- | --- |
| Design value | Compare the same dark and light designs in Swift and web. Try a compact file list and a wide split view. Record time to add the second theme, including build and fixes. Continue only if Mansour prefers the result and the web version saves time or solves a named layout or library need. |
| Changes | Replay empty, failed, renamed, binary and large edits from both agents. Compare file order, selection, counts and patch text with Swift. Allow zero differences. Retry must work once per click. |
| Reading | Compare a long answer with tables, code and edits. Copy text, search, scroll up during streaming and change tabs. No missing or repeated text, scroll jump or lost selection on theme change. |
| Mac controls | Check keyboard focus, shortcuts, VoiceOver labels, zoom and narrow windows in both themes. Every action must still work. |
| Speed | Run 10 warm opens with 100 files and 10,000 changed lines. Compare median time to first useful content and total app plus web memory with five tabs. Pause if either grows over 20%. Test the largest real local workload too. |
| Safety | Try text that looks like HTML, unknown actions, stale tab IDs and repeated events. Expect zero network loads, commands, approvals or cross-tab updates. Kill the web view mid-reply. Expect one current reply and no resend. |

Run `swift build` and `swift run AgentPier --self-check` in `composer`. Include [edit checks](../../../composer/Sources/AgentPier/Workspace/SelfCheck/SelfCheckChanges.swift). Check the bundle offline with `./composer/scripts/build.sh --no-install` and test in `./composer/scripts/scratch-app.sh`. Force quit and reopen. Compare tab IDs, accounts and folders. Resume must wait for Return. Record only test case IDs, counts and timings. Fix each mismatch and repeat before moving on.

## Rollback and point of no return

| Step | Release owner action | Pass rule |
| --- | --- | --- |
| 1 | On a failed check, stop expansion. For a crash, missing bundle or version mismatch, switch the affected panel back automatically. | Original Swift list and original bundled diff open. If WebKit itself is down, show a native error and retry. |
| 2 | Drop pending page events. Restore the selected file and scroll position from Swift. Keep the running session. | No duplicate action, lost draft or changed account. |
| 3 | Rehearse both directions in the scratch app before each release. | A live reply finishes once. Reopening the app preserves the old choice. |

Keep the previous viewer bundle separate during the trial. Removing the old view ends instant rollback. After that, restore its source and matching bundle in a repair build. No database restore should be needed.

## Coexistence and backfill

```mermaid
flowchart LR
  S[Swift session and theme] -->|Current screen data| W[Local web panel]
  W -->|Allowed request| V[Swift checks]
  V -->|Valid selection only| S
  S -->|Fallback| N[Previous view]
```

Swift owns sessions, files, agent processes, accounts, permissions, storage, windows, menus, shortcuts, native text input, file pickers and SwiftTerm. Keep external browsing separate. Web code owns layout and temporary display state. No history copy, second store or background sync. On reload, send a fresh snapshot. During streaming, group updates and request a new snapshot if a revision is missing.

Start with one-way data. Pass values as data, never as script. Bundle scripts, fonts and CSS locally. Treat agent and file text as plain text or cleaned Markdown. Block remote loads and navigation. Never save prompts in preferences or browser storage. Leave logins, agent settings, cmux and the installer alone.

For file selection, allow only a named request with a version, panel ID, revision, request ID and file ID. Swift checks the sending view and main frame, size, types, current tab and file membership. Reject stale, duplicate or unknown requests. Return the new selection or a safe error. Never accept a raw path, shell command or general native call. Keep approvals and sends outside this channel.

## Cutover sequence

| Phase | Owner and action | Entry and pass rule | If it fails |
| --- | --- | --- | --- |
| 1 | Product owner picks two themes and one difficult layout. Developer times the Swift version. | Start with the same sample edits. Record what Swift cannot do easily. | Stop at Swift if it meets all needs. |
| 2 | Developer maps named Swift theme values to CSS variables. Use Tailwind for layout and TypeScript for display data. | Reuse the [local build](../../../composer/diff-viewer/package.json) and diff library. Check both themes, including syntax colours, offline. | Keep the current bundle. |
| 3 | Developer adds the Changes summary and list behind a per-screen switch, off by default. | First test read-only display, then file selection. Pass all Changes checks and rollback. | Switch back to the old list. |
| 4 | Mansour tries Changes for five working days. Developer then tests one completed chat answer with a local Markdown library. | Require design value on both screens. Test live text only after static text passes. | Keep only the panels that earned their place. |
| 5 | Developer moves the transcript, then history, then the sidebar, one at a time. | Each needs a clear benefit, all relevant checks and five stable days before the next. Test a shared web workspace only if separate views cause real focus or memory problems. | Revert the latest screen. |
| 6 | Product owner reviews the editor last. | Keep Swift unless a specific need remains. A separate trial must preserve undo, dictation, Persian text, input methods, paste, attachments, skill paths and exactly one send. | Keep native input. |

## Communication and decommission

Tell Mansour which panel changed, how to switch back and which checks passed. Before making a panel the default, review five working days of use with no lost work or blocked tasks. Keep the fallback through one more release. Remove it only after another successful recovery test and a decision to keep that panel. Keep shared Swift services and the existing app installer.

## Open questions

No decision blocks the trial. A wider move depends on the two design tests.

## Assumptions

- The sample sizes and 20% limit are starting points. Measure the current app before setting release limits.
- The five-day trial and extra release are proposed for one owner. They are not existing ticket deadlines.
- The light theme and split layout are test examples. Mansour chooses the final designs.

