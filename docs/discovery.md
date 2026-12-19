# Eventually Consistent 2.0: discovery

Date: 2026-12-16 · Branch: `redesign/ecc-v2` · Baseline: `7b684da` (`origin/main`)

Outcome: before a single template changes, know exactly what the site is
today, what has to survive, and what the redesign plan got right or wrong
about it. Everything below was measured on the date above. Where something
was not checked, it says so.

Nothing in production was touched. The only writes are this file,
`docs/redirect-manifest.md` and three check scripts under `scripts/`.

## The short version

- **Live matches source.** A build of `origin/main` with the pinned Hugo is
  byte-identical to the live site across all 163 text files. The suspected
  live-versus-source mismatch is not real.
- **Every legacy URL is accounted for.** 40 rows in the redirect manifest,
  37 hold today, 3 are pages that do not exist yet. The check for the
  post-redesign state is written and red, as it should be until Phase 3.
- **Two outbound links on the Tailor page are broken right now,** on the
  live site. That is a bug today, not a redesign task.
- **The EGAD! source repository is archived** (read-only). The flagship's
  "View source" action needs an owner decision.
- **DNS is already on Route 53.** The AWS migration does not need a DNS
  provider move, only record changes. Mail records exist and must survive.
- **A design exists for the marketing pages, not for the journal.** Home,
  product detail variants and the design system are in Stitch. Journal,
  article, search, About and 404 screens are not.

## 1. Repository baseline

| Item | Value |
|---|---|
| Remote | `eventually-consistent-code-org/eventually-consistent.io` (public) |
| `origin/main` | `7b684da297a5e87729bd5a24b303f210311362be`, 2026-12-16, merge of PR #8 |
| Matches spec baseline | yes, same SHA |
| Working branch | `redesign/ecc-v2`, cut from `origin/main`, no upstream set |
| Theme | PaperMod submodule pinned at `154d006e0182dfc7da38008323976b02e6bfab4a` |
| Hugo in CI | Extended 0.163.3 (`.github/workflows/hugo.yml`) |
| Deploy | push to `main`, GitHub-hosted `ubuntu-latest`, GitHub Pages artifact |
| Tracker before this work | 0 issues, 0 milestones |

Custom code on top of the theme, all of it small:

| Path | Bytes | Role |
|---|---|---|
| `layouts/list.html` | 4,635 | list override: flash badges, home feed limited to posts |
| `layouts/home.llms.txt` | 1,497 | `/llms.txt` |
| `layouts/home.llmsfull.txt` | 938 | `/llms-full.txt` |
| `layouts/_partials/extend_head.html` | 2,592 | analytics script (production only), badge styles |
| `layouts/_partials/templates/schema_json.html` | 6,147 | JSON-LD override |
| `layouts/shortcodes/img.html` | 518 | image shortcode |
| `assets/css/extended/aqua.css` | 9,166 | the Aqua restyle |

Content: 10 posts, 5 project pages plus the section index, About, Archive,
Search. All TOML frontmatter. No drafts.

## 2. Pinned build

Local Homebrew Hugo is 0.172.2, newer than CI. Evidence builds used the CI
pin instead: the 0.163.3 macOS package, checksum-verified against the
release's `checksums.txt`, expanded to a scratch directory, never installed.

```text
$ shasum -a 256 hugo_extended_0.163.3_darwin-universal.pkg
1a50eba794dcfd5429c1f002cf44653cc4de90507d85e33d83b9fbbab55e9aa2   (matches checksums.txt)

$ HUGO_ENVIRONMENT=production HUGO_ENV=production hugo --gc --minify --baseURL "https://eventually-consistent.io/"
hugo v0.163.3-4d22555aebf458d5d150500c9ac4bee5b24cf0d3+extended darwin/arm64

WARN  deprecated: project config key languageCode was deprecated in Hugo v0.158.0 ... Use locale instead.
WARN  deprecated: .Language.LanguageDirection was deprecated in Hugo v0.158.0 ... Use .Language.Direction instead.
WARN  deprecated: .Language.LanguageCode was deprecated in Hugo v0.158.0 ... Use .Language.Locale instead.

 Pages            │ 114
 Paginator pages  │   0
 Static files     │  23
 Processed images │   1
 Aliases          │  45
Total in 68 ms          (exit 0)
```

