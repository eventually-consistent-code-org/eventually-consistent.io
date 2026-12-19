#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Plays the author on publishing day. Each case copies the site  #
# to a scratch folder, plants a post, runs a production build    #
# and looks at what a reader would get: home, the journal, the   #
# product page, the feeds and the search index. No template is   #
# edited in any case, which is the point.                        #
##################################################################

# Usage: check-journal.sh
#   HUGO=/path/to/hugo picks the binary (default: hugo on PATH). Use the
#   pinned one from .github/workflows/hugo.yml when the result is evidence.
#
# The working tree is never touched; every build happens in a temp folder
# that is removed on the way out.
#
# Exit: 0 every case held, 1 at least one case did not,
#       2 nothing could be checked (no hugo, no python3, or the clean site
#         does not build).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
hugo="${HUGO:-hugo}"
canary="ZZJOURNAL4c81e7"
cases=0
failed=0

for tool in "$hugo" python3; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool not found... nothing was checked." >&2
    exit 2
  fi
done

work="$(mktemp -d "${TMPDIR:-/tmp}/ec-journal.XXXXXX")"
trap 'rm -rf "$work"' EXIT
site="$work/site"
out="$work/out"
log="$work/build.log"

# Dates relative to the moment this runs, so "new" is always newer than the
# newest real post and "future" is always still ahead.
stamp() {
  python3 -c "import datetime, sys; print((datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=int(sys.argv[1]))).strftime('%Y-%m-%dT%H:%M:%SZ'))" "$1"
}
recent="$(stamp -2)"
earlier="$(stamp -3)"
future="$(stamp 720)"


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

