#!/bin/sh
# Fetches what this library is built with into this folder, and the compiler into `bin`: run it once, and again after `git pull`. Nothing of it is part of this repository.
set -eu; cd "$(dirname "$0")"
get() { # ADDRESS COMMIT FOLDER...: these folders as they were at that commit
  url=$1; at=$2; shift 2; t=$(mktemp -d); git -C "$t" init -q
  git -C "$t" config core.sparseCheckout true; for d in "$@"; do echo "/$d/"; done > "$t/.git/info/sparse-checkout"
  git -C "$t" fetch -q --depth 1 --filter=blob:none "$url" "$at"; git -C "$t" -c advice.detachedHead=false checkout -q FETCH_HEAD
  for d in "$@"; do rm -rf "./$d"; mkdir -p "$(dirname "$d")"; cp -r "$t/$d" "$d"; done; rm -rf "$t"; echo "  $* from $url"; }
compiler() { # ADDRESS SHA-256
  [ "$(cat bin/.is 2>/dev/null)" != "$2" ] || return 0
  [ "$(uname -sm)" = "Linux x86_64" ] || { echo "there is a compiler to fetch for Linux on x86-64 only: this is $(uname -sm)" >&2; exit 1; }
  mkdir -p bin; curl -fsSL --retry 3 -o bin/.tar "$1"; echo "$2  bin/.tar" | sha256sum -c --quiet; tar -xzf bin/.tar -C bin blood; rm -f bin/.tar; echo "$2" > bin/.is; echo "  bin/blood from $1"; }
get https://github.com/anomalyco/blood c28f09053cb2fdabfd3bd6ee6aa8222ad3614309 std pkg/diff pkg/git pkg/verify pkg/walk
compiler https://github.com/anomalyco/blood/releases/download/v0.0.30/blood-0.0.30-linux-x86_64.tar.gz 634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab
echo "ready"
