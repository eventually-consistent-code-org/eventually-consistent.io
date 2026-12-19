+++
title = "S.C.O.P.E"
date = 2026-12-16T00:00:00Z
lastmod = 2026-12-19T00:00:00Z
draft = false
tags = ["scope", "okr-tracking", "self-hosted"]
summary = "A self-hosted place where strategy and delivery meet: objectives, key results and the work behind them, in one tool."
description = "S.C.O.P.E (Strategic Coordination, Objectives, Portfolios and Execution) is a self-hosted tool that ties objectives and key results to the work behind them. Pre-release, built on OpenProject."

# Product record. This frontmatter is the only place these facts live.
product_id = "scope"
visibility = "public"
status = "in-development"
category = "planning"
headline = "Know why you're doing the work. Know whether it actually worked."
sort_order = 60
logo = "img/products/scope.png"
+++

Ever closed every ticket in a quarter and still not been able to say whether
any of it mattered? The board was green, the sprint reports looked great, and
the number the business actually cared about didn't move... or maybe it did,
and nobody could tell you which piece of work moved it. That gap is what
S.C.O.P.E is for.

## What is S.C.O.P.E?

The letters stand for **Strategic Coordination, Objectives, Portfolios &
Execution**, and the idea is simpler than the name. A team writes down an
objective and the measurable results that would prove it, links the work it is
already doing, and checks in on the numbers each week. Strategy and delivery
live in one place, so the answer to "did it work?" is on the screen instead of
in somebody's spreadsheet.

Why does that need its own tool? Because most shops run two. One holds the
goals, one holds the tickets, and the only thing connecting them is a person
who remembers. Here's the rule S.C.O.P.E is built around:

> Finishing the work is not evidence that the outcome happened.

Shipping the feature is delivery. Whether signups went up is the result. The
value is in the connection between the two, and that connection is the part
that usually lives in nobody's system.

It's self-hosted. Your plans, your numbers and your work stay on
infrastructure you run.

## Standing on OpenProject

S.C.O.P.E doesn't start from an empty folder. It's built on
[OpenProject](https://www.openproject.org/), which brings the delivery side
already grown up: work items, boards, Gantt charts, time and cost tracking.
Why build on somebody else's project? Because delivery tooling is a solved
problem, and spending two years re-solving it would add nothing you could use.
The part worth building is the strategy side, so that's the part being built.

A few things follow from that choice:

- **It stays close to upstream.** S.C.O.P.E's own code lives in its own
  modules, with its own tests, and edits to OpenProject's files are kept near
  zero and written down one by one. That's what keeps upgrades possible.
- **OpenProject's contracts are kept.** Its data model, its permissions and
  its API stay compatible, so what already works keeps working.
- **It carries the same license.** OpenProject is GPLv3, so S.C.O.P.E is too.
- **The measurement side comes from [OKRDoKey](/products/okrdokey/).** The
  scoring arithmetic teams already rely on there is the arithmetic S.C.O.P.E
  has to match. No silent rescoring.

S.C.O.P.E is an independent project. It is not affiliated with OpenProject or
endorsed by it.

## Where it is today

Pre-release, and early. Nothing has been released and nothing here is ready
for production. I'm not going to dress that up, so here is exactly what
exists:

- **The foundation is in.** OpenProject 18.0.2, pinned to one release.
- **There is a Strategy page, and it's empty.** It opens for users who hold a
  "View strategy" permission, and it says "No objectives yet." That is the one
  S.C.O.P.E screen there is.
- **One word has changed.** A "work package" reads "work item."
- **The expected scores are written down before the engine is.** 92 fixture
  files, produced by running OKRDoKey's own scoring code, record the answers
  the measurement engine will have to give. The engine itself isn't built.
- **A regression check runs on every pull request and every night,** over
  S.C.O.P.E's own tests and a slice of OpenProject's, so a change that breaks
  what was inherited gets caught the day it lands.
- **No objectives, no key results, no check-ins, no scoring.** Not yet.

Everything else you'd see in the running application is OpenProject, as
upstream shipped it. That's a foundation and not much of a strategy tool...
which is the honest state of it.

## What comes first

The strategy side, on its own: objectives, key results and a weekly check-in.
Linking them to the work comes after that, and the portfolio views after that.
Why that order? Because a tool that links your work to an objective is only
as good as the objective, and a team has to be able to write one down and
score it honestly before linking anything to it means much.

Here's the design for that first piece, the current cycle with its objectives
and key results on one page:

{{< mockup src="/img/mockups/scope.webp" alt="The S.C.O.P.E strategy page as designed: a quarter's three objectives, each with an owner, a key result and a progress bar, a reality check note under the first one, and a table of health measures at the bottom." width="1280" height="1226" >}}
The strategy page for one quarter. None of this is built yet, and today that page says "No objectives yet." The team, the people and every number are made up.
{{< /mockup >}}

## What you'll need

- A place to run it. S.C.O.P.E is self-hosted, and there is no hosted version.
- Docker.

There's nothing to install yet, and the source isn't public yet. When there
is something to run, this page is where it'll be.

More to come...