185 files written, 109 of them HTML. The first warning is ours
(`hugo.toml`); the other two come from the theme.

Uncompressed weight of the current home page, from that build: HTML
18,358 bytes, stylesheet 24,117 bytes, search script 18,538 bytes. That is
the number PERF-02 has to beat or justify.

## 3. Live site

Probed with `curl` on 2026-12-16.

| Request | Result |
|---|---|
| `https://eventually-consistent.io/` | 200, `server: GitHub.com`, `cache-control: max-age=600` |
| `http://eventually-consistent.io/` | 301 to `https://eventually-consistent.io/` |
| `https://www.eventually-consistent.io/` | 301 to the apex |
| `/posts/reading-is-the-job` (no slash) | 301 to the slashed URL |
| `/projects/cairn/`, `/projects/cairn-quickstart/` | 200, alias pages (297 and 330 bytes) |
| `/index.xml` | 200 `application/xml` |
| `/index.json` | 200 `application/json` |
| `/llms.txt`, `/llms-full.txt`, `/robots.txt` | 200 `text/plain` |
| `/sitemap.xml` | 200, 63 URLs |
| `/.well-known/security.txt` | 200, expires 2027-10-01 |
| `/journal/`, `/products/`, `/privacy/` | 404 (do not exist yet) |
| `/definitely-not-here/` | 404 with the themed page: a real 404 status |

TLS: Let's Encrypt, subject `eventually-consistent.io`, SAN covers the apex
and `www`, valid 2026-11-12 to 2027-02-10 (renewed by GitHub Pages).

Headers worth knowing for Phase 5: Pages already sends
`strict-transport-security: max-age=31556952` with no `includeSubDomains`.
The CloudFront policy has to send an equivalent or the site loses HSTS at
cutover.

Latest Pages deployment: workflow run for `7b684da`, 2026-12-16T10:23:33Z,
success. Live `last-modified` is 10:23:56Z the same day.

### Live versus source

```text
$ scripts/compare-live.sh <pinned-build>/public
identical=163 different=0 http_errors=0
live matches the build.          (exit 0)
```

The check was made to fail on purpose before it was trusted: one appended
comment in `index.html` gives `DIFF index.html build=18376 live=18358`,
exit 1; an empty directory gives "nothing was compared", exit 2.

### DNS

| Record | Value |
|---|---|
| NS | four `awsdns` name servers: the zone is hosted on Route 53 |
| apex A / AAAA | the four GitHub Pages addresses, IPv4 and IPv6 |
| `www` CNAME | the organization's `github.io` host |
| MX | one record, a hosted mail provider |
| TXT | SPF and a mail-provider verification record |

Which AWS account owns the zone was **not checked**; no AWS API was called
in this phase. The mail records are the ones a careless cutover breaks.

### Browser baseline

Chromium via Playwright, 7 routes at 1440, 390 and 320 pixels wide, full-page
screenshots kept locally (not committed).

- Every route returned its expected status; one `h1` per page except the 404
  page, which has none; no image without an `alt` attribute.
- The document scrolls sideways by 22px at every width tested. At 320px the
  six-item menu also runs to x=379 against a 305px viewport. Cause of the
  constant 22px not isolated; the header and the custom scrollbar are both
  replaced in Phase 2, so it gets re-measured there.
- Only third-party script: the analytics counter, production builds only.

Not run in this phase: Lighthouse, an automated accessibility scan, any
performance trace, screen-reader passes. They are Phase 2 and Phase 6 work
and are listed in the acceptance mapping below.

Note for whoever writes the browser tests: those two dozen page loads hit the
analytics counter. Block that host in test runs.

## 4. Routes and redirects

Full table in [`redirect-manifest.md`](redirect-manifest.md).

