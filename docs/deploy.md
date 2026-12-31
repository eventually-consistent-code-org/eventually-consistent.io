# Moving the site to AWS: infrastructure, deploy and rollback

What happens to a build after it passes the checks, and how you put an old
one back? This is the whole path, from an empty AWS account to the day DNS
changes hands, with the commands.

**Where it stands (2026-12-30): stage 0 is applied, and nothing past it.**
The staging site exists on a `cloudfront.net` address: the buckets, the
distribution, a firewall with no rules, the two edge functions, the
headers, the deploy role and three budget alarms. Three releases have been
deployed to it since 2026-12-23, and it was rolled back twice.
It is on CloudFront's flat-rate Free plan since 2026-12-22, see step 6
below. No certificate was requested and no DNS record was touched.
The site is served by GitHub Pages, by the same workflow as before, and
stays that way until the owner approves the cutover. What it costs is in [cost.md](cost.md).

## Outcome:

- **Infrastructure as code**, in `infrastructure/terraform/`, run with
  OpenTofu. A private bucket, a CloudFront distribution in front of it, two
  small functions at the edge, security headers, budget alarms and a deploy
  role. No server, no long-lived key.
- **Four switches, all off.** With all four off, the code builds a staging
  site on a `cloudfront.net` address and touches no certificate and no DNS.
  The last switch is the production cutover.
- **A deploy you can undo.** Every deploy saves the build as an artifact
  before it changes the site. A rollback puts an artifact back, after
  checking it is the one that was saved.
- **Checked without an account.** `scripts/check-infra.sh` validates the
  code and plans it with placeholder credentials and the network to AWS cut.
  `scripts/check-deploy.sh` tests the deploy script against a stand-in for
  the `aws` command.

## What gets built

| Piece | What it is for |
| --- | --- |
| Site bucket | The site's files. Private, encrypted, versioned. Only the distribution reads it |
| Artifact bucket | One archive and one checksum per release, kept a year. Only the deploy role reads and writes it, and a saved release is written once: the bucket refuses an upload that would replace it |
| Distribution | Serves the site over HTTPS, HTTP/2 and HTTP/3, compressed. HTTP is sent to HTTPS |
| Firewall | A web ACL in front of the distribution, with no rules: it lets everything through and keeps no samples of requests. It is there because a flat-rate plan needs one attached. Applied 2026-12-20 |
| Edge function, going in | Real 301s for moved addresses, `www` to the apex in one hop, `/about` to `/about/`, and directory indexes |
| Response headers | AWS's ready-made security policy: HSTS for a year on this host only (as Pages sends today), no sniffing, a referrer policy, framing by the site itself only |
| Edge function, going out | What the ready-made policy lacks: a content security policy that only reports for now, a permissions policy, and no framing at all. It also says `noindex` on a `cloudfront.net` address, and only there. CloudFront does not run it when the origin answers an error, so the 404 page goes without these three |
| Certificate | For the apex and `www`. Stage 1 |
| Budget alarms | One per threshold in [cost.md](cost.md), by email |
| Deploy role | What the deploy workflow becomes: write to the two buckets, invalidate this distribution. It cannot delete, and it cannot change infrastructure. Only a run started from `main`, in the `aws-production` environment of this repository, can take it |
| State bucket | Where OpenTofu remembers what it built. Made once by `bootstrap/` |

Two design choices worth knowing:

- **A missing page is a real 404.** The distribution may list the bucket as
  well as read it, which is what makes S3 answer "not found" instead of "not
  allowed" for a key that isn't there. The 404 then gets the site's own 404
  page. A 403 stays a 403.
- **One list of moved addresses.** The edge function's redirects are
  generated from [redirect-manifest.md](redirect-manifest.md) by
  `scripts/generate-redirects.py`, and the check fails when the two drift or
  when the build has an alias page the function would answer differently.
  The Hugo alias pages stay in the build as the fallback.

## The four stages

Each stage is one variable in `terraform.tfvars`. Turn one on, plan, read
the plan, apply. A stage switched on without the one before it does not
plan, and the check proves that.

| Stage | Variable | What changes | Who can see it |
| --- | --- | --- | --- |
| 0 | (none) | Buckets, distribution, function, headers, role, budgets | Nobody. It answers on a `cloudfront.net` address only |
| 1 | `request_certificate` | A certificate is requested | Nobody |
| 2 | `validate_with_dns` | The certificate's validation records are added to the zone | Nobody. They change where nothing points |
| 3 | `attach_domain` | The distribution answers for the apex and `www` | Nobody, until DNS points at it |
| 4 | `cutover_dns` | The apex and `www` records point at the distribution | **Everybody. This is the cutover** |

