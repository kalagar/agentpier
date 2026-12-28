---
title: "Look at a page beside the chat"
ticket: 3
status: done
interactive: true
review: "medium"
baseline_revision: "53c8da8e2227cb902f3d47b6b3cd922651e2f9ab"
---

# Result

The side panel has a third type of tab, "Browser". It shows the page at the address that Mansour enters, or the reason why there is none.

## How it was checked

- **Self-check:** `composer/.build/debug/AgentPier --self-check` on the final code: "Self-check passed." The cases of this story are in `SelfCheckBrowser.swift`. They load real pages from a small server inside the check. Of 16 deliberate faults in the code, 15 made them fail. The one that did not removes the guard against a late error of an older load (`BrowserPage.swift:221`).
- **Live:** the real app in a scratch copy with its own home folder and stub agents. A driver inside that copy sent keys and clicks. The driver is not in the repository.
- **Dialogs and file choosers, added later:** the self-check passes on the final code. All 22 deliberate faults in this part made it fail. Not tried live.
- **After the review fixes:** the live check was repeated only for opening a page, a stopped server and ⌘W. The other live results are from before those fixes.

## Verification & AC Proof

Source files without a folder are in `composer/Sources/AgentPier/Workspace/`.

| ID | Implementation (file:line) | Executed Test / Command | Observed Result |
|---|---|---|---|
| E07-REQ-18 | `BrowserPage.swift:101`, `BrowserView.swift:38` | Live: `python3 -m http.server 8123` in a side panel terminal, `localhost:8123` in a browser tab; self-check | The page shows, as in frame 04i. A link and a link for a new window work, also Back |
| E07-REQ-18, web page | `BrowserPage.swift:67` | Live: `example.com` | `https://example.com/` shows |
| E07-REQ-18, two tabs | `SidePanel.swift:168` | Self-check; live with three tabs | Each keeps its page |
| E07-REQ-18, reload | `BrowserPage.swift:126` | Self-check; live: file changed, Reload | The new content shows |
| E07-REQ-19 | `BrowserPage.swift:221`, `BrowserView.swift:85` | Self-check; live: server stopped, Reload, server started, Try Again | "localhost:8123 did not answer. Check that the server is running." The address stays, as in frame 04j. Try Again shows the page |
| E07-REQ-19, wrong address | `BrowserPage.swift:242` | Self-check; live: `http://no-such-host.invalid` | "no-such-host.invalid was not found. Check the address." |
| E07-REQ-19, certificate | `BrowserPage.swift:242` | Live: local server with its own certificate | "The certificate of localhost:8443 is not trusted." |
| E07-REQ-19, offline | `BrowserPage.swift:242` | Self-check of the text only | The Mac was not taken offline |
| E07-REQ-18, after a restart: address | `SavedState.swift:94`, `BrowserPage.swift:113` | Self-check; live: quit and reopen | The tabs are back; a tab loads its address when it comes on screen. A file without an address still loads |
| E07-REQ-18, after a restart: signed in | `BrowserPage.swift:11` | A test app with the same storage call and `Info.plist`, without its own home folder | Still signed in, also after quitting at once. `NOT VERIFIED` in AgentPier itself: with the home folder of `scratch-app.sh`, WebKit writes no cookie file, so the scratch app was signed out |
| E07-REQ-18, default browser | `BrowserPage.swift:145` | Live | Chrome requested the page |
| New tab, loading, stop | `BrowserView.swift:38` | Live | As in frame 12 |
| Dialogs of a page (asked for later) | `BrowserDialogs.swift:75` | Self-check with real sheets | The page gets the answer to `alert()`, `confirm()` and `prompt()`. `NOT VERIFIED` by hand in the app |
| File choosers (asked for later) | `BrowserDialogs.swift:35` | Self-check: cancelled, and two temporary files | The page gets the files. Choosing in the panel by hand is `NOT VERIFIED`: the check replaces the panel's choice |
| ⌘W | `SidePanel.swift:52`, `BrowserView.swift:26` | Self-check; live with the keyboard in the address, in the page and on a page that failed | Only the tab closes |
| Links in an answer | none changed | — | Not affected |
| INV-5 | `uninstall.sh:46` | `./install.sh --yes --home <temporary folder>`; launcher from a copy of the `--no-install` build with its own id | Installer: exit 0. The launcher opened its normal window. No session was started from it. The new line of `uninstall.sh` was only checked for syntax |
| OKR-1 | `WorkspaceController.swift:288` | Live: chat and page side by side | Works; the epic measures the effect later |

## Review

Medium: one independent reviewer, two passes. One medium and four low findings, no high ones. Not covered by the reviewer: the match with Figma and the restart, which are in the table above.

- **Fixed:** after a failure, an address that differs only after "#" left the tab empty; Back had the same gap in single-page apps; a file that a page makes itself hid the page; uninstalling left the browser's sign-ins. New checks cover the first three. The checks for "#" and for the file fail without the fix; for Back this was not tried separately.
- **Added at Mansour's request:** `alert()`, `confirm()`, `prompt()` and file choosers. A second independent review of this part found one high, two medium and four low problems. All are fixed, with checks: endless dialogs that also blocked ⌘Q, a closed window that came back, long texts that pushed the buttons off the screen, dialogs behind a failure or under search and Usage, a file chooser that did not name the site, and a folder chooser that took files. The fixes had no further review.
- **Fixed later, with 7.4:** a new browser tab did not take the cursor while the side panel was closed.
- **Open:** none.
- **Rejected:** none.

## Rulings

- The name of a tab without a title is the whole address, as in EXPERIENCE.md. Figma shows only the host.
- A restored tab loads when it comes on screen, not at the start, so that many tabs do not all load at once.
- A link for a new window opens in the same tab. Sign-ins that need a second window do not work.
- `http://` or `https://` shows in the address only where leaving it out would mean another address.
- The app's zoom applies to the page too.
- A password typed in an address is not saved.
- A page can open only mail links in another app. A file that cannot be shown has a message that names the default browser.
- `Info.plist` allows http pages in web views only. The rest of the app keeps the system's rule.
- The icons are SF Symbols, as elsewhere in the app.
- Dialogs and file choosers name the site. A page that is not on screen, or is behind something of the app, gets "Cancel" at once.
- From its second dialog on, a page can be silenced until the user loads a page with Reload, Try Again or the address field.
- A dialog shows at most 20 lines and 2000 characters.