```text
$ scripts/check-redirects.sh <pinned-build>/public today
ok=37 broken=0 skipped=3
redirect manifest holds.         (exit 0)

$ scripts/check-redirects.sh <pinned-build>/public planned
MISSING DEST  /privacy/ -> /privacy/
MISSING DEST  /products/ -> /products/
MISSING SOURCE  /journal/ (should redirect to /posts/)
MISSING DEST  /projects/ -> /products/
... (7 more product rows)
ok=27 broken=11 skipped=2
redirect manifest does not hold. (exit 1)
```

The second run is the Phase 3 to-do list in machine form. Chain detection was
proved separately: turning `/projects/egad/` into an alias in a copy of the
build makes the check report `CHAIN /projects/cairn/ -> /projects/egad/ -> /`.

Two things the spec did not know:

1. **GitHub Pages cannot issue a 301 for a path.** Hugo aliases are 200 pages
   with a meta refresh and a canonical link. Real permanent redirects arrive
   with the edge function in Phase 5; until then "redirect" means alias.
2. **The Cairn aliases will chain if nobody looks.** They point at
   `/projects/egad/` today. Moving that page without re-pointing them makes
   two hops.

## 5. Machine-readable outputs and structured data

All five home outputs (`HTML`, `RSS`, `JSON`, `llms`, `llmsfull`) hang off the
home page kind. Replacing the home template must not disturb the other four.

JSON-LD types found in the baseline build:

| Page | Types |
|---|---|
| Home | `WebSite`, `Person` |
| Post | `BlogPosting`, `BreadcrumbList`, `Person`, `WebPage` |
| EGAD! page | `SoftwareSourceCode`, `BreadcrumbList`, `Person` |
| Quick-start | `TechArticle`, `BreadcrumbList`, `Person`, `WebPage` |
| About | `ProfilePage`, `Person`, `BreadcrumbList` |
| Projects list | `BreadcrumbList` only |

The publisher is a `Person` today by design (`params.schema.publisherType`).
The spec wants `Organization` for the studio "when appropriate"; that is an
owner decision, not a default.

One trap for Phase 3: `layouts/home.llmsfull.txt` ranges over every regular
page except search and archive. Any new content file lands in
`/llms-full.txt` automatically, card or no card. The non-public-product test
has to look there.

## 6. Products

Facts from read-only queries against the public source hosts on 2026-12-16.
"Proposed label" was a proposal; the owner approved all four on 2026-12-19.

| Product | Source link | License (as detected by the host) | Releases | Live destination | Proposed label | Owner decision |
|---|---|---|---|---|---|---|
| EGAD! | 200, public, **archived (read-only)** | MIT | no release object; tags `v5` to `v7`; package version 2.9.3 | none, it installs as a plugin | available | approved 2026-12-19 |
| TagManager | 200, public | **none detected** | none | none, self-hosted | available | approved 2026-12-19 |
| OKRDoKey | 200, public | Apache-2.0 | none | none, self-hosted | available | approved 2026-12-19 |
| Tailor | **404 for an anonymous visitor** | not visible | not visible | page links a hostname with **no DNS record** | in development | approved 2026-12-19 |

```text
$ scripts/check-links.sh
ok          200  https://github.com/eventually-consistent-code-org/cairn2
ok          200  https://github.com/eventually-consistent-code-org/okrdokey
ok          200  https://github.com/eventually-consistent-code-org/TagManager
BROKEN      404  https://github.com/eventually-consistent-code-org/tailor
BROKEN      000  https://tailor.eventually-consistent.io
... (9 more ok)
ok=12 unverified=0 broken=2
broken links found.              (exit 1)
```

What that means for the catalog:

- **Tailor cannot carry a "Try" or "View source" action today.** Neither
  target resolves for a visitor. Until one does, its page gets "Learn more"
  and nothing else. The broken links are live now and worth fixing on `main`
  without waiting for the redesign.
- **EGAD!'s source link works but lands on a read-only archive.** Fine for
  "View source" only if that is still the canonical public home.
- **TagManager has no license file the host can detect,** and its repository
  description still describes the original tag-check script. The product page
  should not state a license until one exists.
- **Nothing here has a release object.** No page should say "download".

