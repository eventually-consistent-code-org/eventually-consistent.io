# Design system

Outcome: one set of tokens and one set of parts, so every page of the site
looks like it came from the same hands, and a change to a color or a size
happens in exactly one file.

This is the working reference for the 2.0 redesign. It describes what is in
the repo on the `redesign/ecc-v2` branch, not what is planned.

## Where things live

| What | File |
| --- | --- |
| Tokens (color, type, space, radius, elevation, focus, motion) | `assets/css/extended/00-tokens.css` |
| Base (canvas, links, focus ring, skip link, wide vs reading layout, grid) | `assets/css/extended/10-base.css` |
| Components (header, footer, buttons, status, cards, flagship) | `assets/css/extended/20-components.css` |
| Journal: reading surfaces, the journal front page, the article, search | `assets/css/extended/60-journal.css` |
| Page layouts (the intro on home and catalog, the product page) | `assets/css/extended/30-pages.css` |
| Status, product category and article category vocabulary | `data/vocab.toml` |
| Markdown tables (a focusable wrapper that scrolls) | `layouts/_markup/render-table.html` |
| Partials | `layouts/_partials/{header,footer,status-label,product-card,flagship-panel,journal-card}.html` |
| Product partials (the public list, a product's card, its logo, the rules) | `layouts/_partials/products/` |
| Home, catalog, product page | `layouts/home.html`, `layouts/products/list.html`, `layouts/products/single.html` |
| Journal front page, article | `layouts/posts/list.html`, `layouts/posts/single.html` |
| Search page and its script (the script takes the place of the theme's file of the same name; the theme is not edited) | `layouts/search.html`, `assets/js/fastsearch.js` |
| Every published post, newest first (the one list) | `layouts/_partials/journal/posts.html` |
| What each post looked like before the redesign | `scripts/baseline/posts.json` |
| Product logos (resized to WebP at build time) | `assets/img/products/` |
| Review page | `content/fixture.md` + `layouts/fixture.html` (draft, local only) |

PaperMod concatenates everything under `assets/css/extended/` in name order
into the one stylesheet, which is why the files carry number prefixes: tokens
first, base second, components after. The theme submodule is not edited.

## Rules of the house

- Read a token, never a hex value (`scripts/check-raw-colors.sh` fails on
  one). New selectors start with `ec-`.
- Links navigate, buttons change state. Nothing is one dressed as the other.
- The gel treatment is for genuine actions: the primary button, pagination,
  back to top. Cards, panels and navigation stay flat.
- A card is one link. The title is the link and CSS stretches it over the
  card, so a screen reader hears one link with one name.
- Status is words first. Color and the dot back the words up, never replace
  them.
- Nothing appears only on hover, and nothing that holds text has a fixed
  height.
- Light theme only. Dark is deferred on purpose, not half-supported.
- System fonts. Nothing is fetched from a third party.

## Two layouts, one `<main>`

Reading pages keep the 740px column. A marketing template opts into the
1200px canvas by wrapping its content in `<div class="ec-wide">`; the base
layer widens `<main>` with `:has()`. A browser without `:has()` shows the
narrow column instead: plainer, still readable.

Inside an article the prose is narrower than the column: `--ec-measure`
(36rem) holds paragraphs, lists, quotes and headings to 65 to 75 characters
a line. Code, tables and pictures keep all 740px, since a wrapped command
is worse than a wide one. Measured on 2026-12-19 in headless Chromium at
1440px across six posts, counting the characters on every full line of
every long paragraph: median 67 to 69, 10th percentile 60 to 63, 90th
72 to 73. Before that rule the same count gave a median of 90; the "65 to
75" comment the tokens file carried since Phase 2 had never been measured.
On a 390px phone a line runs about 40 characters, which is what the
screen allows.

## Using the parts

```go-html-template
{{ partial "status-label.html" (dict "status" "available") }}

{{/* a product page's card: everything comes from its frontmatter */}}
{{ partial "products/card.html" (dict "page" . "status" true) }}

{{/* the same card by hand, for a test case */}}
{{ partial "product-card.html" (dict
    "title" "A name" "href" "/somewhere/" "summary" "One sentence."
    "category" "Infrastructure" "status" "available" "logo" "img/products/mark.png") }}

{{ partial "flagship-panel.html" (dict
    "title" "EGAD!" "headline" "…" "href" "/products/egad/"
    "logo" "img/products/egad.webp" "logoAlt" "EGAD! shield and wordmark") }}

{{ partial "journal-card.html" . }}
```

A design mockup goes on a page through its own shortcode, and only that
way:

```go-html-template
{{< mockup src="/img/mockups/name.webp" alt="What the picture shows." width="1280" height="1024" >}}
One or two sentences on what it is, and what in it is made up.
{{< /mockup >}}
```

The shortcode writes "Design mockup, not a screenshot." in front of the
caption, so a design is never shown as if it were the running product. The
build stops when `src` is outside `/img/mockups/`, when `alt`, `width` or
`height` is missing, and when the plain `img` shortcode is pointed at a
mockup. `scripts/check-mockups.py` holds the built pages to the same rule.

Logo paths are under `assets/`, not `static/`: the build resizes them. How a
product gets onto these pages at all is in [products.md](products.md).

Each partial documents its own parameters at the top of the file. Navigation
comes from `[menu.main]` and `[menu.footer]` in `hugo.toml`; only add a footer
entry once its page exists.

## Seeing it

```bash
hugo server -D        # then open http://localhost:1313/fixture/
```

The fixture shows every component in every state, including the awkward ones
(a very long title, artwork that is not on disk, an empty list). It is a
draft, so a production build never contains it.

## Checks

Every check, what runs them and how each was proven able to fail is in
[validation.md](validation.md). The ones that guard the design system:

| Check | What it guards | How it was proven able to fail |
| --- | --- | --- |
| `scripts/check-contrast.py` | Every text/background pairing the components use meets WCAG 2.2 AA (4.5:1 text, 3:1 focus ring) | Put the old gel highlight `#8CC2F5` back: white on it is 1.88:1, exit 1 |
| `scripts/check-raw-colors.sh` | No stylesheet but the tokens file carries a raw color (a `90-legacy-*` file would be skipped by name and say so; none is left since the old home hero went) | Appended `color: #ff0000` to a copy of the components file: reported, exit 1 |
| `scripts/check-fixture-absent.sh <build>` | The fixture is still a draft and is in no page, feed or index of a production build | Ran it against a `-D` build: route and marker reported, exit 1 |
| `status-label.html` | A product cannot carry a status that is not in `data/vocab.toml` | Changed one status to `shipping-soon`: the build stopped with an error |
| `scripts/check-posts.py <build>` | Every post the baseline knows is still at its address with the same title, publication date, tags, body text and code. A post the baseline has never seen is reported as new and passes; a deliberate edit to an old post means rewriting the baseline with `--update` in the same change | Damaged a copy of the build five ways (one word of prose, one space inside a code block, one tag link, one publication date, one post deleted): five lines, exit 1. A build with no posts, or a missing baseline file, exits 2 |
| `scripts/check-outputs.py <build>` | The machine-readable side: both feeds, the search index, the sitemap, `llms.txt`, `llms-full.txt` and `robots.txt` exist and parse; every address they name is a page in the build (which is what keeps a draft or a private page out); every post and product is in each; the sitemap lists no redirect; every page's canonical address is its own; structured data parses, fits the kind of page, never carries a rating or a price, and only says "source code" with a repository address. With `--base-url` it also asks a running host for each output and checks the status and content type | Damaged a copy of the build 17 ways, one at a time (2026-12-19): 17 of 17 caught, exit 1. Empty folder: exit 2. `--base-url file:///...`: refused, exit 2 |
| `scripts/check-journal.sh` | Publishing needs no template edit (see [publishing.md](publishing.md)): a planted post reaches home, the journal, its product page, both feeds, the search index, the sitemap and the LLM exports; a future-dated, draft or expired post is in no file; editing an old post does not move it; a featured post never takes first place; a tie keeps one order; a long journal paginates with real links; a product page joins on ids, never words; wrong frontmatter stops the build | Planted three defects in a copy (order by `lastmod`, post validation off, product page joined on tags): 7 of 18 cases fail, exit 1. No hugo: exit 2 |
| `scripts/check-products.sh` | The product rules hold against one hostile page per rule (see [products.md](products.md)) | Switched the checks off: 17 of 20 cases fail, exit 1 |
| `scripts/check-privacy.sh <production-build>` | Every host a page loads from is named on the privacy page and every host named there is really loaded; the site's own files set no cookie and use no browser storage; the 404 page offers home, products and journal; the footer links the privacy page | In a copy of the build: added a font host and a storage call to one page, named a stale host, put the old 404 back. Six lines reported, exit 1. A development build also fails, by design: it leaves the counter out |
| `scripts/check-catalog.sh <build>` | Every product page has exactly one card in the catalog; home has one flagship, no product twice and three journal cards; an action that points inside the site lands on a built page | In a copy of the build: dropped one card, doubled one on home, pointed one action at a missing page. Three lines reported, exit 1 |

The scripts are run by hand today. Wiring them into the pull
request workflow is tracked with the rest of the validation suite (#23).

## Responsive and accessibility contract

Measured on 2026-12-16 in headless Chromium against a local build of this
branch, at 320, 375, 390, 768, 1024, 1440 and 1920 pixels wide, across the
fixture, home, journal index, an article, the product index, a product page
and About (49 page loads):

| Contract | Result |
| --- | --- |
| The page never scrolls sideways | 0px overflow on all 49. The live site overflowed by 22px at the three widths measured in `docs/discovery.md` |
| Header, footer and action targets are at least 44px tall | None under 44px |
| Primary navigation is present and marks the current section | 3 links everywhere; `aria-current` set on section and child pages |
| Keyboard focus is always visible | 31 tab stops on the fixture, all with a 3px ring |
| The skip link is the first stop and skips the header | Next stop after it is the first link in the content |
| Navigation works with scripts off | At 320px: 3 nav links and 6 footer links visible, Journal link navigates |
| Reduced motion is honored | Sphere animation off, button transitions 0s |
| Forced colors keeps the focus ring | 3px solid outline |
| One `h1`, one header, one `main`, one footer; no image without `alt` | Holds on the 6 routes checked |
| 200% zoom does not scroll sideways | 0 of 7 routes at a 640px layout viewport (a 1280px window at 200%) |
| No serious or critical finding from an automated scan | axe-core 4.14.1, WCAG 2.0/2.1/2.2 A and AA plus best-practice rules, 12 routes at 390 and 1440px: 24 scans, 0 violations |

The first scan was not clean, and none of what it found was new. All three
are on the live site today:

- Plain text in code blocks was 1.35:1. The old stylesheet put a light panel
  under the theme's dark-panel text color. Code blocks are a dark panel again
  (11.48:1), and the color pairing is in the contrast check.
- Comments in highlighted code were 4.31:1 on the live site's light panel,
  and the theme's own gray is 3.61:1 on a dark one. Now 7.57:1.
- Wide tables and long code lines scrolled inside an element a keyboard could
  not reach. The `<pre>` (a tab stop already) scrolls now, and tables sit in a
  focusable region.

The browser passes above were run by hand through Playwright; nothing in the
repo re-runs them yet. An automated scan finds a minority of accessibility
problems, so a clean one is a floor, not a result. Not measured yet: a screen
reader pass, a Lighthouse run, and any browser other than Chromium. Those
belong to the validation work in #23 and the staging verification in #27.

### The journal, the article and search

Measured on 2026-12-19, the same way (headless Chromium, a local build):

| Contract | Result |
| --- | --- |
| The journal and five articles never scroll sideways | 0px on 42 loads, 320 to 1920px |
| A line of article text is 65 to 75 characters | Median 67 to 69 at 1440px across six posts (it was 90 before `--ec-measure`); about 40 at 390px |
| Journal tools are 44px targets | Tags 44x44, Archive 51x44, Search 47x44, RSS 44x44 at 320px |
| Search always says where it stands | Loading, "Ready. 21 pages to search.", "5 results for ...", "Nothing found for ...", and "Search is not available right now" when the index fails to load, answers 404, or comes back empty. The line is a live region, so a screen reader hears it |
| Search results are text, never markup | Typing `<img src=x onerror=alert(1)>` adds no image to the page |
| Search works from the keyboard | Down arrow moves into the results, up arrow returns to the box, Escape clears it |
| Archive, tags, the journal and an article work with scripts off | Archive lists 10 posts, tags 40 topics, a tag page its posts, the journal 10 cards; the search box is disabled with a note pointing at the archive and the tags |
| No finding from an automated scan | axe-core 4.14.1: the journal and five articles (12 scans), then search in three states, archive and tags at 390 and 1440px (10 scans): 0 violations |

The search scan was not clean the first time: the two links in the "Rather
browse?" sentence were told apart from the text by color alone. They are
underlined now.

## TODO:

# - Owner to confirm the four status labels in `data/vocab.toml`
# - Self-hosted brand fonts, if the owner wants them over the system stack
# - Dark theme

More to come...
