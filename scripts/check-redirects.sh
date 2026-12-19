#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Walks docs/redirect-manifest.md against a Hugo build. Every    #
# legacy URL has to land on a real page in one hop. A missing    #
# page fails. A redirect that points at another redirect fails.  #
##################################################################

# Usage: check-redirects.sh [build_dir] [today|planned]
#   build_dir  defaults to ./public
#   today      checks the "today" column (default)
#   planned    checks the "after redesign" column; expected to fail until
#              the product pages actually move
#
# Manifest rows look like:
#   | `/projects/cairn/` | `/projects/egad/` | `/products/egad/` | alias |
# A dash in the checked column means "does not exist in this state" and
# the row is skipped, and counted, so a skip is never mistaken for a pass.
#
# Exit: 0 all rows hold, 1 at least one row is broken,
#       2 no rows were read (an empty match is a failure, never a pass).

set -euo pipefail


# Variables
pub="${1:-public}"
mode="${2:-today}"
manifest="$(cd "$(dirname "$0")/.." && pwd)/docs/redirect-manifest.md"
base="https://eventually-consistent.io"
ok=0
bad=0
skipped=0

case "$mode" in
  today)   col=2 ;;
  planned) col=3 ;;
  *) echo "unknown mode: $mode (want today or planned)" >&2; exit 2 ;;
esac

if [ ! -d "$pub" ]; then
  echo "no build directory at $pub... build first." >&2
  exit 2
fi

if [ ! -f "$manifest" ]; then
  echo "no manifest at $manifest" >&2
  exit 2
fi


# Maps a URL path to the file Hugo writes for it
path_to_file() {
  case "$1" in
    */) echo "$pub${1}index.html" ;;
    *)  echo "$pub$1" ;;
  esac
}

# True when the file is a Hugo alias page (a meta refresh, nothing else)
is_alias() {
  grep -q 'http-equiv=\("\)\{0,1\}refresh' "$1"
}

# Where an alias page sends the visitor, as a site-relative path
alias_target() {
  grep -o 'url=[^">]*' "$1" | head -1 | sed -e 's/^url=//' -e "s|^$base||"
}


# Main
echo "checking $manifest ($mode) against $pub..."

while IFS='|' read -r _ src today planned _; do

  src="$(echo "$src" | tr -d ' `')"
  if [ "$col" -eq 2 ]; then dest="$today"; else dest="$planned"; fi
  dest="$(echo "$dest" | tr -d ' `')"

  if [ "$dest" = "-" ] || [ -z "$dest" ]; then
    skipped=$((skipped + 1))
    continue
  fi

  srcfile="$(path_to_file "$src")"
  destfile="$(path_to_file "$dest")"

  # The destination has to be a real page, not a second redirect
  if [ ! -f "$destfile" ]; then
    bad=$((bad + 1))
    echo "MISSING DEST  $src -> $dest"
    continue
  fi

  if [ "${destfile##*.}" = "html" ] && is_alias "$destfile"; then
    bad=$((bad + 1))
    echo "CHAIN  $src -> $dest -> $(alias_target "$destfile")"
    continue
  fi

  # Same path on both sides: the page just has to exist, which it does
  if [ "$src" = "$dest" ]; then
    ok=$((ok + 1))
    continue
  fi

  if [ ! -f "$srcfile" ]; then
    bad=$((bad + 1))
    echo "MISSING SOURCE  $src (should redirect to $dest)"
    continue
  fi

  got="$(alias_target "$srcfile" || true)"
  if [ "$got" != "$dest" ]; then
    bad=$((bad + 1))
    echo "WRONG TARGET  $src -> ${got:-nothing} (want $dest)"
    continue
  fi

  ok=$((ok + 1))

done < <(grep '^| `/' "$manifest")

echo "ok=$ok broken=$bad skipped=$skipped"

if [ $((ok + bad + skipped)) -eq 0 ]; then
  echo "no manifest rows were read... nothing was checked." >&2
  exit 2
fi

if [ "$bad" -gt 0 ]; then
  echo "redirect manifest does not hold."
  exit 1
fi

echo "redirect manifest holds."
exit 0
