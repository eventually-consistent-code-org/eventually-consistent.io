#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Every check, one command. Give it a production build and it    #
# runs the lot, says which held and which did not, and exits     #
# with one answer. This is what the pull request workflow runs.  #
##################################################################

# Usage: check-all.sh <production-build>
#   HUGO=/path/to/hugo picks the binary for the checks that build scratch
#   copies (default: hugo on PATH).
#   SKIP="links browser" leaves checks out by name. A skipped check is
#   printed as skipped and counted, never passed quietly.
#
# The names: static outputs posts local-links catalog privacy redirects
#            contrast raw-colors fixture products journal secrets cost
#            mockups infra deploy links browser
#
# A check that could not run (its own exit 2: a tool missing, nothing to
# look at) is not a pass. It makes the whole run exit 2.
#
# Exit: 0 every check held, 1 at least one did not,
#       2 at least one could not run, or no build was given.

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
build="${1:-}"
skip=" ${SKIP:-} "
held=0
failed=0
blocked=0
skipped=0

if [ -z "$build" ] || [ ! -f "$build/index.html" ]; then
  echo "usage: check-all.sh <production-build>   (no index.html in: ${build:-nothing given})" >&2
  exit 2
fi
build="$(cd "$build" && pwd)"

log="$(mktemp "${TMPDIR:-/tmp}/ec-check-all.XXXXXX")"
trap 'rm -f "$log"' EXIT

# Runs one check. $1 name, the rest is the command.
run() {
  name="$1"
  shift

  case "$skip" in
    *" $name "*)
      skipped=$((skipped + 1))
      printf '%-12s skipped (asked to)\n' "$name"
      return
      ;;
  esac

  status=0
  "$@" >"$log" 2>&1 || status=$?
  # The last line that carries numbers is the check's own summary
  summary="$(grep -E '[a-z_]+=[0-9]' "$log" | tail -n 1 || true)"
  if [ -z "$summary" ]; then
    summary="$(tail -n 1 "$log")"
  fi

  if [ "$status" -eq 0 ]; then
    held=$((held + 1))
    printf '%-12s ok       %s\n' "$name" "$summary"
  elif [ "$status" -eq 2 ]; then
    blocked=$((blocked + 1))
    printf '%-12s BLOCKED  could not run (exit 2)\n' "$name"
    tail -n 6 "$log" | sed 's/^/             /'
  else
    failed=$((failed + 1))
    printf '%-12s FAIL     exit %s  %s\n' "$name" "$status" "$summary"
    tail -n 25 "$log" | sed 's/^/             /'
  fi
}


# Main
echo "running every check against $build..."

run static      "$root/scripts/static-analysis.sh"
run outputs     python3 "$root/scripts/check-outputs.py" "$build"
run posts       python3 "$root/scripts/check-posts.py" "$build"
run local-links python3 "$root/scripts/check-local-links.py" "$build"
run catalog     "$root/scripts/check-catalog.sh" "$build"
run privacy     "$root/scripts/check-privacy.sh" "$build"
run redirects   "$root/scripts/check-redirects.sh" "$build" planned
run contrast    python3 "$root/scripts/check-contrast.py"
run raw-colors  "$root/scripts/check-raw-colors.sh"
run fixture     "$root/scripts/check-fixture-absent.sh" "$build"
run products    "$root/scripts/check-products.sh"
run journal     "$root/scripts/check-journal.sh"
run secrets     "$root/scripts/check-secrets.sh"
run cost        python3 "$root/scripts/estimate-cost.py" --check "$root/docs/cost.md"
run mockups     python3 "$root/scripts/check-mockups.py" "$build"
run infra       "$root/scripts/check-infra.sh" "$build"
run deploy      "$root/scripts/check-deploy.sh"
run links       "$root/scripts/check-links.sh"
run browser     "$root/scripts/check-browser.sh"

echo "held=$held failed=$failed blocked=$blocked skipped=$skipped"

if [ $((held + failed + blocked)) -eq 0 ]; then
  echo "every check was skipped... nothing was checked." >&2
  exit 2
fi

if [ "$failed" -gt 0 ]; then
  echo "at least one check did not hold."
  exit 1
fi

if [ "$blocked" -gt 0 ]; then
  echo "at least one check could not run, so this is not a pass."
  exit 2
fi

echo "every check held."
exit 0
