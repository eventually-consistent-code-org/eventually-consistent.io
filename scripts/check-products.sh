#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-16           #
########################

##################################################################
# Plays the hostile author against the product rules. Each case  #
# copies the site to a scratch folder, plants one bad page, and  #
# runs a production build. The bad page has to stop the build,   #
# and a private draft has to be missing from every file.         #
##################################################################

# Usage: check-products.sh
#   HUGO=/path/to/hugo picks the binary (default: hugo on PATH). Use the
#   pinned one from .github/workflows/hugo.yml when the result is evidence.
#
# The working tree is never touched; every build happens in a temp folder
# that is removed on the way out.
#
# Exit: 0 every case held, 1 at least one case did not,
#       2 nothing could be checked (no hugo, or the clean site does not build).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
hugo="${HUGO:-hugo}"
canary="ZZCANARY7f3a91"
cases=0
failed=0

if ! command -v "$hugo" >/dev/null 2>&1; then
  echo "hugo not found (looked for: $hugo)... nothing was checked." >&2
  exit 2
fi

work="$(mktemp -d "${TMPDIR:-/tmp}/ec-products.XXXXXX")"
trap 'rm -rf "$work"' EXIT
site="$work/site"
out="$work/out"
log="$work/build.log"


# A clean copy of the site, so one case never sees another's leftovers
fresh() {
  rm -rf "$site" "$out"
  mkdir -p "$site"
  cp -Rf "$root/content" "$root/layouts" "$root/data" "$root/assets" \
         "$root/static" "$root/archetypes" "$root/hugo.toml" "$site/"
}

# Same flags as the deploy workflow. Returns hugo's own exit status.
build() {
  rm -rf "$out"
  HUGO_ENVIRONMENT=production HUGO_ENV=production "$hugo" \
    --source "$site" --themesDir "$root/themes" --destination "$out" \
    --cacheDir "$work/cache" --gc --minify \
    --baseURL "https://eventually-consistent.io/" >"$log" 2>&1 &
  pid=$!

  # A build takes about a second. One that is still going after two
  # minutes has hung, and a hung build is a failed one, said out loud.
  waited=0
  while kill -0 "$pid" 2>/dev/null; do
    if [ "$waited" -ge 120 ]; then
      kill -9 "$pid" 2>/dev/null || true
      wait "$pid" 2>/dev/null || true
      echo "ERROR the build hung and was stopped after 120 seconds" >>"$log"
      echo "       (a build hung and was stopped after 120 seconds)"
      return 124
    fi
    sleep 1
    waited=$((waited + 1))
  done

  wait "$pid"
}

# Plants a product page. $1 file name, $2 visibility, $3 draft, $4 extra
# top-level frontmatter, $5 extra tables.
plant() {
  cat > "$site/content/products/$1.md" <<EOF
+++
title = "Hostile $1 $canary"
date = 2026-12-16T00:00:00Z
summary = "Planted by check-products.sh. $canary"
product_id = "$1"
visibility = "$2"
draft = $3
status = "in-development"
sort_order = 900
${4:-}
${5:-}
+++

Body text $canary.
EOF
}

pass() {
  echo "ok     $1"
}

fail() {
  failed=$((failed + 1))
  echo "FAIL   $1"
  echo "       $2"
}

# The build has to stop, and for the reason named, not for a typo of mine
must_stop() {
  cases=$((cases + 1))
  if build; then
    fail "$1" "the build succeeded; this page would have shipped"
  elif ! grep -q "$2" "$log"; then
    fail "$1" "the build stopped, but not with: $2"
    grep -m 3 'ERROR' "$log" | sed 's/^/       /' || true
  else
    pass "$1"
  fi
}

# The outputs the issue names, plus the page itself: search index, feeds,
# sitemap, both LLM exports and the catalog. The private case below searches
# every file in the build, not only these.
outputs="index.json index.xml sitemap.xml llms.txt llms-full.txt products/index.xml products/index.html"

# What gives a planted page away: its marker text or its address
trace="$canary|zz-canary"


# Main
echo "checking the product rules with $("$hugo" version | cut -d' ' -f1-2)..."

fresh
if ! build; then
  echo "the clean site does not build... nothing was checked." >&2
  tail -n 15 "$log" >&2
  exit 2
fi
echo "clean site builds."

# Control: a public page with the canary. If the search below can not find
# the canary where it IS published, finding nothing later proves nothing.
cases=$((cases + 1))
fresh
plant "zz-canary" "public" "false"
if ! build; then
  fail "control: a public canary page builds" "the build stopped"
  tail -n 5 "$log" | sed 's/^/       /'
