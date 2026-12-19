# Redirect manifest

Outcome: every URL the site serves today keeps working after the redesign,
and gets there in one hop.

This file is read by a machine. `scripts/check-redirects.sh` walks every row
that starts with a backticked path and fails on a missing page or a redirect
that points at another redirect. Keep one URL per row.

```bash
scripts/check-redirects.sh public today      # what the site does now
scripts/check-redirects.sh public planned    # what it has to do after Phase 3
```

## How to read a row

- **Source**: the URL someone may already have bookmarked, linked or indexed.
- **Today**: where it lands on the current site. Same as source = a real page.
- **After redesign**: where it has to land once product pages move. Proposed,
  not decided; the `/products/` move is settled in issue #18.
- A dash means the URL does not exist in that state.

## Mechanism, and why it matters

GitHub Pages cannot send a real HTTP redirect for a path. A Hugo `alias`
writes a tiny HTML page with a `<meta http-equiv=refresh>` and a canonical
link to the destination. Browsers and search engines follow it, but it is a
200 response, not a 301. So "permanent redirect" in the spec means two
different things depending on the host:

| Host | What a legacy URL returns |
|---|---|
| GitHub Pages (today, and through Phase 4) | 200 alias page, meta refresh, canonical to the destination |
| CloudFront (Phase 5 onward) | 301 from the viewer-request function, generated from this manifest |

The Hugo aliases stay in place after the move to CloudFront as the portable
fallback. The edge function reads the same rows, so there is one list.

## Pages

