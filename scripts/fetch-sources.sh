#!/bin/sh
# Fetch the sources named in sources.env: one commit of each, without history.
#
#   fetch-sources.sh DIR [llvm] [sdk] [picolibc] [rust] [libc]     (default: all five)
#
# The checkouts are DIR/llvm, DIR/sdk, DIR/picolibc, DIR/rust and DIR/libc. A variable in the
# environment wins over sources.env, so LLVM_REPO=/path/to/a/clone takes LLVM from a local
# repository. LLVM_PATHS="compiler-rt/lib/builtins libunwind" (any NAME_PATHS) checks out only
# those folders and files, and downloads only their contents.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
dir=$1; shift
[ $# -gt 0 ] || set -- llvm sdk picolibc rust libc
while IFS='=' read -r key value; do
    case $key in ''|'#'*) continue ;; esac
    eval "[ -n \"\${$key:-}\" ] || $key=\$value"
done < "$here/sources.env"
mkdir -p "$dir"
for name in "$@"; do
    upper=$(echo "$name" | tr '[:lower:]' '[:upper:]')
    eval "repo=\$${upper}_REPO rev=\$${upper}_REV paths=\${${upper}_PATHS:-}"
    d=$dir/$name
    if [ -d "$d/.git" ] && [ "$(git -C "$d" rev-parse HEAD 2>/dev/null)" = "$rev" ]; then
        echo "== $name: already at $rev" >&2
        continue
    fi
    echo "== $name: $repo $rev" >&2
    [ ! -e "$d" ] || { echo "$d exists and is not at $rev: remove it first" >&2; exit 1; }
    git init -q "$d"
    git -C "$d" remote add origin "$repo"
    filter=
    if [ -n "$paths" ]; then
        filter=--filter=blob:none
        # shellcheck disable=SC2046
        git -C "$d" sparse-checkout set --no-cone $(for p in $paths; do echo "/$p"; done)
    fi
    n=0
    # shellcheck disable=SC2086
    until git -C "$d" -c protocol.version=2 fetch -q --depth 1 $filter origin "$rev"; do
        n=$((n + 1)); [ $n -lt 4 ] || { echo "cannot fetch $repo $rev" >&2; exit 1; }
        sleep $((n * 10))
    done
    git -C "$d" -c advice.detachedHead=false checkout -q FETCH_HEAD
done
