#!/bin/bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Tests the deploy and rollback script without an AWS account.   #
# A stand-in for the aws command writes down every call it gets  #
# and keeps "buckets" as folders, so the tests can read exactly  #
# what a deploy would have done, in what order.                  #
##################################################################

# Usage: check-deploy.sh
#
# What this proves: the order of an upload, the headers on each kind of
# file, that nothing is deleted, and that a bad release, a bad build and a
# bad artifact are refused before anything is uploaded.
# What it does not prove: that the real aws command accepts these calls.
# That takes an account, and waits for the staging rehearsal.
#
# Exit: 0 every case held, 1 at least one did not, 2 the tests could not run.

set -uo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
deploy="$root/scripts/deploy-site.sh"
work="$(mktemp -d)"
log="$work/calls.log"
cases=0
failed=0
release="abc1234"
hash="0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"

trap 'rm -rf "$work"' EXIT

if ! command -v python3 >/dev/null 2>&1 || [ ! -x "$deploy" ]; then
  echo "python3 or scripts/deploy-site.sh is missing... nothing was tested." >&2
  exit 2
fi

# The stand-in: records the call, copies to and from folders, and fails on
# anything a deploy has no business asking for (a delete, a sync)
cat > "$work/aws" <<'EOF'
#!/bin/bash
echo "$*" >> "$FAKE_LOG"
if [ -n "${FAKE_FAIL_ON:-}" ] && [[ "$*" == *"$FAKE_FAIL_ON"* ]]; then exit 1; fi
case "$1 $2" in
  "s3 cp")
    case "$3" in
      s3://*) [ -f "$FAKE_BUCKETS/${3#s3://}" ] || exit 1; cp -f "$FAKE_BUCKETS/${3#s3://}" "$4" ;;
      *) mkdir -p "$(dirname "$FAKE_BUCKETS/${4#s3://}")"; cp -f "$3" "$FAKE_BUCKETS/${4#s3://}" ;;
    esac ;;
  "s3api head-object") [ -f "$FAKE_BUCKETS/$4/$6" ] || exit 254 ;;
  "s3api put-object")
    # Write-once, the way the bucket policy and S3 behave together: no
    # If-None-Match is refused, and so is a key that is already there
    [[ "$*" == *"--if-none-match *"* ]] || exit 64
    [ ! -e "$FAKE_BUCKETS/$4/$6" ] || exit 1
    mkdir -p "$(dirname "$FAKE_BUCKETS/$4/$6")"; cp -f "$8" "$FAKE_BUCKETS/$4/$6" ;;
  "cloudfront create-invalidation") echo "IFAKE0000000" ;;
  *) echo "the stand-in was asked for something a deploy never does: $*" >&2; exit 64 ;;
esac
EOF
chmod +x "$work/aws"

export AWS_CLI="$work/aws" FAKE_LOG="$log" FAKE_BUCKETS="$work/buckets"
export SITE_BUCKET="site-bucket" ARTIFACT_BUCKET="artifact-bucket" DISTRIBUTION_ID="EDFDVBD6EXAMPLE"


# fresh_build: a small site with one of every kind of file a deploy handles
fresh_build() {
  rm -rf "$work/build" "$work/buckets" "$log"
  mkdir -p "$work/build/about" "$work/build/posts/first" "$work/build/assets/css" \
           "$work/build/img" "$work/build/.well-known" "$work/buckets"
  : > "$log"

  for page in index.html 404.html about/index.html posts/index.html posts/first/index.html; do
    echo "<html><body>$page</body></html>" > "$work/build/$page"
  done

  echo "body{}" > "$work/build/assets/css/stylesheet.$hash.css"
  echo "png" > "$work/build/img/photo.png"
  echo "<rss/>" > "$work/build/index.xml"
  echo "<urlset/>" > "$work/build/sitemap.xml"
  echo "[]" > "$work/build/index.json"
  echo "User-agent: *" > "$work/build/robots.txt"
  echo "Contact: mailto:security@example.com" > "$work/build/.well-known/security.txt"
  echo "example.com" > "$work/build/CNAME"
}


