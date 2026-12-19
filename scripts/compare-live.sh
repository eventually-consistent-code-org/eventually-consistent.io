#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Compares every text file in a Hugo build against the live site #
# byte for byte. Answers "is live the same as source?" with a    #
# count instead of a hunch.                                      #
##################################################################

# Usage: compare-live.sh [build_dir] [base_url]
#   build_dir  defaults to ./public
#   base_url   defaults to https://eventually-consistent.io
#
# The build has to match how CI builds or the diff means nothing: the
# pinned Hugo Extended from .github/workflows/hugo.yml, --gc --minify,
# and the production baseURL. A newer local Hugo will show differences
# that are the compiler's, not the site's.
#
# Exit: 0 everything identical, 1 something differs or will not fetch,
#       2 nothing to compare (an empty match is a failure, never a pass).

set -euo pipefail


# Variables
pub="${1:-public}"
base="${2:-https://eventually-consistent.io}"
base="${base%/}"
same=0
differ=0
err=0


if [ ! -d "$pub" ]; then
  echo "no build directory at $pub... build first." >&2
  exit 2
fi

tmp="$(mktemp -t ec-live.XXXXXX)"
trap 'rm -f "$tmp"' EXIT

# Text outputs only. Images ride along with the commit that added them and
# fetching all of them proves nothing the HTML does not.
files="$(cd "$pub" && find . -type f \( -name '*.html' -o -name '*.xml' \
  -o -name '*.json' -o -name '*.txt' -o -name '*.css' -o -name '*.js' \) \
  | sed 's|^\./||' | sort)"

if [ -z "$files" ]; then
  echo "no text files under $pub... nothing was compared." >&2
  exit 2
fi


# Main
echo "comparing $pub against $base..."

while IFS= read -r f; do

  # curl failing outright (DNS, timeout) is an error row, not a silent skip
  code="$(curl -sS -m 20 -o "$tmp" -w '%{http_code}' "$base/$f" 2>/dev/null || echo "ERR")"

  if [ "$code" != "200" ]; then
    err=$((err + 1))
    echo "HTTP $code  $f"
    continue
  fi

  if cmp -s "$pub/$f" "$tmp"; then
    same=$((same + 1))
  else
    differ=$((differ + 1))
    echo "DIFF  $f  build=$(wc -c < "$pub/$f" | tr -d ' ') live=$(wc -c < "$tmp" | tr -d ' ')"
  fi

done <<< "$files"

echo "identical=$same different=$differ http_errors=$err"

if [ "$differ" -gt 0 ] || [ "$err" -gt 0 ]; then
  echo "live and build disagree."
  exit 1
fi

echo "live matches the build."
exit 0
