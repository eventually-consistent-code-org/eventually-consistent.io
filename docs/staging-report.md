# Staging verification, 2026-12-25

Is the copy on AWS good enough to put the real address on? Every check that
was asked of it is below, with how to run it again and what came back. What
was not checked is listed too, because that is the part you'd want to know.

**Release on staging: `23c69a3`.** It is the site as it stands on the live
address, before the logo fix below. This is lab work on one day (issue #27).
It is not a certification of anything.

## Outcome:

- **Nothing found that blocks the move.** Two problems turned up, both are
  fixed. One of the fixes is on staging, the other needs a deploy.
- **Three things are left** before #27 can close: a rollback across a page
  that changed, a screen reader, and a real Safari.

## What was checked

`$U` is the staging address, `$BUILD` the release's saved artifact.

| Check | Command | Result |
| --- | --- | --- |
| Every file is there, byte for byte, with the right type and headers | `scripts/check-host.py "$BUILD" "$U"` | 178 files, 0 wrong |
| Moved addresses answer 301 and land on a real page | the same run | 57 of 57 |
| A missing page is a real 404 with the site's own page | the same run | held, a draft's address included |
| http goes to https, a missing slash is added, no request can send a visitor to another site, POST, PUT and DELETE are refused | the same run | held |
| Staging is not indexed | the same run | failed at first, see below. 178 of 178 say `noindex` now |
| The buckets refuse a stranger | the same run, with `SITE_BUCKET` and `ARTIFACT_BUCKET` set | 403 for a file and for the list, both buckets |
| Feeds, sitemap, search index, robots and structured data | `scripts/check-outputs.py "$BUILD" --base-url "$U"` | 412 checked, 0 wrong |
| Every page works in Chrome, Firefox, WebKit, an iPhone and an Android phone | `SITE_URL="$U" BROWSERS="chromium firefox webkit iphone android" scripts/check-browser.sh` | 355 of 355 |
| Automated accessibility scan, phone and desktop width | in the same run | no findings on 14 pages |
| Keyboard: Tab reaches everything, in order, and shows where you are | `BROWSERS="chromium firefox" scripts/check-browser.sh keyboard` | 30 of 30, on a build of the same pages |
| Home page weight | Lighthouse 13.9.1, phone settings | 52 KB in 10 requests. Budget 1 MB |
| Our own JavaScript | the same | none, except 18 KB before compression on the search page. Budget 50 KB compressed |
| Accessibility and SEO in Lighthouse | the same, 4 pages, 3 runs each | 100 and 100 in all 12 runs before `noindex`. SEO reads 69 since, for that one reason |
| A fork's pull request cannot deploy | read from the workflows and the environment's settings | the pull request workflow is read-only and is handed no secret; the AWS environment takes `main` only and asks the owner |
| Deploy and rollback | [deploy.md](deploy.md) | done 2026-12-23 |

## What was found

- **Search engines were free to index staging.** Nothing told them not to.
  The outgoing edge function now says `noindex` on a `cloudfront.net`
  address and on no other. Applied and seen 2026-12-25.
- **The text on product pages jumped when the logo arrived**, in Chrome.
  Lighthouse saw it in one run of three on a phone (0.148, where 0.1 is the
  limit). A style cancelled the picture's size, so no room was kept for it:
  200 pixels on Optica. The live site does it too. Fixed in the template,
  and `layout-shift.spec.js` holds it in five browsers. It reaches staging
  with the next deploy.

## Exceptions

- **Two thumbnails differ between a build made on a Mac and one made on
  GitHub.** Same picture, different compression, a few bytes. Compare a host
  with the saved artifact, not with your own build.
- **The icons on staging come from the live address.** Their links are
  absolute, so the content security policy reports them. That ends when the
  site answers on its own name.
- **No speed score is claimed.** Lighthouse gave the same page anything from
  60 to 100, because the VM it ran in stalls: a trace shows waits of close
  to a second with no processor time spent. The home page's own work in that
  trace was about 0.1 seconds, and taking every shadow and gradient off
  changed nothing. Layout stood still in 23 of 24 runs, and the one that
  moved is the logo above.

## Not run

| What | Why |
| --- | --- |
| VoiceOver, and a second screen reader | A person has to listen. Steps below |
| Safari itself, on a Mac and an iPhone | WebKit is its engine, not the browser |
| A rollback across a page that changed | Needs a release that changes one. The logo fix is one |
| A speed score worth quoting | Needs a real machine, not a VM |
| Field numbers for speed (LCP, INP, CLS from real visitors) | There are none before the site is live there |
| Zoom to 200% and 400% by hand | Narrow widths were tested, zoom was not |
| Whether a fork's pull request really is refused | Read from the settings, not tried |

## By hand, about 15 minutes

1. Open staging in Safari. Go home, Products, Optica, Journal, any article,
   Search. Press Command and plus until 200%. Nothing should be cut off.
2. Press Command and F5 for VoiceOver. On the home page press Control,
   Option and U, then look through Headings, Links and Landmarks. Each name
   should make sense alone.
3. In Search, type `terraform`. VoiceOver should say how many results there are.
4. The same pages on an iPhone.
5. Write what you heard in issue #27, good or bad.

More to come...
