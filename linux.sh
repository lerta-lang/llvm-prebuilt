#!/bin/bash
# Builds the archive of a Linux host in its manylinux container, whose glibc is old enough for the
# archive to work on any current distribution. Usage: linux.sh <host>, with docker.
set -euo pipefail

host=${1:?usage: linux.sh <host>}
case $host in
  linux-amd64) image=quay.io/pypa/manylinux2014_x86_64 ;;
  linux-i386) image=quay.io/pypa/manylinux2014_i686 ;;
  linux-arm64) image=quay.io/pypa/manylinux2014_aarch64 ;;
  *) echo "not a Linux host: $host" >&2; exit 1 ;;
esac

root=$(cd "$(dirname "$0")" && pwd)
# The container's Python has the CMake and Ninja that LLVM needs, newer than its system's.
docker run --rm -v "$root:/w" -u "$(id -u):$(id -g)" -e HOME=/tmp "$image" bash -c '
  set -e
  python=/opt/python/cp312-cp312/bin
  $python/python -m venv /tmp/venv
  /tmp/venv/bin/pip install -q cmake ninja
  PATH=/tmp/venv/bin:$PATH /w/build.sh '"$host"
