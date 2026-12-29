---
title: "Can two Copilot accounts run side by side?"
ticket: 1
status: built
review: medium
baseline_revision: "3b9915cf7954ff8a15a8c73808365a74e5793db5"
---

## Result

Mansour confirmed that he has one Copilot account. The epic defines a shorter connection trial for one account. Copilot CLI 1.0.129 passed that trial. Two-account checks do not apply.

The same branch connects the Copilot choice in a desktop project to the saved CLI sign-in. It sends text, shows replies and approval cards, and resumes saved sessions. The transcript loads on the first new message after reopening a tab.

## Verification & AC Proof

| Check | How checked | Result |
| --- | --- | --- |
| Install | `copilot --version` | 1.0.129 |
| Sign in, first account | Mansour ran `/user show` with token environment overrides removed | CLI reported a signed-in GitHub account |
| Chat | Mansour ran the ACP trial. A real AgentPier window sent a separate reply test. | Both runs returned the expected word. The app displayed the reply. |
| Approval | Mansour ran the ACP allow and deny trial. A test AgentPier window used a local ACP fixture. | The real deny prevented a file from being created and the real allow created it. The app showed the command and dismissed the card on Deny. |
| Continue | A real AgentPier test window closed and reopened before sending a follow-up. | The earlier exchange appeared and the answer remembered the expected word. |
| Wrong account | An empty CLI profile with no token variables or GitHub CLI in the search path attempted to start a chat. | Copilot reported authentication required. The app uses that restricted search path to avoid falling back to GitHub CLI. |
| INV-2 | Reviewed the process launch and used Copilot's own saved sign-in. | AgentPier passes no token and makes no Keychain calls. |
| App self-check | `swift run --package-path composer AgentPier --self-check` | Passed, including Copilot approval changes, draft recovery and replay. |
| Bundle | `./composer/scripts/build.sh --no-install` | Built and signed the local app bundle. |
| Models and effort, folder trust, Stop during a live command, history list, refused account and programmatic sign-out | The single-account app uses the CLI defaults and same chat connection. | NOT VERIFIED in the live trial. |

## Review

An independent medium review checked the backend, workspace and restore paths, approvals and launcher rules. The follow-up fixes refresh changed approval cards, retain unsent drafts, avoid restoring accepted prompts as drafts, and keep the Copilot shortcut in the workspace.
