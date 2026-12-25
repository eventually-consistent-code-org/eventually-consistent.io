#!/usr/bin/env bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Runs a check inside a Tart macOS VM, not on the machine you    #
# are typing on. Copies the working tree and the pinned Hugo     #
# into one scratch folder in the VM, then runs the command you   #
# gave it there. Nothing is installed in the VM and nothing      #
# outside that one folder is touched.                            #
##################################################################

# Usage: TART_VM=<vm name> scripts/in-vm.sh <command> [args...]
#   TART_VM   the VM to use (tart list shows them). No default, so this
#             never guesses at a VM that belongs to something else.
#             A VM that is stopped is started without a window and
#             stopped again on the way out. A VM that was already
#             running is used as it is and left running.
#   HUGO      a hugo binary on this machine to copy in (default: hugo on
#             PATH). Use the pinned one when the result is evidence.
#   LEAVE_OUT top-level folders to leave behind, with spaces between
#             them (default: drafts).
#   HISTORY   set to 1 to send the git history along too (hooks left
#             behind), for a check that reads it, like the secret scan.
#   TOOLS     more programs on this machine to copy in, as paths with
#             spaces between them (say gitleaks and shellcheck). Each one
#             lands beside hugo and is on PATH for the command.
#
# Inside the VM the command runs from the copy of the repo, with HUGO set
# to the copied binary and BUILD set to a fresh production build of the
# copy. npm's cache and Playwright's browsers are kept in the same scratch
# folder, so a browser test downloads once and leaves nothing elsewhere.
# A Python virtual environment at ec-site-test/venv, when there is one,
# is on PATH too (that is where the linters go).
# Both of these work:
#   scripts/in-vm.sh scripts/check-journal.sh
#   scripts/in-vm.sh sh -c 'python3 scripts/check-outputs.py "$BUILD"'
#
# What goes in: tracked files and new files git does not ignore, plus the
# theme. What stays out: anything git ignores, and the top-level folders
# named in LEAVE_OUT (default: drafts), for writing the checks never read.
#
# Exit: the command's own exit status,
#       2 when nothing could be run (no tart, no VM, copy or build failed,
#         or the VM went away part way through).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
vm="${TART_VM:-}"
hugo="${HUGO:-hugo}"
leave_out="${LEAVE_OUT:-drafts}"
# The one folder this script owns inside the VM. The quotes are single on
# purpose: HOME is the VM's home, worked out over there, not this one's.
# shellcheck disable=SC2016
there='$HOME/ec-site-test'

if [ "$#" -eq 0 ]; then
  echo "usage: TART_VM=<vm name> scripts/in-vm.sh <command> [args...]" >&2
  exit 2
fi

if [ -z "$vm" ]; then
  echo "TART_VM is not set... nothing was run. (tart list shows the VMs.)" >&2
  exit 2
fi

for tool in tart git tar split shasum "$hugo"; do
  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool not found... nothing was run." >&2
    exit 2
  fi
done

work="$(mktemp -d "${TMPDIR:-/tmp}/ec-in-vm.XXXXXX")"
started_here="no"

# Leave things as they were found: the scratch folder on this side goes,
# and a VM this script started is stopped. One it did not start is left.
# shellcheck disable=SC2329  # called by the trap on the line after it
tidy() {
  if [ "$started_here" = "yes" ]; then
    echo "stopping $vm (it was stopped when this began)..."
    tart stop "$vm" >/dev/null 2>&1 || echo "could not stop $vm; check tart list." >&2
  fi
  rm -rf "$work"
}
trap tidy EXIT