# line_of <words>: the number of the first call with these words in it
# shellcheck disable=SC2329  # called by before, which holds calls by name
line_of() {
  grep -n -F -- "$1" "$log" | head -1 | cut -d: -f1
}


# holds <name> <test...>: one case
holds() {
  local name="$1"
  shift
  cases=$((cases + 1))

  if "$@"; then
    return 0
  fi

  failed=$((failed + 1))
  echo "FAIL   $name"
}


# before <words> <words>: the first was called, and before the second
# shellcheck disable=SC2329
before() {
  local first second
  first="$(line_of "$1")"
  second="$(line_of "$2")"
  [ -n "$first" ] && [ -n "$second" ] && [ "$first" -lt "$second" ]
}

# The small tests below are handed to holds by name
# shellcheck disable=SC2329
said() { grep -q -F -- "$1" "$log"; }
# shellcheck disable=SC2329
never() { ! grep -q -F -- "$1" "$log"; }
# shellcheck disable=SC2329
quiet() { [ ! -s "$log" ]; }
# shellcheck disable=SC2329
exits() { [ "$rc" -eq "$1" ]; }
# shellcheck disable=SC2329
only_copies() { ! grep -Evq '^(s3 cp |s3api (head|put)-object |cloudfront create-invalidation )' "$log"; }


# refused <name> <command...>: exit 2, and the stand-in was never called
refused() {
  local name="$1"
  shift
  : > "$log"
  "$@" > "$work/out" 2>&1
  rc=$?
  holds "$name is refused" exits 2
  holds "$name uploads nothing" quiet
}


# Main
echo "testing the deploy script against a stand-in for aws..."

# A deploy that goes right
fresh_build
"$deploy" deploy "$work/build" "$release" > "$work/out" 2>&1
rc=$?
holds "a good deploy exits 0" exits 0
holds "the artifact is saved before the site is touched" before "put-object --bucket artifact-bucket --key releases/$release.tar.gz --body" "s3://site-bucket/"
holds "its checksum too" before "put-object --bucket artifact-bucket --key releases/$release.tar.gz.sha256" "s3://site-bucket/"
holds "the artifact is uploaded write-once" said "--if-none-match *"
holds "assets go up before pages" before "stylesheet.$hash.css" "about/index.html"
holds "pictures go up before pages" before "img/photo.png" "about/index.html"
holds "a post goes up before the list that links to it" before "site-bucket/posts/first/index.html" "site-bucket/posts/index.html"
holds "the home page is the last page" before "site-bucket/posts/index.html" "site-bucket/index.html"
holds "the feed goes up after the home page" before "site-bucket/index.html" "site-bucket/index.xml"
holds "the cache is cleared after the last upload" before "site-bucket/sitemap.xml" "cloudfront create-invalidation"
holds "a fingerprinted asset is kept for a year" said "stylesheet.$hash.css --cache-control public, max-age=31536000, immutable"
holds "a page is checked again every time" said "site-bucket/about/index.html --cache-control public, max-age=0, s-maxage=300, must-revalidate --content-type text/html; charset=utf-8"
holds "a picture is kept for a day" said "site-bucket/img/photo.png --cache-control public, max-age=86400 --content-type image/png"
holds "a feed is kept for five minutes" said "site-bucket/index.xml --cache-control public, max-age=300"
holds "the Pages-only CNAME file is not uploaded" never "CNAME"
holds "the right distribution is invalidated, all of it" said "cloudfront create-invalidation --distribution-id EDFDVBD6EXAMPLE --paths /*"
holds "nothing but copies and one invalidation" only_copies
holds "nothing is deleted or synced" never " rm "
holds "the live release is written down" grep -q -x "$release" "$work/buckets/artifact-bucket/releases/current.txt"

