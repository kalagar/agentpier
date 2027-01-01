---
type: epic
title: "TinyASR dictation"
parent: initiative-desktop-app
covers: ["CAP-11"]
okrs: ["OKR-1"]
invariants: ["INV-1", "INV-3", "INV-5"]
sources: ["https://huggingface.co/TelegramMessenger/TinyASR", "https://github.com/dkaraush/tinyasr"]
companions: []
after: []
refined: true
risk: medium
---

# TinyASR dictation

## Description

TinyASR joins macOS Dictation and Whisper as a choice for the mic button, for English, German and Persian. It runs on this Mac and shows words while you speak.

## Outcome

Mansour dictates messages in English, German or Persian inside AgentPier and sees the words while speaking (OKR-1).

## OKRs

| ID | Measure | Baseline | Passable | Good | Excellent | How Measured | Owning Stories |
| --- | --- | --- | --- | --- | --- | --- | --- |
| OKR-1 | Working days in a row with all Claude and Codex work done in AgentPier | Not measured | 5 | 10 | 30 | A daily tally by Mansour, read weekly | S2, S3 |

## Invariants

- **INV-1 — No stored prompts:** AgentPier shall not store prompt text in preferences.
- **INV-3 — Agent settings are read-only:** The app shall not write to agent settings files.
- **INV-5 — Launcher keeps working:** Every epic shall leave the cmux launcher and installer working.

## Requirements

- **E11-REQ-01 — Choice:** The Voice Settings screen shall offer TinyASR beside macOS Dictation and Whisper.
- **E11-REQ-02 — Language:** The Voice Settings screen shall let the user pick English, German or Persian as the TinyASR language.
- **E11-REQ-03 — Models:** The Voice Settings screen shall let the user download and delete the model for each offered language.
- **E11-REQ-04 — Failed download:** IF a model download fails or is cancelled, THEN AgentPier shall not offer that language as installed.
- **E11-REQ-05 (OKR-1) — Dictate:** WHEN the user records with TinyASR, AgentPier shall put the recognized text into the message box where recording started.
- **E11-REQ-06 — On this Mac:** While TinyASR recognizes speech, AgentPier shall keep the audio on this Mac.
- **E11-REQ-07 (OKR-1) — Live words:** While the user speaks, AgentPier shall show the recognized words in the message box.
- **E11-REQ-08 — Settled text:** WHEN recording stops, AgentPier shall replace the live words with the final text once.
- **E11-REQ-09 — Failure:** IF recording or recognition fails, THEN AgentPier shall show the reason and keep the text that was in the message box before.
- **E11-REQ-10 — No Rust needed:** The install and update scripts shall build AgentPier with TinyASR on a Mac without Rust.
- **E11-REQ-11 — Notices:** AgentPier shall ship the licence and credit notices for TinyASR and its parts.

## Story Coverage Matrix

| Story | Chunky Vertical Slice | Requirements Covered | Binding Invariants | OKRs Moved |
| --- | --- | --- | --- | --- |
| **S1** | Spike: quality and shipping | Gates all | none | none |
| **S2** | Dictate with TinyASR | E11-REQ-01 to 06, 09 to 11 | INV-1, INV-3, INV-5 | OKR-1 |
| **S3** | Words while you speak | E11-REQ-07, 08, 09 | INV-1 | OKR-1 |

## Done when

- A message in each of English, German and Persian is dictated with TinyASR and sent (OKR-1).
- Words show while speaking in all three languages.
- A fresh install builds on a Mac without Rust (INV-5).
- macOS Dictation and Whisper work as before.

## Boundaries

- Non-goal: other TinyASR languages, or detecting the language automatically.
- Non-goal: removing or changing macOS Dictation or Whisper.
- Non-goal: the terminal app (version 2).

## References

- parent — _bmad-output/initiative-desktop-app/initiative-desktop-app.md, section Capabilities
- model — https://huggingface.co/TelegramMessenger/TinyASR

## Notes

- Decision: 2027-01-01 — Live words are part of this epic. Stated by Mansour.
- Decision: 2027-01-01 — The language is picked in Voice Settings. Stated by Mansour.
- Decision: 2027-01-01 — The TinyASR library ships already built, so installing needs no Rust. Stated by Mansour.
- Decision: 2027-01-01 — Mansour decides go or stop after the spike; there is no fixed quality bar. Approved by Mansour.
