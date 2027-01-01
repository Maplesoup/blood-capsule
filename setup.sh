#!/bin/sh
# Fetches what this library is built with into this folder: run it once, and again after `git pull`. Nothing of it is part of this repository.
set -eu; cd "$(dirname "$0")"
get() { # ADDRESS COMMIT FOLDER...: these folders as they were at that commit
  url=$1; at=$2; shift 2; t=$(mktemp -d); git -C "$t" init -q
  git -C "$t" config core.sparseCheckout true; for d in "$@"; do echo "/$d/"; done > "$t/.git/info/sparse-checkout"
  git -C "$t" fetch -q --depth 1 --filter=blob:none "$url" "$at"; git -C "$t" -c advice.detachedHead=false checkout -q FETCH_HEAD
  for d in "$@"; do rm -rf "./$d"; mkdir -p "$(dirname "$d")"; cp -r "$t/$d" "$d"; done; rm -rf "$t"; echo "  $* from $url"; }
get https://github.com/anomalyco/blood c28f09053cb2fdabfd3bd6ee6aa8222ad3614309 std pkg/diff pkg/git pkg/verify pkg/walk
echo "ready"
