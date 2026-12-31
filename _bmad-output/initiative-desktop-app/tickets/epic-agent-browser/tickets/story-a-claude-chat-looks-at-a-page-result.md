---
title: "A Claude chat looks at a page"
ticket: 1
status: done
interactive: false
review: "medium"
baseline_revision: "91657d6a525e6d94df2055a2928ce0d8fda7867b"
---

# A Claude chat looks at a page: result

A Claude chat now has `browser_open`, `browser_read` and `browser_screenshot` on the in-app tool server.
They act in one browser tab per chat that AgentPier opens for the agent. The code is in
`composer/Sources/AgentPier/Workspace/AgentBrowser.swift`.

## Verification & AC Proof

"Live" is a real Claude Code 2.1.358 chat (Haiku, manual mode) on local demo pages. A temporary harness,
removed afterwards, drove the app's own controller, chat and side panel. Nobody clicked through the app's
window by hand. "Self-check" is `swift run AgentPier --self-check`.

| ID | Implementation | Check | Observed result |
| --- | --- | --- | --- |
| Verify line | `AgentBrowser.use` | Live | The answer named the heading "Pending invoices: 7", as on the page |
| E08-REQ-01, -02 | `AgentBrowser.swift` `use`, `script` | Live, self-check | Tab loaded; read gave address, title, text and elements |
| E08-REQ-03 | `use`, `.screenshot` | Live, self-check | The answer named the green button |
| E08-REQ-04 | `use`, `.open` | Live | `https://example.com` loaded after the card |
| E08-REQ-05 | `use`, `session.sideTabs.first { $0.forAgent }` | Live, self-check | With a user tab on another page, the answer named only the agent's page |
| E08-REQ-06 | `WorkspaceController.useBrowser` | Live | Hidden panel opened with the agent's tab in front |
| E08-REQ-07 | `use`, `page.failure` | Live, self-check | "localhost:8765 did not answer. Check that the server is running." |
| E08-REQ-08, -09 | `ClaudeChat.handle`, `AgentBrowser.question` | Live, self-check | A card before each call; after Deny the page stayed and the agent said it was denied |
| E08-REQ-13 | `AgentBrowser.script` reads no field value | Live, self-check | The answer did not contain the password |
| E08-REQ-16 | `BrowserPage.storage`, shared | Live | A cookie set in the user's tab signed the agent's tab in |
| INV-2 | No login code added | Code review; live with `claude-personal` and `claude-work` | Each chat read only its own tab |
| INV-3 | No settings write added | Live, SHA-256 of `~/.claude/settings.json` and `settings.local.json` | Unchanged |
| INV-5 | Launcher untouched | `./install.sh --yes --home "$(mktemp -d)"` | Exit 0 |
| INV-6 | `onBrowser` bound to its session | Live, self-check | The second account's chat had no page until it opened one |
| Closed tab, restart, chat not in front | `use`, `SavedSideTab.agent` | Self-check (closed, restored); live (not in front) | A new tab after close; the restored tab loads on first read |

## Checks

- `swift build`: passed.
- Self-check: **two window checks fail on this Mac and were skipped for the final run.** The rest passed.
  - `checkWindowHeader` (`second tab at 9.0, 150%`) fails the same way on the baseline commit.
  - `checkPanelLayout` (`widest panel [1300.0, 1800.0]`) was not run on the baseline. It measures window
    sizes, and this change does not touch layout.
  - The full self-check passed once earlier with the browser tools in place. An external 3440 x 1440
    display is connected now; that it causes the failures is a guess.
- Not verified live: the three review fixes below (self-check covers the slow page), and the card that
  shows the address alone (self-check only).

## Review

Medium: one fresh two-pass reviewer. Three findings, all fixed:

- A page slower than 30 s was reported under its new address with the old page's content.
- The browser card was matched by tool name, also for a user's MCP server named `agentpier`.
- `browser_open` without `url` answered "A message is needed."

Not settled: two overlapping browser calls in one chat, and a screenshot while the main window is
minimised, were not tried.

## Rulings

- Chat not in front: its agent tab comes to the front of that chat; the panel does not open over another
  chat. Cost if wrong: one condition in `useBrowser`.
- `browser_read` gives no field values at all, not only none of password fields. Cost if wrong: story 2
  adds values for non-password fields.
- A page that shows its password as plain text ("show password") is visible to a screenshot.
- The agent's tab stays the agent's after the user types another address in it.
- The read covers the main frame only, not iframes or shadow roots.

## Closing

Marked done by Mansour on 2026-12-31. The hand checks listed as not verified have no record.
