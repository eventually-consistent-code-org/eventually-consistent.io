#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Makes sure the component fixture never ships. It is a review   #
# page for the design system, and a production build that        #
# contains it has leaked a draft.                                #
##################################################################

# Usage: check-fixture-absent.sh [build_dir]
#   build_dir  defaults to ./public (a PRODUCTION build, no -D)
#
# Two things have to be true:
#   1. the fixture source still exists and is still a draft, otherwise
#      "absent from the build" would pass for the wrong reason
#   2. nothing in the build carries the fixture's marker or its route
#
# Exit: 0 fixture exists as a draft and is absent from the build,
#       1 it leaked, 2 the check could not look (no build, no fixture).

set -euo pipefail


# Variables
pub="${1:-public}"
root="$(cd "$(dirname "$0")/.." && pwd)"
fixture="$root/content/fixture.md"
marker="data-ec-fixture"


if [ ! -d "$pub" ]; then
  echo "no build directory at $pub... build first." >&2
  exit 2
fi

# A build with no HTML in it is not a build; an empty match is a failure
pages="$(find "$pub" -name '*.html' | wc -l | tr -d ' ')"
if [ "$pages" -eq 0 ]; then
  echo "no html under $pub... nothing was checked." >&2
  exit 2
fi

if [ ! -f "$fixture" ]; then
  echo "fixture source missing at $fixture... the check has nothing to guard." >&2
  exit 2
fi

if ! grep -qE '^draft[[:space:]]*=[[:space:]]*true' "$fixture"; then
  echo "LEAK RISK  $fixture is not marked draft = true" >&2
  exit 1
fi


# Main
echo "looking for the fixture in $pages pages under $pub..."

leaked=0

if [ -e "$pub/fixture" ]; then
  leaked=$((leaked + 1))
  echo "LEAK  route exists: $pub/fixture"
fi

hits="$(grep -rl -- "$marker" "$pub" || true)"
if [ -n "$hits" ]; then
  leaked=$((leaked + 1))
  echo "LEAK  marker $marker found in:"
  echo "$hits"
fi

# The feeds and indexes are where a hidden page usually escapes
for f in sitemap.xml index.xml index.json llms.txt llms-full.txt; do
  if [ -f "$pub/$f" ] && grep -q -- '/fixture/' "$pub/$f"; then
    leaked=$((leaked + 1))
    echo "LEAK  /fixture/ listed in $f"
  fi
done

if [ "$leaked" -gt 0 ]; then
  echo "fixture leaked into the build."
  exit 1
fi

echo "fixture is a draft and is not in the build."
exit 0
