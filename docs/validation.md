# Validation

How do you know the site still does what it promised after a change? You
don't read it and nod... you run the checks. There are nineteen of them, one
command runs the lot, and every one has been made to fail on purpose so we
know it can.

## The short version

```bash
hugo --gc --minify --baseURL "https://eventually-consistent.io/"   # into public/
scripts/check-all.sh public
```

`held=19 failed=0 blocked=0 skipped=0` and exit 0 is a pass. Nothing else is.

- **Exit 1**: a check did not hold. Its output is printed under its name.
- **Exit 2**: a check could not run (a tool is missing, there was nothing to
  look at). That is not a pass, and the run says so.
- `SKIP="links browser"` leaves checks out by name. A skipped check is printed
  as skipped and counted.

## What each check guards

| Name | Script | What it guards |
| --- | --- | --- |
| `static` | `static-analysis.sh` | The checks themselves: shellcheck, pylint and pycodestyle, clean |
| `outputs` | `check-outputs.py <build>` | Feeds, search index, sitemap, LLM exports and structured data exist, parse, name only built pages, and carry no rating or price |
| `posts` | `check-posts.py <build>` | Every post in the baseline is where it was, saying what it said |
| `local-links` | `check-local-links.py <build>` | Every link, image, stylesheet, script and `#anchor` that stays on the site points at something that is there |
| `catalog` | `check-catalog.sh <build>` | The product pages, the catalog and the home page agree with each product's record |
| `privacy` | `check-privacy.sh <build>` | The site loads only the outside hosts the privacy page names |
| `redirects` | `check-redirects.sh <build> planned` | Every old address in `docs/redirect-manifest.md` lands where it says |
| `contrast` | `check-contrast.py` | Every text and background pairing meets WCAG 2.2 AA |
| `raw-colors` | `check-raw-colors.sh` | No stylesheet but the tokens file carries a raw color |
| `fixture` | `check-fixture-absent.sh <build>` | The component fixture is a draft and is in no page, feed or index |
| `products` | `check-products.sh` | A hostile product page stops the build; a private draft is in no file (20 scratch builds) |
| `journal` | `check-journal.sh` | Publishing needs no template edit; drafts and future posts are in no file; wrong frontmatter and colliding aliases stop the build (21 scratch builds) |
| `secrets` | `check-secrets.sh` | gitleaks finds nothing in the history (or in the files, where there is no history) |
| `cost` | `estimate-cost.py --check docs/cost.md` | The cost table in [cost.md](cost.md) is what the prices and planning numbers add up to; a price read more than 120 days ago is reported as stale |
| `mockups` | `check-mockups.py <build>` | Every picture served from `/img/mockups/` sits in a mockup figure whose caption opens with "Design mockup, not a screenshot.", has alt text, and is in the build |
| `infra` | `check-infra.sh <build>` | The infrastructure code, without an account: the edge redirect list is what [redirect-manifest.md](redirect-manifest.md) says and answers every alias page in the build; the edge function going in holds its table of 53 cases, and the one going out its 16; the distribution uses AWS's own cache and headers policies, which is all the Free plan takes; the code is formatted; both modules validate against the pinned provider; the staging plan touches no DNS and no certificate; the cutover plan touches five records and none of them mail; the deploy role wants an exact audience, repository, environment and branch; a stage switched on out of order does not plan. Credentials are placeholders and the plans run with the network to AWS cut |
| `deploy` | `check-deploy.sh` | The deploy and rollback script against a stand-in for `aws` (77 cases): the artifact is saved before the site changes and is never written over, assets go up before pages and pages before feeds, each kind of file gets its cache header, nothing is deleted, and a bad release, build or artifact is refused before any upload. The last six cases read the two AWS workflows: the five names come from secrets, the account number is masked, and the role's id is checked before the role is taken |
| `links` | `check-links.sh` | Outside links on the product, About and privacy pages answer |
| `browser` | `check-browser.sh` | 105 tests in a real browser: every route loads and holds its shape at phone and desktop width, navigation works at 320px with scripts off, search says where it stands, an accessibility scan is clean, a new post leads, a draft and a future post are nowhere, missing artwork falls back, nothing moves when a picture arrives late, and Tab reaches everything in order with a visible ring |

