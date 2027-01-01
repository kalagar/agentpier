---
title: "See words while you speak"
ticket: "3"
status: built
interactive: true
review: "medium"
baseline_revision: "acc294b92f2878d0d7482d06ac8ad86a6fff428c"
---

## Verification & AC Proof

| ID | Implementation | Executed Test / Command | Observed Result |
| --- | --- | --- | --- |
| E11-REQ-07 | `composer/Support/TinyASR/transcribe.c` (`listen_live`), `composer/Sources/AgentPier/Composer/LiveDictation.swift` | Replayed English, German and Persian clips into the helper's live mode | Words arrived line by line in all three. Words in the app from a live microphone: NOT VERIFIED. |
| E11-REQ-08 | `PromptEditor.swift` (`showDictation`, `insertDictation`), `Voice.swift` (`holdSend`) | `swift run AgentPier --self-check` | Passed: live words are replaced once. Stop with ⇧⌘D, Return and the Send button by hand: NOT VERIFIED. |
| E11-REQ-09 | `Voice.swift` (`transcribe`, `recordingFailedOnMain`), `PromptEditor.swift` (`endDictation`) | Self-check | Passed for removing live words. Disconnecting a microphone: NOT VERIFIED. |
| INV-1 | `LiveDictation.swift` | Read of the change | No preference stores text. |
| OKR-1 | | | NOT VERIFIED: measured by daily use. |

Also run: `swift build` and `./composer/scripts/build.sh --no-install` passed. The helper holds arm64 and x86_64; Intel was not run.

## Rulings

- The final text still comes from the whole recording. The live words are only a preview.
- If the preview fails, recording goes on, and the reason shows after the final text.
- Send during dictation stops it and sends the final text, as Return does.
- Live words clear the box's Undo history. One Undo after dictation takes out the final text.

## Review

Level `medium`, one fresh reviewer. Two defects found and fixed: Send sent the preview, and a draft rewritten from outside kept the preview as text. Send during dictation has no automated test. The fixes were not reviewed again.