The source repository for EGAD! names
`https://www.eventually-consistent.io/projects/cairn/` as its homepage. That
URL has to keep resolving (it is in the manifest).

## 7. Artwork

Committed under `static/img/`:

| File | Size | Alpha | Used by |
|---|---|---|---|
| `logo-sphere.png` | 512 × 512 | yes | header mark, home hero (a second copy lives in `assets/img/`) |
| `egad-logo.webp` | 600 × 200 | no | EGAD! page, quick-start, launch post |
| `tagmanager-icon.jpg` / `-logo.jpg` | 512 × 512 / 640 × 429 | no | TagManager page, share image |
| `okrdokey-icon.jpg` / `-logo.jpg` | 512 × 512 / 640 × 960 | no | OKRDoKey page, share image |
| `tailor-icon.jpg` / `-logo.jpg` | 440 × 440 / 440 × 440 | no | Tailor page, share image |
| `cairn-logo-h.jpg`, `cairn-logo-v.jpg`, `cairn-workflow.png` | various | no | historical posts; not to be reused for EGAD! |
| `me.jpg` | 240 × 320 | no | About, `Person` schema |
| `og-default.png` | 1200 × 630 | yes | default share card |

Gaps for a card grid:

- Product marks are JPEGs with baked-in backgrounds at three different aspect
  ratios. A uniform card needs square marks with transparency.
- Higher-resolution transparent marks have been supplied locally for the
  sphere, OKRDoKey and Tailor (1254 × 1254). None supplied for TagManager or
  EGAD!. Those two use the existing files or a text treatment.
- The EGAD! mark is a 3:1 wordmark. It fits a flagship panel, not a square
  card slot.
- Nothing is in AVIF, and only one WebP exists. Responsive sizes come from
  Hugo's image pipeline in Phase 3; originals move to `assets/` for that.

## 8. Design input

A Stitch project holds a design system and ten exported screens: home,
EGAD! detail, a commercial-app detail variant, a self-hosted detail variant
and a development-preview variant, each at 1440 and 390 pixels.

Tokens match the spec's section 7 table exactly for color, space and radius.

What is missing:

| Gap | Effect |
|---|---|
| Catalog screens would not export (the tool refused a response over 16 MB, twice) | catalog layout comes from the home grid and the card component; owner confirms in Stitch |
| No journal index, article, search, About or 404 screens | Phase 4 has no design to implement; needs another design pass or an explicit "derive from the components" decision |
| No 320 / 768 / 1024 / 1920 examples, no long-title or missing-art states | the responsive contract in Phase 2 is written from the spec, not from pictures |
| No screenshots available from the export | review happens in Stitch or on the local fixture page |

Where the exports depart from the spec, and what Phase 2 does about it:

| Export | Spec | Resolution |
|---|---|---|
| Libre Franklin, Source Sans 3, Source Code Pro from a font CDN | system UI stack, no remote fonts | **owner decision.** Default: system stack. If the faces matter, self-host them. |
| Tailwind from a CDN, an icon font from a CDN | no framework, no new dependency | not vendored. Rebuilt as plain CSS on the tokens; icons as inline SVG. |
| Product card is an article with a button in its footer | card is one semantic link | one link on the title, stretched over the card |
| Footer: privacy, contact, GitHub | brand, founder, RSS, source, privacy, security, contact | follow the spec |
| Journal cards show date and title | also a category | follow the spec once categories exist (Phase 4) |
| Status badges carry `role="status"` | static labels | plain text labels; `role="status"` is for live updates |
| Mobile menu toggles with a script, no Escape, no focus handling | works without JavaScript | native disclosure first, script only as enhancement |
| Flagship panel: one sentence plus subhead | two-sentence description | copy decision, owner |

Copy in the exports that has to be verified against the product before it
ships, because a design tool wrote it: the list of what EGAD! has "shipped
today", a container image path and a "zero external telemetry" line on the
self-hosted variant, and a "public commercial web app" badge on the Tailor
variant that section 6 contradicts.

## 9. The plan against reality

