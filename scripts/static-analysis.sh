#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Lints the checks themselves: shellcheck over the shell         #
# scripts, pylint and pycodestyle over the Python ones. A check  #
# with a bug in it is worse than no check.                       #
##################################################################

# Usage: static-analysis.sh
#   Settings come from pylintrc and tox.ini at the top of the repo.
#   Versions this was last run clean with: shellcheck 0.12.0,
#   pylint 4.2.0, pycodestyle 2.15.0 (2026-12-19).
#
# Exit: 0 clean, 1 at least one finding,
#       2 nothing could be linted (a linter is missing, or no files).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
failed=0

for tool in shellcheck pylint pycodestyle; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool not found... nothing was linted." >&2
    exit 2
  fi
done

shell_files=("$root"/scripts/*.sh)
python_files=("$root"/scripts/*.py)
if [ ! -f "${shell_files[0]}" ] || [ ! -f "${python_files[0]}" ]; then
  echo "found no scripts to lint... nothing was linted." >&2
  exit 2
fi


# Main
echo "linting ${#shell_files[@]} shell scripts and ${#python_files[@]} python scripts..."

if shellcheck "${shell_files[@]}"; then
  echo "ok     shellcheck"
else
  failed=$((failed + 1))
  echo "FAIL   shellcheck"
fi

if pylint --rcfile "$root/pylintrc" --score n "${python_files[@]}"; then
  echo "ok     pylint"
else
  failed=$((failed + 1))
  echo "FAIL   pylint"
fi

if pycodestyle --config "$root/tox.ini" "${python_files[@]}"; then
  echo "ok     pycodestyle"
else
  failed=$((failed + 1))
  echo "FAIL   pycodestyle"
fi

echo "shell=${#shell_files[@]} python=${#python_files[@]} failed=$failed"

if [ "$failed" -gt 0 ]; then
  echo "the checks have lint findings."
  exit 1
fi

echo "the checks are lint clean."
exit 0