if ! tart exec "$vm" true >/dev/null 2>&1; then
  if ! tart get "$vm" >/dev/null 2>&1; then
    echo "there is no VM named $vm... nothing was run." >&2
    exit 2
  fi
  echo "$vm is stopped, starting it..."
  nohup tart run "$vm" --no-graphics --no-audio --no-clipboard >"$work/vm.log" 2>&1 &
  started_here="yes"
  waited=0

  # The guest agent answers once macOS inside has finished starting
  until tart exec "$vm" true >/dev/null 2>&1; do
    waited=$((waited + 3))
    if [ "$waited" -ge 180 ]; then
      echo "$vm did not answer within 180 seconds... nothing was run." >&2
      tail -n 5 "$work/vm.log" >&2 || true
      exit 2
    fi
    sleep 3
  done
  echo "$vm is up."
fi

# Sends one file into the VM. $1 the file here, $2 where it goes there.
#
# The guest agent drops a pipe somewhere past 8 MB (measured 2026-12-19,
# tart 2.43.0: 8 MB arrives, 32 MB dies with "Transport became inactive"),
# so the file goes over in 4 MB pieces.
#   Atomicity: one piece is one append; the file as a whole is not atomic.
#   Visibility: nothing over there reads the file until the checksum below
#     says every byte arrived.
#   Ordering: this loop is the only writer and sends the pieces in order.
send() {
  rm -rf "$work/parts"
  mkdir -p "$work/parts"
  split -b 4m "$1" "$work/parts/p."
  tart exec "$vm" sh -c ": > $2" || return 1

  for part in "$work/parts"/p.*; do
    tart exec -i "$vm" sh -c "cat >> $2" < "$part" || return 1
  done

  here="$(shasum -a 256 "$1" | cut -d' ' -f1)"
  over="$(tart exec "$vm" sh -c "shasum -a 256 $2" | cut -d' ' -f1)"
  if [ -z "$here" ] || [ "$here" != "$over" ]; then
    echo "checksum of $(basename "$1") differs after the copy." >&2
    return 1
  fi
}


# The id of the VM's current start, or nothing when it does not answer. (The
# start time would do, but it moves when the clock is set.) Asked in the
# background with a limit, since a VM on its way down can hang the call.
boot_of() {
  tart exec "$vm" sysctl -n kern.bootsessionuuid >"$work/boot" 2>/dev/null &
  asked=$!
  for _ in 1 2 3 4 5 6 7 8 9 10; do
    if ! kill -0 "$asked" 2>/dev/null; then
      break
    fi
    sleep 0.5
  done
  if kill "$asked" 2>/dev/null; then
    : > "$work/boot"
  fi
  wait "$asked" 2>/dev/null || true
  cat "$work/boot"
}


# Main
echo "copying the working tree into $vm..."

# What git knows about and what is new, minus the private folders and the
# theme's gitlink (the theme's files are added from its own folder below).
# A file git lists but that was deleted in the working tree is skipped.
count=0
: > "$work/present"

while IFS= read -r -d '' f; do
  case "$f" in
    themes/PaperMod) continue ;;
  esac
  case " $leave_out " in
    *" ${f%%/*} "*) continue ;;
  esac
  if [ -e "$root/$f" ]; then
    printf '%s\0' "$f" >> "$work/present"
    count=$((count + 1))
  fi
done < <(git -C "$root" ls-files -co --exclude-standard -z)

while IFS= read -r -d '' f; do
  if [ -e "$root/themes/PaperMod/$f" ]; then
    printf 'themes/PaperMod/%s\0' "$f" >> "$work/present"
    count=$((count + 1))
  fi
done < <(git -C "$root/themes/PaperMod" ls-files -z)

# The history, when asked for. The hooks stay here: they are this
# machine's business and nothing over there should run them.
if [ "${HISTORY:-}" = "1" ]; then
  while IFS= read -r -d '' f; do
    printf '%s\0' "${f#"$root"/}" >> "$work/present"
    count=$((count + 1))
  done < <(find "$root/.git" -type f -not -path "$root/.git/hooks/*" -print0)
fi

if [ "$count" -eq 0 ]; then
  echo "found no files to copy... nothing was run." >&2
  exit 2
fi

