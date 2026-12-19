+++
title = "Privacy"
url = "/privacy/"
date = 2026-12-16T00:00:00Z
summary = "What this site collects about you: a page-view count, and nothing with your name on it."
description = "What this site collects about you: a page-view count, and nothing with your name on it."
schemaType = "WebPage"
hideMeta = true
ShowToc = false
ShowReadingTime = false
ShowWordCount = false
ShowPostNavLinks = false
hiddenInRss = true    # a utility page is not news; keep it out of the feed
# Every host a page loads from is named below in backticks, and
# scripts/check-privacy.sh compares that list with a production build in
# both directions. Add a third-party script and this page has to say so.
#
# The counter's settings were read through its API on 2026-12-19 and are
# the defaults: referrer, browser, screen size, location and sessions on;
# language and individual pageviews off. If that changes in the dashboard,
# the "What gets counted" section has to change with it. Nothing checks
# this for you; check-privacy.sh reads the build, not the dashboard.
+++

Short version: this site counts page views, and that's all it does. No accounts, no forms, no ads, and nothing here sets a cookie.

## What gets counted

Each page loads one small script from `gc.zgo.at`. That's [GoatCounter](https://www.goatcounter.com/), an open source visitor counter, and it reports to `eventually-consistent.goatcounter.com`. For every page view it sends:

- the page's path, its query string if there is one, and its title
- the page you came from, when your browser shares that
- the width of your screen
- whether the visit looks like a bot

That list comes from reading the script itself on December 16, 2026.

Your browser also sends what it sends to every server it talks to: an IP address and a User-Agent header. GoatCounter's documentation (read the same day) says those two are used to work out a browser name, an operating system and a rough location, and to tell a repeat visit from a new one for up to eight hours, held in memory; neither one is written to its database. What gets kept is counts: this page, this hour, this many views. This site runs the counter on its default settings, and the option to store individual page views is off (checked December 19, 2026).

Why have it at all? So I can see which posts get read. That's the whole reason.

## What doesn't happen

- **No cookies.** Nothing on these pages sets one.
- **Nothing else from anywhere else.** No ad networks, no social widgets, no embedded video, no fonts fetched from another company. The counter is the only thing a page loads from another host.
- **No accounts, no comments, no forms.** There's nowhere to type your email.
- **Search stays in your browser.** It runs against an index file from this site, so what you type never leaves the page.

## The host sees you too

The site is served by GitHub Pages. GitHub's documentation says that when a Pages site is visited, "the visitor's IP address is logged and stored for security purposes" (read December 16, 2026). I don't get those logs and can't switch that off; it comes with the hosting.

## Opting out

Open [this link](/#toggle-goatcounter) once. It loads the home page, your browser pops up a note saying counting is off, and the counter skips this browser from then on. It works by saving a single flag, `skipgc`, in your browser's local storage. That flag is the one thing this site ever stores on your machine, and only when you ask for it. Open the link again to turn counting back on. A content blocker that stops `gc.zgo.at` does the same job.

## Links out

Product pages and posts link to other sites, GitHub mostly. Once you follow one, their rules apply and not mine.

## Questions

Find me on [GitHub](https://github.com/eventually-consistent-code). If any of this stops being true, this page changes first…
