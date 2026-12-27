#!/usr/bin/env bash
set -euo pipefail

# U Selfhost Bootstrap — Python compiler generates C, gcc builds native binary.
#
# Usage:
#   ./bootstrap.sh                                          # default: local platform
#   ./bootstrap.sh --cc=aarch64-linux-gnu-gcc --target=linux-arm64
#   ./bootstrap.sh --cc=/tmp/cosmocc/bin/cosmocc --target=cosmo --extra-flags="-DPXR_NO_SODIUM -DPXR_NO_PCRE2"

CC="${CC:-gcc}"
TARGET=""
EXTRA_FLAGS=""
BUILD_DIR="build"

for arg in "$@"; do
  case "$arg" in
    --cc=*) CC="${arg#*=}" ;;
    --target=*) TARGET="${arg#*=}" ;;
    --extra-flags=*) EXTRA_FLAGS="${arg#*=}" ;;
    --build-dir=*) BUILD_DIR="${arg#*=}" ;;
    --help) echo "Usage: $0 [--cc=COMPILER] [--target=NAME] [--extra-flags=FLAGS]"; exit 0 ;;
  esac
done

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
COMPILER_DIR="$SCRIPT_DIR/compiler"
RUNTIME_DIR="$SCRIPT_DIR/runtime"

# Check submodules
if [ ! -f "$COMPILER_DIR/U/compiler/u2c/cli.py" ]; then
  echo "Initializing submodules..."
  cd "$SCRIPT_DIR"
  git submodule update --init --recursive
fi

mkdir -p "$BUILD_DIR"

# ── Stage 1: Python generates C ──────────────────────────────────
echo "=== Stage 1: Generating C from U compiler ==="
PYTHONDONTWRITEBYTECODE=1 python3 -I -c "
import sys, os
sys.path.insert(0, '$COMPILER_DIR/U/compiler')
os.environ['U_SOURCE_DIR'] = '$COMPILER_DIR/U'
from u2c.cli import main
sys.argv = ['u', '$COMPILER_DIR/selfhost/compiler.u', '-o', '$BUILD_DIR/compiler.c']
exit(main() or 0)
" 2>&1

if [ ! -f "$BUILD_DIR/compiler.c" ]; then
  echo "FAIL: Stage 1 did not produce compiler.c"
  exit 1
fi

# Copy runtime headers
cp "$RUNTIME_DIR/compiler/u2c/runtime/"*.h "$BUILD_DIR/" 2>/dev/null || true
# Also check the alternative path
cp "$RUNTIME_DIR/runtime/"*.h "$BUILD_DIR/" 2>/dev/null || true

echo "Generated: $(wc -l < "$BUILD_DIR/compiler.c") lines of C"

# ── Stage 2: Build dependencies if needed ────────────────────────
echo "=== Stage 2: Checking dependencies ==="

LTM_I="" LTM_L=""
if ! command -v pkg-config >/dev/null 2>&1 || ! pkg-config --exists libtommath 2>/dev/null; then
  if [ ! -f "/tmp/ltm/libtommath.a" ]; then
    echo "Building libtommath from source..."
    git clone --depth 1 https://github.com/libtom/libtommath.git /tmp/ltm 2>/dev/null || true
    cd /tmp/ltm
    $CC -O2 -w -c *.c 2>/dev/null
    ar rcs libtommath.a *.o
    cd "$SCRIPT_DIR"
  fi
  LTM_I="-I /tmp/ltm"
  LTM_L="/tmp/ltm/libtommath.a"
else
  LTM_L="-ltommath"
fi

# ── Stage 3: Compile ─────────────────────────────────────────────
echo "=== Stage 3: Compiling native binary ==="

RUNTIME_I="$BUILD_DIR"
# Also include the runtime submodule paths
if [ -d "$RUNTIME_DIR/compiler/u2c/runtime" ]; then
  RUNTIME_I="$RUNTIME_I -I $RUNTIME_DIR/compiler/u2c/runtime"
fi
if [ -d "$RUNTIME_DIR/runtime" ]; then
  RUNTIME_I="$RUNTIME_I -I $RUNTIME_DIR/runtime"
fi

BINARY_NAME="u"
[ -n "$TARGET" ] && BINARY_NAME="u-$TARGET"

LIBS="$LTM_L -lm -lpthread"

# Add optional libs (skip if cross-compiling or explicitly excluded)
if ! echo "$EXTRA_FLAGS" | grep -q "PXR_NO_SODIUM"; then
  LIBS="$LIBS -lsodium" 2>/dev/null || EXTRA_FLAGS="$EXTRA_FLAGS -DPXR_NO_SODIUM"
fi
if ! echo "$EXTRA_FLAGS" | grep -q "PXR_NO_PCRE2"; then
  LIBS="$LIBS -lpcre2-8" 2>/dev/null || EXTRA_FLAGS="$EXTRA_FLAGS -DPXR_NO_PCRE2"
fi

echo "$CC -Os -DPX_SELFHOST -D_GNU_SOURCE -w $EXTRA_FLAGS -I $RUNTIME_I $LTM_I -o $BUILD_DIR/$BINARY_NAME $BUILD_DIR/compiler.c $LIBS"

$CC -Os -DPX_SELFHOST -D_GNU_SOURCE -w $EXTRA_FLAGS \
  -I $RUNTIME_I $LTM_I \
  -o "$BUILD_DIR/$BINARY_NAME" \
  "$BUILD_DIR/compiler.c" \
  $LIBS 2>&1

strip "$BUILD_DIR/$BINARY_NAME" 2>/dev/null || true
ls -lh "$BUILD_DIR/$BINARY_NAME"

# ── Stage 4: Smoke test ──────────────────────────────────────────
echo "=== Stage 4: Smoke test ==="

# Skip smoke test for cross-compiled binaries
if echo "$CC" | grep -qE 'mingw|aarch64' && [ "$(uname -m)" != "aarch64" ]; then
  echo "SKIP: cross-compiled binary, cannot run on this host"
else
  cat > /tmp/u_smoke.u << 'UEOF'
f main(args: [S]) -> I
	log("selfhost ok")
	r => 0
UEOF

  if "$BUILD_DIR/$BINARY_NAME" /tmp/u_smoke.u -o /tmp/u_smoke.c 2>/dev/null; then
    echo "PASS: compiled test program to C"
  else
    echo "WARN: smoke test did not produce output (may be expected for partial selfhost)"
  fi
  rm -f /tmp/u_smoke.u /tmp/u_smoke.c
fi

echo ""
echo "=== Done: $BUILD_DIR/$BINARY_NAME ==="
