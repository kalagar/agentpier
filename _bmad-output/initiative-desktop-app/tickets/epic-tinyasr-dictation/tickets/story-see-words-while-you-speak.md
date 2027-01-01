---
id: 3
type: story
title: "See words while you speak"
parent: epic-tinyasr-dictation
covers: ["E11-REQ-07", "E11-REQ-08", "E11-REQ-09"]
okrs: ["OKR-1"]
invariants: ["INV-1"]
context: []
after: [2]
refined: true
hitl: false
risk: medium
---

# See words while you speak

## Description

With TinyASR chosen, the words appear in AgentPier's message box while the user talks. They may change as more speech arrives. When recording stops, the final text stays. It builds on "Dictate with TinyASR".

## Requirements

- **E11-REQ-07 (OKR-1) — Live words:** While the user speaks, AgentPier shall show the recognized words in the message box.
- **E11-REQ-08 — Settled text:** WHEN recording stops, AgentPier shall replace the live words with the final text once.
- **E11-REQ-09 — Failure:** IF recording or recognition fails, THEN AgentPier shall show the reason and keep the text that was in the message box before.

## Invariants & Boundaries

- Binding invariants: `INV-1` (no stored prompts)
- Must not change: text already in the message box, Whisper and macOS Dictation.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E11-REQ-07 | Speak two sentences in each language | Words appear before recording stops | By hand |
| E11-REQ-08 | Stop with ⇧⌘D, then repeat with Return | Text appears once; Return sends it once | By hand |
| E11-REQ-09 | Disconnect the microphone while recording | Reason shows; earlier draft is intact | By hand |

Verify: in the scratch app, type "Note:", dictate two sentences, and see "Note:" kept and the sentences added once.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-tinyasr-dictation/epic-tinyasr-dictation.md, section Requirements

## Notes

- Decision: 2027-01-01 — If the user types, moves the cursor or switches chat while recording, the live words stay where recording started, in that chat's message box, and what the user typed elsewhere in it is kept. Approved by Mansour.
- Decision: 2027-01-01 — Live words go straight into the message box, not into a separate preview. Approved by Mansour.
- Decision: 2027-01-01 — A failure removes the live words and keeps only the earlier draft. Approved by Mansour.
