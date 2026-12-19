#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Looks for secrets (keys, tokens, passwords) with gitleaks.     #
# This repository is public, so one that lands here is out for   #
# good. In a git checkout the whole history is read; in a plain  #
# copy of the files, the files are.                              #
##################################################################

# Usage: check-secrets.sh
#   GITLEAKS=/path/to/gitleaks picks the binary (default: gitleaks on PATH).
#
# It starts with a control: a key-shaped string is made up on the spot,
# planted in a scratch folder, and gitleaks has to find it. A scanner that
# can not find a planted key proves nothing by finding nothing here.
# The made-up string never touches this repository.
#
# Exit: 0 nothing found, 1 something that looks like a secret,
#       2 nothing could be checked (no gitleaks, the control was not
#         found, or the scan itself failed).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
gitleaks="${GITLEAKS:-gitleaks}"
# gitleaks answers 1 for "found" and for "broke". Asking for 3 on a find
# keeps the two apart.
found=3

if ! command -v "$gitleaks" >/dev/null 2>&1; then
  echo "gitleaks not found (looked for: $gitleaks)... nothing was checked." >&2
  exit 2
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/ec-secrets.XXXXXX")"
trap 'rm -rf "$work"' EXIT


# Main
echo "looking for secrets with gitleaks $("$gitleaks" version)..."

# Control: sixteen random letters and digits behind a real-looking prefix
mkdir -p "$work/control"
shape="$(LC_ALL=C tr -dc 'A-Z2-7' < /dev/urandom | head -c 16 || true)"
printf 'aws_access_key_id = AKIA%s\n' "$shape" > "$work/control/settings.ini"
status=0
"$gitleaks" dir "$work/control" --no-banner --no-color --redact --exit-code "$found" >"$work/control.log" 2>&1 || status=$?
if [ "$status" -ne "$found" ]; then
  echo "control: gitleaks did not find a planted key (exit $status)... nothing was checked." >&2
  tail -n 5 "$work/control.log" >&2
  exit 2
fi
echo "control: a planted key is found."

# The real thing
status=0
if git -C "$root" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  mode="history"
  "$gitleaks" git "$root" --no-banner --no-color --redact --exit-code "$found" >"$work/scan.log" 2>&1 || status=$?
else
  mode="files"
  "$gitleaks" dir "$root" --no-banner --no-color --redact --exit-code "$found" >"$work/scan.log" 2>&1 || status=$?
fi

if [ "$status" -eq "$found" ]; then
  # --redact keeps the secret itself out of this output
  cat "$work/scan.log"
  echo "mode=$mode found=yes"
  echo "something that looks like a secret is in the $mode."
  exit 1
fi

if [ "$status" -ne 0 ]; then
  echo "the scan itself failed (exit $status)... nothing was checked." >&2
  tail -n 10 "$work/scan.log" >&2
  exit 2
fi

# gitleaks says how much it read; a scan that read nothing is not a pass
if ! grep -qE '(commits scanned|scanned ~?[0-9])' "$work/scan.log"; then
  echo "gitleaks did not say what it scanned... nothing was checked." >&2
  tail -n 10 "$work/scan.log" >&2
  exit 2
fi

grep -E '(commits scanned|scanned ~?[0-9])' "$work/scan.log" | sed 's/^.*INF /  /'
echo "mode=$mode found=no"
echo "no secrets found in the $mode."
exit 0
