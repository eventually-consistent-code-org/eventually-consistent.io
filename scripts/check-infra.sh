#!/bin/bash

########################
# Script by John Reed  #
# 2026-12-19           #
########################

##################################################################
# Checks the infrastructure code without touching an account.    #
# Nothing here can create, change or read anything in AWS: the   #
# credentials are placeholders and the plans run with the        #
# network to AWS cut on purpose, so a plan that needs to ask AWS #
# a question fails instead of quietly asking.                    #
##################################################################

# Usage: check-infra.sh [build_dir]
#
#   build_dir   a hugo build. When given, every alias page in it has to be
#               answered the same way by the edge function's redirect list.
#
# What it holds:
#   - the redirect list is what docs/redirect-manifest.md says
#   - the edge function answers its table, the hostile half included
#   - the headers function sends what cdn.tf lists, and leaves the rest alone
#   - the code is formatted, and both modules validate against the pinned
#     provider (the lockfile is read, never rewritten)
#   - the staging plan touches no DNS and no certificate
#   - the cutover plan touches the apex, www and the certificate's own
#     records, and nothing else in the zone
#   - a stage switched on without the one before it does not plan
#   - after the cutover, switching it off again does not plan either: that
#     would delete the site's DNS records instead of putting the old ones back
#
# Exit: 0 everything held, 1 something did not,
#       2 a tool is missing or a step could not run (nothing is claimed).

set -euo pipefail


# Variables
root="$(cd "$(dirname "$0")/.." && pwd)"
build="${1:-}"
code="$root/infrastructure/terraform"
cache="${TF_PLUGIN_CACHE_DIR:-$HOME/.cache/ec-site-tofu-plugins}"
work="$(mktemp -d)"
failed=0

trap 'rm -rf "$work"' EXIT

for tool in tofu node python3; do

  if ! command -v "$tool" >/dev/null 2>&1; then
    echo "$tool is not installed... nothing was checked." >&2
    exit 2
  fi

done

mkdir -p "$cache"
export TF_PLUGIN_CACHE_DIR="$cache"
export TF_IN_AUTOMATION=1
export TF_INPUT=0

# Placeholders. They open nothing: no account has these keys.
export AWS_ACCESS_KEY_ID="placeholder"
export AWS_SECRET_ACCESS_KEY="placeholder"
export AWS_EC2_METADATA_DISABLED="true"
unset AWS_PROFILE AWS_SESSION_TOKEN AWS_DEFAULT_PROFILE


# step <name> <command...>: run it, keep the last line, count a failure
step() {
  local name="$1"
  shift

  if "$@" > "$work/out" 2>&1; then
    printf '%-10s ok     %s\n' "$name" "$(grep -v '^$' "$work/out" | tail -1)"
  else
    printf '%-10s FAIL\n' "$name"
    sed 's/^/           /' "$work/out" | tail -25
    failed=$((failed + 1))
  fi
}


# prepare <module dir> <name>: a scratch copy with a local backend and a
# provider that is told not to look anything up
prepare() {
  local copy="$work/$2"

  mkdir -p "$copy"
  cp -Rf "$1"/. "$copy"/
  rm -rf "$copy/.terraform" "$copy/bootstrap"

  cat > "$copy/check_override.tf" <<'EOF'
terraform {
  backend "local" {}
}

provider "aws" {
  skip_credentials_validation = true
  skip_metadata_api_check     = true
  skip_region_validation      = true
  skip_requesting_account_id  = true
}
EOF

  echo "$copy"
}


# plan <name> <var args...>: plan with the network to AWS cut. Port 9 is the
# discard port: nothing answers there, so any call out fails at once.
# shellcheck disable=SC2329  # called through step, by name
plan() {
  local name="$1"
  shift

  HTTPS_PROXY="http://127.0.0.1:9" HTTP_PROXY="http://127.0.0.1:9" NO_PROXY="" \
    tofu -chdir="$site" plan -no-color -refresh=false -lock=false -out="$work/$name.tfplan" \
    -var-file="$site/terraform.tfvars.example" "$@" > "$work/$name.log" 2>&1
}


