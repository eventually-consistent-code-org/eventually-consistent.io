#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Opens the site in a real browser and uses it the way a reader  #
# would. Builds two scratch copies (the site a visitor gets,     #
# with three posts planted, and one with drafts on for the       #
# fixture page), serves both on this machine and runs the tests  #
# in tests/browser/ against them.                                #
##################################################################

# Usage: check-browser.sh [playwright arguments...]
#   HUGO=/path/to/hugo picks the binary (default: hugo on PATH).
#   PORT=8140 is where the visitor's site is served; the fixture site
#   takes the next one up. Both listen on 127.0.0.1 only.
#   BROWSERS="chromium firefox webkit iphone android" picks what to test
#   in (default: chromium). The last two are phones, touch included.
#   SITE_URL=https://<host> tests that running site instead of a build,
#   through serve-host.py. The tests that need planted posts or the
#   fixture page are left out then, and the run says so.
#
# The working tree is never built into: every build happens in a temp
# folder that is removed on the way out. The one thing written here is
# tests/browser/node_modules, from the lockfile, the first time.
#
# Exit: 0 every test passed, 1 at least one did not,
#       2 nothing could be tested (a tool is missing, a port is taken,
#         a build failed, a server did not start).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
hugo="${HUGO:-hugo}"
port="${PORT:-8140}"
browsers="${BROWSERS:-chromium}"
site_url="${SITE_URL:-}"
fixture_port=$((port + 1))
tests="$root/tests/browser"
new_mark="ZZBROWSERNEW5d2e"
hidden_mark="ZZBROWSERHIDDEN9a41"

for tool in "$hugo" node npm npx python3; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool not found... nothing was tested." >&2
    exit 2
  fi
done

work="$(mktemp -d "${TMPDIR:-/tmp}/ec-browser.XXXXXX")"
servers=""

# shellcheck disable=SC2329  # called by the trap on the line after it
tidy() {
  for pid in $servers; do
    kill "$pid" 2>/dev/null || true
    wait "$pid" 2>/dev/null || true
  done
  rm -rf "$work"
}
trap tidy EXIT

# Dates relative to now, so "new" is the newest post and "future" is ahead
stamp() {
  python3 -c "import datetime, sys; print((datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(hours=int(sys.argv[1]))).strftime('%Y-%m-%dT%H:%M:%SZ'))" "$1"
}

# Plants a post in the scratch copy. $1 slug, $2 date, $3 marker, $4 extra.
plant() {
  cat > "$work/site/content/posts/$1.md" <<EOF
+++
title = "Planted $1 $3"
date = $2
summary = "Planted by check-browser.sh. $3"
${4:-}
+++

Body of $1 $3.
EOF
}

# Is anything already listening there? A second server would be answered
# by the first one's site and every test would pass against the wrong thing.
taken() {
  python3 -c "import socket, sys; s = socket.socket(); s.settimeout(1); sys.exit(0 if s.connect_ex(('127.0.0.1', int(sys.argv[1]))) == 0 else 1)" "$1"
}

# Serves a folder. $1 folder, $2 port. Waits until it answers.
serve() {
  python3 -m http.server "$2" --bind 127.0.0.1 --directory "$1" >"$work/server-$2.log" 2>&1 &
  servers="$servers $!"
  answers "$2"
}

# Waits until something answers on a port. $1 port.
answers() {
  waited=0

  # Usually up in under a second; a busy machine has been seen to take
  # more than ten, so this waits a minute before giving up.
  until taken "$1"; do
    waited=$((waited + 1))
    if [ "$waited" -ge 60 ]; then
      echo "the server on port $1 did not start within a minute... nothing was tested." >&2
      tail -n 5 "$work/server-$1.log" >&2 || true
      exit 2
    fi
    sleep 1
  done
}


# Main
echo "testing the site in a browser with $("$hugo" version | cut -d' ' -f1-2)..."

