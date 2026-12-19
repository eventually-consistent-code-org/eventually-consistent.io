#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# HTTP-checks every external link on the product, About and      #
# privacy pages.                                                 #
# A product page that sends a visitor to a 404 is a broken       #
# promise, so find them before the visitor does.                 #
##################################################################

# Usage: check-links.sh [file.md ...]
#   With no args: content/products/*.md, content/about.md and content/privacy.md.
#
# Three verdicts per link:
#   ok          2xx or 3xx after following redirects
#   unverified  the host refused a script (403, 429, 999); a person has to look
#   BROKEN      anything else, including no DNS and timeouts
#
# Exit: 0 nothing broken, 1 at least one broken link,
#       2 no links found (an empty match is a failure, never a pass).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
ok=0
unverified=0
broken=0

if [ "$#" -gt 0 ]; then
  files=("$@")
else
  files=()
  for f in "$root"/content/products/*.md "$root/content/about.md" "$root/content/privacy.md"; do
    [ -f "$f" ] && files+=("$f")
  done
fi

if [ "${#files[@]}" -eq 0 ]; then
  echo "no content files to read... nothing was checked." >&2
  exit 2
fi

# Only http and https are ever fetched; anything else in the content is
# not a link this script will follow.
urls="$(grep -ohE 'https?://[^ )"<>`]+' "${files[@]}" | sed -e 's/[].,;:]*$//' | sort -u || true)"

if [ -z "$urls" ]; then
  echo "no links found in ${#files[@]} files... nothing was checked." >&2
  exit 2
fi


# Main
echo "checking links in ${#files[@]} files..."

while IFS= read -r u; do

  code="$(curl -sS -L -o /dev/null -m 20 -A 'Mozilla/5.0 (link-check)' -w '%{http_code}' -- "$u" 2>/dev/null || true)"
  code="${code:-000}"

  case "$code" in
    2??|3??)
      ok=$((ok + 1))
      echo "ok          $code  $u"
      ;;
    403|429|999)
      unverified=$((unverified + 1))
      echo "unverified  $code  $u"
      ;;
    *)
      broken=$((broken + 1))
      echo "BROKEN      $code  $u"
      ;;
  esac

done <<< "$urls"

echo "ok=$ok unverified=$unverified broken=$broken"

if [ "$broken" -gt 0 ]; then
  echo "broken links found."
  exit 1
fi

echo "no broken links."
exit 0