| The planning documents say | Found |
|---|---|
| Baseline `7b684da`, recheck | confirmed, it is `origin/main` |
| Hugo Extended 0.163.3, PaperMod submodule | confirmed |
| Pages deployment on hosted runners | confirmed, as of PR #8 on 2026-12-16. `README.md` still says self-hosted runners: stale sentence |
| Ten articles; EGAD!, quick-start, OKRDoKey, TagManager, Tailor | confirmed |
| A live-versus-source discrepancy may exist | it does not: 163 of 163 identical |
| `www` is an alternate hostname | confirmed, 301 to apex, certificate covers both |
| SEO, JSON-LD, RSS, search, `llms.txt` must survive | all present and inventoried |
| Route 53 optional, keep the DNS provider if suitable | the zone is already on Route 53 |
| Existing `/projects/` URLs must permanently redirect | possible as aliases now, as 301s only from Phase 5 |
| Tailor is an existing public product with a live destination to verify | no public source, no live destination |
| EGAD!: confirm current release and migration status | public source is archived; no release object |
| Privacy page explains actual data processing | there is something to explain: a cookieless analytics counter loads in production |
| Add an article `category` field | Hugo's default `categories` taxonomy already emits an empty `/categories/`. Use the taxonomy or a plain param, decide in Phase 4, not both |
| Terraform | fine; whether the tool is Terraform or OpenTofu is open |
| Phases numbered 0 to 5 | the tracker numbers them 1 to 6 (it has no phase 0). Spec milestone N is tracker phase N+1 |

## 10. Risk register

| # | Risk | Likelihood | Impact | Mitigation | Phase |
|---|---|---|---|---|---|
| R1 | New home template breaks RSS, search index or LLM exports, which share the home page kind | medium | high | endpoint check on every build; compare feeds to the baseline build | 3, 4 |
| R2 | Cairn aliases become a two-hop chain when product pages move | high if ignored | medium | `check-redirects.sh planned` must be green before merge | 3 |
| R3 | A non-public product leaks through `/llms-full.txt`, the search index or the sitemap even though no card shows it | medium | high | page not generated at all; hostile fixture test across every output | 3 |
| R4 | `aqua.css` styles `button`, `a`, `h1`–`h3` and `main.main` globally, so new components inherit gel and window chrome | certain | medium | scope legacy rules to the reading layout before adding components | 2 |
| R5 | Local Hugo is newer than CI; local builds differ from deployed ones | certain | low | evidence builds use the pin; document how to get it | all |
| R6 | Theme and config already emit three deprecation warnings | low | medium later | no Hugo or theme bump inside this project; separate change | none |
| R7 | Remote fonts or a CSS CDN arrive with the design exports | medium | medium | plain CSS, system fonts by default, self-host if chosen | 2 |
| R8 | Tailor page ships broken links again in the new design | certain without a decision | medium | `check-links.sh` in PR validation; "Learn more" only until a target exists | 3 |
| R9 | Flagship points at an archived repository | certain | low to medium | owner names the canonical public source | 3 |
| R10 | DNS cutover disturbs mail records | low | high | export the zone first; change apex and `www` only; separate approval | 6 |
| R11 | Content Security Policy blocks the analytics script, inline styles or raw HTML in posts | high on first try | medium | report-only first; inventory inline code before enforcing | 5 |
| R12 | HSTS disappears at cutover | medium | medium | response headers policy matches what Pages sends today | 5 |
| R13 | Planning material that names unreleased work gets committed to a public repo | medium | high | stays untracked; nothing from it is quoted in docs or issues | all |
| R14 | Journal pages get designed ad hoc because no screens exist | high | medium | design pass before Phase 4, or a written decision to derive | 4 |
| R15 | The "New!" and "Updated" flash badges live in `layouts/list.html` and a helper script; a new journal card drops them silently | medium | low | carry them into the journal card or retire them on purpose | 4 |
| R16 | Browser tests inflate analytics | certain | low | block the counter host in test runs | 4 |

## 11. Component map

Who owns what once the design becomes templates. Hugo's current lookup is
already in use here (`layouts/home.llms.txt`, `layouts/_partials/`), so
`layouts/home.html` and section folders need no config change. A smoke build
at the pin confirms each one when it lands.

