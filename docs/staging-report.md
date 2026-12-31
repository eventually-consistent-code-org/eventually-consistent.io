# Staging verification, 2026-12-25 to 2026-12-30

Is the copy on AWS good enough to put the real address on? Every check that
was asked of it is below, with how to run it again and what came back. What
was not checked is listed too, because that is the part you'd want to know.

**Release on staging: `fbd70a9`**, the site as it stands on the live address,
logo fix included, since 2026-12-30. The checks in the first table ran on
2026-12-25 against `23c69a3`, the release before that fix, and the ones that
compare files ran again on `fbd70a9`. This is lab work (issue #27). It is
not a certification of anything.

## Outcome:

- **Nothing found that blocks the move.** Two problems turned up, both are
  fixed, and both fixes are on staging.
- **A rollback puts changed pages back.** Tried on 2026-12-28, across a
  release that changed every product page.
- **The by-hand part was done by the owner**, 2026-12-28: "it all looks
  good". What nobody has tried is under "Not run".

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
| Deploy and rollback | [deploy.md](deploy.md) | done 2026-12-23, and again across changed pages, see below |
| Zoom to 200% in Safari, VoiceOver, search, an iPhone | the steps at the end, by the owner | "it all looks good", 2026-12-28. No notes per step |

## Out, back and out again

The logo fix changes every product page, so it makes the test the first
rollback couldn't be: do the old pages really come back?

| Step | What `check-host.py` said against the saved release |
| --- | --- |
| Deploy `fbd70a9`, 2026-12-25 | 178 files, 0 wrong. The new logo sizes are up |
| Roll back to `23c69a3`, 2026-12-28, 3m42s | 178 files, 0 wrong. The old sizes are back. Asked against `fbd70a9` at the same moment: 79 wrong, as it should be |
| Deploy `fbd70a9` again, 2026-12-30 | 178 files, 0 wrong. `check-outputs.py --base-url`: 412 checked, 0 wrong |

One deploy in between failed. It was approved two days after it was built,
and the build was only kept for one. It stopped before it reached AWS, and
staging still matched `23c69a3` afterwards. Builds are kept for seven days
now, so approve within the week.

## What was found

- **Search engines were free to index staging.** Nothing told them not to.
  The outgoing edge function now says `noindex` on a `cloudfront.net`
  address and on no other. Applied and seen 2026-12-25.
- **The text on product pages jumped when the logo arrived**, in Chrome.
  Lighthouse saw it in one run of three on a phone (0.148, where 0.1 is the
  limit). A style cancelled the picture's size, so no room was kept for it:
  200 pixels on Optica. The live site did it too. Fixed in the template,
  and `layout-shift.spec.js` holds it in five browsers. Live since
  2026-12-25, on staging too.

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
| A second screen reader, next to VoiceOver | Nobody has sat down with one |
| A speed score worth quoting | Needs a real machine, not a VM |
| Field numbers for speed (LCP, INP, CLS from real visitors) | There are none before the site is live there |
| Zoom to 400% by hand | 200% was looked at, and narrow widths were tested |
| Whether a fork's pull request really is refused | Read from the settings, not tried |

## By hand, about 15 minutes

Done once, 2026-12-28. Worth doing again after a change to the design.

1. Open staging in Safari. Go home, Products, Optica, Journal, any article,
   Search. Press Command and plus until 200%. Nothing should be cut off.
2. Press Command and F5 for VoiceOver. On the home page press Control,
   Option and U, then look through Headings, Links and Landmarks. Each name
   should make sense alone.
3. In Search, type `terraform`. VoiceOver should say how many results there are.
4. The same pages on an iPhone.
5. Write down what you heard, good or bad.

More to come...
