---
title: "Find anything with ⌘K"
ticket: 2
status: built
interactive: true
review: "medium"
baseline_revision: "4df298d057c06e286e0e00b8a139c688ddd81a33"
---

# Find anything with ⌘K: result

## How it was checked

"Self-check" is `cd composer && swift run AgentPier --self-check`; the cases are in `checkSearch` in `Workspace/SelfCheck.swift:1640`. "Live" is a scratch copy of the app with its own home folder, 1,806 made-up conversations, two Claude accounts that work and a Codex stub that fails. A driver in that copy, which is not in the repository, posted keys and clicks and took screenshots.

The live run was repeated after the review fixes. The scratch app often lost its place as the active app because the Mac was in use, and checks that need the keyboard window then fail. No single run after the last edit had every check pass while active. Each check passed while active in at least one run. The check "opens from the side panel's terminal" passed while active only before the last edit, which did not touch its code. Source paths are relative to `composer/Sources/AgentPier/`.

## Verification & AC Proof

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E03-REQ-14 | `Workspace/WorkspaceController.swift:173`, `Workspace/WorkspaceView.swift:132` | Live, ⌘K | Opens over the dimmed window with the cursor in the field. A click on Search: NOT VERIFIED |
| E03-REQ-14, from everywhere | `Workspace/WorkspaceController.swift:179` | Live, from a draft, a terminal tab and the side panel's terminal | Opens; draft and terminal tab unchanged |
| E03-REQ-14, already open | `Workspace/WorkspaceController.swift:173` | Live | Closes. A held ⌘K counts once |
| E03-REQ-14, no project | `Workspace/SearchPalette.swift:75` | Self-check | Only "Add project" |
| E03-REQ-14, menu open | `Workspace/WorkspaceController.swift:179` | Live, model menu | The menu closes, the palette opens |
| E03-REQ-15 | `Workspace/SearchPalette.swift:75` | Self-check; live without text | Order: Open tabs, Past conversations, Projects, Actions |
| E03-REQ-15, empty group | `Workspace/SearchPalette.swift:75` | Self-check | "Projects" and "Actions" only |
| E03-REQ-15, once only | `Workspace/SearchPalette.swift:75` | Self-check | Only under "Open tabs" |
| E03-REQ-15, rows | `Workspace/SearchPalette.swift:383` | Live, compared by eye with the frame | As drawn; differences are under Rulings |
| E03-REQ-15, nothing typed | `Workspace/SearchPalette.swift:75` | Self-check; live | All tabs, ten conversations, all projects, actions; the first row is chosen |
| E03-REQ-16 | `Workspace/SearchPalette.swift:69` | Self-check; live | Any case, inside a word, match in bold |
| E03-REQ-16, accents and spaces | `Workspace/SearchPalette.swift:69` | Self-check | Both found |
| E03-REQ-16, special characters | `Workspace/SearchPalette.swift:69` | Self-check | Taken as they are |
| E03-REQ-16, order | `Workspace/SearchPalette.swift:75` | Self-check; live | Newest first; the last of 1,803 is reached |
| E03-REQ-16, no match | `Workspace/SearchPalette.swift:75` | Self-check; live | "No results", the actions stay |
| E03-REQ-16, message text | `Workspace/SearchPalette.swift:75` | Code: only names are compared | A search for a word from a message: NOT VERIFIED |
| E03-REQ-16, quick typing | `Workspace/SearchPalette.swift:69` | Live, keys without a pause | The results fit the final text |
| E03-REQ-17 | `Workspace/PastConversations.swift:76` | Live, project not selected | Found, with the name of its project |
| E03-REQ-17, all accounts | `Workspace/PastConversations.swift:76` | Live, two made-up Claude accounts | Found. Real accounts and Codex: NOT VERIFIED |
| E03-REQ-17, folder not added | `Workspace/SearchPalette.swift:75` | Self-check | Not found |
| E03-REQ-17, still reading | `Workspace/PastConversations.swift:71` | Self-check; live | "Reading conversations…"; the chosen row stays |
| E03-REQ-17, account fails | `Workspace/PastConversations.swift:61` | Self-check; live | One notice names the account, the others show |
| E03-REQ-18, tab | `Workspace/WorkspaceController.swift:203` | Self-check | Project and tab come to the front |
| E03-REQ-18, conversation | `Workspace/WorkspaceController.swift:263` | Self-check; live | Its project is selected, with its account. Continuing with a real agent: NOT VERIFIED |
| E03-REQ-18, where it opens | `Workspace/WorkspaceController.swift:263` | Self-check; live | An empty tab is used; one with text stays, and typing goes to the opened chat |
| E03-REQ-18, project | `Workspace/WorkspaceController.swift:203` | Self-check | Selected with its last tab |
| E03-REQ-18, actions | `Workspace/WorkspaceController.swift:203` | Self-check for "Reopen closed tab"; live for "Add project" | Work. The other two by Return in the palette: NOT VERIFIED |
| E03-REQ-18, keys and mouse | `Workspace/SearchPalette.swift:126` | Live | ↓ and ↑ skip headings, the chosen row stays in view, a click opens |
| E03-REQ-18, nothing chosen | `Workspace/SearchPalette.swift:199` | Live | Nothing opens |
| E03-REQ-18, input method | `Workspace/SearchPalette.swift:199` | Live with an accent set by code | No result opens. Real ⌥E: NOT VERIFIED |
| E03-REQ-18, gone meanwhile | `Workspace/WorkspaceController.swift:263` | Not changed since story 1 | NOT VERIFIED from the palette |
| E03-REQ-19 | `Workspace/WorkspaceController.swift:263` | Self-check; live | A further tab; the empty one stays |
| E03-REQ-19, other rows | `Workspace/WorkspaceController.swift:203` | Self-check for a tab | Same as Return. Project and action: NOT VERIFIED |
| E03-REQ-20 | `Workspace/PastList.swift:60` | Live, opened by code | Only this project, newest first, with its name. A click on "Show all": NOT VERIFIED |
| E03-REQ-20, search in it | `Workspace/SearchPalette.swift:75` | Self-check; live | Only this project; all are back after deleting the text |
| E03-REQ-20, left again | `Workspace/WorkspaceController.swift:179` | Live | ⌘K searches everything |
| E03-REQ-20, link | `Workspace/PastList.swift:60` | Live with more than three | The link shows. Exactly three and four: NOT VERIFIED |
| E03-REQ-21 | `Workspace/WorkspaceController.swift:190` | Live, one line with a selected word | Draft and selection stay, the next letter replaces the word |
| E03-REQ-21, new tab | `Workspace/SearchPalette.swift:199` | Live | Only the palette closes |
| E03-REQ-21, working agent | `Workspace/SearchPalette.swift:199` | None | NOT VERIFIED. The palette is a window of its own, so Esc does not reach the chat |
| E03-REQ-21, click outside | `Workspace/SearchPalette.swift:141` | Live | Closes, and no tab opens or changes |
| E03-REQ-21, opened again | `Workspace/WorkspaceController.swift:179` | Live | Empty field |
| Many conversations | `Workspace/SearchPalette.swift:75` | Live, debug build, 1,806 conversations | About 15 to 20 ms to search and 30 to 40 ms to draw for each letter. The real list: NOT VERIFIED |
| Small window | `Workspace/SearchPalette.swift:218` | Live, 640 × 540 at 100% and 200% | Field and hints stay, the results scroll. At 200% "Open in new tab" is shortened |
| VoiceOver | `Workspace/SearchPalette.swift:303` | None | NOT VERIFIED |
| INV-1 | `Workspace/SearchPalette.swift:9` | Typed words searched in the scratch copy's settings, cache and preferences | No match |
| INV-5 | no launcher change | `./install.sh --yes --home "$(mktemp -d)"`; `./composer/scripts/build.sh --no-install`; scratch copy with `--agent codex` | Exit 0 twice; the launcher process runs. Its window and ⌘F: NOT VERIFIED |
| INV-6 | `Workspace/WorkspaceController.swift:263` | Self-check: account and project of the opened tab | Correct. `$CODEX_HOME` with a real account: NOT VERIFIED |
| INV-7 | `Workspace/WorkspaceController.swift:217` | Self-check; live, also with Return held on a tab with unsent text | No agent works, no message is sent |
| OKR-1 | whole change | Daily use by Mansour | NOT VERIFIED |