| Designed thing | Template | CSS |
|---|---|---|
| Header, primary nav, mobile disclosure | `layouts/_partials/header.html` (overrides the theme's) | `components.css` |
| Footer | `layouts/_partials/footer.html` (overrides the theme's) | `components.css` |
| Gel action, quiet action | classes on a link, no partial | `components.css` |
| Status label | `layouts/_partials/status-label.html` | `components.css` |
| Product card | `layouts/_partials/product-card.html` | `components.css` |
| Flagship panel | `layouts/_partials/flagship-panel.html` | `landing.css` |
| Journal card | `layouts/_partials/journal-card.html` | `journal.css` |
| Home | `layouts/home.html` | `landing.css` |
| Catalog | `layouts/products/list.html` | `products.css` |
| Product detail | `layouts/products/single.html` | `products.css` |
| Journal index | `layouts/posts/list.html` (today's `layouts/list.html` logic moves here) | `journal.css` |
| Article, search, archive, tags | theme templates, restyled | `journal.css`, scoped |
| 404 | `layouts/404.html` | `base.css` |
| Tokens | none | `tokens.css` |
| Component fixture page | a layout rendered only outside production | none of its own |

## 12. Acceptance mapping

| Gate | Phase | Issue | Check |
|---|---|---|---|
| HOME-01 | 3, 4 | #17, #21 | browser test: headline, action, flagship visible; newest three posts; new-post fixture |
| CAT-01 | 3 | #16 | hostile fixture absent from every output; duplicate-ID fixture fails the build |
| PROD-01 | 3 | #17 | `scripts/check-links.sh` green; artwork-or-fallback test |
| JOUR-01 | 4 | #20 | post URLs and rendered bodies compared to the baseline build |
| JOUR-02 | 4 | #21 | product-relationship fixture, no template edit |
| NAV-01 | 2 | #15 | keyboard and touch pass; no overflow at 320px |
| A11Y-01 | 2, 6 | #15, #27 | automated scan plus manual keyboard, reader, zoom, contrast |
| PERF-01 | 6 | #27 | field data after launch; lab numbers reported separately |
| PERF-02 | 6 | #27 | home transfer and script weight against the section 2 baseline |
| SEO-01 | 3, 4 | #18, #22 | `scripts/check-redirects.sh planned` green; JSON-LD parses; no draft in sitemap |
| SEC-01 | 5 | #24 | anonymous bucket read denied; headers verified |
| DEP-01 | 5 | #25 | PR job has no deploy permission; rollback rehearsed |
| DEP-02 | 6 | #28 | post-cutover probes: real 404, directory routing |
| OPS-01 | 5, 6 | #26, #28 | dated cost estimate, approved budget, runbook |

## 13. Decisions that need the owner

None of these block local work on the design system. All of them block a
public launch.

| # | Decision | Default if nobody decides | Needed by |
|---|---|---|---|
| D1 | Headline, supporting copy, tagline | the spec's proposed wording, marked proposed | Phase 3 |
| D2 | Availability label for each product (section 6 table) | the proposed labels. **Decided 2026-12-19: as proposed** | Phase 3 |
| D3 | EGAD!: canonical public source and primary action | "Read the quick-start", no source claim | Phase 3 |
| D4 | Tailor: what the page may offer | "Learn more" only. **Decided 2026-12-19: in development, no action** | Phase 3 |
| D5 | TagManager license statement | say nothing about license | Phase 3 |
| D6 | Fonts: system stack or the designed faces, self-hosted | system stack. **Decided 2026-12-16: system stack** | Phase 2 |
| D7 | Move product pages to `/products/`; where the quick-start lives | move; `/products/egad-quickstart/`. **Decided 2026-12-16: move** | Phase 3 |
| D8 | Footer contact detail, privacy wording, keep the analytics counter | no contact link; describe the counter as it is | Phase 3 |
| D9 | Publisher in structured data: person or organization | stays a person | Phase 4 |
| D10 | Designs for journal, article, search, About, 404 | derive from the components | Phase 4 |
| D11 | AWS account, region, zone ownership, plan, budget, Terraform or OpenTofu | nothing is provisioned | Phase 5 |
| D12 | Any additional product page beyond the four above | none published | Phase 3 |

Decided so far:

- 2026-12-16, owner: the Phase 2 design direction is approved as built on
  `redesign/ecc-v2`. That covers D6 (system fonts), a header with no menu
  button on phones (the three links sit on a second row), and Search, Archive
  and Tags moving from the header to the footer. It does not cover the status
  labels in `data/vocab.toml` (D2) or anything in Phase 3 and later.
- 2026-12-16, owner: product pages move from `/projects/` to `/products/`
  (D7). The quick-start moves with them, per the default. Done in #18.
- 2026-12-16, owner: "all projects can be publicly talked about but the
  repository may or may not be". Read as: every product in the portfolio
  may be named on the site, and a source link is shown only where the
  repository is public. That settles D12 (there are eight product pages
  now, four of them new and marked in development) and the naming half of
  D2. It does not settle each product's status, which stays a proposal
  marked `TODO(owner)` in that product's frontmatter. Done in #16 and #17.
- Defaults applied without a decision, each one a line to change:
  Tailor is marked in development and offers no action, since neither its
  source nor its hosted address resolved for a visitor on 2026-12-16 (D4);
  EGAD!'s action is "Read the quick-start", with the public source
  repository as a second link (D3); no page states a license (D5); the home
  headline is the proposed wording (D1); the footer has no contact link and
  the privacy page describes the counter as it is (D8). Done in #17 and #19.
- 2026-12-19, owner: "use your recommended statuses". That settles the
  rest of D2 and D4: EGAD!, TagManager and OKRDoKey are available; Tailor,
  Optica, S.C.O.P.E, Majyx AI and Ballot Foundry are in development. The
  `TODO(owner)` marks on status lines are gone, each replaced by the date.
- 2026-12-19, owner: "leave the catalog intro". `content/products/_index.md`
  stays as written.
- 2026-12-19, owner: supplied the Tailor logo, the purple mark the page
  already uses as its share image. It replaces the earlier artwork in
  `assets/img/products/tailor.png`.
- 2026-12-19, owner: rewrote the home headline and lede (D1) and the
  studio paragraph on About in his own words, and confirmed the category
  labels in `data/vocab.toml` as they stand.
- 2026-12-19: the counter's settings, read through its API with a key
  the owner made for the purpose, are the defaults (collect value 190:
  referrer, browser, screen size, location and sessions on; language and
  individual pageviews off; no data retention limit set). The privacy
  page says so, dated. The contact line stays the GitHub profile. That
  settles D8; no `TODO(owner)` is left in the site.
- 2026-12-19, owner: "phase 4". Started without a decision on D9 or D10,
  so both defaults apply and each is a line to change: the publisher in
  structured data stays a person (D9), and the journal, article and
  search pages are derived from the Phase 2 components, there being no
  design for them (D10). Done in #20 to #22.

## 14. Work plan

Six milestones on the tracker, twenty issues.

| Phase | Milestone | Issues | Gate before it starts |
|---|---|---|---|
| 1 | Discovery | #9, #10, #11, #12 | none |
| 2 | Design system | #13, #14, #15 | owner approves the design direction (D6 at least) |
| 3 | Product-first site | #16, #17, #18, #19 | D1 to D5, D7, D8 |
| 4 | Journal integration | #20, #21, #22, #23 | D9, D10 |
| 5 | Infrastructure and deployment | #24, #25, #26 | D11; plan only, no apply |
| 6 | Relaunch and handoff | #27, #28 | explicit approval for DNS, budget and retirement, each on its own |

Each phase ends in a reviewable pull request against `main`. `main` stays
deployable throughout; the GitHub Pages pipeline is not touched until the
cutover is approved.

TODO:
# - re-measure the 22px sideways scroll once the header is replaced
# - fix the stale runner sentence in README.md
# - decide the Tailor links on main, ahead of the redesign

More to come...