# Plants a post. $1 slug, $2 date, $3 extra frontmatter lines, $4 body.
plant() {
  cat > "$site/content/posts/$1.md" <<EOF
+++
title = "Planted $1 $canary"
date = $2
${3:-}
+++

${4:-Body of $1 $canary.}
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

# The posts on a built page, in the order a reader meets them
cards() {
  grep -o 'data-ec-post=[^ >]*' "$1" | sed 's/^data-ec-post=//; s/"//g' || true
}

# Builds, or records the failure and says so
built() {
  if build; then
    return 0
  fi
  fail "$1" "the build stopped"
  grep -m 3 'ERROR' "$log" | sed 's/^/       /' || true
  return 1
}

# The build has to stop, and for the reason named
must_stop() {
  cases=$((cases + 1))
  if build; then
    fail "$1" "the build succeeded; this post would have shipped"
  elif ! grep -q "$2" "$log"; then
    fail "$1" "the build stopped, but not with: $2"
    grep -m 3 'ERROR' "$log" | sed 's/^/       /' || true
  else
    pass "$1"
  fi
}

# A planted post must be in no file at all. $1 case name, $2 what to look for.
must_be_absent() {
  cases=$((cases + 1))
  if ! built "$1"; then
    return
  fi
  scanned="$(find "$out" -type f | wc -l | tr -d ' ')"
  hits="$(grep -rlE "$2" "$out" || true)"
  if [ "$scanned" -eq 0 ]; then
    fail "$1" "the build wrote no files, so nothing was searched"
  elif [ -n "$hits" ]; then
    fail "$1" "found in: $(echo "$hits" | sed "s|$out/||" | tr '\n' ' ')"
  else
    pass "$1 ($scanned files searched)"
  fi
}

# Every output a published post should reach
outputs="index.html posts/index.html index.xml posts/index.xml index.json sitemap.xml llms.txt llms-full.txt"


# Main
echo "checking the journal with $("$hugo" version | cut -d' ' -f1-2)..."

fresh
if ! build; then
  echo "the clean site does not build... nothing was checked." >&2
  tail -n 15 "$log" >&2
  exit 2
fi
clean_order="$(cards "$out/posts/index.html")"
clean_home="$(cards "$out/index.html")"
total="$(echo "$clean_order" | grep -c . || true)"
if [ "$total" -eq 0 ]; then
  echo "found no posts on the clean journal page... nothing was checked." >&2
  exit 2
fi
newest_real="$(echo "$clean_order" | head -n 1)"
oldest_real="$(echo "$clean_order" | tail -n 1)"
echo "clean site builds: $total posts, newest $newest_real."

# ---- A new post, published the ordinary way -------------------------
# This is also the control for the absent cases below: if the canary can
# not be found where it IS published, finding nothing later proves nothing.
cases=$((cases + 1))
name="a new post reaches home, the journal, its product page, the feeds and the search index"
fresh
plant "zz-new" "$recent" 'products = ["tagmanager"]
category = "engineering"
excerpt = "Excerpt line '"$canary"'-EXCERPT."
summary = "Summary line."'
if built "$name"; then
  missing=""
  for f in $outputs products/tagmanager/index.html posts/zz-new/index.html; do
    if [ ! -f "$out/$f" ] || ! grep -qE "$canary|zz-new" "$out/$f"; then
      missing="$missing $f"
    fi
  done
  if [ -n "$missing" ]; then
    fail "$name" "not found in:$missing"
  else
    pass "$name"
  fi
fi

cases=$((cases + 1))
name="the new post is first on home and leads the journal"
if [ -f "$out/index.html" ]; then
  home_first="$(cards "$out/index.html" | head -n 1)"
  journal_first="$(cards "$out/posts/index.html" | head -n 1)"
  home_count="$(cards "$out/index.html" | grep -c . || true)"
  if [ "$home_first" != "/posts/zz-new/" ] || [ "$journal_first" != "/posts/zz-new/" ]; then
    fail "$name" "home starts with ${home_first:-nothing}, the journal with ${journal_first:-nothing}"
  elif [ "$home_count" -ne 3 ]; then
    fail "$name" "home shows $home_count posts, not 3"
  else
    pass "$name"
  fi
else
  fail "$name" "there is no home page to look at"
fi

cases=$((cases + 1))
name="its card shows the excerpt and the category label"
if [ -f "$out/index.html" ] && grep -q "$canary-EXCERPT" "$out/index.html" \
   && grep -q "Engineering" "$out/posts/index.html" \
   && ! grep -q "Summary line" "$out/index.html"; then
  pass "$name"
else
  fail "$name" "home does not carry the excerpt, or shows the summary beside it"
fi

cases=$((cases + 1))
name="the baseline check lets a new post through as new"
if [ -d "$out/posts" ] && python3 "$root/scripts/check-posts.py" "$out" >"$work/posts.log" 2>&1 \
   && grep -q "^new      /posts/zz-new/" "$work/posts.log"; then
  pass "$name"
else
  fail "$name" "check-posts.py did not pass it as new"
  tail -n 3 "$work/posts.log" 2>/dev/null | sed 's/^/       /' || true
fi

# ---- Excerpt falls back to summary, then to the start of the body ----
cases=$((cases + 1))
name="with no excerpt the card shows the summary"
fresh
plant "zz-new" "$recent" 'summary = "Summary line '"$canary"'-SUMMARY."'
if built "$name"; then
  if grep -q "$canary-SUMMARY" "$out/index.html"; then
    pass "$name"
  else
    fail "$name" "home does not carry the summary"
  fi
fi

cases=$((cases + 1))
name="with neither the card shows the start of the post"
fresh
plant "zz-new" "$recent" "" "Opening words $canary-BODY of the post."
if built "$name"; then
  if grep -q "$canary-BODY" "$out/index.html"; then
    pass "$name"
  else
    fail "$name" "home does not carry the start of the body"
  fi
fi

# ---- What must never be published -----------------------------------
fresh
plant "zz-future" "$future"
must_be_absent "a future-dated post is in no output" "$canary|zz-future"

fresh
plant "zz-draft" "$recent" "draft = true"
must_be_absent "a draft post is in no output" "$canary|zz-draft"

fresh
plant "zz-expired" "$earlier" "expiryDate = $recent"
must_be_absent "an expired post is in no output" "$canary|zz-expired"

# ---- Editing an old post never makes it new -------------------------
cases=$((cases + 1))
name="editing an old post does not move it"
fresh
oldest_file="$site/content/posts/$(basename "$oldest_real").md"
if [ ! -f "$oldest_file" ]; then
  fail "$name" "could not find the oldest post's file ($oldest_file)"
else
  # lastmod set to today, the way an edit would be recorded
  sed -i.bak "s/^date = .*/&\\
lastmod = $recent/" "$oldest_file"
  rm -f "$oldest_file.bak"
  if built "$name"; then
    if [ "$(cards "$out/posts/index.html")" != "$clean_order" ] || [ "$(cards "$out/index.html")" != "$clean_home" ]; then
      fail "$name" "the order on the journal or on home changed"
    elif ! grep -q "Updated" "$out$oldest_real/index.html"; then
      fail "$name" "the post does not say it was updated"
    else
      pass "$name"
    fi
  fi
fi

# ---- A featured post never takes the first place --------------------
cases=$((cases + 1))
name="a featured post is second, the newest still leads, nothing shows twice"
fresh
sed -i.bak "s/^date = .*/&\\
featured = true/" "$oldest_file"
rm -f "$oldest_file.bak"
if built "$name"; then
  order="$(cards "$out/posts/index.html")"
  first="$(echo "$order" | sed -n 1p)"
  second="$(echo "$order" | sed -n 2p)"
  unique="$(echo "$order" | sort -u | grep -c . || true)"
  shown="$(echo "$order" | grep -c . || true)"
  if [ "$first" != "$newest_real" ] || [ "$second" != "$oldest_real" ]; then
    fail "$name" "first is $first, second is $second"
  elif [ "$shown" -ne "$total" ] || [ "$unique" -ne "$total" ]; then
    fail "$name" "$shown cards for $total posts, $unique of them different"
  elif ! grep -q "Featured" "$out/posts/index.html"; then
    fail "$name" "nothing says Featured"
  else
    pass "$name"
  fi
fi

# ---- Two posts with one timestamp: the same order every build --------
cases=$((cases + 1))
name="two posts with the same timestamp keep one fixed order"
fresh
plant "zz-tie-a" "$earlier"
plant "zz-tie-b" "$earlier"
if built "$name"; then
  one="$(cards "$out/posts/index.html" | grep 'zz-tie' | tr '\n' ' ')"
  build || true
  two="$(cards "$out/posts/index.html" | grep 'zz-tie' | tr '\n' ' ')"
  # Z to A by file path, the rule written in journal/posts.html
  if [ "$one" != "/posts/zz-tie-b/ /posts/zz-tie-a/ " ] || [ "$one" != "$two" ]; then
    fail "$name" "first build: $one second build: $two"
  else
    pass "$name"
  fi
fi

# ---- More posts than fit on a page -----------------------------------
cases=$((cases + 1))
name="a long journal paginates with real links and loses no post"
fresh
i=1
while [ "$i" -le 12 ]; do
  plant "zz-old-$i" "2020-01-$(printf '%02d' "$i")T00:00:00Z"
  i=$((i + 1))
done
if built "$name"; then
  expected=$((total + 12))
  if [ ! -f "$out/posts/page/2/index.html" ]; then
    fail "$name" "there is no second page"
  else
    all="$(cat "$out/posts/index.html" "$out"/posts/page/[2-9]/index.html | grep -o 'data-ec-post=[^ >]*' | sort)"
    shown="$(echo "$all" | grep -c . || true)"
    unique="$(echo "$all" | sort -u | grep -c . || true)"
    if [ "$shown" -ne "$expected" ] || [ "$unique" -ne "$expected" ]; then
      fail "$name" "$shown cards across the pages for $expected posts, $unique of them different"
    elif ! grep -q 'href=[^ >]*/posts/page/2/' "$out/posts/index.html"; then
      fail "$name" "page 1 has no link to page 2"
    elif ! grep -q 'rel=prev' "$out/posts/page/2/index.html"; then
      fail "$name" "page 2 has no link back"
    else
      pass "$name ($expected posts over the pages)"
    fi
  fi
fi

# ---- A product page lists posts by id, never by a matching word ------
cases=$((cases + 1))
name="a post that only mentions a product by name is not listed on its page"
fresh
plant "zz-namedrop" "$recent" 'tags = ["tagmanager"]' "TagManager TagManager tagmanager $canary."
sed -i.bak "s/^title = .*/title = \"TagManager tips $canary\"/" "$site/content/posts/zz-namedrop.md"
rm -f "$site/content/posts/zz-namedrop.md.bak"
if built "$name"; then
  if grep -qE "$canary|zz-namedrop" "$out/products/tagmanager/index.html"; then
    fail "$name" "the product page lists it"
  else
    pass "$name"
  fi
fi

# ---- Frontmatter that is present and wrong stops the build -----------
fresh
plant "zz-bad" "$recent" 'category = "miscellany"'
must_stop "an unknown category stops the build" "unknown category"

fresh
plant "zz-bad" "$recent" 'products = "tagmanager"'
must_stop "products as a bare string stops the build" "products has to be a list"

fresh
plant "zz-bad" "$recent" 'featured = "yes"'
must_stop "featured that is not true or false stops the build" "featured has to be true or false"

fresh
plant "zz-bad" "$recent" 'excerpt = 42'
must_stop "an excerpt that is not text stops the build" "excerpt has to be text"

# ---- Old addresses never collide --------------------------------------
fresh
plant "zz-bad" "$recent" 'aliases = ["/about/"]'
must_stop "an alias that is a real page's address stops the build" "is already the address of a page"

# Hugo reads an alias with no leading slash from the post's own folder
# (content-management/urls in its docs), so "../about" is /about/ again.
fresh
plant "zz-bad" "$recent" 'aliases = ["../about"]'
must_stop "the same address reached by a relative alias still stops the build" "is already the address of a page"

fresh
plant "zz-one" "$recent" 'aliases = ["/zz-old-address/"]'
plant "zz-two" "$earlier" 'aliases = ["/zz-old-address/"]'
must_stop "two posts claiming one alias stops the build" "is claimed by two pages"

echo "cases=$cases failed=$failed"

if [ "$cases" -eq 0 ]; then
  echo "no cases ran... nothing was checked." >&2
  exit 2
fi

if [ "$failed" -gt 0 ]; then
  echo "the journal did not hold."
  exit 1
fi

echo "the journal held."
exit 0
