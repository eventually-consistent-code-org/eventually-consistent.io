#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Holds the privacy page to what the built site actually does.   #
# Every host a page loads from has to be named on that page, and #
# every host the page names has to be one a page really loads.   #
##################################################################

# Usage: check-privacy.sh <production_build_dir>
#
# Run it against a PRODUCTION build. A development build leaves the
# counter out, so the page would name a host nothing loads, and this
# script says so.
#
# Also checked, because the same issue asks for them: the 404 page links
# home, to products and to the journal; the footer links the privacy
# page; About and security.txt are still there; and the site's own pages
# set no cookie and store nothing in the browser.
#
# What it can not see: what a third-party script does once it is loaded,
# and what the web host logs. The page dates those as claims.
#
# Exit: 0 all good, 1 something does not match,
#       2 nothing to check (no build, no pages, no privacy page).

set -euo pipefail


# Variables
build="${1:-}"
bad=0

if [ -z "$build" ] || [ ! -d "$build" ]; then
  echo "usage: check-privacy.sh <production_build_dir>... nothing was checked." >&2
  exit 2
fi

privacy="$build/privacy/index.html"
home="$build/index.html"

if [ ! -f "$privacy" ] || [ ! -f "$home" ]; then
  echo "no privacy page or no home page in $build... nothing was checked." >&2
  exit 2
fi

npages="$(find "$build" -name '*.html' | wc -l | tr -d ' ')"
if [ "$npages" -eq 0 ]; then
  echo "no HTML pages in $build... nothing was checked." >&2
  exit 2
fi

note() {
  bad=$((bad + 1))
  echo "WRONG  $1"
}

# The site's own host, from the home page's canonical link
own="$(grep -oE 'rel="?canonical"? href="?https?://[^/" >]+' "$home" | grep -oE '[^/]+$' | head -n 1 || true)"
own="${own:-eventually-consistent.io}"


# Main
echo "checking $npages pages in $build against the privacy page (own host: $own)..."

# Everything a browser fetches without being asked: scripts, images, frames,
# media, stylesheets and hints in <link>, the counter's endpoint, form
# targets, and url(...) in the stylesheets.
loaded="$(
  {
    grep -rhoE '<(script|img|iframe|source|video|audio|embed|track|input)[^>]*[ "]src="?(https?:)?//[^" >]+' "$build" --include='*.html' || true
    grep -rhoE '<object[^>]*[ "]data="?(https?:)?//[^" >]+' "$build" --include='*.html' || true
    grep -rhoE '<link[^>]*rel="?(stylesheet|preload|modulepreload|preconnect|dns-prefetch|prefetch|icon|manifest)[^>]*>' "$build" --include='*.html' | grep -oE 'href="?(https?:)?//[^" >]+' || true
    grep -rhoE 'data-goatcounter="?(https?:)?//[^" >]+' "$build" --include='*.html' || true
    grep -rhoE '<form[^>]*action="?(https?:)?//[^" >]+' "$build" --include='*.html' || true
    grep -rhoE 'url\(["'"'"']?(https?:)?//[^)"'"'"' ]+' "$build" --include='*.css' || true
    grep -rhoE '@import ["'"'"']?(https?:)?//[^"'"'"' ;]+' "$build" --include='*.css' || true
  } | grep -oE '//[^/" >)]+' | sed 's#^//##' | sort -u | grep -vxE "(www\.)?$own" || true
)"

# The hosts the privacy page names, in backticks (rendered as <code>)
named="$(grep -oE '<code>[a-z0-9.-]+\.[a-z]{2,}</code>' "$privacy" | sed -E 's#</?code>##g' | sort -u || true)"

echo "loaded from other hosts: $(echo "$loaded" | tr '\n' ' ')"
echo "named on the privacy page: $(echo "$named" | tr '\n' ' ')"

for h in $loaded; do
  if ! grep -qx "$h" <<< "$named"; then
    note "pages load from $h, and the privacy page does not name it"
  fi
done
for h in $named; do
  if ! grep -qx "$h" <<< "$loaded"; then
    note "the privacy page names $h, and no page loads from it (stale, or this is not a production build)"
  fi
done

# The site's own pages and scripts keep nothing in the browser
stores="$(grep -rlE 'document\.cookie|localStorage|sessionStorage|indexedDB' "$build" --include='*.html' --include='*.js' || true)"
if [ -n "$stores" ]; then
  note "the site's own files touch cookies or browser storage: $(echo "$stores" | sed "s#$build##g" | tr '\n' ' ')"
fi

# 404: the three ways out
notfound="$build/404.html"
if [ ! -f "$notfound" ]; then
  note "there is no 404.html"
else
  # Only the page's own content counts: the header links two of these on
  # every page, so reading the whole file would pass with an empty 404.
  body="$(tr -d '\n' < "$notfound" | grep -oE '<main.*</main>' || true)"
  for path in "/" "/products/" "/posts/"; do
    if ! grep -qE "href=\"?(https?://${own})?${path}[\" >]" <<< "$body"; then
      note "404.html does not offer a link to $path"
    fi
  done
fi

# The footer of an ordinary page links the privacy page
if ! grep -qE "href=\"?(https?://${own})?/privacy/[\" >]" "$home"; then
  note "the home page does not link /privacy/"
fi

for f in about/index.html .well-known/security.txt; do
  if [ ! -f "$build/$f" ]; then
    note "$f is missing from the build"
  fi
done

echo "pages=$npages loaded_hosts=$(echo "$loaded" | sed '/^$/d' | wc -l | tr -d ' ') named_hosts=$(echo "$named" | sed '/^$/d' | wc -l | tr -d ' ') wrong=$bad"

if [ "$bad" -gt 0 ]; then
  echo "the privacy page and the site disagree."
  exit 1
fi

echo "the privacy page matches what the site loads."
exit 0
