#!/usr/bin/env bash
# Get the pinned Strata source, add our patch, build the engine and prepare Python. Nothing outside this folder is changed.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
COMMIT=64056e7d70b1a39ab2a69bb5bb33896e881a7bfd
SHA=8575ccd318619d923f2dad97541c6580d1d24d6f2443e5267a599ca80838a1c4
say() { printf '\n== %s\n' "$*"; }
stop() { printf '\nStopped: %s\n' "$*" >&2; exit 1; }

say "Checking this computer"
[ "$(uname -s)-$(uname -m)" = Linux-x86_64 ] || stop "this setup needs Linux on a 64-bit Intel or AMD processor."
for c in curl tar patch python3 g++ cmake ninja nvidia-smi sha256sum; do command -v "$c" >/dev/null || missing="${missing:-} $c"; done
[ -z "${missing:-}" ] || stop "please install:$missing (Ubuntu: sudo apt install build-essential cmake ninja-build python3-venv curl patch)"
NVCC="${NVCC:-$(command -v nvcc || ls -d /usr/local/cuda/bin/nvcc 2>/dev/null || true)}"
[ -x "$NVCC" ] || stop "the NVIDIA CUDA Toolkit was not found. Install version 13.1 from https://developer.nvidia.com/cuda-downloads, or set NVCC=/path/to/nvcc."
mapfile -t gpus < <(nvidia-smi --query-gpu=name,memory.total,compute_cap --format=csv,noheader,nounits)
printf '%s\n' "${gpus[@]}"
[ "${#gpus[@]}" -ge 2 ] || stop "two NVIDIA cards are needed; found ${#gpus[@]}."
archs=$(nvidia-smi --query-gpu=compute_cap --format=csv,noheader | head -2 | tr -d '. ' | sort -u | paste -sd';')
[ "$archs" = 86 ] || echo "Note: only RTX 30 cards (compute 8.6) have been tested. Yours: $archs. It may not start; please report what happens."
ram=$(awk '/MemTotal/{print int($2/1048576)}' /proc/meminfo)
[ "$ram" -ge 58 ] || echo "Note: this was made for 64 GB of RAM and you have $ram GB. It will probably not load."

say "Getting the Strata source (commit ${COMMIT:0:8})"
mkdir -p build
[ -f build/strata.tar.gz ] && echo "$SHA  build/strata.tar.gz" | sha256sum -c --quiet 2>/dev/null || {
  curl -fL --retry 3 "https://codeload.github.com/Niko1221/Strata/tar.gz/$COMMIT" -o build/strata.part && mv build/strata.part build/strata.tar.gz; }
echo "$SHA  build/strata.tar.gz" | sha256sum -c --quiet || stop "the source does not match its checksum. Delete build/strata.tar.gz and try again."
rm -rf build/strata && mkdir build/strata
tar -xzf build/strata.tar.gz -C build/strata --strip-components=1
patch -s -p1 -d build/strata < patches/nemochonk-dual-gpu.patch
patch -s -p1 -d build/strata < patches/nemochonk-dual-gpu-perf.patch
echo "Patch added."

say "Building the engine"
cmake -S build/strata/engine/src/nemochonk -B build/engine -G Ninja -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_CUDA_COMPILER="$NVCC" -DCMAKE_CUDA_ARCHITECTURES="$archs" > build/configure.log 2>&1 || { tail -20 build/configure.log; stop "configuring failed (build/configure.log)."; }
cmake --build build/engine -j "${JOBS:-4}" --target ncx > build/build.log 2>&1 || { grep -m10 -i error build/build.log; stop "the build failed (build/build.log)."; }
mkdir -p bin && cp build/engine/ncx bin/strata-nemochonk

say "Preparing Python"
[ -x .venv/bin/python ] || python3 -m venv .venv
.venv/bin/python -m pip install -q --disable-pip-version-check -r build/strata/terminal/requirements.txt psutil
say "Done. Next: ./download.sh"
