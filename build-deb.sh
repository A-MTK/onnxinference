#!/usr/bin/env bash
# Extract the GStreamer onnx plugin (libgstonnx.so) from Debian's gstreamer1.0-plugins-bad
# and repackage it as a STANDALONE .deb. Run inside a debian:sid environment (native 1.28
# apt) — no sudo, no extra sources. Installing the result pulls only the GStreamer
# core/base/bad *libraries* + ONNX Runtime, not plugins-bad's ~283-package codec chain.
set -euo pipefail
VER="${1:-0}"
ARCH="$(dpkg --print-architecture)"
MA="$(dpkg-architecture -qDEB_HOST_MULTIARCH)"      # e.g. aarch64-linux-gnu
GSTDIR="usr/lib/${MA}/gstreamer-1.0"

apt-get update -qq
apt-get download gstreamer1.0-plugins-bad
DEB="$(ls gstreamer1.0-plugins-bad_*_"${ARCH}".deb | head -1)"

rm -rf extract pkg
dpkg-deb -x "$DEB" extract
test -f "extract/${GSTDIR}/libgstonnx.so" || { echo "libgstonnx.so not in the package"; exit 1; }
mkdir -p "pkg/${GSTDIR}" pkg/DEBIAN
cp "extract/${GSTDIR}/libgstonnx.so" "pkg/${GSTDIR}/"

cat > pkg/DEBIAN/control <<CTRL
Package: gstreamer1.0-onnxinference
Version: ${VER}
Architecture: ${ARCH}
Maintainer: A-MTK <noreply@example.com>
Section: libs
Priority: optional
Depends: libgstreamer1.0-0 (>= 1.28), libgstreamer-plugins-base1.0-0 (>= 1.28), libgstreamer-plugins-bad1.0-0 (>= 1.28), libonnxruntime1.23
Description: Standalone GStreamer onnxinference element
 The onnx plugin (libgstonnx.so) extracted from gstreamer1.0-plugins-bad, so installing
 it pulls only the GStreamer core/base/bad libraries + ONNX Runtime, not the full
 plugins-bad codec dependency chain (~283 packages).
CTRL
dpkg-deb --build --root-owner-group pkg "gstreamer1.0-onnxinference_${VER}_${ARCH}.deb"
echo "== built gstreamer1.0-onnxinference_${VER}_${ARCH}.deb =="
dpkg-deb -I "gstreamer1.0-onnxinference_${VER}_${ARCH}.deb" | sed -n '/Depends/p'
