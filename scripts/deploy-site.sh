#!/bin/bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Puts a built site on AWS, and puts an earlier one back.        #
# A deploy saves the build as an artifact first, so there is     #
# always something to go back to, then uploads the files in an   #
# order that never leaves a page pointing at something that is   #
# not there yet. It never deletes anything.                      #
##################################################################

# Usage: deploy-site.sh deploy <build_dir> <release>
#        deploy-site.sh rollback <release>
#
#   release     the commit the build was made from: 7 to 40 hex characters,
#               lowercase, the way git prints it.
#
# Environment:
#   SITE_BUCKET        where the site's files go
#   ARTIFACT_BUCKET    where each release's artifact and checksum are kept
#   DISTRIBUTION_ID    the distribution to invalidate afterwards
#   AWS_CLI            the aws command to use (default: aws)
#
# The order of an upload, and why:
#   1. fingerprinted assets   a page never asks for a stylesheet that is not up
#   2. pictures and the rest  nor for a picture
#   3. pages, deepest first   a list never links to a page that is not up
#   4. feeds and indexes      and a feed never announces one
#
# Exit: 0 the release is live, 1 a step failed part way (say so, and the
#       artifact of the release before is still there to roll back to),
#       2 refused before anything was uploaded.

set -euo pipefail


# Variables
mode="${1:-}"
aws="${AWS_CLI:-aws}"
work="$(mktemp -d)"
uploaded=0

trap 'rm -rf "$work"' EXIT


# refuse <why>: stop before anything has been uploaded
refuse() {
  echo "refused: $1" >&2
  echo "nothing was uploaded." >&2
  exit 2
}


