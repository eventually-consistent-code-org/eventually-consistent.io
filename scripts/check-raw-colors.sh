#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# "Read a token, never a hex value." This is the part that       #
# checks. A raw color anywhere but the tokens file means a       #
# second source of truth just got started.                       #
##################################################################

# Usage: check-raw-colors.sh [css_dir]
#   css_dir  defaults to assets/css/extended
#
# Looks for #hex and rgb()/rgba()/hsl() values in every stylesheet except:
#   00-tokens.css   where colors are supposed to be named
#   90-legacy-*     old styling carried over as-is, on its way out
#
# Exit: 0 no raw colors, 1 found some, 2 nothing to check.

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
dir="${1:-$root/assets/css/extended}"
pattern='#[0-9a-fA-F]{3,8}([^0-9a-zA-Z_-]|$)|(rgb|hsl)a?\('

checked=0
found=0


if [ ! -d "$dir" ]; then
  echo "no stylesheet directory at $dir..." >&2
  exit 2
fi


# Main
echo "looking for raw colors in $dir..."

for f in "$dir"/*.css; do

  [ -f "$f" ] || continue
  name="$(basename "$f")"

  case "$name" in
    00-tokens.css|90-legacy-*) echo "skip  $name"; continue ;;
  esac

  checked=$((checked + 1))

  # grep exits 1 on no match, which is the good case here
  hits="$(grep -nE -- "$pattern" "$f" || true)"

  if [ -n "$hits" ]; then
    found=$((found + 1))
    echo "RAW   $name"
    echo "$hits"
  else
    echo "ok    $name"
  fi

done

echo "checked=$checked with_raw_colors=$found"

# No stylesheet looked at is a failure, never a pass
if [ "$checked" -eq 0 ]; then
  echo "nothing was checked." >&2
  exit 2
fi

if [ "$found" -gt 0 ]; then
  echo "raw colors found; name them in 00-tokens.css."
  exit 1
fi

echo "every color comes from a token."
exit 0