The frontmatter rules (required product fields, unique product ids, allowed
link schemes, known categories, aliases that don't collide) live in the
templates under `layouts/_partials/`, so a page that breaks one stops the
build itself. `products` and `journal` are the checks that prove those stops
work.

## Proof each one can fail

A check that has never been red has only ever measured itself. Each of these
was broken on purpose once, and this is what happened. Dates are when it was
last done.

| Check | How it was broken | Result |
| --- | --- | --- |
| `static` | A function in a new check grew past pylint's limit (not on purpose, the first run found it) | exit 1, the finding printed (2026-12-19) |
| `outputs` | A copy of the build damaged 17 ways, one at a time: a feed naming a page that was not built, a sitemap listing a redirect, a rating in structured data, an empty search index, and so on | 17 of 17 caught, exit 1; empty folder exit 2 (2026-12-19) |
| `posts` | A word changed in a post body, a space in a code block, a tag link, a date, a post deleted | 5 of 5 caught, exit 1 (2026-12-19) |
| `local-links` | An image deleted, a page deleted, a heading the table of contents points at renamed, a link climbing out of the site, a stale entry on the known list, a known entry with no reason, an empty folder | 7 of 7 caught (2026-12-19) |
| `catalog`, `privacy`, `redirects`, `contrast`, `raw-colors`, `fixture`, `links` | Recorded in [design-system.md](design-system.md) and [products.md](products.md) | (2026-12-16) |
| `products` | Each of its 20 cases is a planted bad page; the control case proves the canary is findable where it is published | (2026-12-16) |
| `journal` | Three defects planted in the templates: order by `lastmod`, post validation off, product page joined on tags | 7 of 18 cases failed, exit 1 (2026-12-19) |
| `secrets` | A key-shaped string made up on the spot, planted in a scratch folder, and again committed then deleted in a scratch repository | Found in the files and in the history, exit 1; no gitleaks exit 2. The script plants a control like this on every run (2026-12-19) |
| `cost` | A total in the document made cheaper by hand; the end marker removed; a document that is not there | Drift named, exit 1; exit 2; exit 2 (2026-12-19) |
| `mockups` | The label taken off one caption; a mockup shown as a plain picture; a picture path that climbs out of the build; a build with no mockups at all. And in the templates: a mockup from outside `/img/mockups/`, and a mockup through the plain `img` shortcode | Exit 1 three times, exit 2 for the empty build, and both template cases stopped the build with the error naming the shortcode; the untouched build passed as the control (2026-12-19) |
| `infra` | Thirteen breaks, one at a time, each in a scratch copy: unformatted code, the function's safety test switched off, the redirect list edited by hand, a mail record slipped into the code, a bucket opened to public ACLs, http left as http, code that has to ask AWS a question, a wildcard branch in the deploy role's trust, the branch condition taken out, a wildcard environment, a branch variable given as a wildcard, a machine without `tofu`, a plan that creates nothing | 13 of 13 caught: the named step failed with exit 1 eleven times, and exit 2 twice. The code that asks AWS a question died at the dead proxy, which is the proof the plans cannot reach an account (2026-12-19) |
| `deploy` | Ten defects planted in the deploy script, one at a time: pages before assets, a release id a character too short or long let through, the climbing-path test removed, the link test removed, the checksum no longer compared, a delete added, assets no longer cached for a year, the site changed before the artifact is saved, the write-once header dropped, a saved artifact written over on a second deploy | 10 of 10 caught, exit 1 each; the script as written passed as the control (2026-12-19) |
| `deploy`, the workflow cases | Five defects planted in copies of the two AWS workflows, one at a time: a bucket read from a variable, the role read from a variable, one name written in by hand, the account mask set to false, the mask line removed | 5 of 5 caught, exit 1 each; the workflows as written passed as the control (2026-12-20) |
| `infra`, the firewall rules | Five breaks, one at a time, each in a scratch copy: the firewall taken off the distribution, a firewall that blocks by default, six rules where the Free plan covers five, a firewall for the wrong service, a second firewall slipped in | 5 of 5 caught: the `staging` step failed with exit 1 each time; the code as written passed as the control (2026-12-20) |
| `infra`, the edge locations | The distribution limited to the cheapest price class again, in a scratch copy | Caught: `staging` and `cutover` both failed, exit 1 (2026-12-22) |
| `infra`, the policies and the headers | Eight breaks, one at a time, each in a scratch copy: a cache policy of our own, a headers policy of our own, a different ready-made policy, the outgoing function not attached, framing loosened, the permissions policy dropped, a header name with capitals, a function that wipes the other headers | 8 of 8 caught: the first four by `staging` and `cutover`, the rest by `headers`, exit 1 each time; the code as written passed as the control (2026-12-22) |
| `infra`, the repository's ids | Two breaks, each in a scratch copy: the repository given without its ids, and the ids stripped on the way into the role's trust | 2 of 2 caught: the variable's own rule refused the first, `cutover` the second, exit 1 each time; the code as written passed as the control (2026-12-22) |
| `browser`, the late picture | The pages as they were before the fix, then the fixed page with the logo's size taken out | 10 of 12 failed each time in Chromium, the home page's two held; the fixed pages passed 60 of 60 in five browsers (2026-12-25) |
| `browser`, the keyboard walk | The ring around the cards removed; a tab order forced on header links | 4 of 15 failed, then 15 of 15; the pages as written passed (2026-12-25) |
| `infra`, staging kept out of search | Seen at the edge before the rule was applied, by `check-host.py` | 178 of 178 files reported, exit 1; 0 after (2026-12-25) |
| `infra`, the way back from the cutover | The guard on the three DNS records taken off, in a scratch copy | Caught: `no-undo` and `no-undo-2` both failed, exit 1; the code as written passed as the control (2026-12-31) |
| `browser`, the keyboard walk's timing | The walk as it was, repeated 40 times in two browsers, next to the one that waits for the page to hold still | The old one failed 13 of 293 times on a page whose link back to the top fades in late: it pressed Tab before the link was there. The one that waits passed 180 of 180, and 40 of 40 on the page that had failed (2026-12-31) |
| `check-host.py`, asking an edge for another name | The real name asked of the staging edge, which has no certificate for it; an `EDGE` that is not a CloudFront name | Every request refused on the certificate, exit 1; exit 2 with nothing asked (2026-12-31) |
| `check-host.py`, run by hand | A byte added to a page, a page that is not up, a moved address with the wrong target, a published page marked draft, an address with a path on it, a folder with no build | 6 of 6 caught: exit 1 for the first four, exit 2 for the last two (2026-12-25) |
| `in-vm.sh`, a VM that restarts | A stand-in for `tart` that reports a new start part way through | Stopped within seconds, exit 2; a command that exits 3 still exits 3 (2026-12-25) |
| `deploy`, the role's id | Four breaks, each in a scratch copy: the id read from a variable, the id not read from the secret, the check on it loosened, the check moved after the role is taken. The check itself was also run with nothing, half an id and an ARN | 4 of 4 caught, exit 1 each time; the check refused all three and let a well-formed id through (2026-12-23) |
| `browser` | A copy of the site broken 7 ways, one at a time: search silent on no results, the journal oldest first, a page wider than a phone, links told apart by color alone, navigation hidden, missing artwork as a broken image, the fixture shipping | 7 of 7 caught, each by the test written for it (2026-12-19) |
| `check-all.sh` | The `static` failure above | `held=14 failed=1`, exit 1 (2026-12-19) |

## What the checks found

Not nothing. On the way to green:

- **A build that could hang.** With one kind of bad frontmatter, Hugo 0.163.3
  hung instead of stopping, about one build in eight. The template now avoids
  the combination that triggers it (16 of 16 builds stop cleanly), and the
  scratch-build checks stop any build that runs past two minutes and call it
  a failure.
- **A link on every page that points at nothing.** The theme links a Safari
  pinned-tab icon the site does not have. It is on the known list in
  `scripts/baseline/local-links-known.txt` with its reason, because the fix
  needs an approved one-color mark and none is invented here.
- **Search and archive pages announced as blog posts** in structured data.
  Fixed.
- **Two links told apart by color alone** on the search page. Underlined.

## Where the checks run

- **Pull requests:** `.github/workflows/pr.yml` builds the site and runs
  `check-all.sh` on a GitHub-hosted runner, with read-only permission, no
  secrets and no deploy. Tools are pinned: actions by commit, Hugo,
  gitleaks and OpenTofu by version and checksum, the linters and the browser test tools by
  version. Outside links are checked in their own step that reports and does
  not block, since a stranger's site being down should not fail your pull
  request.
- **On a Mac, in a VM:** `scripts/in-vm.sh` copies the working tree into a
  Tart macOS VM and runs a command there, so scratch builds, planted fixtures
  and a test browser stay off the machine you work on:

  ```bash
  TART_VM=<vm name> HISTORY=1 TOOLS="/path/to/gitleaks /path/to/shellcheck /path/to/tofu" \
    scripts/in-vm.sh sh -c 'scripts/check-all.sh "$BUILD"'
  ```

  It tests the tree as it is, committed or not, and never changes it.
  Everything it needs lives in one folder in the VM.

## What is not checked

Better said here than found out later:

- The pull request workflow going red on GitHub. It has run once, on the
  pull request that added it, and passed: `held=14 failed=0 blocked=0
  skipped=1` in 1m58s on `ubuntu-latest`, with outside links `ok=14` in
  their own step (2026-12-19). Every red proof above was made on a Mac, in
  the VM. Nobody has watched the workflow itself fail yet.
- Most of AWS. The checks themselves touch no account: `infra` plans
  against nothing and `deploy` talks to a stand-in. Real deploys to
  staging and two rollbacks were run between 2026-12-23 and 2026-12-30 and held,
  looked at by hand and not by one of these checks
  ([deploy.md](deploy.md) lists what is seen and what is not).
- Every pull request runs Chromium only. Firefox, WebKit (Safari's engine,
  not Safari) and two phones are run by hand with `BROWSERS`, last on
  2026-12-25 ([staging-report.md](staging-report.md)).
- A screen reader, by these checks. The owner went through staging with
  VoiceOver once (2026-12-28). An automated accessibility scan finds a
  minority of problems, so a clean scan is a floor.
- The live host, unless you ask. `check-host.py <build> https://<host>`
  compares a running host with a build, file by file, and is run by hand
  after a deploy.
- Page speed. No Lighthouse run is part of this.

## TODO:

# - Make the workflow fail once on a pull request, on purpose, and record it here
# - A one-color SVG mark for the Safari pinned-tab link, then drop the
#   known-list entry
# - `check-host.py` against the host after each deploy, by itself
# - A second browser on every pull request

More to come...
