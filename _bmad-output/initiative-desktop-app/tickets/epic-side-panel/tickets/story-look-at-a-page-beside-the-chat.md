---
id: 3
type: story
title: "Look at a page beside the chat"
parent: epic-side-panel
covers: ["E07-REQ-18", "E07-REQ-19"]
okrs: ["OKR-1"]
invariants: ["INV-5"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: [2]
refined: true
hitl: false
risk: medium
---

# Look at a page beside the chat

## Description

A new type of side panel tab, "Browser", shows a web page beside the chat. Mansour enters an address, such as that of a local app, and looks at the page while the agent works. In this story only Mansour uses the browser; the agent cannot see it.

## Requirements

- **E07-REQ-18 — Browser:** WHEN Mansour enters an address in a browser tab, AgentPier shall show that page in the tab.
- **E07-REQ-19 — Page fails:** IF a page cannot be loaded, THEN AgentPier shall show the reason in the browser tab.

## Invariants & Boundaries

- Binding invariants: `INV-5` (Launcher keeps working)
- Must not change: links in an answer open in the default browser (E05-REQ-09).
- Out: the agent sees or controls the page; owner: epic-agent-browser.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| E07-REQ-18 | Run `python3 -m http.server 8123` in a side panel terminal and enter `localhost:8123` in a browser tab | The page shows; links in it work | By hand in the app |
| E07-REQ-18, web page | Enter `example.com` without `https://` | The page shows | By hand in the app |
| E07-REQ-18, two tabs | Open two browser tabs with different addresses and switch between them | Each keeps its page | By hand in the app |
| E07-REQ-18, reload | Change the served file and reload | The new content shows | By hand in the app |
| E07-REQ-19 | Stop the server and load the page again | The tab shows the reason, and the address stays | By hand in the app |
| E07-REQ-19, wrong address | Enter `http://no-such-host.invalid` | The tab shows the reason | By hand in the app |
| E07-REQ-18, after a restart | Sign in to a local test page that sets a lasting cookie, quit and reopen | The tab loads the same address, still signed in | By hand in the app |
| E07-REQ-18, default browser | Click the button after the address | The page opens in the default browser | By hand in the app |
| INV-5 | Run `./install.sh --yes --home "$(mktemp -d)"` and open the launcher from a `--no-install` build | Both work as before | By hand |

Verify: Start a local web server, open its address in a browser tab, then stop the server and load the page again.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/epic-side-panel.md, section Requirements
- prd — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/prd-epic-side-panel/prd-epic-side-panel.md, section Rules, edge cases and failure modes
- ux — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md, sections Browser and State patterns
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505 (04i Browser)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3768 (04j Browser, Page Fails)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=63-3765 (12 Side Panel States: new tab, loading)

## Notes

- Decision: 2026-12-27 — The agent's use of the browser is a separate epic. Agreed by Mansour.
- Decision: 2026-12-27 — The design is final: frames 04i, 04j and 12. The bar has back, forward, reload, the address, and a button for the default browser. Approved by Mansour.
- Decision: 2026-12-27 — The browser stays signed in after a restart, in AgentPier's own storage, separate from Safari. The last address of each tab loads again. Approved by Mansour.
- From 7.2: add the page type as a case of SideTab.Kind (menu, icon and saving follow from it), open it with newSideTab, and report its keyboard focus in SidePanel.focusedContent so that ⌘W closes it.
