#!/bin/sh
# Builds ffmpeg for macOS and Linux: LGPL only, and needing nothing on the machine it runs on but the system itself.
#
#   sh ffmpeg.sh <darwin-arm64|darwin-x64|linux-arm64|linux-x64> <ffmpeg-7.1.1.tar.xz> <output file> [jobs]
#
# The Mac builds run on a Mac with Apple's command-line tools; the Linux ones in Docker. The Windows builds are
# `.github/workflows/ffmpeg.yml`'s: they need only Windows.
#
# WHY NOT THAT WORKFLOW FOR ALL SIX (2026-12-26): its Mac arm64 build picked up the runner's Homebrew X11 libraries and
# does not start on a Mac without them, and its Linux builds need glibc 2.35 or 2.38 and OpenSSL 3 as separate packages,
# so they do not start on Debian 12, on Red Hat 9 or in a slim container. Two things differ here: `--disable-autodetect`
# names every library instead of taking what the builder happens to have, and the Linux program is one static file (musl,
# OpenSSL and zlib inside).
set -eu
target=$1 src=$2 out=$3 jobs=${4:-4}
want=733984395e0dbbe5c046abda2dc49a5544e7e0e1e2366bba849222ae9e3a03b1 # ffmpeg.org/releases/ffmpeg-7.1.1.tar.xz
got=$( (sha256sum "$src" 2>/dev/null || shasum -a 256 "$src") | cut -d' ' -f1)
[ "$got" = "$want" ] || { echo "not ffmpeg 7.1.1's official source: $got" >&2; exit 1; }

common="--disable-gpl --disable-nonfree --disable-doc --disable-debug --disable-shared --enable-static --disable-x86asm
  --disable-autodetect --enable-pthreads --enable-zlib --enable-iconv --disable-ffplay --disable-ffprobe"

if [ "${target%%-*}" = linux ] && [ -z "${IN_DOCKER:-}" ]; then
  arch=arm64; [ "$target" = linux-x64 ] && arch=amd64
  here=$(cd "$(dirname "$0")" && pwd); srcdir=$(cd "$(dirname "$src")" && pwd); outdir=$(cd "$(dirname "$out")" && pwd)
  exec docker run --rm --platform "linux/$arch" -e IN_DOCKER=1 -v "$here:/recipe:ro" -v "$srcdir:/src:ro" -v "$outdir:/out" \
    alpine:3.22 sh /recipe/ffmpeg.sh "$target" "/src/$(basename "$src")" "/out/$(basename "$out")" "$jobs"
fi

work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
case $target in
darwin-*)
  export MACOSX_DEPLOYMENT_TARGET=12.0 # the oldest macOS the product runs on
  set -- --enable-securetransport --enable-audiotoolbox --enable-videotoolbox --enable-avfoundation --enable-bzlib --extra-libs=-liconv
  if [ "$target" = darwin-x64 ]; then
    export CFLAGS="-arch x86_64" LDFLAGS="-arch x86_64"
    set -- "$@" --arch=x86_64 --enable-cross-compile --target-os=darwin
  fi ;;
linux-*)
  apk add -q build-base pkgconf linux-headers openssl-dev openssl-libs-static zlib-dev zlib-static
  # musl gives a thread 128 KB of stack; ffmpeg's decoders want what glibc gives.
  set -- --enable-openssl --enable-v4l2-m2m --pkg-config-flags=--static --extra-ldflags="-static -Wl,-z,stack-size=8388608" ;;
*) echo "unknown target $target" >&2; exit 1 ;;
esac
tar xJf "$src" -C "$work" --strip-components=1
cd "$work"
# shellcheck disable=SC2086
./configure --prefix="$work/out" $common "$@" >configure.log 2>&1 || { tail -30 configure.log ffbuild/config.log; exit 1; }
grep '^License' configure.log
make -j"$jobs" ffmpeg >make.log 2>&1 || { tail -40 make.log; exit 1; }
cp ffmpeg "$out"
echo "built $target: $(wc -c <"$out") bytes"