| Source | Today | After redesign | Mechanism | Note |
|---|---|---|---|---|
| `/` | `/` | `/` | page | home template changes in Phase 3, URL does not |
| `/about/` | `/about/` | `/about/` | page | |
| `/search/` | `/search/` | `/search/` | page | |
| `/archives/` | `/archives/` | `/archives/` | page | |
| `/tags/` | `/tags/` | `/tags/` | page | plus 42 `/tags/<tag>/` pages, all unchanged |
| `/categories/` | `/categories/` | `/categories/` | page | empty taxonomy list today |
| `/404.html` | `/404.html` | `/404.html` | page | Pages serves it with a real 404 status |
| `/privacy/` | - | `/privacy/` | page | new in Phase 3 (#19) |
| `/products/` | - | `/products/` | page | new in Phase 3 (#17) |

## Journal

Post URLs never change. `/posts/` stays the canonical list; `/journal/` is the
name in the navigation and redirects to it.

| Source | Today | After redesign | Mechanism | Note |
|---|---|---|---|---|
| `/posts/` | `/posts/` | `/posts/` | page | |
| `/journal/` | - | `/posts/` | alias | new alias, from `content/posts/_index.md` (#20) |
| `/posts/hello-eventually-consistent/` | `/posts/hello-eventually-consistent/` | `/posts/hello-eventually-consistent/` | page | |
| `/posts/wiring-gsd-and-beads/` | `/posts/wiring-gsd-and-beads/` | `/posts/wiring-gsd-and-beads/` | page | |
| `/posts/containers-a-means-to-an-end/` | `/posts/containers-a-means-to-an-end/` | `/posts/containers-a-means-to-an-end/` | page | |
| `/posts/country-built-to-invent/` | `/posts/country-built-to-invent/` | `/posts/country-built-to-invent/` | page | |
| `/posts/four-tools-three-weeks/` | `/posts/four-tools-three-weeks/` | `/posts/four-tools-three-weeks/` | page | |
| `/posts/the-work-harness/` | `/posts/the-work-harness/` | `/posts/the-work-harness/` | page | |
| `/posts/the-harness-runs-itself/` | `/posts/the-harness-runs-itself/` | `/posts/the-harness-runs-itself/` | page | |
| `/posts/the-community-is-the-design-review/` | `/posts/the-community-is-the-design-review/` | `/posts/the-community-is-the-design-review/` | page | |
| `/posts/introducing-egad/` | `/posts/introducing-egad/` | `/posts/introducing-egad/` | page | |
| `/posts/reading-is-the-job/` | `/posts/reading-is-the-job/` | `/posts/reading-is-the-job/` | page | |

## Products (the part that moves)

The two Cairn-era aliases are the ones to watch. Today they point at
`/projects/egad/`. If `/projects/egad/` itself becomes an alias to
`/products/egad/`, leaving them alone makes a two-hop chain. They have to be
re-pointed straight at the final page in the same change.

| Source | Today | After redesign | Mechanism | Note |
|---|---|---|---|---|
| `/projects/` | `/projects/` | `/products/` | alias | |
| `/projects/egad/` | `/projects/egad/` | `/products/egad/` | alias | |
| `/projects/egad-quickstart/` | `/projects/egad-quickstart/` | `/products/egad-quickstart/` | alias | decided 2026-12-16: the tutorial moves with the product pages |
| `/projects/tagmanager/` | `/projects/tagmanager/` | `/products/tagmanager/` | alias | |
| `/projects/tailor/` | `/projects/tailor/` | `/products/tailor/` | alias | |
| `/projects/okrdokey/` | `/projects/okrdokey/` | `/products/okrdokey/` | alias | |
| `/projects/cairn/` | `/projects/egad/` | `/products/egad/` | alias | re-point directly, never via `/projects/egad/` |
| `/projects/cairn-quickstart/` | `/projects/egad-quickstart/` | `/products/egad-quickstart/` | alias | re-point directly |

## Hugo's own pagination aliases

Hugo writes a `/page/1/` alias for every paginated list (45 alias pages in the
baseline build, 43 of them this kind). Nothing links to them. Three listed
here so the check exercises a real alias today.

| Source | Today | After redesign | Mechanism | Note |
|---|---|---|---|---|
| `/page/1/` | `/` | - | alias | gone since the new home page (#17): it shows the three newest posts and no longer paginates |
| `/posts/page/1/` | `/posts/` | `/posts/` | alias | |
| `/projects/page/1/` | `/projects/` | - | alias | goes away with the section |
| `/projects/index.xml` | `/projects/index.xml` | - | file | section feed; goes away with the section, the new one is `/products/index.xml`. A static host cannot redirect a feed |

## Machine-readable endpoints

These are consumed by feed readers, search, crawlers and AI agents. Same URL,
same content type, before and after.

| Source | Today | After redesign | Mechanism | Note |
|---|---|---|---|---|
| `/index.xml` | `/index.xml` | `/index.xml` | file | RSS, `application/xml` |
| `/index.json` | `/index.json` | `/index.json` | file | search index |
| `/sitemap.xml` | `/sitemap.xml` | `/sitemap.xml` | file | 63 URLs in the baseline |
| `/robots.txt` | `/robots.txt` | `/robots.txt` | file | |
| `/llms.txt` | `/llms.txt` | `/llms.txt` | file | section name inside changes from Projects to Products |
| `/llms-full.txt` | `/llms-full.txt` | `/llms-full.txt` | file | |
| `/humans.txt` | `/humans.txt` | `/humans.txt` | file | |
| `/.well-known/security.txt` | `/.well-known/security.txt` | `/.well-known/security.txt` | file | |

## Host-level redirects

Not rows the script can check against a build; verified against the live host
on 2026-12-16 (output in `docs/discovery.md`).

- `http://eventually-consistent.io/*` to `https://eventually-consistent.io/*`, 301.
- `https://www.eventually-consistent.io/*` to the apex, 301.
- `/posts/<slug>` without the trailing slash to `/posts/<slug>/`, 301.

## Links that live outside this repo

- The EGAD! source repository's package manifest names
  `https://www.eventually-consistent.io/projects/cairn/` as its homepage. Today
  that is a 301 (www to apex) followed by an alias page: it works, in two
  steps. After Phase 5 the edge function can answer it with a single 301 to
  the final product page. Until then it stays a host redirect plus one alias.
  Do not edit the package; keep the URL resolving.

TODO:
# - a row here is a row at the edge: run scripts/generate-redirects.py after
#   editing this file, and scripts/check-infra.sh fails until you do
# - add a row per new product page when one is published

More to come...
