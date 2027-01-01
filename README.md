# onnxinference

The GStreamer **`onnxinference`** element (gst-plugins-bad's onnx plugin,
`libgstonnx.so`) packaged as a **standalone `.deb`**.

## Why
`gstreamer1.0-plugins-bad` bundles ~250 plugins; installing it pulls a **~283-package
codec dependency chain** (svt-av1, openal, srt, …). The `onnxinference` element only
needs the GStreamer core/base/bad *libraries* + ONNX Runtime. This repo extracts just
`libgstonnx.so` and repackages it, so the image installs the element **without** that
chain.

## Depends (only)
`libgstreamer1.0-0 (>=1.28)`, `libgstreamer-plugins-base1.0-0 (>=1.28)`,
`libgstreamer-plugins-bad1.0-0 (>=1.28)`, `libonnxruntime<ver>` (which transitively
pulls abseil/protobuf/onnx/xnnpack/re2/cpuinfo — ONNX Runtime's own runtime).
The versions are taken at build time from sid's `gstreamer1.0-plugins-bad` (its entries for
these four libraries), and the onnxruntime one is checked against the library the plugin
links: sid moves on (0.1.1 said `libonnxruntime1.23`; sid replaced it with 1.32 and removed
1.23, which broke every image build), so rebuild (a new `v*` tag) when it does.

> These 1.28 libraries live in Debian **sid** (trixie ships 1.26). The car image
> installs the GStreamer 1.28 core/base from sid (`apt -t sid`) and then this `.deb`.

## Build / release
Push a `v*` tag → CI (native arm64 runner) extracts `libgstonnx.so` from sid's
plugins-bad, builds `gstreamer1.0-onnxinference_<ver>_arm64.deb`, and attaches it to
the GitHub Release. `build-deb.sh` runs the same steps locally.