Stage 4 changes three records: the apex `A`, the apex `AAAA` and the `www`
`CNAME`. Nothing else in the zone is in this code, and `check-infra.sh`
fails a plan that holds a mail or zone record. Undoing the cutover means
putting the old values back, so write them down before stage 4. `destroy`
will not do that for you, and the three records refuse to be destroyed. The
order, the checks and the way back are in [runbook.md](runbook.md).

## One-time setup (the owner's hands)

Steps 1 to 4 were done on 2026-12-20, on the owner's word, and so were 7
and 8: the environment and its two rules, and the secrets, each
listed back the same day. Step 5 was done then too. Step 6 is open, in
#33, and is waiting on a decision. Each step is the owner's to do or to
ask for, and each one that costs money or changes something outside this
repository says so.

1. **Decide the plan and the budget** in [cost.md](cost.md).
2. **Make the state bucket.** Creates one bucket. Pennies a month.

   ```bash
   tofu -chdir=infrastructure/terraform/bootstrap init
   tofu -chdir=infrastructure/terraform/bootstrap apply
   ```

3. **Fill in the two local files.** Both are ignored by git, on purpose:
   they name your account's resources.

   ```bash
   cd infrastructure/terraform
   cp -f backend.hcl.example backend.hcl                 # the state bucket's name goes here
   cp -f terraform.tfvars.example terraform.tfvars       # the alarm address goes here
   tofu init -backend-config=backend.hcl
   ```

4. **Plan stage 0, read it, apply it.** Creates the staging site.

   ```bash
   tofu plan -out=stage0.tfplan
   tofu apply stage0.tfplan
   tofu output
   ```

5. **Switch on the Project tag as a cost allocation tag** in the billing
   console, or with `aws ce update-cost-allocation-tags-status`. Until
   then the budgets count nothing, because they only count what carries
   the tag. Done 2026-12-20: the tag reads back `Active`. The billing
   guide says reports can take a day to follow.
6. **Subscribe the distribution to a flat-rate plan,** if that was the
   decision. That is a console or CLI step; this code does not do it.
   It is also not one step: a plan needs a web ACL attached to the
   distribution first, and the stage 0 that was applied had none. The
   code carries one now (`firewall.tf`), and it was applied on
   2026-12-20: one added, the distribution changed, a second plan found
   nothing to change, and the staging address answered the same seven
   requests the same way.

   ```bash
   aws pricing-plan-manager create-subscription --region us-east-1 \
     --plan-family CloudFront --plan-tier FREE \
     --resource-arns "$(tofu output -raw distribution_arn)" "$(tofu output -raw firewall_arn)"
   ```

   It was refused four times before it worked. The error only says "not
   eligible for this subscription tier" and names the distribution. The
   reason is in the console, on the plan's own button, and there were two:
   a price class, the setting that limits which edge locations serve a
   site, and then custom cache and response headers policies, which start
   at the Business plan. Both are gone from the code, and
   `check-plan.py` refuses them from here on. Accepted 2026-12-22.

   Swapping a policy takes two applies. OpenTofu deletes the old one
   before it changes the distribution, and AWS refuses to delete a policy
   in use. Apply the distribution first
   (`-target=aws_cloudfront_distribution.site`), then the rest.
7. **Make the `aws-production` environment, with its two rules.** In the
   repository settings, under Environments: limit deployment branches to
   `main`, and add yourself as a required reviewer so a deploy waits for a
   click. These are not optional. The role checks the branch itself, and
   the environment checks it again from GitHub's side: two locks, kept by
   two different systems.
8. **Tell GitHub where things are.** Five secrets on the `aws-production`
   environment. Four from `tofu output`: `AWS_DEPLOY_ROLE_ARN`,
   `AWS_SITE_BUCKET`, `AWS_ARTIFACT_BUCKET`, `AWS_DISTRIBUTION_ID`. The
   fifth is `AWS_DEPLOY_ROLE_ID`, the role's own id, which the role step
   prints when it signs in. A role that is deleted and made again gets a
   new id, so set this one again then:

   ```bash
   aws iam get-role --role-name <the deploy role> --query Role.RoleId --output text
   ```

   Why
   secrets, when they name things and open nothing? Because a step's
   inputs and environment are printed in its log, and this repository's
   logs are public. A secret is masked there; a variable is not. And why
   on the environment? So only a job that has passed the environment's
   two rules is ever handed them.

