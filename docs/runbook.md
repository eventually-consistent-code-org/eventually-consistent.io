# Runbook: the move to AWS, and running the site after it

How do you move a live site to a new host without anyone noticing, and how
do you get back if they do? This is the order, the commands, and the two
ways back. One undoes a release, the other undoes the move, and they are
not the same thing.

**Where it stands (2026-12-31): gate 1 is done, the rest is not.** The
certificate is issued and nothing uses it yet. The site is served by GitHub
Pages. This is written before the move so nobody has to think it up during
one. How the pieces work is in [deploy.md](deploy.md),
and what staging proved is in [staging-report.md](staging-report.md).

## Outcome:

- **Five separate yeses from the owner**, one per gate below. A yes to one
  is not a yes to the next.
- **Three DNS records change**, and mail is not one of them.
- **The way back is written down first**, and it takes one command.

## Before you start

| What | How you know |
| --- | --- |
| Staging serves the release you want live | `check-host.py` against the saved release says `wrong=0` |
| The infrastructure matches its code | `tofu plan` says "No changes" |
| The old DNS values are saved | An export of the whole zone and an undo file, both kept outside this repository. Compare them with the zone again on the day |
| GitHub Pages still works | The live site answers, and its certificate has weeks left, see the next section |
| Nothing else is going on | No open deploy, and an hour in which you can watch |

The DNS lifetime (TTL) on all three records is already 300 seconds, so there
is nothing to lower in advance (read 2026-12-31). The zone has no CAA
record of its own, but that is not the whole story: `www` borrows GitHub's.
See gate 1.

## The date to know: 2027-02-10

GitHub's certificate for this domain ends that day (read from the Pages
settings, 2026-12-31). GitHub's documentation does not say whether it renews
while the domain points somewhere else, and issuing one depends on DNS that
points at GitHub. So take it as: **it probably won't.**

Until that day, undoing the move is one DNS change. After it, the site would
come back with a dead certificate, and browsers remember for a year that
this site is HTTPS only, so a visitor gets an error they can't click past.
A new one can take up to an hour once DNS points back (GitHub's
documentation, read 2026-12-31).

Decide about the old host before then, or accept the longer way back.

## The gates

Every `tofu` step is the same three moves: change one line in
`terraform.tfvars`, plan to a file, read it, and apply that file.

```bash
cd infrastructure/terraform
tofu plan -out=step.tfplan
tofu apply step.tfplan
```

What each plan has to say was read from the real account on 2026-12-31,
without applying anything. A plan that says something else is a reason to
stop.

### Gate 1: the certificate

`hosted_zone_id`, `request_certificate = true` and `validate_with_dns = true`.

- **The plan says:** 4 to add, 0 to change, 0 to destroy. The certificate,
  its two proof records in DNS, and the wait for AWS to see them.
- **Who can tell:** nobody. The two records are new names nothing uses.
- **Undo:** switch both off again. That deletes the certificate and the two
  records.

**Done 2026-12-31, on the second try.** The first request failed with
`CAA_ERROR`, and here is why. A CAA record says which certificate
authorities may issue for a name. `www` is a CNAME to GitHub, so a lookup
for its CAA record follows the CNAME and gets GitHub's answer: DigiCert,
Let's Encrypt and Sectigo. Amazon is not on that list. The apex passed and
`www` did not.

What got it through, should it ever be needed again:

1. In one DNS change, swap the `www` CNAME for `A` and `AAAA` records with
   the same GitHub addresses it already resolved to. Visitors reach the same
   servers and the same certificate. Save the batch that puts it back first.
2. Wait out the old record's five minutes, and check that public resolvers
   answer with no CNAME and no CAA for `www`.
3. Ask again: `tofu plan -replace='aws_acm_certificate.site[0]'`, to a file,
   then apply. A failed certificate can't be retried, only replaced.
4. Put the CNAME back and compare the zone with the export.

The swap was in place for a little over eight minutes. Afterwards the zone
held its 13 records unchanged plus the two proof records, and `tofu plan`
said "No changes".

AWS renews this certificate by itself only while something uses it (it read
"ineligible" on 2026-12-31, attached to nothing). Whether a renewal looks at
CAA again was not checked. It only matters if `www` points at GitHub when
one comes due, which is after a move that was undone and left that way.

### Gate 2: the domain on the distribution

`attach_domain = true`.

- **The plan says:** 0 to add, 3 to change, 0 to destroy. The distribution
  changes. The other two are policies that get worked out again because
  they name it.
- **Who can tell:** nobody, DNS still points at GitHub.
- **Then test the real name on the new host, before DNS knows about it:**

  ```bash
  EDGE=<the cloudfront.net name> scripts/check-host.py <the saved release> https://eventually-consistent.io
  ```

  It asks the new edge for the real name: the certificate, all the files,
  the moved addresses, the 404, `www` to the apex, and that nothing says
  `noindex`. It has to end with `wrong=0`. **Don't go on without that.**
- **Undo:** switch it off again.

### Gate 3: the words that name the host

