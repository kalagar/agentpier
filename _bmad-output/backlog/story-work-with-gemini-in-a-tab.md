---
id: 17
type: story
title: "Work with Gemini in a tab"
invariants: ["INV-1", "INV-2", "INV-3", "INV-4", "INV-5", "INV-6", "INV-7"]
context: ["_bmad-output/initiative-desktop-app/initiative-desktop-app.md"]
after: []
refined: true
hitl: false
risk: high
---

# Work with Gemini in a tab

## Description

Mansour chooses Gemini for a tab, signs it in from AgentPier, and works with it as with Copilot, on his Google AI Pro account.

- **Today:** only the cmux toolbar has a Gemini button. The AgentPier app does not run Gemini.
- **Not included:** a second Gemini account, an installer question, past Gemini conversations in the list and search, suggested replies, images and file mentions.

## Requirements

- **REQ-01 — Choose Gemini:** AgentPier shall list the Gemini account in the account menu of a new session.
- **REQ-02 — Official CLI only:** AgentPier shall run Gemini only through Google's unmodified Antigravity CLI (`agy`).
- **REQ-03 — Sign in and out:** WHEN Mansour chooses to sign Gemini in or out, AgentPier shall run the sign-in or sign-out of `agy`.
- **REQ-04 — Sign-in state:** The Accounts window shall show whether the Gemini account is signed in.
- **REQ-05 — Google account only:** AgentPier shall start `agy` without any inherited Google API key or cloud credential.
- **REQ-06 — CLI missing:** IF `agy` is not installed, THEN AgentPier shall say so in the new session view.
- **REQ-07 — Not allowed:** IF Google refuses the request, THEN AgentPier shall show Google's reason in the tab.
- **REQ-08 — Live text:** WHILE Gemini writes an answer, AgentPier shall show the text as it arrives.
- **REQ-09 — Same choices:** AgentPier shall run each Gemini tab with the model, effort and folder shown in that tab.
- **REQ-10 — Stop:** WHEN Mansour presses Stop, AgentPier shall end the current Gemini turn.
- **REQ-11 — Ask first:** WHEN Gemini requests an approval, AgentPier shall show the approval card in its tab.
- **REQ-12 — Pass on the answer:** WHEN Mansour answers an approval, AgentPier shall send that answer to Gemini.
- **REQ-13 — Unknown request:** IF Gemini sends a request that AgentPier does not support, THEN AgentPier shall refuse it.
- **REQ-14 — Connection lost:** IF the `agy` process ends during a turn, THEN AgentPier shall show the reason in its tab.
- **REQ-15 — After a restart:** WHEN AgentPier opens again, AgentPier shall restore each Gemini tab with its conversation.
- **REQ-16 — Permission level:** WHEN Mansour picks a permission level in a Gemini tab, AgentPier shall run that tab with it.
- **REQ-17 — cmux button:** WHEN Mansour presses the cmux Gemini button, the button shall start `agy`.

## Invariants & Boundaries

- Binding invariants: `INV-1` (No stored prompts), `INV-2` (Hands off logins), `INV-3` (Agent settings are read-only), `INV-4` (Close is safe), `INV-5` (Launcher keeps working), `INV-6` (Right account, right folder), `INV-7` (Resume waits for you)
- Must not change: Claude, Codex and Copilot accounts and tabs, and the approval card.

## Verification

