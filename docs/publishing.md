# Publishing a post

What does it take to get a new article onto the home page, the journal and
the right product page? One Markdown file. No template gets edited, ever...
if you find yourself opening `layouts/` to publish, something is wrong and
it's worth stopping to ask why.

## The short version

```bash
hugo new content posts/my-new-post.md     # starts as a draft
hugo server -D                            # read it the way a visitor will
# set draft = false, then open a pull request
```

When it merges, the post is:

- the lead card on the journal (`/posts/`), labelled "Latest"
- the first of the three cards on the home page
- in both feeds, the search index, the sitemap and the LLM exports
- on a product's page, if the post names that product

`scripts/check-journal.sh` plants a post and proves each of those on a real
build, 21 cases in all.

## Frontmatter

A post needs a `title` and a `date`. Everything else is optional, and
leaving a line out never breaks anything.

| Field | What it does | If you leave it out |
| --- | --- | --- |
| `summary` | The line on cards and the meta description | Hugo uses the start of the post |
| `excerpt` | A shorter line for cards only | the card uses `summary` |
| `category` | A small label on the card and above the title | no label; nothing is guessed |
| `products` | Product ids, like `["egad"]`. Puts the post on those product pages, and puts those products at the foot of the post | the post is on no product page |
| `featured` | `true` gives the post the second big card on the journal | it sits in date order |
| `lastmod` | Shows "Updated" and the date under the title | no update line |
| `ShowToc` | `false` turns the table of contents off for this post | long posts get one, short ones don't |

The four categories are `product-news`, `engineering`, `perspectives` and
`building-in-public`. They live in `data/vocab.toml`, where you can reword
the labels or add a fifth.

A field that is present and wrong stops the build with a sentence saying
which file and why: a category that isn't in the list, `products` written
as a bare string, a product id that isn't a public product, `featured`
that isn't `true` or `false`. A typo in one of these would otherwise fail
quietly, no label and no error, which is the worst way to fail.

## Which post is "the latest"

The one with the newest `date`. That's the whole rule.

- **Editing an old post never moves it.** `lastmod` is shown, and never
  sorted on.
- **A featured post never takes the first place.** It gets the second big
  card; the newest post keeps the first.
- **A post dated in the future isn't published** until that date passes
  and the site is built again. Drafts and expired posts are in no file at
  all, not the feeds, not the search index, not the sitemap.
- **Two posts with the very same timestamp** fall back to file name, Z to
  A. That only matters for the two posts from 2026-06-19.

So the "Latest" label follows the newest post on its own. The older
`flashNew` flag isn't read by the journal page any more, which means it
can't go stale there. `flashNew` and `flashUpdated` still put their badges
on the tag pages, and `flashUpdated` adds a small "Updated" to a journal
card.

## Products and posts

A post reaches a product page through `products = ["<id>"]` and nothing
else. A post that says "TagManager" forty times and is tagged
`tagmanager` is still not on the TagManager page until it names the id...
matching on words would put the wrong posts there the first time two
products share a word.

The ids are each product's `product_id` (see [products.md](products.md)).
Naming a product that isn't public stops the build, so a post can't leak
one.

## The old posts are held still

`scripts/check-posts.py <build>` compares every post with
`scripts/baseline/posts.json`: its address, title, publication date, tags,
body text and code. The baseline was taken from the last commit before
the redesign.

- A new post isn't in the baseline. It's reported as `new` and passes.
- If you mean to edit an old post, edit it, build, and rewrite the
  baseline in the same change:
  `scripts/check-posts.py public --update`. The diff of that file is the
  record that the edit was on purpose.
- If the check fails and you didn't edit anything, a template changed what
  readers see. That's the case it exists for.

## What stops you

| You did | What happens |
| --- | --- |
| A category that isn't in `data/vocab.toml` | build stops: `unknown category` |
| `products = "egad"` (no brackets) | build stops: `products has to be a list` |
| A product id that isn't public | build stops: `is not a public product` |
| `featured = "yes"` | build stops: `featured has to be true or false` |
| A link to a product page that isn't built | build stops: `is not a page in this build` |
| An `aliases` entry that is a real page's address | build stops: `is already the address of a page` |
| Two pages with the same `aliases` entry | build stops: `is claimed by two pages` |
| Changed an old post without updating the baseline | `check-posts.py` exits 1 and names the post |

## TODO:

# - A post can't yet be marked as part of a series
# - Category pages (`/categories/`) exist but are empty; the label on a
#   card isn't a link yet
# - Nothing checks that `summary` is short enough for a search result

More to come...
