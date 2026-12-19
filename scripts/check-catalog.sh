#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Reads a built site and checks the product pages against each   #
# other: every product page has exactly one card in the catalog, #
# the home page has one flagship and three journal cards, and    #
# every action on a product page goes somewhere.                 #
##################################################################

# Usage: check-catalog.sh <build_dir>
#
# Works from the HTML alone. A product page marks itself with
# data-ec-product, a card with data-ec-card, the flagship with
# data-ec-flagship, an action with data-ec-action. Outbound action
# links are fetched by check-links.sh, not here.
#
# Exit: 0 all good, 1 something is off,
#       2 nothing to check (no build, no catalog, no product pages).

set -euo pipefail


# Variables
build="${1:-}"
bad=0

if [ -z "$build" ] || [ ! -d "$build" ]; then
  echo "usage: check-catalog.sh <build_dir>... nothing was checked." >&2
  exit 2
fi

catalog="$build/products/index.html"
home="$build/index.html"

if [ ! -f "$catalog" ] || [ ! -f "$home" ]; then
  echo "no home page or no catalog in $build... nothing was checked." >&2
  exit 2
fi

# The minifier drops quotes where it can, so both spellings are read
attr() {
  grep -oE "$1=\"?[a-z0-9-]+\"?" "$2" | sed -E "s/^$1=\"?//; s/\"\$//" || true
}

note() {
  bad=$((bad + 1))
  echo "WRONG  $1"
}


# Main
echo "checking the catalog in $build..."

# Every product page Hugo built, by the id it carries
pages=""
for f in "$build"/products/*/index.html; do
  [ -f "$f" ] || continue
  id="$(attr data-ec-product "$f" | head -n 1)"
  [ -n "$id" ] && pages="$pages $id"
done
pages="$(echo "$pages" | tr ' ' '\n' | sed '/^$/d' | sort)"

if [ -z "$pages" ]; then
  echo "no product pages found... nothing was checked." >&2
  exit 2
fi
count="$(echo "$pages" | wc -l | tr -d ' ')"
echo "$count product pages."

# Catalog: each product once, and nothing that has no page
cards="$(attr data-ec-card "$catalog" | sort)"

for id in $pages; do
  n="$(echo "$cards" | grep -cx "$id" || true)"
  if [ "$n" -ne 1 ]; then
    note "catalog shows $id $n times (want 1)"
  fi
done
for id in $(echo "$cards" | sort -u); do
  if ! grep -qx "$id" <<< "$pages"; then
    note "catalog has a card for $id, which has no product page"
  fi
done

# Home: one flagship, cards only for real products, none twice, and the
# flagship is not repeated as a card
flags="$(attr data-ec-flagship "$home")"
nflags="$(echo "$flags" | sed '/^$/d' | wc -l | tr -d ' ')"
if [ "$nflags" -ne 1 ]; then
  note "home has $nflags flagship panels (want 1)"
fi
homecards="$(attr data-ec-card "$home" | sort)"
dupes="$(echo "$homecards" | uniq -d)"
if [ -n "$dupes" ]; then
  note "home shows a product twice: $(echo "$dupes" | tr '\n' ' ')"
fi
for id in $homecards; do
  if ! grep -qx "$id" <<< "$pages"; then
    note "home has a card for $id, which has no product page"
  fi
  if [ "$id" = "$flags" ]; then
    note "home shows the flagship $id again as a card"
  fi
done
njournal="$(grep -o 'ec-card--journal' "$home" | wc -l | tr -d ' ')"
if [ "$njournal" -ne 3 ]; then
  note "home has $njournal journal cards (want 3)"
fi

# Product pages: one h1 each, and an action that points inside the site
# has to land on a file in this build
actions=0
for f in "$build"/products/*/index.html; do
  [ -f "$f" ] || continue
  grep -q 'data-ec-product' "$f" || continue
  h1="$(grep -o '<h1' "$f" | wc -l | tr -d ' ')"
  if [ "$h1" -ne 1 ]; then
    note "${f#"$build"} has $h1 h1 elements (want 1)"
  fi
  href="$(grep -oE '<a [^>]*data-ec-action[^>]*>' "$f" | grep -oE 'href="?[^" >]+' | sed -E 's/^href="?//' | head -n 1 || true)"
  [ -n "$href" ] || continue
  actions=$((actions + 1))
  case "$href" in
    https://*) ;;
    /*)
      target="$build${href%/}/index.html"
      if [ ! -f "$target" ]; then
        note "${f#"$build"} action goes to $href, which is not in this build"
      fi
      ;;
    *)
      note "${f#"$build"} action has an address that is neither https nor a site path: $href"
      ;;
  esac
done

echo "products=$count catalog_cards=$(echo "$cards" | sed '/^$/d' | wc -l | tr -d ' ') home_cards=$(echo "$homecards" | sed '/^$/d' | wc -l | tr -d ' ') flagship=${flags:-none} journal_cards=$njournal actions=$actions wrong=$bad"

if [ "$bad" -gt 0 ]; then
  echo "the catalog does not add up."
  exit 1
fi

echo "the catalog adds up."
exit 0
