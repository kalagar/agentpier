---
title: "Dictate with TinyASR"
ticket: 2
status: built
interactive: true
review: medium
baseline_revision: "91fa742dec0614b84e573b86c14e34f75d2db4ae"
---

# Dictate with TinyASR

Voice Settings offers TinyASR in English, German and Persian. TinyASR reads the local recording after the user stops. Return uses the same submit action as the original message box.

## Verification & AC Proof

| ID | Code | Check | Result |
| --- | --- | --- | --- |
| E11-REQ-01 | `VoiceSettingsView.swift` | Opened Voice Settings in the scratch app | macOS Dictation, Whisper and TinyASR were visible. |
| E11-REQ-02 | `TinyASR.swift`, `Voice.swift` | Opened Voice Settings in the scratch app | English, German and Persian were listed. Downloading German selected it. English stayed selected after restarting the scratch app. |
| E11-REQ-03 | `TinyASR.swift` | Downloaded and deleted the German model in the scratch app | Installed status appeared after download. Delete removed the status and reduced disk use to 0 MB. |
| E11-REQ-04 | `TinyASR.swift` | Exercised the app download code in an isolated bundle with a cancelled download and with DNS blocked | Both runs left the model unavailable. A failed network call reported its reason. |
| E11-REQ-05 | `Voice.swift`, `PromptEditor.swift` | Transcribed synthetic samples through the bundled helper. The self-check covers insertion and submission after the original editor is detached. | Self-check passed. Live microphone and Return-to-send with all three languages: NOT VERIFIED. |
| E11-REQ-06 | `TinyASR.swift`, `transcribe.c` | Transcribed English, German and Persian in a network-restricted process | All three returned text without network access. |
| E11-REQ-09 | `Voice.swift`, `TinyASR.swift` | Transcribed using a deliberately damaged model | The helper returned a model error. Denied microphone access and draft preservation in an app window: NOT VERIFIED. |
| E11-REQ-10 | `composer/scripts/build.sh`, `update.sh` | Built the signed release with system-only PATH. Ran installer with a temporary home. Inspected both architectures. | No Rust was needed for the app build. Running the installer build on a clean Intel Mac: NOT VERIFIED. |
| E11-REQ-11 | `composer/Support/TinyASR` | Inspected the signed app bundle | Both licenses and the attribution file were present. |
| INV-1 | `Voice.swift` | Reviewed preferences and transcript handling | The saved selection is a model ID. The transcript goes to the existing draft. |
| INV-3 | `Voice.swift`, `TinyASR.swift` | Reviewed app file writes | Model and recording writes go to AgentPier storage and temporary files. |
| INV-5 | `install.sh`, `update.sh` | Ran the sandbox installer and the no-install update | Both passed. The installed launcher was not exercised. |
| OKR-1 | — | User's own recordings and daily tally | NOT VERIFIED. |

## Review

The independent medium review covered the app, helper, settings and build paths. It found three issues. The fixes keep the original editor when a tab is hidden, wait for the recording result before transcribing, and report a missing TinyASR model.

## Rulings

- Use the `en-fa` pack for Persian. It handled the synthetic mixed sample better than `fa`, although it still got “Swift” wrong. Mansour’s recordings will test whether this pack suits his dictation.
- Bundle a prebuilt helper for both Mac architectures. The app build can ship TinyASR without Rust. Updating TinyASR requires rebuilding the helper.