If the account already has a GitHub OIDC provider, put its ARN in
`github_oidc_provider_arn`. An account holds one, and a second one fails to
create.

## Deploying

```text
Actions > Deploy to AWS (manual) > Run workflow > type "deploy"
```

Only from `main`, only by hand. It builds, then waits for the owner's
approval. The build is kept for seven days: approve later than that and the
run fails before it reaches AWS, so start a new one. What it does, in order:

1. Builds the site the way production does and runs the build's checks.
2. Saves the build as `releases/<commit>.tar.gz` with its checksum. If that
   fails, the site is not touched. A release is saved once: deploy the same
   commit again and the artifact it already has is kept, not replaced.
3. Uploads fingerprinted assets, then pictures and the rest, then pages
   (deepest first, the home page last), then feeds and indexes. A page never
   points at something that isn't up yet.
4. Clears the edge cache and writes down which release is live.

It never deletes a file. A page removed from the site stays in the bucket
until someone removes it on purpose, and a file it overwrites is still there
as an older version for 30 days.

| Kind of file | Cache-Control |
| --- | --- |
| Fingerprinted CSS and JS | `public, max-age=31536000, immutable` |
| Pictures, fonts, text files | `public, max-age=86400` |
| Pages | `public, max-age=0, s-maxage=300, must-revalidate` |
| Feeds, sitemap, search index | `public, max-age=300` |

A file type the script has not been taught stops the deploy before anything
is uploaded. That is on purpose: teach it in `scripts/deploy-site.sh`, with
its content type, and it ships.

## Rolling back

```text
Actions > Roll back AWS (manual) > Run workflow > the commit to go back to, and "rollback"
```

The script fetches that release's artifact, compares it with its checksum,
refuses an archive with a path that climbs out of it or a link in it, and
then uploads it exactly the way a deploy does.

What protects the way back? Two different things, for two different
problems. The checksum catches an archive that was damaged or half written.
It does nothing against someone who can write to the bucket, since they
could replace both files... so the bucket does not let them. An upload to a
saved release has to ask S3 to refuse if the key is already there, the
bucket's policy refuses any upload that does not ask, and the deploy role
cannot delete. A release, once saved, stays the release that was saved.

## What the logs say

One line per change of state, with the release in it:

```text
release 3d0e04c: saving the artifact...
artifact saved.
uploading 4 asset files...
release 3d0e04c -> live (232 files, invalidation I2J0EXAMPLE)
```

And one per way it can fail: the artifact not saved (site untouched), an
upload failing part way (which file, how many went before it, and the
rollback command), the cache not cleared, the live record not written.
Exit 2 always means "refused, nothing uploaded."

## What is proven, and what is not