# The old copy goes first, so a file deleted here is gone there too
tar -C "$root" --null -T "$work/present" -czf "$work/site.tgz"
if ! tart exec "$vm" sh -c "rm -rf $there/site && mkdir -p $there/site $there/bin" \
   || ! send "$work/site.tgz" "$there/site.tgz" \
   || ! tart exec "$vm" sh -c "tar -xzf $there/site.tgz -C $there/site && rm -f $there/site.tgz"; then
  echo "copying the site into $vm failed... nothing was run." >&2
  exit 2
fi

arrived="$(tart exec "$vm" sh -c "find $there/site -type f | wc -l" | tr -d ' ')"
if [ "$arrived" != "$count" ]; then
  echo "$count files were sent and $arrived arrived... nothing was run." >&2
  exit 2
fi
echo "$count files copied."

# Hugo is big, so a program only travels when the copy over there is not
# this one. Hugo keeps the name hugo whatever its file is called here.
carry() {
  here_path="$(command -v "$1" || true)"
  if [ -z "$here_path" ]; then
    echo "$1 not found on this machine... nothing was run." >&2
    exit 2
  fi
  want="$(shasum -a 256 "$here_path" | cut -d' ' -f1)"
  have="$(tart exec "$vm" sh -c "shasum -a 256 $there/bin/$2 2>/dev/null" | cut -d' ' -f1 || true)"
  if [ "$want" = "$have" ]; then
    echo "$2 is already there."
    return
  fi
  echo "copying $2..."
  if ! send "$here_path" "$there/bin/$2" || ! tart exec "$vm" sh -c "chmod +x $there/bin/$2"; then
    echo "copying $2 into $vm failed... nothing was run." >&2
    exit 2
  fi
}

carry "$hugo" hugo

for tool in ${TOOLS:-}; do
  carry "$tool" "$(basename "$tool")"
done

# Same flags as the deploy workflow
echo "building the site in $vm..."
if ! tart exec "$vm" sh -c "rm -rf $there/build && HUGO_ENVIRONMENT=production HUGO_ENV=production $there/bin/hugo --source $there/site --destination $there/build --gc --minify --baseURL https://eventually-consistent.io/ >$there/build.log 2>&1 || { tail -n 15 $there/build.log; exit 1; }"; then
  echo "the site does not build in $vm... nothing was run." >&2
  exit 2
fi

# The command arrives as separate words and is run as separate words
quoted=""
for word in "$@"; do
  quoted="$quoted $(printf '%q' "$word")"
done

echo "running in $vm ($(tart exec "$vm" sw_vers -productVersion), $(tart exec "$vm" sh -c "$there/bin/hugo version" | cut -d' ' -f1-2)):$quoted"
status=0
booted="$(boot_of)"
tart exec "$vm" bash -c "cd $there/site && export PATH=$there/bin:$there/venv/bin:\$PATH HUGO=$there/bin/hugo BUILD=$there/build npm_config_cache=$there/npm-cache PLAYWRIGHT_BROWSERS_PATH=$there/browsers && $quoted" &
running=$!

# A VM that restarts mid-run leaves the line above waiting for good (seen
# 2026-12-24: a kernel panic over there, nine hours of silence here). So
# it is asked now and then which start this is. No answer is not a restart: a
# busy VM can be slow to say.
#   Atomicity: one question, one answer. Visibility: the answer comes from
#   the VM's kernel, not from a file. Ordering: this loop is the only
#   thing that stops the run.
while kill -0 "$running" 2>/dev/null; do
  sleep 5
  now="$(boot_of)"
  if [ -n "$now" ] && [ "$now" != "$booted" ]; then
    kill "$running" 2>/dev/null || true
    wait "$running" 2>/dev/null || true
    echo "$vm restarted during the run... there is no result." >&2
    exit 2
  fi
done
wait "$running" || status=$?

# A VM that went away mid-run looks like a failed check unless it is asked
if ! tart exec "$vm" true >/dev/null 2>&1; then
  echo "$vm stopped answering during the run (exit $status)... the result is not to be trusted." >&2
  exit 2
fi

echo "exit $status from $vm."
exit "$status"