else
  missing=""
  for f in $outputs products/zz-canary/index.html; do
    if [ ! -f "$out/$f" ] || ! grep -qE "$trace" "$out/$f"; then
      missing="$missing $f"
    fi
  done
  if [ -n "$missing" ]; then
    fail "control: the canary is findable where it is published" "not found in:$missing"
  else
    pass "control: the canary is findable in every output when the page is public"
  fi
fi

# The hostile case the issue names: private, a draft, and nowhere at all
cases=$((cases + 1))
fresh
plant "zz-canary" "private" "true"
if ! build; then
  fail "a private draft is absent from every output" "the build stopped"
  tail -n 5 "$log" | sed 's/^/       /'
else
  scanned="$(find "$out" -type f | wc -l | tr -d ' ')"
  hits="$(grep -rlE "$trace" "$out" || true)"
  if [ "$scanned" -eq 0 ]; then
    fail "a private draft is absent from every output" "the build wrote no files, so nothing was searched"
  elif [ -n "$hits" ]; then
    fail "a private draft is absent from every output" "found in: $(echo "$hits" | tr '\n' ' ')"
  else
    pass "a private draft is absent from every output ($scanned files searched)"
  fi
fi

fresh
plant "zz-canary" "private" "false"
must_stop "private but not a draft stops the build" "is not public, but the page is not a draft"

fresh
plant "zz-canary" "private" "false" "" "[build]
list = \"never\""
must_stop "private, not a draft, hidden from every list, still stops the build" "is not public, but the page is not a draft"

fresh
cat > "$site/content/products/zz-noid.md" <<EOF
+++
title = "No id $canary"
date = 2026-12-16T00:00:00Z
+++
EOF
must_stop "a page in products/ with no product_id stops the build" "needs product_id"

fresh
plant "zz-canary" "public" "false"
sed -i.bak 's/^product_id = .*/product_id = "egad"/' "$site/content/products/zz-canary.md"
must_stop "a duplicate product_id stops the build" "duplicate product_id"

fresh
plant "zz-canary" "public" "false" "featured = true"
must_stop "a second featured product stops the build" "more than one featured product"

fresh
plant "zz-canary" "public" "false" "logo = \"img/products/not-on-disk.png\""
must_stop "a logo that is not on disk stops the build" "is not a file under assets"

fresh
plant "zz-canary" "public" "false"
sed -i.bak 's/^status = .*/status = "shipping-soon"/' "$site/content/products/zz-canary.md"
must_stop "an unknown status stops the build" "unknown status"

fresh
plant "zz-canary" "public" "false" "category = \"miscellaneous\""
must_stop "an unknown category stops the build" "unknown category"

fresh
plant "zz-canary" "public" "false" "repo = \"http://example.com/plain-http\""
must_stop "a source link that is not https stops the build" "has to be an https"

for bad in "javascript:alert(1)" "data:text/html,x" "//evil.example/x" "http://example.com/"; do
  fresh
  plant "zz-canary" "public" "false" "" "[primary_action]
label = \"Try\"
url = \"$bad\""
  must_stop "an action pointing at $bad stops the build" "primary_action url"
done

# An action may point inside the site, but only at a page that exists
fresh
plant "zz-canary" "public" "false" "" "[primary_action]
label = \"Read\"
url = \"/products/zz-private/\""
must_stop "an action pointing at a product that is not built stops the build" "primary_action url"

fresh
plant "zz-canary" "public" "false"
sed -i.bak 's/^status = .*/status = "available"/' "$site/content/products/zz-canary.md"
must_stop "available with no way to get it stops the build" "there is no primary_action"

# Links INTO a private product, from pages that are themselves public
fresh
plant "zz-canary" "private" "true"
cat > "$site/content/posts/zz-linker.md" <<EOF
+++
title = "Links to a private product"
date = 2026-12-16T00:00:00Z
+++

See [the secret one](/products/zz-canary/).
EOF
must_stop "a post linking a private product stops the build" "is not a page in this build"

fresh
plant "zz-canary" "private" "true"
cat > "$site/content/posts/zz-tagger.md" <<EOF
+++
title = "Names a private product"
date = 2026-12-16T00:00:00Z
products = ["zz-canary"]
+++

Words.
EOF
must_stop "a post naming a private product id stops the build" "is not a public product"

fresh
plant "zz-canary" "private" "true"
cat > "$site/content/products/zz-guide.md" <<EOF
+++
title = "Guide to a private product"
date = 2026-12-16T00:00:00Z
doc_for = "zz-canary"
+++

Words.
EOF
must_stop "a guide for a private product stops the build" "is not a public product"

echo "cases=$cases failed=$failed"

if [ "$cases" -eq 0 ]; then
  echo "no cases ran... nothing was checked." >&2
  exit 2
fi

if [ "$failed" -gt 0 ]; then
  echo "the product rules did not hold."
  exit 1
fi

echo "the product rules held."
exit 0
