---
id: 2
type: story
title: "Dictate with TinyASR"
parent: epic-tinyasr-dictation
covers: ["E11-REQ-01", "E11-REQ-02", "E11-REQ-03", "E11-REQ-04", "E11-REQ-05", "E11-REQ-06", "E11-REQ-09", "E11-REQ-10", "E11-REQ-11"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-3", "INV-5"]
context: []
after: [1]
refined: true
hitl: false
risk: medium
---

# Dictate with TinyASR

## Description

AgentPier's mic button uses macOS Dictation or a downloaded Whisper model. This story adds TinyASR as a third choice in Voice Settings, for English, German and Persian. The user records, stops, and the text lands in the message box. Words while speaking come in the next story. It uses the library, version and model files that the spike records.

## Requirements

- **E11-REQ-01 — Choice:** The Voice Settings screen shall offer TinyASR beside macOS Dictation and Whisper.
- **E11-REQ-02 — Language:** The Voice Settings screen shall let the user pick English, German or Persian as the TinyASR language.
- **E11-REQ-03 — Models:** The Voice Settings screen shall let the user download and delete the model for each offered language.
- **E11-REQ-04 — Failed download:** IF a model download fails or is cancelled, THEN AgentPier shall not offer that language as installed.
- **E11-REQ-05 (OKR-1) — Dictate:** WHEN the user records with TinyASR, AgentPier shall put the recognized text into the message box where recording started.
- **E11-REQ-06 — On this Mac:** While TinyASR recognizes speech, AgentPier shall keep the audio on this Mac.
- **E11-REQ-09 — Failure:** IF recording or recognition fails, THEN AgentPier shall show the reason and keep the text that was in the message box before.
- **E11-REQ-10 — No Rust needed:** The install and update scripts shall build AgentPier with TinyASR on a Mac without Rust.
- **E11-REQ-11 — Notices:** AgentPier shall ship the licence and credit notices for TinyASR and its parts.

## Invariants & Boundaries

- Binding invariants: `INV-1` (no stored prompts), `INV-3` (agent settings are read-only), `INV-5` (installer keeps working)
- Must not change: macOS Dictation, Whisper, ⇧⌘D, and Return to stop and send.

## Verification

| Case / ID | Input / Condition | Expected Observable Output | Check Method |
| --- | --- | --- | --- |
| E11-REQ-01, 02 | Open Voice Settings | TinyASR and three languages can be picked; the pick stays after restart | Scratch app |
| E11-REQ-03 | Download, then delete German | German shows installed, then not installed | Scratch app |
| E11-REQ-04 | Cancel a download | Language is not installed | Scratch app |
| E11-REQ-05 | Record one sentence per language, press Return | Text is inserted and sent once | By hand |
| E11-REQ-06 | Network off, model installed | Dictation still works | By hand |
| E11-REQ-04 | Network drops during a download | Reason shows; language is not installed | By hand |
| E11-REQ-09 | Damaged model file, then record | Reason shows; draft unchanged | By hand |
| E11-REQ-09 | Microphone access refused | Reason shows; draft unchanged | By hand |
| E11-REQ-10 | Build a fresh clone with `cargo` off the PATH | Build succeeds | `./composer/scripts/build.sh --no-install` |
| E11-REQ-11 | Open the built app bundle | Notice files are present | Inspect bundle |

Verify: in the scratch app, pick TinyASR and Persian, dictate a sentence and press Return; it is sent once.

## References

- model — https://huggingface.co/TelegramMessenger/TinyASR/blob/main/INTEGRATION.md
- parent — _bmad-output/initiative-desktop-app/tickets/epic-tinyasr-dictation/epic-tinyasr-dictation.md, section Requirements
- spike — _bmad-output/initiative-desktop-app/tickets/epic-tinyasr-dictation/tickets/spike-is-tinyasr-good-enough.md

## Notes

- Decision: 2027-01-01 — Return, ⇧⌘D and the recording chip behave as they do with Whisper. Approved by Mansour.
- Decision: 2027-01-01 — "Without Rust" holds on Apple silicon and Intel Macs. Approved by Mansour.