## Rulings

- Ruling: "still reading", "No results", the failure notice and the project label reuse existing parts - Figma draws none of them, and Mansour chose this on 2026-12-27.
- Ruling: an action is chosen by itself only if its name contains the text - otherwise Return on "No results" would start something. The arrow keys still reach it.
- Ruling: "No results" does not show when the name of an action matches.
- Ruling: ages read "3 days ago" and "last week" as in frame 05; the sidebar keeps its short form.
- Ruling: icons are the system's symbols, as in the rest of the app.
- Ruling: the search is a window of its own above the workspace - this keeps the draft, its selection and the shells unchanged.
- Ruling: accounts are read one project after the other - this keeps it to one Codex process for each account, but many projects take longer the first time.

## Review

Level: medium, one independent reviewer, two passes. Verdict: four findings, all confirmed and fixed; none rejected. The fixes were tested, but not reviewed again.

- Fixed: after opening a conversation of another project, typing could go into a hidden tab. Self-check and live.
- Fixed: the same step marked a finished tab as seen. Same cause; no test of its own.
- Fixed: ⌘K soon after "Show all" skipped the other projects without a sign. Self-check.
- Fixed: removing a project left its "Show all" search open. NOT VERIFIED live.
- Fixed, from an open point: a held ⌘K opened and closed the search. Live.
