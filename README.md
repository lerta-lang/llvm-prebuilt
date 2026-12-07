# llvm-prebuilt

LLVM, clang and lld, built for each host that [Lerta](https://github.com/lerta-lang/lerta) runs on, for the compiler's own LLVM: the library that builds Lerta's programs without a clang of the user's.

Each release holds `llvm-<version>-<host>.tar.xz` for these hosts, and `SHA256SUMS`:

- `linux-amd64`, `linux-i386`, `linux-arm64`
- `macos-amd64`, `macos-arm64`
- `windows-amd64`, `windows-i386`, `windows-arm64`

An archive holds:

- **Libraries:** the static libraries of LLVM, clang and lld, their headers and `llvm-config`.
- **Tools:** the `clang` and `lld` of that LLVM.

It is built for the X86 and AArch64 targets only, without zlib, zstd or libxml2:

- **Linux:** it needs glibc 2.17, as it is built in a manylinux2014 container.
- **macOS:** it needs macOS 11.
- **Windows:** it is built with [llvm-mingw](https://github.com/mstorsjo/llvm-mingw), for its libc++ and UCRT.

## Building

`build.sh <host>` builds an archive in `dist/`. It builds a Linux host with `linux.sh <host>` in its container with docker, a macOS host on that Mac, and a Windows host on Linux. [build.yml](.github/workflows/build.yml) builds all of them for each push to main, and [release.yml](.github/workflows/release.yml) releases those of a commit when it is tagged `<LLVM version>-<revision>`, within the 90 days that they last.

## License

The scripts are under the MIT or Apache 2.0 license, as Lerta is. LLVM is under the Apache 2.0 license with LLVM exceptions, whose text each archive holds in `LICENSE.TXT`.