# holds <stage> <var args...>: the plan has to succeed and pass check-plan.py
# shellcheck disable=SC2329  # called through step, by name
holds() {
  local stage="$1"
  shift

  if ! plan "$stage" "$@"; then
    tail -20 "$work/$stage.log"
    return 1
  fi

  tofu -chdir="$site" show -json "$work/$stage.tfplan" > "$work/$stage.json"
  python3 "$root/scripts/check-plan.py" "$stage" "$work/$stage.json"
}


# refuses <words in the error> <var args...>: the plan has to fail, and say why
# shellcheck disable=SC2329  # called through step, by name
refuses() {
  local why="$1"
  shift

  if plan refused "$@"; then
    echo "it planned, and should have been refused"
    return 1
  fi

  if ! grep -q "$why" "$work/refused.log"; then
    echo "it failed for some other reason:"
    tail -12 "$work/refused.log"
    return 1
  fi

  echo "refused: $why"
}


# after_cutover <resource> <key> <type>: pretends the cutover happened, with a
# state that holds one of its records, and prints the plan argument that reads
# it. With the switch off, the plan then wants to delete that record
# shellcheck disable=SC2329  # called in a step's arguments
after_cutover() {
  cat > "$work/$1.tfstate" <<EOF
{
  "version": 4, "terraform_version": "1.10.0", "serial": 1,
  "lineage": "00000000-0000-0000-0000-000000000000", "outputs": {},
  "resources": [{
    "mode": "managed", "type": "aws_route53_record", "name": "$1",
    "provider": "provider[\"registry.opentofu.org/hashicorp/aws\"]",
    "instances": [{"index_key": $2, "schema_version": 2, "attributes": {
      "id": "Z0000000EXAMPLE_example.com_$3", "zone_id": "Z0000000EXAMPLE",
      "name": "example.com", "type": "$3", "ttl": 300, "records": ["example"]}}]
  }]
}
EOF
  echo "-state=$work/$1.tfstate"
}


# Main
echo "checking the infrastructure code..."

if [ -n "$build" ]; then
  step redirects python3 "$root/scripts/generate-redirects.py" --check --build "$build"
else
  step redirects python3 "$root/scripts/generate-redirects.py" --check
fi

step function node "$code/functions/viewer-request.test.js"
step headers node "$code/functions/viewer-response.test.js"
step format tofu fmt -check -recursive "$code"

site="$(prepare "$code" site)"
state="$(prepare "$code/bootstrap" bootstrap)"

# The provider is downloaded from the registry here, once, into the cache.
# -lockfile=readonly: the hashes in git are the ones that count.
if ! tofu -chdir="$site" init -no-color -lockfile=readonly > "$work/init.log" 2>&1 ||
   ! tofu -chdir="$state" init -no-color -lockfile=readonly >> "$work/init.log" 2>&1; then
  echo "tofu init did not finish... nothing after it was checked." >&2
  tail -15 "$work/init.log" >&2
  exit 2
fi

step validate tofu -chdir="$site" validate -no-color
step bootstrap tofu -chdir="$state" validate -no-color

provider="arn:aws:iam::000000000000:oidc-provider/token.actions.githubusercontent.com"
all_on=(-var request_certificate=true -var validate_with_dns=true -var attach_domain=true
        -var cutover_dns=true -var hosted_zone_id=Z0000000EXAMPLE
        -var "github_oidc_provider_arn=$provider")

step staging holds staging
# The cutover plan names an identity provider that already exists, the other
# path through iam.tf. That also makes the role's trust readable in the plan,
# which is where check-plan.py holds it to an exact audience, subject and branch
step cutover holds cutover "${all_on[@]}"
step no-cert refuses "attach_domain needs request_certificate" -var attach_domain=true
step no-attach refuses "cutover_dns needs hosted_zone_id and attach_domain" \
  -var cutover_dns=true -var hosted_zone_id=Z0000000EXAMPLE
step no-zone refuses "validate_with_dns needs hosted_zone_id" \
  -var request_certificate=true -var validate_with_dns=true

step no-undo refuses "aws_route53_record.www\[0\] has prevent_destroy set" "$(after_cutover www 0 CNAME)"
step no-undo-2 refuses "aws_route53_record.apex\[\"A\"\] has prevent_destroy set" "$(after_cutover apex '"A"' A)"

if [ "$failed" -gt 0 ]; then
  echo "steps=13 failed=$failed"
  echo "the infrastructure code did not hold."
  exit 1
fi

echo "steps=13 failed=0"
echo "the infrastructure code held, and no account was touched."
exit 0
