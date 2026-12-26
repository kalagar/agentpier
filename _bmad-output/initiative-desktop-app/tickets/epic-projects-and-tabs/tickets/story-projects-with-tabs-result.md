---
title: 'Projects with tabs'
type: feature
ticket: '1'
created: '2026-12-26'
status: built
baseline_revision: '169be5123ea66535cbafd1b8665172b25794b645'
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context: ["AGENTS.md", "_bmad-output/initiative-desktop-app/tickets/epic-projects-and-tabs/tickets/story-projects-with-tabs.md"]
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Traces:** E01-REQ-01, E01-REQ-02, E01-REQ-03, E01-REQ-04, E01-REQ-05, E01-REQ-06, E01-REQ-17, E01-REQ-21, E01-REQ-23, E01-REQ-24, E01-REQ-25, E01-REQ-26, E01-REQ-27, E01-REQ-28, E01-REQ-31, E01-REQ-32, INV-5, INV-6, OKR-1

**Problem:** The desktop app has one flat list of sessions, grouped by folder. The user cannot keep a set of session and terminal tabs per project.

**Approach:** The sidebar lists projects. Each project owns a row of tabs, and a tab is an agent session or a login shell. Build on the existing `Session`, `DeferredChat`, `SidePanel` and saved-session code.

## Boundaries & Constraints

**Always:**
- INV-5: the launcher window, `--cli` mode and installer behave as before.
- INV-6: a chat runs only under the account and folder its tab shows.
- Keep: restore and resume from `sessions.json` (same file format), stop agents on quit, the Codex no-approval note, "Open in iTerm2", the slash command menu, the warnings before unsent text is lost.
- Colours only from `Theme`. No prompt text in any saved file.

**Never:**
- Saving unsent text, the project list, terminal tabs or empty tabs across restarts; reopen with Shift-Cmd-T; missing-account tabs (story 1.2).
- Marking tabs whose agent was cut off by an app close (story 1.3). Suggested replies (story 1.4).
- New dependencies. Running `install.sh`, `uninstall.sh` or `build.sh` without the sandbox or `--no-install` form.

## I/O & Edge-Case Matrix

| ID | Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----|----------|--------------|---------------------------|----------------|
| E01-REQ-01 | Add project | Folder chosen in an open panel | Listed once and selected; adding it again only selects it | Cancel changes nothing |
| E01-REQ-02 | Open tab | Plus menu, or an empty project | Session or terminal can be chosen | With no project, only Add Project is offered |
| E01-REQ-04 | Switch project | A selected, then B, then A | Only that project's tabs show; its last selected tab is in front; A kept working | — |
| E01-REQ-05 | States | Turn runs / asks / ends behind another tab / Stop pressed or process ended / otherwise | Working / Needs you / Finished until opened / Stopped / Idle | A turn that ends in the tab in front is Idle |
| E01-REQ-06 | Terminal tab | Open one | `$SHELL -l` in the project folder | — |
| E01-REQ-17 | Folder missing | Send, start a session, open a terminal tab or the side panel shell | Nothing starts; the tab or panel says "Folder not found: path"; unsent text stays | Works again once the folder is back |
| E01-REQ-21 | Days log | Two messages in one day | Date is in `~/.config/session-composer/days.txt` once, as local `yyyy-MM-dd`, one per line | A write error never blocks the message |
| E01-REQ-23, E01-REQ-24 | Remove project | Confirm | Its tabs and side panel shell end; folder and conversations untouched | Cancel changes nothing |
| E01-REQ-25 | New session tab | Project used before | Last account in that project, with its model and effort there | Never used: the app-wide last choice |
| E01-REQ-26 | Cmd-W | Workspace window in front | Selected tab closes, window stays, a neighbour tab is selected | No tab: nothing. Another window in front: that window closes |
| E01-REQ-27 | Cmd-J | Beside a terminal tab | Own shell, one per project | — |
| E01-REQ-28 | Close a tab or quit while working | Agent busy | Asks first | Cancel changes nothing |
| E01-REQ-31 | Sign in | Settings, Sign in | Separate window; no project or tab added; closing it ends the login command | — |
| E01-REQ-32 | Project of a tab | New session tab | No project chip, recents, browse or folder drop | — |

