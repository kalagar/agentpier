# TinyASR runtime

The bundled `tinyasr-transcribe` is a macOS 15+ executable for arm64 and x86_64.
With `-` as the recording it reads 16 kHz mono float samples on stdin and prints
the words while they are spoken.
Gorge bundles the executable as-is, so regular builds and installs need no Rust.
To rebuild it, check out [TinyASR](https://github.com/dkaraush/tinyasr) at
`82df8aaa266baacd80f54f80459028dd24e55b31` and run the following from the Gorge checkout.
This build uses Rust 1.95.0 and requires both macOS targets.

```bash
upstream=/path/to/tinyasr
assets="$PWD/composer/Support/TinyASR"
tmp="$(mktemp -d)"
for arch in arm64 x86_64; do
    target="${arch/arm64/aarch64}-apple-darwin"
    MACOSX_DEPLOYMENT_TARGET=15.0 cargo build --manifest-path "$upstream/Cargo.toml" \
        --release --no-default-features --features std,c-api --target "$target"
    clang -arch "$arch" -mmacosx-version-min=15.0 -O2 -Wall -Wextra -Werror \
        -I "$upstream/include" "$assets/transcribe.c" "$upstream/target/$target/release/libtinyasr.a" \
        -framework AudioToolbox -framework CoreFoundation -o "$tmp/tinyasr-$arch"
done
lipo -create "$tmp/tinyasr-arm64" "$tmp/tinyasr-x86_64" -output "$assets/tinyasr-transcribe"
strip -S "$assets/tinyasr-transcribe"
codesign --force --sign - --timestamp=none "$assets/tinyasr-transcribe"
```

TinyASR by dkaraush and contributors, and the Telegram Messenger TinyASR
models, are distributed under Apache 2.0. The models were trained primarily on
[ESPnet YODAS v3](https://huggingface.co/datasets/espnet/yodas3), licensed
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The dataset card lists
source credits. Voice activity detection uses [Silero VAD](https://github.com/snakers4/silero-vad)
under the MIT license.
