---
title: "Is TinyASR good enough?"
ticket: 1
status: in-progress
baseline_revision: "91fa742dec0614b84e573b86c14e34f75d2db4ae"
---

# TinyASR trial on Apple silicon

- TinyASR source commit `82df8aaa266baacd80f54f80459028dd24e55b31`
- TelegramMessenger/TinyASR model revision `e536ec4abc61625b162a37275b9bdb6b23c1cc5d`
- All four packs use `silero_vad.onnx.gz`. The expanded VAD file is 2,204,103 bytes.
- The C API probe streamed mono 16 kHz audio in 320 ms chunks. Every pack returned partial words and a final transcript with the network sandbox enabled.

| Language and pack | Expanded pack bytes | Audio | Wall time | Peak resident memory | Nonempty partials | Final text |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| English, en-ru-uk | 38,257,705 | 3.71 s | 0.68 s | 100 MiB | 10 | Hello, I am testing local dictation in Agent Pio. |
| German, fr-de | 37,013,290 | 3.51 s | 0.59 s | 91 MiB | 9 | Heute teste ich die Strackerinnen. Morgen scheine ich eine Nachricht. |
| Persian, fa | 40,114,515 | 5.79 s | 1.51 s | 140 MiB | 16 | سلام، من دارم بیگ بنا می‌کویم، بهم روی وب تکان می‌کویم. |
| Persian, en-fa | 34,619,127 | 5.79 s | 0.86 s | 123 MiB | 12 | سلام، من دارم دیکته را آزمایش می‌کنم. امروز روی پروژه کار می‌کند. |

The English clip used the macOS Karen voice. The German and Persian clips used eSpeak NG. The Persian sentence included “Swift”. Both Persian packs missed that word. The en-fa pack tracked the rest of the sentence more closely in this sample.

`cargo build --offline --release --features c-api` produced a 20,861,512-byte arm64 archive. Cross-compiling with the same flags and `--target x86_64-apple-darwin` produced a 21,810,632-byte archive. Clang linked both probes with the macOS 15 deployment target. `lipo -create probe probe-intel -output probe-universal` produced a probe with both architectures. Both architectures declare macOS 15 as their minimum and link only to macOS libSystem. Intel runtime is unverified because this Mac cannot run the Intel probe.

A local probe using a damaged model file failed with an error from TinyASR. The C probe, synthetic clips, raw events, and timing logs are in the local scratch folder `/tmp/agentpier-tinyasr.gQptKF`.

For shipping without Rust, the release process can build and package a universal helper in advance. A local app build can copy that executable into the bundle. Ship the Apache 2.0 TinyASR license and the MIT Silero VAD license, and preserve the upstream credit for YODAS v3.

Decision, 2027-01-01. Mansour approved building the app on `main` now and testing his recordings later. The comparison with Whisper Large v3 Turbo is pending.
