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

# The Depends are plugins-bad's own entries for the libraries this plugin links -- never
# written here by hand: sid moves on (onnxruntime 1.23 -> 1.32 removed libonnxruntime1.23
# from the archive, and a hard-coded "libonnxruntime1.23" made every image build fail).
PARENT_DEPS="$(dpkg-deb -f "$DEB" Depends | tr ',' '\n' | sed 's/^ *//')"
dep() {   # the parent's entry for package name $1 (regex), exactly one
    local got
    got="$(printf '%s\n' "$PARENT_DEPS" | grep -E "^($1)( |$)" || true)"
    [ "$(printf '%s' "$got" | grep -c .)" = 1 ] || { echo "plugins-bad Depends: no single $1 entry: '$got'"; exit 1; }
    printf '%s' "$got"
}
# plugins-bad pins its own library to its exact build ("= 1.28.10-3+b2"); this plugin only
# links it, so any build of that upstream version or later will do -- an exact pin would
# break the next image build the day sid rebuilds plugins-bad
BAD="$(dep 'libgstreamer-plugins-bad1\.0-0' | sed -E 's/\(= ([0-9][0-9.]*)[^)]*\)/(>= \1)/')"
DEPS="$(dep 'libgstreamer1\.0-0'), $(dep 'libgstreamer-plugins-base1\.0-0'), ${BAD}, $(dep 'libonnxruntime[0-9.]+')"
# the onnxruntime package must be the one whose library the plugin links (its soname)
SONAME="$(objdump -p "pkg/${GSTDIR}/libgstonnx.so" | awk '/NEEDED/ && /libonnxruntime/ {print $2}')"
ORT="$(dep 'libonnxruntime[0-9.]+' | cut -d' ' -f1)"
test -n "$SONAME" || { echo "libgstonnx.so links no libonnxruntime"; exit 1; }
case "$SONAME" in
    libonnxruntime.so.${ORT#libonnxruntime}*) ;;
    *) echo "plugin links $SONAME but plugins-bad depends on $ORT"; exit 1;;
esac
echo "== Depends: $DEPS (plugin links $SONAME)"

cat > pkg/DEBIAN/control <<CTRL
Package: gstreamer1.0-onnxinference
Version: ${VER}
Architecture: ${ARCH}
Maintainer: A-MTK <noreply@example.com>
Section: libs
Priority: optional
Depends: ${DEPS}
Description: Standalone GStreamer onnxinference element
 The onnx plugin (libgstonnx.so) extracted from gstreamer1.0-plugins-bad, so installing
 it pulls only the GStreamer core/base/bad libraries + ONNX Runtime, not the full
 plugins-bad codec dependency chain (~283 packages).
CTRL
dpkg-deb --build --root-owner-group pkg "gstreamer1.0-onnxinference_${VER}_${ARCH}.deb"
echo "== built gstreamer1.0-onnxinference_${VER}_${ARCH}.deb =="
dpkg-deb -I "gstreamer1.0-onnxinference_${VER}_${ARCH}.deb" | sed -n '/Depends/p'