# The same commit deployed again: the saved artifact is not written over
before_sum="$(shasum -a 256 "$work/buckets/artifact-bucket/releases/$release.tar.gz" | cut -d' ' -f1)"
echo "<html><body>changed</body></html>" > "$work/build/about/index.html"
: > "$log"
"$deploy" deploy "$work/build" "$release" > "$work/out" 2>&1
rc=$?
after_sum="$(shasum -a 256 "$work/buckets/artifact-bucket/releases/$release.tar.gz" | cut -d' ' -f1)"
holds "deploying the same commit again exits 0" exits 0
holds "and keeps the artifact it already saved" test "$before_sum" = "$after_sum"
holds "and never tries to write over it" never "put-object"
holds "the site has the later build" grep -q -F "changed" "$work/buckets/site-bucket/about/index.html"

# An upload to releases/ that does not ask for write-once is refused by the stand-in, as the bucket would
"$work/aws" s3api put-object --bucket artifact-bucket --key "releases/$release.tar.gz" --body "$work/out" > /dev/null 2>&1
rc=$?
holds "an overwrite of a saved release is refused" exits 64
"$work/aws" s3api put-object --bucket artifact-bucket --key "releases/$release.tar.gz" --body "$work/out" --if-none-match "*" > /dev/null 2>&1
rc=$?
holds "and so is one that asks nicely, because the release is already there" exits 1
holds "the saved artifact is still the first one" test "$before_sum" = "$(shasum -a 256 "$work/buckets/artifact-bucket/releases/$release.tar.gz" | cut -d' ' -f1)"

# A rollback that goes right, from the artifact that deploy just saved
: > "$log"
"$deploy" rollback "$release" > "$work/out" 2>&1
rc=$?
holds "a good rollback exits 0" exits 0
holds "a rollback uploads the pages again" said "site-bucket/about/index.html"
holds "a rollback puts back what the artifact holds, not what came after" grep -q -F "about/index.html" "$work/buckets/site-bucket/about/index.html"
holds "a rollback clears the cache" said "cloudfront create-invalidation"
holds "a rollback deletes nothing either" only_copies

# The hostile release: none of these is a commit
for bad in "../../etc" "abc1234; rm -rf /" "--help" "" "ABCDEF1" "abc123" \
           "0123456789abcdef0123456789abcdef012345678" "abc1234
rm"; do
  refused "the release '$(printf '%s' "$bad" | tr '\n' ' ')'" "$deploy" deploy "$work/build" "$bad"
done

# The build that should not ship
fresh_build
echo "<?php" > "$work/build/shell.php"
refused "a build holding a file type nobody taught the script" "$deploy" deploy "$work/build" "$release"
fresh_build
rm -f "$work/build/404.html"
refused "a folder that is not a built site" "$deploy" deploy "$work/build" "$release"
fresh_build
refused "a deploy with no distribution named" env -u DISTRIBUTION_ID "$deploy" deploy "$work/build" "$release"
refused "a first word that is neither deploy nor rollback" "$deploy" destroy "$work/build" "$release"

# Failures part way
fresh_build
FAKE_FAIL_ON="put-object --bucket artifact-bucket --key releases/$release.tar.gz --body" "$deploy" deploy "$work/build" "$release" > "$work/out" 2>&1
rc=$?
holds "an artifact that cannot be saved stops the deploy" exits 1
holds "and the site is not touched" never "s3://site-bucket/"
fresh_build
FAKE_FAIL_ON="site-bucket/about/index.html" "$deploy" deploy "$work/build" "$release" > "$work/out" 2>&1
rc=$?
holds "an upload that fails part way exits 1" exits 1
holds "and says the site is between two releases" grep -q "part way between two releases" "$work/out"
holds "and does not clear the cache" never "cloudfront create-invalidation"

# The hostile artifact
fresh_build
"$deploy" deploy "$work/build" "$release" > /dev/null 2>&1
echo "tampered" >> "$work/buckets/artifact-bucket/releases/$release.tar.gz"
# refused_rollback <name> [release]: exit 2, and nothing went to the site.
# A rollback has to ask for the artifact first, so the stand-in is called;
# what it must never see is an upload to the site bucket.
refused_rollback() {
  : > "$log"
  "$deploy" rollback "${2:-$release}" > "$work/out" 2>&1
  rc=$?
  holds "$1 is refused" exits 2
  holds "$1 uploads nothing to the site" never "s3://site-bucket/"
}
refused_rollback "an artifact changed after it was saved"

