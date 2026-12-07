#!/bin/bash
# Builds the archive of LLVM, clang and lld for a host, as dist/llvm-<version>-<host>.tar.xz: their
# static libraries, headers and llvm-config, for linking a program with them, and the clang and lld
# that build for that LLVM. Usage: build.sh <host>, where the host is one of HOSTS.
#
# A Linux host builds in its manylinux container, a macOS host on its own system, and a Windows
# host on Linux with llvm-mingw (see .github/workflows/build.yml).
set -euo pipefail

LLVM_VERSION=23.1.7
LLVM_SHA256=dad1251bcc0b96000c6dc68097b571b7de9794cb77c30c0adbd35d297de6923c
LLVM_MINGW_VERSION=20261117
LLVM_MINGW_SHA256=e7a15a49a2ea95e9f3d8a9d0cfabe5052a4b10fb4777cc54de5a8c27b64bb701
HOSTS="linux-amd64 linux-i386 linux-arm64 macos-amd64 macos-arm64 windows-amd64 windows-i386 windows-arm64"

host=${1:?usage: build.sh <host>}
[[ " $HOSTS " == *" $host "* ]] || { echo "unknown host: $host (one of $HOSTS)" >&2; exit 1; }

root=$(cd "$(dirname "$0")" && pwd)
work=$root/work
name=llvm-$LLVM_VERSION-$host
mkdir -p "$work" "$root/dist"

# Downloads the archive at a URL and extracts it in work/ once, as the directory it holds, after
# checking its SHA-256. The directory appears only when it is whole, so that a run cut short is
# done again.
fetch() {
  local url=$1 dir=$2 sha256=$3
  [ -d "$work/$dir" ] && return
  local archive=$work/$(basename "$url") actual
  curl -sSfL -o "$archive" "$url"
  actual=$({ sha256sum "$archive" 2>/dev/null || shasum -a 256 "$archive"; } | cut -d ' ' -f 1)
  if [ "$actual" != "$sha256" ]; then
    rm "$archive"
    echo "bad checksum: $url" >&2
    exit 1
  fi
  rm -rf "$work/extracting"
  mkdir "$work/extracting"
  tar xf "$archive" -C "$work/extracting"
  mv "$work/extracting/$dir" "$work/$dir"
  rm -rf "$work/extracting" "$archive"
}

source_dir=llvm-project-$LLVM_VERSION.src
fetch "https://github.com/llvm/llvm-project/releases/download/llvmorg-$LLVM_VERSION/$source_dir.tar.xz" \
  "$source_dir" "$LLVM_SHA256"
source=$work/$source_dir

# What the shim of Lerta links with, and the clang and lld that build its runtime, with no library
# of the system beyond libc and the C++ library, so that the archive works on any system of its host.
components=(
  llvm-config llvm-headers llvm-libraries
  clang clang-resource-headers clang-headers clang-libraries
  lld lld-headers lldCommon lldELF lldMachO lldCOFF lldMinGW
)
cmake_args=(
  -G Ninja -S "$source/llvm" -B "$work/build-$host"
  -DCMAKE_BUILD_TYPE=Release
  -DCMAKE_INSTALL_PREFIX="$work/$name"
  -DLLVM_ENABLE_PROJECTS="clang;lld"
  -DLLVM_TARGETS_TO_BUILD="X86;AArch64"
  -DLLVM_DISTRIBUTION_COMPONENTS="$(IFS=';'; echo "${components[*]}")"
  # For the shim, a shared library that the static libraries are linked into.
  -DLLVM_ENABLE_PIC=ON
  -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_LIBXML2=OFF
  -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_LIBPFM=OFF
  -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF
  -DLLVM_INCLUDE_DOCS=OFF -DCLANG_INCLUDE_TESTS=OFF -DCLANG_INCLUDE_DOCS=OFF
  -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_ENABLE_ARCMT=OFF
  # Two links at once at most, as each takes gigabytes, and a 32-bit linker has only 4 GB.
  -DLLVM_PARALLEL_LINK_JOBS=2
)

case $host in
  linux-*)
    # The tools, as the container's libstdc++ is newer than old systems have.
    cmake_args+=(-DLLVM_STATIC_LINK_CXX_STDLIB=ON) ;;
  macos-*)
    # The oldest macOS that the arm64 Macs have, which the Intel ones have too.
    cmake_args+=(-DCMAKE_OSX_DEPLOYMENT_TARGET=11.0) ;;
  windows-*)
    case $host in
      windows-amd64) arch=x86_64 ;;
      windows-i386) arch=i686 ;;
      windows-arm64) arch=aarch64 ;;
    esac
    mingw_dir=llvm-mingw-$LLVM_MINGW_VERSION-ucrt-ubuntu-22.04-x86_64
    fetch "https://github.com/mstorsjo/llvm-mingw/releases/download/$LLVM_MINGW_VERSION/$mingw_dir.tar.xz" \
      "$mingw_dir" "$LLVM_MINGW_SHA256"
    mingw=$work/$mingw_dir
    # The tools that the build runs, such as tblgen, LLVM builds for Linux by itself.
    cmake_args+=(
      -DCMAKE_SYSTEM_NAME=Windows
      -DCMAKE_C_COMPILER="$mingw/bin/$arch-w64-mingw32-clang"
      -DCMAKE_CXX_COMPILER="$mingw/bin/$arch-w64-mingw32-clang++"
      -DCMAKE_RC_COMPILER="$mingw/bin/$arch-w64-mingw32-windres"
      -DCMAKE_FIND_ROOT_PATH="$mingw/$arch-w64-mingw32"
      -DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER
      -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY
      -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY
      -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY
      -DLLVM_HOST_TRIPLE="$arch-w64-windows-gnu"
      -DCMAKE_EXE_LINKER_FLAGS="-static"
    ) ;;
esac

cmake "${cmake_args[@]}"
ninja -C "$work/build-$host" install-distribution
cp "$source/llvm/LICENSE.TXT" "$work/$name/"
tar cJf "$root/dist/$name.tar.xz" -C "$work" "$name"
echo "$root/dist/$name.tar.xz"
