---
id: 1
type: spike
title: "Is TinyASR good enough?"
parent: epic-tinyasr-dictation
covers: []
context: []
after: []
refined: true
hitl: true
risk: medium
---

# Is TinyASR good enough?

## Description

Nobody has run TinyASR here. Its numbers come from its authors, and they say nothing about Persian mixed with English terms. Both stories of this epic wait on Mansour's go or stop.

## Approach

1. Build TinyASR in a scratch folder, outside the app, at one pinned version.
2. Mansour records five short clips each in English, German and Persian with English terms.
3. Transcribe every clip with TinyASR and Whisper Large v3 Turbo. Try both Persian packs, `fa` and `en-fa`.
4. Build the library for Apple silicon and Intel and record its size.
5. Mansour reads the results and decides go or stop.

## Acceptance Criteria

1. **Candidate comparison:** The 15 clips show both engines' text side by side.
   Verify: a table in this ticket's result file.
2. **Working prototype:** TinyASR transcribes all three languages on this Mac and reports partial text while audio arrives.
   Verify: the commands and output are in the result file.
3. **Shipping facts:** The result file states the pinned version, library size per chip type, model sizes, memory use, time per clip and the licence notices to ship. It names the model files used, including the voice detection file and any pack shared by two languages. It proposes how the built library is stored and rebuilt.
   Verify: each item is in the result file.
4. **Owner sign-off:** Mansour says go or stop.
   Verify: a dated Decision line in this ticket's Notes.

## References

- parent — _bmad-output/initiative-desktop-app/tickets/epic-tinyasr-dictation/epic-tinyasr-dictation.md
- model — https://huggingface.co/TelegramMessenger/TinyASR
- code — https://github.com/dkaraush/tinyasr

## Notes

- Decision: 2027-01-01 — Five clips per language are enough to decide. Approved by Mansour.