# A checksum file that vouches for some other file on the machine
echo "$(shasum -a 256 /etc/hosts | cut -d' ' -f1)  /etc/hosts" > "$work/buckets/artifact-bucket/releases/$release.tar.gz.sha256"
refused_rollback "a checksum file that names another file"

# An artifact with a path that climbs, and one with a link, each with a checksum that matches
python3 - "$work" "$release" <<'EOF'
import hashlib
import io
import pathlib
import sys
import tarfile

work, release = pathlib.Path(sys.argv[1]), sys.argv[2]
for name, entries in (("climb", [("../climbed.html", None)]), ("link", [("escape", "/tmp"), ("escape/planted.html", None)])):
    target = work / f"{name}.tar.gz"
    with tarfile.open(target, "w:gz") as tar:
        for page in ("index.html", "404.html"):
            info = tarfile.TarInfo(page)
            info.size = 4
            tar.addfile(info, io.BytesIO(b"page"))
        for path, link in entries:
            info = tarfile.TarInfo(path)
            if link:
                info.type = tarfile.SYMTYPE
                info.linkname = link
                tar.addfile(info)
            else:
                info.size = 4
                tar.addfile(info, io.BytesIO(b"evil"))
    digest = hashlib.sha256(target.read_bytes()).hexdigest()
    (work / f"{name}.tar.gz.sha256").write_text(f"{digest}  {release}.tar.gz\n")
EOF

for kind in climb link; do
  cp -f "$work/$kind.tar.gz" "$work/buckets/artifact-bucket/releases/$release.tar.gz"
  cp -f "$work/$kind.tar.gz.sha256" "$work/buckets/artifact-bucket/releases/$release.tar.gz.sha256"
  refused_rollback "an artifact with a $kind in it"
done

holds "nothing was planted outside the unpack folder" test ! -e /tmp/planted.html
refused_rollback "a rollback to a release that was never saved" "fffffff"


# The two AWS workflows. A step's inputs and environment are printed in its
# log, and this repository's logs are public, so the five names come from
# secrets (a log masks those) and the role step masks the account number.
# names_from_secrets <file>: all five are read from secrets, none from vars
# shellcheck disable=SC2329  # handed to holds by name, like the small tests above
names_from_secrets() {
  local n

  if grep -q 'vars\.AWS_' "$1"; then
    return 1
  fi

  for n in AWS_DEPLOY_ROLE_ARN AWS_SITE_BUCKET AWS_ARTIFACT_BUCKET AWS_DISTRIBUTION_ID \
           AWS_DEPLOY_ROLE_ID; do
    grep -q "secrets\.$n }}" "$1" || return 1
  done
}

# id_checked_first <file>: the role's id is checked before the role is taken,
# because taking it is what prints the id
# shellcheck disable=SC2329  # handed to holds by name, like the small tests above
id_checked_first() {
  local check take

  # The dollar sign is the workflow's own text, not a variable of this script
  # shellcheck disable=SC2016
  check="$(grep -n '\[\[ "${ROLE_ID}" =~ ^AROA' "$1" | cut -d: -f1)"
  take="$(grep -n 'uses: aws-actions/configure-aws-credentials' "$1" | cut -d: -f1)"
  [ -n "$check" ] && [ -n "$take" ] && [ "$check" -lt "$take" ]
}

for flow in deploy-aws rollback-aws; do
  holds "$flow reads the five names from secrets" \
    names_from_secrets "$root/.github/workflows/$flow.yml"
  holds "$flow masks the account number" \
    grep -q -E '^ +mask-aws-account-id: true$' "$root/.github/workflows/$flow.yml"
  holds "$flow checks the role's id before taking the role" \
    id_checked_first "$root/.github/workflows/$flow.yml"
done

echo "cases=$cases failed=$failed"

if [ "$failed" -gt 0 ]; then
  echo "the deploy script did not hold."
  exit 1
fi

echo "the deploy script held."
exit 0
