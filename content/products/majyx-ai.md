+++
title = "Majyx AI"
date = 2026-12-16T00:00:00Z
lastmod = 2026-12-19T00:00:00Z
draft = false
tags = ["majyx-ai", "macos"]
summary = "Personal system intelligence for macOS."
description = "Majyx AI is a design for a resident systems engineer on Apple silicon Macs: it watches what changes, connects a change to its impact, and shows its evidence. A design proposal, nothing built yet."
headline = "It's not magic. It's engineering."

# Product record. This frontmatter is the only place these facts live.
product_id = "majyx-ai"
visibility = "public"
status = "in-development"
category = "macos"
sort_order = 70
logo = "img/products/majyx-ai.png"
+++

Ever had your Mac crawl for ten minutes, the fans come up, the beach ball
spin... and by the time you get Activity Monitor open, whatever did it is
gone? Now it's Tuesday, the machine is fine, and you have no idea what
happened or whether it'll happen again. That's the problem Majyx AI is being
designed around.

One thing up front, because it changes how you should read everything below:
**Majyx AI is a design, not a product.** Nothing is built and nothing has been
measured. What follows is what it's meant to be and why.

## What is Majyx AI?

A personal systems engineer that lives on your Mac. It answers technical
questions, watches what changes, works out what a change did, prepares a safe
fix, and then checks whether the fix actually worked.

There are monitors already, and good ones. A monitor shows you what's
happening right now. The question you really have is usually a different
one: *what changed, and what did it do?* So the monitor here is a
capability, not the product. The product is two things:

| Piece | What it's for |
| --- | --- |
| **Mac Doctor** | The part you talk to. Ask what happened at 2:14 and why the machine was slow |
| **Delta Ledger** | The memory. What was installed, updated or changed, what it did, and how any fix turned out |

## Evidence first

Here's the rule the whole design hangs on: it shows its evidence, and it says
what it couldn't see.

- **Timing alone is never proof.** An app updating five minutes before a
  slowdown is a lead, not a verdict. Majyx AI is meant to rank the plausible
  explanations, show what supports each one and what argues against it, and
  tell you where it has no data.
- **Missing data is shown as missing.** A gap in the record is drawn as a
  gap. It doesn't get smoothed over into a line that looks like "nothing
  happened."
- **A fix that ran is not a fix that worked.** After an action, it compares
  before and after, and "no measurable improvement" is an answer it's
  allowed to give.

Why so strict? Because a tool that sounds confident and is wrong about your
machine is worse than no tool. You'd act on it.

## The AI is optional

That's an odd thing to say about something with AI in the name, so here's
what it means. The findings come from deterministic rules that are always
there. A language model, when you turn one on, explains them and helps you
ask better questions. It never decides that something succeeded, and it
never gets to run anything on its own.

- **Local first.** On-device models are the preferred path.
- **Cloud only if you say so,** with what's being sent shown to you first.
  It never falls back to the cloud quietly.
- **No always-on model.** Watching your Mac should not cost you a chunk of
  the memory you were trying to get back.

## It asks before it reaches

The first launch is designed to ask for no broad permissions at all. The
first job, reconstructing a slowdown after the fact, has to work without
them. Anything deeper is asked for when you reach for the feature that needs
it, with the reason attached, and saying no just means that feature stays
off. No nagging.

The same goes for fixes. Reading is free. A small, reversible cleanup can be
approved ahead of time. Uninstalling or resetting something gets a
confirmation every time, with a preview of what will be touched, and what
gets removed is meant to sit in a recovery vault for 30 days before it's
gone for good. Some things it will never do by itself: turn off a
protection, delete your documents, or reboot.

## What it isn't

- **Not an antivirus.** macOS ships its own protections. Majyx AI is meant to
  check that they're current, not replace them.
- **Not remote control.** There's no remote desktop and no relay. If you
  want help from someone else, you export a report you've previewed, with
  usernames, paths and serial numbers taken out, and send it however you
  like.
- **Not for Intel Macs,** and not planned for the Mac App Store at first.

## Where it is today

A design proposal. No code, no benchmarks, no test results, and the name
itself is still provisional. The first milestone on paper is the smallest
one that proves the idea: an observer that, with no special permissions, can
reconstruct a slowdown after the process that caused it has exited, and tell
you what changed around it. Everything else waits on that working.

## What you'll need

- An Apple silicon Mac
- macOS 26 or later

There's nothing to download. When there is, this page is where it'll be.

More to come...