for p in "$port" "$fixture_port"; do
  if taken "$p"; then
    echo "port $p is already in use (set PORT to move)... nothing was tested." >&2
    exit 2
  fi
done

build_both() {
  mkdir -p "$work/site"
  cp -Rf "$root/content" "$root/layouts" "$root/data" "$root/assets" \
         "$root/static" "$root/archetypes" "$root/hugo.toml" "$work/site/"
  plant "zz-browser-new" "$(stamp -1)" "$new_mark"
  plant "zz-browser-draft" "$(stamp -1)" "$hidden_mark" "draft = true"
  plant "zz-browser-future" "$(stamp 720)" "$hidden_mark"

  # The site a visitor gets, addressed to the local server so links stay here
  if ! HUGO_ENVIRONMENT=production HUGO_ENV=production "$hugo" \
       --source "$work/site" --themesDir "$root/themes" --destination "$work/visitor" \
       --cacheDir "$work/cache" --gc --minify \
       --baseURL "http://127.0.0.1:$port/" >"$work/visitor.log" 2>&1; then
    echo "the visitor's site does not build... nothing was tested." >&2
    tail -n 15 "$work/visitor.log" >&2
    exit 2
  fi

  # The same site with drafts on, which is the only place the fixture lives
  if ! "$hugo" --source "$work/site" --themesDir "$root/themes" --destination "$work/fixture" \
       --cacheDir "$work/cache" --buildDrafts --environment development \
       --baseURL "http://127.0.0.1:$fixture_port/" >"$work/fixture.log" 2>&1; then
    echo "the fixture site does not build... nothing was tested." >&2
    tail -n 15 "$work/fixture.log" >&2
    exit 2
  fi
  echo "both sites built."
}

if [ -z "$site_url" ]; then
  build_both
fi

if [ ! -d "$tests/node_modules/@playwright/test" ]; then
  echo "installing the test tools from the lockfile..."
  if ! npm --prefix "$tests" ci --no-audit --no-fund >"$work/npm.log" 2>&1; then
    echo "npm ci failed... nothing was tested." >&2
    tail -n 15 "$work/npm.log" >&2
    exit 2
  fi
fi

# A phone here is an engine with a phone's size, touch and name
engines=""
for name in $browsers; do
  case "$name" in
    chromium | android) engine="chromium" ;;
    webkit | iphone) engine="webkit" ;;
    firefox) engine="firefox" ;;
    *) echo "no browser called $name... nothing was tested." >&2; exit 2 ;;
  esac
  case " $engines " in *" $engine "*) ;; *) engines="$engines $engine" ;; esac
done

# Asks for the browser this version of the tests wants; a no-op once it is there
# shellcheck disable=SC2086  # a list of names from the case above, on purpose
if ! (cd "$tests" && npx playwright install $engines >"$work/browser.log" 2>&1); then
  echo "the browser could not be installed... nothing was tested." >&2
  tail -n 15 "$work/browser.log" >&2
  exit 2
fi

if [ -z "$site_url" ]; then
  serve "$work/visitor" "$port"
  serve "$work/fixture" "$fixture_port"
  echo "serving on 127.0.0.1:$port and :$fixture_port."
else
  python3 "$root/scripts/serve-host.py" "$site_url" "$port" >"$work/server-$port.log" 2>&1 &
  servers="$servers $!"
  answers "$port"
  echo "testing the running site, not a build."
  echo "not run: publishing and fixture (they need planted pages)."
  set -- a11y routes nav search layout-shift keyboard fixture-absent "$@"
fi

status=0
(cd "$tests" && \
  EC_SITE_URL="http://127.0.0.1:$port" EC_FIXTURE_URL="http://127.0.0.1:$fixture_port" \
  EC_BROWSERS="$browsers" EC_NEW_MARK="$new_mark" EC_HIDDEN_MARK="$hidden_mark" \
  npx playwright test "$@") || status=$?

if [ "$status" -ne 0 ]; then
  echo "the browser tests did not pass."
  exit 1
fi

echo "the browser tests passed."
exit 0