| Claim | Held by | Kind |
| --- | --- | --- |
| The code validates against the pinned provider | `check-infra.sh`, steps `validate` and `bootstrap` | asserted |
| Stage 0 touches no DNS and no certificate | `check-infra.sh`, step `staging`. The real apply of 2026-12-20 agreed: 25 resources, none of them a record or a certificate, the zone's record count unchanged, and a second plan found nothing to change | asserted |
| The cutover touches five records and none of them mail | `check-infra.sh`, step `cutover` | asserted |
| A stage out of order does not plan | `check-infra.sh`, three `no-` steps | asserted |
| Switching the cutover off again does not delete the site's DNS records | `check-infra.sh`, steps `no-undo` and `no-undo-2` | asserted |
| The checks never call AWS | Plans run with the proxy pointed at a dead port; code that needs AWS fails there | asserted |
| Redirects only ever stay on this site | `viewer-request.test.js`, the hostile half of its table | asserted |
| The distribution has a firewall attached, it is one for CloudFront, it lets through by default and it carries no more rules than the Free plan covers | `check-infra.sh`, steps `staging` and `cutover` | asserted |
| The distribution is on the Free plan | `list-subscriptions`: tier FREE, status ACTIVE, and a second plan of this code still finds nothing to change | seen, 2026-12-22 |
| The distribution uses AWS's own cache and headers policies, none of ours, and runs both edge functions | `check-infra.sh`, steps `staging` and `cutover` | asserted |
| Staging is kept out of search engines, and the real site never is | `viewer-response.test.js`, five of its cases. At the edge: 178 of 178 files on the staging address said `noindex` | asserted under Node, seen 2026-12-25 |
| The outgoing function sends the three headers `cdn.tf` lists and leaves the rest alone | `check-infra.sh`, step `headers` | asserted, under Node |
| At the edge, the outgoing function's DENY wins over the policy's SAMEORIGIN | Every one of the 178 files served on 2026-12-23 carried DENY, the permissions policy and the content security policy. AWS's documentation does not promise it | seen, 2026-12-23 |
| What staging serves is what was uploaded | All 235 objects asked for at the edge on 2026-12-23: 178 came back byte for byte with a 200, 57 answered 301 as moved addresses, 0 wrong. A missing page got the site's own 404 page | seen once, 2026-12-23 |
| The distribution is served from every edge location, which a flat-rate plan asks for | `check-infra.sh`, steps `staging` and `cutover` | asserted |
| The deploy role wants an exact audience, repository, environment and branch, no wildcard, and the repository with its two ids | `check-infra.sh`, step `cutover`, which reads the role's trust out of the plan | asserted |
| A deploy that cannot take the role uploads nothing | The first run, 2026-12-22: the role named the repository without its ids, GitHub's token has them, and AWS refused it. The job stopped before the deploy step | seen once, 2026-12-22 |
| A run from another branch does not deploy | A run from the review branch, 2026-12-22: both jobs skipped by the workflow's own condition. The environment's rule and the role's were not reached | partly seen, 2026-12-22 |
| The deploy script saves a release once and never writes over one | `check-deploy.sh` | asserted, against a stand-in |
| The two AWS workflows read the five names from secrets, never from variables, ask for the account number to be masked, and check the role's id is set before they take the role | `check-deploy.sh`, its last six cases | asserted |
| A run's log does not print the four names or the account number as text | The whole logs of three good runs, two deploys and a rollback, searched for each: 0 hits | seen, 2026-12-23 |
| Nor the role's id | The first run printed it. It became a secret the same day and that run's log was deleted. The two runs since print `***` in its place, and the same search still finds it in a kept copy of the first log | seen, 2026-12-23 |
| The bucket refuses an overwrite of a saved release | Tried on the first release, 2026-12-23, by the owner's own user: an upload that did not ask first got AccessDenied from the bucket policy, one that asked got PreconditionFailed, and the number of versions did not change | seen once, 2026-12-23 |
| GitHub puts the branch in the token's `ref` for a manual run | The role requires it, and AWS let the run from `main` in | seen once, 2026-12-23 |
| Upload order, headers, no deletes | `check-deploy.sh` | asserted, against a stand-in |
| A bad release, build or artifact is refused before any upload | `check-deploy.sh` | asserted, against a stand-in |
| The real `aws` command accepts the script's calls | Two deploys: 235 files each, the artifact and its checksum, the invalidation, the live record. One rollback: the download, the same 235 files, the invalidation, the live record | seen, 2026-12-23 |
| The workflows run | Deploy twice, roll back once, each after the owner approved it | seen, 2026-12-23 |
| The function behaves at the edge as it does under Node | Seven requests to the staging address on 2026-12-20: a moved address, a missing slash and `/journal/` each got their 301, http went to https, and a missing page and a doubled-slash path got a 404 and no redirect. The rest of the table has not been asked at the edge | partly seen, 2026-12-20 |
| A missing page is a real 404, and carries the ready-made policy's headers | Four requests on 2026-12-22, after the policies were swapped: a 404 from the empty bucket, not a 403, with HSTS, no sniffing, the referrer policy and SAMEORIGIN, and without the three the outgoing function adds. The redirects answered the same way | seen once, 2026-12-22 |
| A rollback works against the real thing | `150349f` rolled back to `23c69a3`, 2026-12-23, 3m29s: the live record went back to `23c69a3`, every object in the bucket was written again, and all 235 asked for at the edge came back right, 0 wrong. Both artifacts were left as they were | seen once, 2026-12-23 |
| A rollback replaces pages that differ | `fbd70a9` rolled back to `23c69a3`, 2026-12-28, 3m42s. Every product page differs between the two: all 178 files matched the old release afterwards, and the same check against the new one found 79 wrong | seen once, 2026-12-28 |

The rehearsal is done (2026-12-23): a deploy, a look at every file it put
up, an overwrite that was refused, a second deploy, and a rollback to the
first. The live record and the time on each object say the rollback
happened. The pages can't, because the two releases hold the same files.
So it was done again on 2026-12-28, across a release that changed every
product page, and there the pages say it too
([staging-report.md](staging-report.md)).

## TODO:

# - Which workflow file may take the role is not pinned, only the branch
# - Watch the content security policy reports, then make it enforce
# - A metric and an alarm for a failed deploy, once there is a deploy to fail

More to come...