| Case | Input / Condition | Expected Observable Output | Check Method |
|---|---|---|---|
| REQ-01 | Open the account menu of a new tab | Gemini shows after Copilot | By hand |
| REQ-02 | Look at the processes while a Gemini tab is open | The tab runs `agy` | By hand |
| REQ-03 | Sign out, then sign in | The state follows; Google's own sign-in runs | By hand |
| REQ-04 | The check fails or takes longer than 15 seconds | "Could not check", never "Signed in" | Self-check |
| REQ-05 | Start with `GEMINI_API_KEY` set | `agy` does not receive it | Self-check |
| REQ-06 | No `agy` | The tab says to install it; the text stays | By hand |
| REQ-07 | Google refuses, for example at the limit | Google's words show; the message is back in the box | Self-check |
| REQ-08, 09 | Ask which folder it is in, with a chosen model and effort | It answers live with the project's folder | By hand |
| REQ-10 | Press Stop while `sleep 60` runs, then send again | The command ends; the same conversation goes on | By hand |
| REQ-11, 12 | Allow one request, deny another | Only the allowed one is done | By hand |
| REQ-13, 14 | An unsupported request; end `agy` during an answer | It is refused; then the tab shows the reason | Self-check, and by hand |
| REQ-15 | Quit, reopen, wait | Earlier messages show once, nothing is sent | Self-check, and by hand |
| REQ-16 | Pick each level, then ask for a file change | Gemini asks, or does not ask, as the level says | By hand in a test project |
| REQ-17, INV-5 | `./install.sh --yes --home "$(mktemp -d)"`, then look at the cmux files | The Gemini button starts `agy` | By hand |

Self-check means `cd composer && swift run AgentPier --self-check`.

Verify: Sign in from AgentPier, open a Gemini tab, pick a model and a level, have it make a small code change, restart, and continue.

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Invariants
- related — _bmad-output/backlog/story-add-an-account-in-settings.md
- plans and limits — https://antigravity.google/docs/plans
- what Google permits — https://antigravity.google/docs/faq
- Gemini CLI replaced — https://developers.googleblog.com/en/an-important-update-transitioning-gemini-cli-to-antigravity-cli/
- related — _bmad-output/initiative-desktop-app/tickets/epic-copilot-accounts/tickets/story-work-with-copilot-in-a-tab.md

## Notes

- Source: Mansour, 2026-12-28: he has a Gemini Pro account and wants Gemini added if it can be used for coding.
- Decision: 2026-12-28 — Backlog only, no refinement for now. Stated by Mansour.
- Checked 2026-12-28: Google AI Pro includes `agy`. Its limit refreshes every 5 hours, up to a weekly limit.
- Checked 2026-12-28: Google's FAQ permits a third-party UI over the unmodified CLI, for example through the Agent Client Protocol (`agy acp`) or headless mode. It prohibits using the account's tokens in other software; that can suspend Antigravity access.
- Checked 2026-12-28: the older `gemini` CLI stopped serving Google AI Pro on 2026-06-18. This Mac has both `gemini` 0.64.0 and `agy` 1.5.30.
- Finding: the cmux Gemini button starts `gemini` when it is installed and `agy` only otherwise (`cmux/cmux.base.json:44`), so on this Mac it starts the CLI that no longer serves Pro accounts.
- Decision: 2026-12-31 — Refine and build now. This replaces the 2026-12-28 backlog-only decision. Stated by Mansour.
- Decision: 2026-12-31 — The first version matches the Copilot set. Stated by Mansour.
- Decision: 2026-12-31 — The cmux button fix is part of this story. Stated by Mansour.
- Decision: 2026-12-31 — `agy` is signed in with the Pro account. Stated by Mansour.
- Checked 2026-12-31: `agy` 1.6.6 answers `agy acp` with protocol version 1, can load sessions, and offers Google sign-in, API key and Vertex sign-in. No message was sent to a model.
- Assumption: REQ-05, AgentPier uses the Google sign-in only, never an API key or Vertex.
- Open question: Which models, effort levels and permission levels does `agy` offer over ACP? The builder reads them first.
- High-risk check: with `agy` signed out and `GEMINI_API_KEY` set, no answer arrives.
- For the builder: Copilot already has an ACP chat and provider to share. Many places treat every account that is not Claude or Copilot as Codex.
- Open question: `agy acp` reports the plan as "Antigravity Starter Quota" (free-tier). Which Google account is signed in? Owner: Mansour, before the hand test.