</frozen-after-approval>

## Code Map

All paths under `composer/Sources/AgentPier/`.

- `Workspace/SessionStore.swift` -- `Session` (a tab), `SessionStore` (flat list, one `selection`, `groups`, `keepSaved`), `DeferredChat` (wraps the real chat until the first message; every workspace message goes through its `start` or `send`).
- `Workspace/WorkspaceController.swift` -- window, menu, `newSession`, `restore`, `close`, `confirmQuit`, `signIn`, `browse`.
- `Workspace/WorkspaceView.swift` -- sidebar, `SessionRow` (glyph, title, state, account), ZStack that keeps every chat view alive, `NewSessionView`.
- `Workspace/ClaudeChat.swift`, `CodexChat.swift` -- set `busy`. `AgentChat` protocol is in the latter. Claude can queue messages: one `result` ends one turn and the next turn begins with a `message_start` stream event.
- `Workspace/SidePanel.swift` -- one shell per folder, `ShellHost`. `TerminalHost.swift` -- sign-in terminal, created inside the view.
- `Workspace/SessionHistory.swift` -- `SavedSessions` (do not change its format), `selfCheck()`.
- `Composer/ComposerModel.swift`, `ComposerView.swift` -- shared with the launcher window; behaviour there must not change.
- `Composer/PromptEditor.swift` -- `PromptTextView.performKeyEquivalent` runs for every text view in the window, hidden ones too, so Cmd-Return can start a hidden tab.
- `Preferences/PreferencesStore.swift` -- each `ComposerModel` holds its own copy and saves all of it, so two open tabs overwrite each other's choices.
- `App/AppDelegate.swift`, `App/main.swift` -- no change expected.

## Tasks & Acceptance

**Execution:**
- [x] `Preferences/PreferencesStore.swift` -- reload from disk before each change; add optional `projectAgents: [String: AgentID]?`, set in `recordLaunch` -- optional so today's file still decodes.
- [x] `Composer/ComposerModel.swift`, `ComposerView.swift` -- `init(agent:project:)` with a fixed project: preselect that project's last agent if still configured; hide project chip, recents, browse and project hints, folder drop. In `start()`, fixed project only, a missing folder sets `errorMessage` -- the disabled state can be stale.
- [x] `Composer/PromptEditor.swift` -- handle Cmd-Return only when the text view is the first responder.
- [x] `Workspace/TabState.swift` (new) -- `TurnState` and `TabState` (see Design Notes), pure values.
- [x] `Workspace/ClaudeChat.swift`, `CodexChat.swift` -- replace the stored `busy` with `turn: TurnState`; `busy` becomes a protocol extension; set `turn.stopped` in `interrupt()`; Claude sets busy on a non-nested `message_start`.
- [x] `Workspace/TerminalHost.swift`, `SidePanel.swift` -- one observable `TerminalProcess` that owns view, delegate, `ended` and `stop()`; used by side panel, terminal tabs and sign-in. Move `ShellHost` here. Interactive zsh ignores SIGTERM, so `stop()` sends SIGHUP to the shell.
- [x] `Workspace/DaysLog.swift` (new) -- append today once; called by `DeferredChat` after an accepted message.
- [x] `Workspace/SessionStore.swift` -- non-optional project per tab; terminal tab; projects, selected project, selected tab per project; folder check in `DeferredChat.send` for new, running and restored chats; refusal notice shown last and replaced, not repeated; a restored chat with a missing folder keeps its notice but is not closed for good.
- [x] `Workspace/WorkspaceController.swift` -- Add Project (Cmd-O), Remove Project, New Session (Cmd-N), New Terminal (Cmd-T), Close Tab (Cmd-W), Close Window (Shift-Cmd-W), sign-in window (one per account, a second click brings it forward, closes itself on exit code 0).
- [x] `Workspace/WorkspaceView.swift` -- project sidebar with each project's most urgent tab state and "Folder not found", tab row with plus menu and close buttons, empty states. Reuse `SessionRow`'s look for tabs. Model and effort in the tab's tooltip.
- [x] `Workspace/SessionHistory.swift` -- extend `selfCheck()` with `TurnState`, `TabState` and day-log cases, without touching real files.
- [x] `composer/README.md`, and the days log file name in the story's Notes -- keep docs true.

