# Writing posts

A practical guide to authoring on Eventually Consistent.

## Create a post

```bash
hugo new posts/nullifiers-explained.md
```

This copies `archetypes/default.md` and pre-fills the date. Edit the file under
`content/posts/`.

## Frontmatter

TOML frontmatter sits between `+++` fences at the top:

```toml
+++
title = "Nullifiers, explained"
date = 2026-06-19T00:00:00Z
draft = false                       # true = hidden from the published site
tags = ["zk", "cryptography"]
summary = "What a nullifier is and why double-voting can't happen."
+++
```

| Field | Notes |
|---|---|
| `title` | post heading + browser title |
| `date` | publish date; controls ordering |
| `draft` | `true` keeps it out of production builds; flip to `false` to publish |
| `tags` | drive the `/tags/` index; reuse existing tags where possible |
| `summary` | shown in post lists and meta description; write one |
| `cover` | optional image — `[cover]` table with `image = "img.png"` |
| `ShowToc` | per-post override of the table of contents (default on) |

## Body

Standard Markdown. Useful extras enabled in this site:

### Code

Fenced blocks get syntax highlighting + a copy button:

````markdown
```rust
fn nullifier(secret: Fr, election_id: Fr) -> Fr {
    poseidon([secret, election_id])
}
```
````

Specify the language after the opening fence for correct highlighting.

### Images

Put files in `static/` and reference them from root:

```markdown
![QBFT round](/img/qbft-round.png)
```

`static/img/qbft-round.png` → `/img/qbft-round.png`.

### Tables, quotes, lists

All standard Markdown. Raw HTML is allowed (`unsafe` rendering is on) for the
occasional `<details>` block or embed.

## Preview

```bash
hugo serve -D        # -D includes drafts; http://localhost:1313, live reload
```

## Publish

```bash
git add content/posts/nullifiers-explained.md static/img/...
git commit -m "post: nullifiers explained"
git push
```

The push triggers the Actions workflow, which builds and deploys to Pages in
about a minute. Watch it under the repo's **Actions** tab.

## Conventions

- One post per file, kebab-case filename → becomes the URL slug.
- Always set `summary` and at least one `tag`.
- Keep drafts as `draft = true` until ready; they won't leak to production.
- Prefer reusing existing tags over inventing near-duplicates.


## Product transitions and technical claims

- Project pages live under `content/projects/`; keep a stable machine-friendly slug and add Hugo `aliases` for replaced public paths.
- Use EGAD! in display prose and `egad` as the slug. The expansion is Engineering Governance for Agentic Development; the category is agentic engineering control plane.
- For EGAD! (formerly Cairn), distinguish features supported by the released Cairn engine from target-state capabilities. Verify installation commands against the product repository; don't rename commands, packages, config paths or release identifiers ahead of an actual release.
- For historical posts, retain the original title, date, terminology, measurements and code examples. Add a brief dated update pointing to the current project page when relevant.
- For technical metrics, link to a versioned source or dated repository snapshot; don't imply that tests were independently rerun if they weren't.
- Keep approved production branding assets under `static/img/`; don't repurpose the old Cairn mark as the EGAD! shield. The web-optimized logo is `static/img/egad-logo.webp`; preserve its blue-to-purple exclamation and full expansion.
