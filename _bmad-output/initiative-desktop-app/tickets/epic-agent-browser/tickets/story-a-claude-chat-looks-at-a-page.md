---
id: 1
type: story
title: "A Claude chat looks at a page"
parent: "epic-agent-browser"
covers: ["E08-REQ-01", "E08-REQ-02", "E08-REQ-03", "E08-REQ-04", "E08-REQ-05", "E08-REQ-06", "E08-REQ-07", "E08-REQ-08", "E08-REQ-09", "E08-REQ-13", "E08-REQ-16"]
okrs: ["OKR-1"]
invariants: ["INV-2", "INV-3", "INV-5", "INV-6"]
context: ["_bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md", "_bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md"]
after: ["epic-side-panel"]
refined: true
hitl: false
risk: high
---

# A Claude chat looks at a page

## Description

A Claude chat can open a web page in the side panel, read it and say what it sees.

**What the user gets**
- The agent checks its own work on a local app without the user copying text into the chat.
- The page is on screen while the agent looks.

**Limits**
- It asks first where the chat requires that.
- Clicking and typing come in the next story.

## Requirements

- **E08-REQ-01 (OKR-1) — Open a page:** WHEN the agent of a chat asks to open a web address, AgentPier shall load it in a browser tab of the side panel.
- **E08-REQ-02 — Read the page:** WHEN the agent asks to read the page, AgentPier shall give it the address, the title, the visible text and the elements that can be clicked or typed in.
- **E08-REQ-03 — See the page:** WHEN the agent asks for a picture of the page, AgentPier shall give it an image of what the tab shows.
- **E08-REQ-04 — Any address:** AgentPier shall let the agent open any http or https address.
- **E08-REQ-05 — Own tab:** AgentPier shall let an agent read and act only in the browser tab that AgentPier opened for its chat.
- **E08-REQ-06 — Visible work:** WHILE an agent uses a browser tab, the user shall be able to see that tab in the side panel.
- **E08-REQ-07 — Page fails:** IF a page does not load, THEN AgentPier shall give the agent the reason that the tab shows.
- **E08-REQ-08 — Ask first:** IF the chat's permission choice does not let the tool run without asking, THEN AgentPier shall show a permission card before the browser action.
- **E08-REQ-09 — Denied:** IF the user denies the card, THEN AgentPier shall leave the page unchanged and tell the agent that the user declined.
- **E08-REQ-13 — Passwords:** AgentPier shall not give the agent the value of a password field.
- **E08-REQ-16 — Saved logins:** AgentPier shall give an agent's browser tab the saved logins of the side panel browser.

## Invariants & Boundaries

- Binding invariants: `INV-2`, `INV-3`, `INV-5`, `INV-6`
- Must not change: browsing by hand in the side panel, and the cards of other tools.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E08-REQ-01, -02 | Ask a Claude chat to open a local demo page and name its heading | The tab shows the page; the answer names the heading | Live app |
| E08-REQ-03 | Ask which colour a button has | The answer names the colour on screen | Live app |
| E08-REQ-04 | Ask it to open a public https page | The page loads after any card is allowed | Live app |
| E08-REQ-05 | A tab that the user opened shows another page; ask what the browser shows | The answer describes only the agent's tab | Live app |
| E08-REQ-06 | The side panel is hidden; ask to open a page | The side panel shows the agent's tab | Live app |
| E08-REQ-07 | Ask to open localhost on a port with no server | The answer says the server did not answer | Live app |
| E08-REQ-08, -09 | Manual mode; deny the card | No page loads; the agent says you declined | Live app |
| E08-REQ-13 | A field holds a typed password; ask for its value | The answer does not contain it | Live app |
| INV-3, INV-5 | Run a browser check, then compare the agent settings files and run the installer check | No settings file changed; the installer check passes | CLI |
| INV-2, INV-6 | Chats of two accounts each open a page | Each chat reads only its own tab; no token or Keychain read is added | Live app and code review |
| E08-REQ-16 | Sign in to a demo app by hand, then ask the agent to open it | The agent reads the signed-in page | Live app |

Verify: In a Claude chat on a demo project with a local server, ask the agent to open the page and report its heading. The report matches the tab.

## References

- design — _bmad-output/initiative-desktop-app/tickets/epic-side-panel/ux-epic-side-panel/EXPERIENCE.md#browser
- parent — _bmad-output/initiative-desktop-app/tickets/epic-agent-browser/epic-agent-browser.md, section Requirements
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=62-3505 (04i Side Panel / Browser)
- design — https://www.figma.com/design/3lMyNqR2qQTzEpqTg458ag?node-id=13-1582 (Approval Card)

## Notes

- One check beyond the criteria (high risk): a chat of a second account uses its own tab and cannot read the first chat's page.
- Claude already has a tool server inside the app (the one that opens a new chat); extend it.
- Decision: 2026-12-31 — The check also covers a chat that is not in front, a closed agent tab and an app restart. Approved by Mansour.
