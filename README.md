# eventually-consistent.io

Source for **Eventually Consistent** — a blog on cryptography, distributed
systems, infrastructure-as-code, and agentic tooling. Built with
[Hugo](https://gohugo.io/) + the [PaperMod](https://github.com/adityatelange/hugo-PaperMod)
theme, deployed to GitHub Pages via GitHub Actions.

## Publishing a post

```bash
# 1. create a draft (archetype pre-fills frontmatter)
hugo new posts/my-post-title.md

# 2. write it in content/posts/my-post-title.md, then flip draft to false
#    +++  draft = false  +++

# 3. preview locally (drafts included)
hugo serve -D            # http://localhost:1313

# 4. publish
git add content/posts/my-post-title.md
git commit -m "post: my post title"
git push                 # Actions builds + deploys automatically
```

Every push to `main` triggers `.github/workflows/hugo.yml`, which builds the
site and deploys it to Pages. No manual build step.

## Local setup

```bash
brew install hugo        # extended version (PaperMod needs it)
git clone --recurse-submodules git@github.com:eventually-consistent-code-org/eventually-consistent.io.git
# already cloned without submodules?
git submodule update --init --recursive
```

## Structure

| Path | Purpose |
|---|---|
| `hugo.toml` | site config (title, menu, params, theme settings) |
| `content/posts/` | blog posts (one Markdown file each) |
| `content/products/` | product pages and tutorials; use aliases to preserve renamed URLs |
| `drafts/social/` | social drafts, not site pages |
| `content/about.md` · `archives.md` · `search.md` | static pages |
| `archetypes/default.md` | frontmatter template for `hugo new` |
| `themes/PaperMod/` | theme (git submodule — don't edit; override in `layouts/`) |
| `.github/workflows/hugo.yml` | build + deploy to Pages |

## Production domain and deployment

The canonical site is `https://eventually-consistent.io/`. `static/CNAME`
contains the apex domain; `hugo.toml` sets the local base URL, and CI builds
with the URL supplied by GitHub Pages. The Pages workflow uses self-hosted
`little-ci` runners and pins Hugo Extended to 0.163.3.

Review changes on a branch before merging: a push to `main` deploys to
production. Preserve old public URLs when renaming a product by using Hugo
`aliases` in the replacement page. Product pages live under `/products/`;
every old `/projects/` address redirects straight to its page there. EGAD! is
the new identity for Cairn; `/projects/cairn/` and `/projects/cairn-quickstart/`
redirect to their EGAD! replacements. Keep historical posts and released commands intact; use a dated
notice for the transition. See the [EGAD! overview](content/products/egad.md).

See `docs/writing-posts.md` for the full authoring guide (frontmatter, code,
images, tags).
