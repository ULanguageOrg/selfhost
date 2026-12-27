# U Selfhost — Build the U Compiler from Source

The U compiler bootstraps from Python to native binary through a 4-stage pipeline:

1. **Python generates C** — the Python compiler (`u2c`) compiles `compiler.u` to C
2. **gcc builds the native binary** — standard C11, no special toolchain
3. **Smoke test** — the binary compiles a test program
4. **Package** — tar.gz + sha256 for distribution

## Prerequisites

- Python 3.10+ (for stage 1 only — the output is pure C)
- gcc or clang
- zlib, pcre2, libtommath (optional — built from source if missing)

## Quick Build

```bash
./bootstrap.sh
```

Produces `build/u` (or `build/u.exe` on Windows).

## Build for Specific Platforms

### Linux x86_64

```bash
sudo apt-get install -y gcc zlib1g-dev libpcre2-dev
./bootstrap.sh
```

### Linux ARM64 (cross-compile from x86_64)

```bash
sudo apt-get install -y gcc-aarch64-linux-gnu
./bootstrap.sh --cc=aarch64-linux-gnu-gcc --target=linux-arm64
```

### macOS (Apple Silicon or Intel)

```bash
brew install pcre2 zlib libtommath
./bootstrap.sh
```

### macOS Universal (fat binary)

```bash
./bootstrap.sh --target=macos-x64
./bootstrap.sh --target=macos-arm64
lipo -create build/u-macos-x64 build/u-macos-arm64 -output build/u-macos-universal
```

### Windows (cross-compile from Linux)

```bash
sudo apt-get install -y gcc-mingw-w64-x86-64
./bootstrap.sh --cc=x86_64-w64-mingw32-gcc --target=windows-x64
```

### Cosmopolitan (runs on any OS)

```bash
mkdir -p /tmp/cosmocc && cd /tmp/cosmocc
wget -q https://cosmo.zip/pub/cosmocc/cosmocc.zip && unzip -q cosmocc.zip
cd -
./bootstrap.sh --cc=/tmp/cosmocc/bin/cosmocc --target=cosmo --extra-flags="-DPXR_NO_SODIUM -DPXR_NO_PCRE2"
```

## Repository Structure

```
selfhost/
  bootstrap.sh          — main build script
  compiler/             — git submodule: ULanguageOrg/compiler
  runtime/              — git submodule: ULanguageOrg/runtime
  .github/workflows/
    release.yml         — GitHub Actions: build all platforms on tag push
```

## How bootstrap.sh Works

```
compiler/U/compiler/u2c/  (Python)
         │
         ▼  python3 -c "from u2c.cli import main; ..."
  build/compiler.c  +  build/u_runtime.h
         │
         ▼  gcc -Os -DPX_SELFHOST ...
  build/u  (native binary)
         │
         ▼  ./build/u test.u
  "ok"  (smoke test passes)
```

The Python compiler is used once to generate C. After that, the native binary is self-contained — no Python needed at runtime.