**Acceptance Criteria:**
- E01-REQ-03: WHILE two tabs use different accounts, each agent process shall run with its own tab's account, model, effort and folder.
- OKR-1: the days log shall hold one line per day with a sent message.

## Implementation Notes

- The plan was not shown for approval: the ticket was already approved and no product decision was open.
- Checked in a throwaway copy with its own app ID and home folder, driven by real key events: all matrix rows except those below. Claude (two accounts) and Codex got five short messages, one of them a resume after a restart.
- Not exercised: the real login command (a stand-in script ran in the sign-in window), choosing a folder in the open panel (only that it opens), mouse clicks on tabs and menus, and a Codex process that dies during a turn.

## Plan Change Log

## Review Triage Log

Pass 1 (quick): high 0, medium 3, low 2, false 0, maybe-false 0.

| Finding | Verdict | Route | Evidence |
|---|---|---|---|
| A Codex process that dies during a turn shows Finished | medium | patch | `turnEnded()` counted it as finished. It now marks the turn stopped and says why. |
| Side panel shell takes the keyboard when the project changes | medium | patch | Reproduced on 7 of 7 switches. The panel now takes focus only when it is shown or its shell is opened; rerun passed 7 of 7. |
| The previous Codex process can end the next turn | medium | patch | The output handler never checked its process. It now ignores a replaced one. |
| Slash menu stays empty in a tab created while its folder was missing | low | reject | Rare, and the fix adds state; a new tab has the menu. |
| "Folder not found" stays in the chat after the folder is back | low | reject | It explains the refused message and goes with the next one sent. |

## Design Notes

**State is derived, not observed.** Nothing watches for "finished"; a hidden window would miss it. Leaving a tab records the turn count seen so far.

```swift
struct TurnState {
    var busy = false { didSet {
        if busy && !oldValue { stopped = false }
        if !busy && oldValue && !stopped { finished += 1 }
    } }
    var stopped = false        // the user pressed Stop
    private(set) var finished = 0
}
// order: ended -> stopped, asking -> needsYou, busy -> working,
// turn.stopped -> stopped, !front && finished > seen -> finished, else idle
```

`front` means the selected tab of the selected project. All selection changes go through the store, which first marks the tab being left as seen. The sidebar shows the most urgent of Needs you, Finished, Working.

**Terminals live outside the views,** as the side panel does already. Put only the selected terminal in the view tree, so a hidden shell can never keep keyboard focus. Chat and composer views stay alive in the ZStack; bump `promptFocusToken` when an unstarted tab is selected.

**Refresh after Finder.** Folder checks read the disk; re-render project rows when the app becomes active.

**Warnings.** Quit and Remove Project share one text for "agents still working" and "unsent drafts". Closing one tab keeps today's text. Side panel shells and terminal tabs never cause a warning.

## Verification

**Commands (in `composer/`):**
- `swift build` -- expected: no errors or new warnings
- `swift run AgentPier --self-check` -- expected: passes
- `./scripts/build.sh --no-install` -- expected: bundle in `.build/bundle/AgentPier.app`
- `../install.sh --yes --home "$(mktemp -d)"` -- expected: finishes

**Manual checks:**
- The story's Verification table, by hand in the built app. Do not launch the app from the implementer; the main session does this.