# class_of <path>: which of the four groups a file is uploaded in.
# Prints nothing for a file type this script has not been taught, and the
# deploy stops: an unknown file is a decision, not something to guess at.
class_of() {
  case "$1" in
    CNAME) echo "skip" ;;
    assets/*)
      # Only a name with a content hash in it can be cached forever
      if [[ "$1" =~ \.[0-9a-f]{16,}\.(css|js)$ ]]; then echo "asset"; else echo "static"; fi ;;
    *.html) echo "page" ;;
    *.xml|*.json|robots.txt|llms.txt|llms-full.txt) echo "index" ;;
    *.css|*.js|*.png|*.jpg|*.jpeg|*.webp|*.avif|*.gif|*.svg|*.ico|*.woff2|*.txt|*.webmanifest) echo "static" ;;
  esac
}


# type_of <path>: the Content-Type, said out loud so it never depends on
# what the machine running the deploy happens to know
type_of() {
  case "$1" in
    *.html) echo "text/html; charset=utf-8" ;;
    *.css) echo "text/css; charset=utf-8" ;;
    *.js) echo "text/javascript; charset=utf-8" ;;
    *.json) echo "application/json" ;;
    *.webmanifest) echo "application/manifest+json" ;;
    *.xml) echo "application/xml; charset=utf-8" ;;
    *.txt) echo "text/plain; charset=utf-8" ;;
    *.png) echo "image/png" ;;
    *.jpg|*.jpeg) echo "image/jpeg" ;;
    *.webp) echo "image/webp" ;;
    *.avif) echo "image/avif" ;;
    *.gif) echo "image/gif" ;;
    *.svg) echo "image/svg+xml" ;;
    *.ico) echo "image/x-icon" ;;
    *.woff2) echo "font/woff2" ;;
  esac
}


# cache_of <class>: how long a browser and the edge may keep it
cache_of() {
  case "$1" in
    asset) echo "public, max-age=31536000, immutable" ;;
    static) echo "public, max-age=86400" ;;
    page) echo "public, max-age=0, s-maxage=300, must-revalidate" ;;
    index) echo "public, max-age=300" ;;
  esac
}


# plan_upload <dir>: sort every file into its group, or refuse
plan_upload() {
  local dir="$1" file class

  : > "$work/asset"; : > "$work/static"; : > "$work/page"; : > "$work/index"

  while IFS= read -r file; do
    file="${file#./}"
    class="$(class_of "$file")"

    case "$class" in
      skip) ;;
      "") refuse "$file is a kind of file this script has not been taught to upload" ;;
      *) echo "$file" >> "$work/$class" ;;
    esac

  done < <(cd "$dir" && find . -type f | LC_ALL=C sort)

  # Deepest pages first, the home page last
  awk -F/ '{ print NF "\t" $0 }' "$work/page" | LC_ALL=C sort -k1,1nr -k2,2 | cut -f2- > "$work/page.sorted"
  mv -f "$work/page.sorted" "$work/page"

  if [ ! -s "$work/page" ]; then
    refuse "there are no pages in $dir"
  fi
}


# upload <dir>: send the four groups, in order
upload() {
  local dir="$1" class file

  for class in asset static page index; do
    echo "uploading $(wc -l < "$work/$class" | tr -d ' ') $class files..."

    while IFS= read -r file; do

      if ! "$aws" s3 cp "$dir/$file" "s3://$SITE_BUCKET/$file" \
          --cache-control "$(cache_of "$class")" --content-type "$(type_of "$file")" --only-show-errors; then
        echo "release $release: upload failed at $file, after $uploaded files... the site is part way between two releases." >&2
        echo "roll back with: deploy-site.sh rollback <the release before this one>" >&2
        exit 1
      fi

      uploaded=$((uploaded + 1))
    done < "$work/$class"

  done
}


# go_live: clear the edge cache and write down which release is live
go_live() {
  local invalidation

  echo "clearing the edge cache..."

  if ! invalidation="$("$aws" cloudfront create-invalidation --distribution-id "$DISTRIBUTION_ID" \
      --paths "/*" --query "Invalidation.Id" --output text)"; then
    echo "release $release: uploaded, but the edge cache was not cleared... pages may be up to five minutes old." >&2
    exit 1
  fi

  echo "$release" > "$work/current.txt"

  if ! "$aws" s3 cp "$work/current.txt" "s3://$ARTIFACT_BUCKET/releases/current.txt" \
      --content-type "text/plain; charset=utf-8" --only-show-errors; then
    echo "release $release: live, but the record of which release is live was not written." >&2
    exit 1
  fi

  echo "release $release -> live ($uploaded files, invalidation $invalidation)"
}


# Main
case "$mode" in
  deploy)   build="${2:-}"; release="${3:-}" ;;
  rollback) build=""; release="${2:-}" ;;
  *) refuse "the first word has to be deploy or rollback" ;;
esac

# A release is a commit. Anything else (a path, a flag, a blank, a second
# line) is refused. The whole string is matched, not a line of it.
if ! [[ "$release" =~ ^[0-9a-f]{7,40}$ ]]; then
  refuse "the release has to be a commit: 7 to 40 hex characters"
fi

for name in SITE_BUCKET ARTIFACT_BUCKET DISTRIBUTION_ID; do

  if [ -z "${!name:-}" ]; then
    refuse "$name is not set"
  fi

done

if [ "$mode" = "deploy" ]; then

  if [ ! -f "$build/index.html" ] || [ ! -f "$build/404.html" ]; then
    refuse "$build does not look like a built site: no index.html or no 404.html"
  fi

  plan_upload "$build"

  echo "release $release: saving the artifact..."
  tar -czf "$work/$release.tar.gz" -C "$build" .
  (cd "$work" && shasum -a 256 "$release.tar.gz" > "$release.tar.gz.sha256")

  # The artifact goes up before the site changes: no release without a way
  # back to it. A release is saved once: the upload asks S3 to refuse if the
  # key is already there, and the bucket refuses any upload that does not
  # ask. Deploying the same commit again keeps the artifact it already has.
  if "$aws" s3api head-object --bucket "$ARTIFACT_BUCKET" --key "releases/$release.tar.gz.sha256" > /dev/null 2>&1; then
    echo "release $release already has a saved artifact, keeping it."
  else

    for file in "$release.tar.gz" "$release.tar.gz.sha256"; do

      if ! "$aws" s3api put-object --bucket "$ARTIFACT_BUCKET" --key "releases/$file" \
          --body "$work/$file" --if-none-match "*" > /dev/null; then
        echo "release $release: the artifact was not saved... the site was not touched." >&2
        exit 1
      fi

    done

    echo "artifact saved."
  fi

  upload "$build"
  go_live
  exit 0
fi

# Rollback: fetch the artifact, check it is the one that was saved, unpack
# it somewhere safe, and upload it the same way a deploy does
echo "release $release: fetching the artifact..."

for file in "$release.tar.gz" "$release.tar.gz.sha256"; do

  if ! "$aws" s3 cp "s3://$ARTIFACT_BUCKET/releases/$file" "$work/$file" --only-show-errors; then
    refuse "there is no artifact for release $release"
  fi

done

# Only the hash is taken from the checksum file. The file name in it is
# ignored: it could name any file on this machine.
expected="$(cut -d' ' -f1 "$work/$release.tar.gz.sha256" | head -1)"
actual="$(shasum -a 256 "$work/$release.tar.gz" | cut -d' ' -f1)"

if ! [[ "$expected" =~ ^[0-9a-f]{64}$ ]] || [ "$expected" != "$actual" ]; then
  refuse "the artifact for release $release does not match its checksum"
fi

# Nothing in the artifact may land outside the folder it is unpacked in:
# no path that climbs, and nothing but plain files and folders (a link can
# point anywhere, and the next file can be written through it)
# The listings are written down first and read second: a check that reads
# a pipe can be cut short, and this one must not be.
if ! tar -tzf "$work/$release.tar.gz" > "$work/names" || ! tar -tvzf "$work/$release.tar.gz" > "$work/listing"; then
  refuse "the artifact for release $release could not be read"
fi

if grep -Eq '(^/|(^|/)\.\.(/|$))' "$work/names"; then
  refuse "the artifact for release $release has a path that climbs out of it"
fi

if grep -Evq '^[-d]' "$work/listing"; then
  refuse "the artifact for release $release holds something that is not a file or a folder"
fi

mkdir -p "$work/site"
tar -xzf "$work/$release.tar.gz" -C "$work/site"

if [ ! -f "$work/site/index.html" ] || [ ! -f "$work/site/404.html" ]; then
  refuse "the artifact for release $release is not a built site"
fi

plan_upload "$work/site"
echo "artifact checked."
upload "$work/site"
go_live
exit 0
