# MasterTask — builds

Binaries MasterTask needs that nobody publishes in the shape it requires. Each is built from its upstream's
own source by a workflow in this repository and published as a release asset, so MasterTask verifies them on
exactly the same digest-checked path as every other artifact in its catalog.

| Workflow | Why it exists here |
|---|---|
| [`ffmpeg.yml`](.github/workflows/ffmpeg.yml) | Nobody publishes an **LGPL** ffmpeg for macOS, and no one publishes any ffmpeg for **Windows ARM64** |
| [`whisper.yml`](.github/workflows/whisper.yml) | whisper.cpp publishes no **Windows ARM64** binary |
| [`cuda-linux.yml`](.github/workflows/cuda-linux.yml) | Neither llama.cpp nor whisper.cpp publishes a **Linux CUDA** build; run with a 13.x toolkit it builds the **CUDA 13** ones NVIDIA's Blackwell cards need |
| [`whisper-gpu.yml`](.github/workflows/whisper-gpu.yml) | whisper.cpp publishes no **Vulkan** build (AMD, Intel, NVIDIA through one library) and no **CUDA 13** Windows build |
| [`onnxruntime-linux-gpu.yml`](.github/workflows/onnxruntime-linux-gpu.yml) | ONNX Runtime publishes its **OpenVINO** (Intel) and **MIGraphX** (AMD) Linux providers only as Python wheels; built from the pinned tag against the versions its own CI uses |
| [`sdcpp.yml`](.github/workflows/sdcpp.yml) | stable-diffusion.cpp, the **picture engine**: its Mac build needs **macOS 26**, and it publishes no **Linux CUDA**, **Linux arm64**, **SYCL** or **Windows arm64** build; also **c2patool** (the Content Credentials signer) for **Linux and Windows arm64**, which its maker does not publish |
| [`onnxruntime-windows-gpu.yml`](.github/workflows/onnxruntime-windows-gpu.yml) | ONNX Runtime's **DirectML** and **OpenVINO** Windows builds exist only as NuGet packages; repackaged with their vendors' licence texts after checking NuGet's SHA-512 |

## ffmpeg

### Why this repository is public

**Two reasons, and neither is that anyone is expected to browse it.**

1. **LGPL-2.1-or-later source availability.** MasterTask distributes these binaries publicly. The LGPL asks
   that the corresponding source and *"the scripts used to control compilation and installation"* be
   available. FFmpeg's source is upstream and public; the build recipe is
   [`ffmpeg.sh`](ffmpeg.sh) for macOS and Linux and [`.github/workflows/ffmpeg.yml`](.github/workflows/ffmpeg.yml)
   for Windows, here.
2. **No credential in the publish path.** MasterTask's catalog builder fetches every artifact from a public
   upstream — llama.cpp, whisper.cpp, Hugging Face, Chrome for Testing. ffmpeg was the single exception, and
   that one exception is why a GitHub token had to exist at all. A token expires; a public release does not.

### What is built

`--disable-gpl --disable-nonfree`, static, self-contained. That keeps the build to the LGPL component set —
the licence family written for use inside closed commercial software — and, by construction, drops the
patent-encumbered encoders (x264/x265): **this build cannot encode H.264/H.265.** Decoding through the
native decoders remains, which is what video *ingest* needs.

| Platform | Built | Note |
|---|---|---|
| macOS arm64 · x64 | ✅ | [`ffmpeg.sh`](ffmpeg.sh) since `-r6`; x64 is cross-built on Apple Silicon. macOS 12 or newer |
| Linux x64 · arm64 | ✅ | [`ffmpeg.sh`](ffmpeg.sh) since `-r6`: one static file, for any Linux. It holds musl (MIT), OpenSSL 3 (Apache-2.0) and zlib, unmodified; their licence texts are in the `LICENSE-linux-*.txt` beside it |
| Windows x64 | ✅ | cross-compiled from Linux with mingw-w64, as BtbN does |
| Windows arm64 | ✅ | cross-compiled with **llvm-mingw** (pinned `20260826`), which carries the `aarch64-w64-mingw32` target Ubuntu's mingw-w64 does not. Feasible only because Windows brings its own TLS (schannel) — every other cross target would need a crypto library built for the target |

### `-r6`: macOS and Linux need nothing installed

Up to `-r5` the workflow built all six. Its macOS arm64 program needed Homebrew's X11 libraries, and its Linux programs
needed a recent glibc and OpenSSL 3 as separate packages, so they did not start on a plain Mac, on Debian 12 or on Red
Hat 9. [`ffmpeg.sh`](ffmpeg.sh) builds those four without such needs, and with everything MasterTask asks of ffmpeg; the source is ffmpeg.org's
own `ffmpeg-7.1.1.tar.xz`, whose SHA-256 the script checks. The two Windows programs are `-r5`'s, byte for byte.

```sh
sh ffmpeg.sh linux-x64 ffmpeg-7.1.1.tar.xz ./ffmpeg-linux-x64
```

### How a build is run

The Windows programs (do not publish this workflow's macOS and Linux ones: see `-r6` above):

Actions → **ffmpeg (all platforms, LGPL)** → Run workflow → enter the FFmpeg tag (e.g. `n7.1.1`).
It creates a release tagged `ffmpeg-<version>-lgpl` carrying one asset per platform. GitHub publishes a
sha256 for every asset, so MasterTask verifies these on exactly the same path as every other artifact —
there is no "no digest" exception anywhere in the catalog.
