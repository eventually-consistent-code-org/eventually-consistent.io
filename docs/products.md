# Adding a product

How does a product get onto the site? One Markdown file in
`content/products/`. Its frontmatter is the product record, and it is the
only place those facts live: the home page, the catalog, the product page,
the search index and the LLM exports all read it. There is no second list
to keep in step…

## The short version

```bash
hugo new content products/my-thing.md   # starts private and draft
hugo server -D                          # preview it
```

Fill in the frontmatter, write the page, and when it is ready to be seen
set **both** of these:

```toml
visibility = "public"
draft = false
```

Then open a pull request. That is the whole publishing step.

## The fields

| Field | Required | What it does |
|---|---|---|
| `title` | yes | The product's name |
| `summary` | yes | One sentence. The card, the search result and the meta description |
| `product_id` | yes | Stable id. Never changes, even if the name does (EGAD! used to be Cairn) |
| `visibility` | yes | `"public"` publishes. Anything else, or nothing, keeps it private |
| `draft` | yes for private | A private product has to be a draft |
| `status` | yes | A key in `data/vocab.toml`: `available`, `preview`, `in-development`, `archived` |
| `sort_order` | yes | Whole number. Low numbers come first in the catalog |
| `category` | no | A key in `data/vocab.toml` |
| `headline` | no | One line about the outcome, shown large on the product page |
| `logo` | no | A file under `assets/`, e.g. `img/products/my-thing.png`. No logo: the name is shown instead |
| `featured` | no | `true` on one product only, the home page flagship |
| `repo` | no | Source address. Only when the repository is public |
| `docs` | no | Documentation address |
| `[primary_action]` | when `available` or `preview` | `label` and `url`: the one thing a visitor should do |

The file name is the address: `content/products/my-thing.md` is served at
`/products/my-thing/`. There is no `slug` field on purpose, one place to
get it wrong is enough.

A guide that belongs to a product (the EGAD! quick-start is one) sits in
the same folder with `doc_for = "<product_id>"` and `type = "doc"` instead
of a product record. It keeps the article layout and is listed on its
product's page.

A post can name the products it is about with `products = ["egad"]`. That
is how a product page finds its related articles: by id, never by title.

## Where a product shows up

- **Home.** The one product with `featured = true` gets the flagship panel.
  The grid under it is every other public product whose status is
  `available` or `preview`: the things a visitor can have today.
- **Catalog** (`/products/`). Every public product, once, grouped by
  status in the order `data/vocab.toml` gives.
- **Its own page.** The top is built from the frontmatter: logo, name,
  headline, summary, status, the primary action, then "Documentation" and
  "View source" when `docs` and `repo` are set. Everything under that is
  the page's own writing. Guides and related posts follow, found by id.

All three read one list (`layouts/_partials/products/public.html`), and
`scripts/check-catalog.sh <build>` counts the result: 8 product pages, 8
cards in the catalog, one flagship, on 2026-12-16.

A logo is a file under `assets/img/products/`, a few hundred pixels is
plenty. The build writes the sizes it needs as WebP. A wide wordmark and a
square icon both work; only the height is fixed.

## Why private means draft

Leaving a card out of a list does not make a page private. The page still
gets built, and the sitemap, the feed, the search index and `llms.txt` all
still carry it. So the rule here is blunter: a product that is not public
has to be a draft, and Hugo never creates a draft in a production build.
No page, no sitemap row, no feed item, no search record.

What if somebody flips `draft = false` on a private product by accident?
The build stops and names the file. It does not quietly publish, and it
does not quietly skip.

## What stops the build

Every rule below is checked on every build (`layouts/_partials/products/`,
called from `extend_head.html`), and each one has been shown red by
`scripts/check-products.sh`, which plants one bad page per case in a
scratch copy of the site:

| Rule | Asserted by (case in `check-products.sh`) |
|---|---|
| Not public and not a draft | "private but not a draft stops the build", also with the page hidden from every list |
| A private draft is in no output at all | "a private draft is absent from every output" (searches every file of the build) |
| A page in `products/` is a product or a guide | "a page in products/ with no product_id stops the build" |
| `product_id` is unique | "a duplicate product_id stops the build" |
| One featured product at most | "a second featured product stops the build" |
| A named logo is on disk | "a logo that is not on disk stops the build" |
| Status and category come from the vocabulary | "an unknown status…", "an unknown category…" |
| Source and docs links are `https://` | "a source link that is not https stops the build" |
| An action is `https://` or a `/path/` to a page in the build | four hostile URLs (`javascript:`, `data:`, `//host`, `http://`) and one private page |
| `available` and `preview` say how to get it | "available with no way to get it stops the build" |
| Nothing public points at a private product | a post that links one, a post that names its id, a guide written for one |

Result on 2026-12-16 with the pinned Hugo 0.163.3: `cases=20 failed=0`,
exit 0. Shown red the same day by switching the checks off: with the two
calls in `extend_head.html` commented out, 17 of the 20 cases fail; with
`layouts/_markup/render-link.html` removed, the linking case fails. The
control case in the script publishes the same planted page and has to find
it in the search index, both feeds, the sitemap, both LLM exports and the
catalog, so "found nothing" can not come from a search that finds nothing.

```bash
HUGO=/path/to/pinned/hugo scripts/check-products.sh
```

## What the rules do not cover

- **Raw HTML links.** Only Markdown links pass through the link check. A
  hand-written `<a href="/products/secret/">` in a page body is not seen.
- **Whether a product really is what its status says.** The build checks
  that `available` has an action. It can not check that the action
  delivers; `scripts/check-links.sh` fetches every outbound link and that
  is as far as a script goes.
- **A failed build still leaves files on disk.** Hugo reports the error
  and exits non-zero after writing what it had. Nothing ships because the
  deploy job stops at a failed step (GitHub Actions' default behavior, as
  of 2026-12; the workflow does not override it).
- **Pull requests.** `check-products.sh` is run by hand today. Wiring it
  into pull-request checks is issue #23.

## TODO:

# - run check-products.sh in pull-request checks (#23)
# - owner: confirm each product's status and the category labels
# - a check for raw HTML links into /products/

More to come...