The privacy page says who sees a visitor's address, and it names GitHub
Pages. `static/humans.txt` and the README name it too. The owner approves
the new words, the pull request is merged, and that release is deployed to
AWS and checked, right before gate 4. For the few minutes in between the
page describes the host you are about to be on.

### Gate 4: DNS. This is the move

`cutover_dns = true`.

- **The plan says:** 3 to add, 0 to change, 0 to destroy: the apex `A`, the
  apex `AAAA` and `www`. It says "add" because this code has never owned
  them. They exist, and this overwrites them. A plan that names any other
  record is wrong.
- **Who can tell:** everybody, over about five minutes. Some networks hold
  on to old answers for longer. Both hosts have the same site, so
  a visitor sees the same pages either way.

Then look at it from outside, straight away:

```bash
dig +short eventually-consistent.io A @1.1.1.1
dig +short eventually-consistent.io A @8.8.8.8
scripts/check-host.py <the saved release> https://eventually-consistent.io
scripts/check-outputs.py <the saved release> --base-url https://eventually-consistent.io
SITE_URL=https://eventually-consistent.io BROWSERS="chromium firefox webkit iphone android" scripts/check-browser.sh
dig +short eventually-consistent.io MX @1.1.1.1
```

And by hand: the home page on a phone with wifi off, a search, a feed
reader, and one email in and one out. Write the output into issue #28.
**The launch is not done until that is there.**

Undo it if any of these is true and you don't have the reason within ten
minutes: pages don't load, the certificate is refused, or `check-host.py`
finds missing files. A wrong word or a crooked picture is not a reason to
undo DNS. That is a release problem, see below.

### Gate 5: retiring the old host

Not on the same day. Keep GitHub Pages deploying until the owner says
otherwise, and not past the date above without deciding. When the time
comes, take the custom domain off Pages and stop its workflow, in that
order, and only with DNS already pointing away from GitHub. GitHub warns
that a domain still pointing at a disabled Pages site can be taken over by
someone else.

## Two ways back

Which one? Ask what is broken. If the pages are wrong, roll back the
release. If the host is wrong, undo DNS.

### The pages are wrong: roll back the release

Actions > Roll back AWS (manual), the commit to go back to, and "rollback".
It was done twice on staging and took about four minutes after the approval
([deploy.md](deploy.md)). DNS is not touched.

### The host is wrong: undo DNS

Works by itself, needs no build and no GitHub. The undo file holds the three
old records exactly as they were exported.

```bash
aws route53 change-resource-record-sets --hosted-zone-id <zone> --change-batch file://dns-undo.json
aws route53 wait resource-record-sets-changed --id <the change id it printed>
dig +short eventually-consistent.io A @1.1.1.1
```

The last line should print GitHub's four addresses, which start with
`185.199.`. Most visitors are back within five minutes.

**Do not undo it by turning `cutover_dns` off.** That asks to delete the
three records, and a site with no records is a site that is gone. The
records refuse to be deleted for that reason, and `check-infra.sh` proves
they do. After the undo, let the code forget them, then switch it off:

```bash
tofu state rm 'aws_route53_record.apex["A"]' 'aws_route53_record.apex["AAAA"]' 'aws_route53_record.www[0]'
# cutover_dns = false in terraform.tfvars
tofu plan          # has to say "No changes"
```

## Every day after the move

**Publishing takes one more step.** Merging to `main` still updates GitHub
Pages by itself. It does not update AWS, and after gate 4 AWS is what people
see. So:

1. Merge the pull request ([publishing.md](publishing.md)).
2. Actions > Deploy to AWS (manual) > Run workflow > type "deploy".
3. Approve it when it asks. Within seven days, or start a new one.
4. Look at the page. The edge cache is cleared by the deploy.

Forget step 2 and the article is on GitHub's copy, where nobody looks.

**What to look at in the first week:** the site itself, once a day, and the
budget emails. The alarms are at $5, $15 and $30 a month, and they do count:
the first real amount was read back on 2026-12-31. The distribution keeps
request and error counts in CloudWatch, with no visitor data in them:

```bash
aws cloudwatch get-metric-statistics --region us-east-1 --namespace AWS/CloudFront \
  --metric-name 5xxErrorRate --dimensions Name=DistributionId,Value=<id> Name=Region,Value=Global \
  --start-time <yesterday> --end-time <now> --period 3600 --statistics Average
```

## Known limitations

- **No access logs**, on purpose ([cost.md](cost.md)). After an incident
  there are counts to look at, not requests.
- **Nobody is paged.** No alarm watches for errors or for the site being
  down. The budget alarms are the only ones there are.
- **Two hosts, two deploys** until the old one is retired.
- **A deleted page stays up on AWS.** A deploy never deletes a file, so
  taking a page down means deleting it from the bucket by hand as well.
- **The content security policy only reports.** It blocks nothing yet.
- **The undo is written, not rehearsed.** The file was compared with the
  zone it came from (2026-12-31). Running it for real means moving DNS.

## TODO:

# - Decide whether a merge should start the AWS deploy by itself
# - An alarm for a site that is down, once it is the real one
# - Keep "where it stands" current, gate by gate

More to come...
