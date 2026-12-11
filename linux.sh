#!/bin/bash
# Builds the archive of a Linux host in its container: a manylinux one, whose glibc is old enough
# for the archive to work on any current distribution, or, for a musl host, an Alpine one.
# Usage: linux.sh <host>, with docker.
set -euo pipefail

host=${1:?usage: linux.sh <host>}
root=$(cd "$(dirname "$0")" && pwd)

case $host in
  linux-amd64|linux-arm64)
    [ "$host" = linux-amd64 ] && arch=x86_64 || arch=aarch64
    # The container's Python has the CMake and Ninja that LLVM needs, newer than its system's.
    docker run --rm -v "$root:/w" -u "$(id -u):$(id -g)" -e HOME=/tmp \
      "quay.io/pypa/manylinux2014_$arch" bash -c '
      set -e
      python=/opt/python/cp312-cp312/bin
      $python/python -m venv /tmp/venv
      /tmp/venv/bin/pip install -q cmake ninja
      PATH=/tmp/venv/bin:$PATH /w/build.sh '"$host" ;;
  linux-musl-*)
    # Alpine 3.25, whose packages are installed as root; so the build runs as root too, and gives
    # what it wrote to the user afterwards.
    image=alpine@sha256:69447917796609cfd4bc55d0e4989e311549510ca3c5ee4eb768e25dce5f78bc
    docker run --rm -v "$root:/w" "$image" sh -c '
      set -e
      apk add -q bash build-base cmake samurai python3 linux-headers musl-dev curl xz tar
      trap "chown -R '"$(id -u):$(id -g)"' /w/work /w/dist" EXIT
      /w/build.sh '"$host" ;;
  *) echo "not a Linux host: $host" >&2; exit 1 ;;
esac
