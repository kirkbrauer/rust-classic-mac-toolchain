#!/bin/sh
# Build and install the part of LLVM that the toolchain needs: the libraries rustc links, clang
# (it compiles the C library and the start code), lld (pef-ld and code-ld) and a few tools.
#
#   build-llvm.sh LLVM_SOURCE BUILD_DIR INSTALL_DIR
#
# The targets are the host's, PowerPC and M68k. Nothing outside the system is linked in (no
# zstd, zlib, libxml2 or libedit), so that rustc and lld need no library the user may not have.
# Assertions are on, as in the builds the port was tested with: the M68k target is experimental
# and an assertion is how it reports what it cannot compile.
set -eu
src=$(cd "$1" && pwd); build=$2; prefix=$3
case $(uname -m) in
    arm64|aarch64) host_target=AArch64 ;;
    x86_64|amd64) host_target=X86 ;;
    *) echo "unknown machine $(uname -m)" >&2; exit 1 ;;
esac
components="llvm-libraries;llvm-headers;llvm-config;cmake-exports;clang;clang-resource-headers;lld"
components="$components;llvm-ar;llvm-nm;llvm-ranlib;llvm-objcopy;llvm-strip"
# shellcheck disable=SC2086
cmake -G Ninja -S "$src/llvm" -B "$build" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$prefix" \
    -DLLVM_ENABLE_PROJECTS="clang;lld" \
    -DLLVM_TARGETS_TO_BUILD="$host_target;PowerPC" \
    -DLLVM_EXPERIMENTAL_TARGETS_TO_BUILD=M68k \
    -DLLVM_ENABLE_ASSERTIONS=ON \
    -DLLVM_ENABLE_ZSTD=OFF -DLLVM_ENABLE_ZLIB=OFF -DLLVM_ENABLE_LIBXML2=OFF \
    -DLLVM_ENABLE_LIBEDIT=OFF -DLLVM_ENABLE_TERMINFO=OFF -DLLVM_ENABLE_BINDINGS=OFF \
    -DLLVM_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_BENCHMARKS=OFF -DLLVM_INCLUDE_EXAMPLES=OFF \
    -DLLVM_INCLUDE_DOCS=OFF -DCLANG_ENABLE_STATIC_ANALYZER=OFF -DCLANG_ENABLE_ARCMT=OFF \
    -DLLVM_PARALLEL_LINK_JOBS="${LLVM_LINK_JOBS:-2}" \
    -DLLVM_DISTRIBUTION_COMPONENTS="$components" \
    ${LLVM_CMAKE_ARGS:-}
cmake --build "$build" --target distribution
cmake --build "$build" --target install-distribution
"$prefix/bin/llvm-config" --version
"$prefix/bin/pef-ld" --version
"$prefix/bin/code-ld" --version
