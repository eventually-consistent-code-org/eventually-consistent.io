+++
title = "Ballot Foundry"
date = 2026-12-16T00:00:00Z
lastmod = 2026-12-19T00:00:00Z
draft = false
tags = ["ballot-foundry", "elections"]
summary = "Election and governance technology for organizations, built so a result can be checked instead of taken on faith. A research proof of concept."
description = "Ballot Foundry is election and governance technology for organizations, built so members can check a result instead of taking it on faith. A research proof of concept: it has not run a real election and nothing is deployed."
headline = "Democracy. Engineered."

# Product record. This frontmatter is the only place these facts live.
product_id = "ballot-foundry"
visibility = "public"
status = "in-development"
category = "elections"
sort_order = 80
logo = "img/products/ballot-foundry.png"

[primary_action]
label = "Visit ballotfoundry.org"
url = "https://ballotfoundry.org/"
+++

When your homeowners association elects a board, or your union ratifies a
contract, how do you know the count is right? Mostly you don't. Somebody
tallies it, somebody announces it, and everyone else takes their word for it.
The process runs on email threads and spreadsheets that nobody outside the
room can check. Ballot Foundry is an attempt to do better... and to be plain
about how far along that attempt is.

So, plainly, before anything else:

**Ballot Foundry is a research proof of concept. It has not run a real
election, and none of its voting services are deployed.** The code is built
and tested locally. Read everything below with that in mind.

## What is Ballot Foundry?

Election and governance technology built around clarity, transparency and
accountable decision-making. The trick it's trying to pull off is holding
three things at once:

- **The ballot stays secret.** Nobody can tie a vote back to the person who
  cast it.
- **The tally stays honest.** The count can be checked against a record that
  can't be quietly edited.
- **You can check for yourself,** on your own machine, without asking the
  people who ran the election to vouch for it.

Any one of those is easy. Two is manageable. All three together is the hard
part. And the last one is the point of the whole thing: evidence you can
verify beats a result you have to trust.

## Who it's being built for

Organizations. These are the votes the design has in mind:

- **Community associations.** Board elections, budget approvals and rule
  changes.
- **Boards and member organizations.** Director elections and resolutions.
- **Universities and associations.** Student government, faculty senate,
  professional association ballots.
- **Unions.** Officer elections and contract ratification votes.

No organization runs a binding vote on Ballot Foundry today. And some of
those votes carry legal duties of their own, union elections under federal
law for one. Whether the evidence Ballot Foundry produces meets a given legal
or fiduciary duty has not been assessed. That's a question for your counsel,
not for a product page.

## What about government elections?

A separate research direction, not an offering. Here's why I won't blur that
line:

- Most U.S. jurisdictions do not permit internet voting for binding
  elections.
- The design aims to align with the U.S. Voluntary Voting System Guidelines
  (VVSG) 2.0. It is not certified, and today it does not meet the
  guidelines' software-independence requirement.

Election technology is one place where "close enough" is a lie with
consequences. So the claim stops exactly where the evidence does.

## Where it is today

Each piece below exists as code and passes its own tests on a developer's
machine. None of it is deployed.

| Piece | What exists | Where it stops |
| --- | --- | --- |
| **Elections** | A voter app, an admin app for election officials, and contracts on a private chain per election | Rolls of up to 1,024 voters, one ballot per voter, and only the first race on a ballot is cast. A ballot cast from the voter app is currently refused, so the path does not run end to end yet |
| **Eligibility proofs** | Zero-knowledge proofs that a voter is on the roll, without saying which voter | The voter app proves for the 1,024-voter size only |
| **Proof** | A standalone checker and an offline verifier you can run yourself | The checker cannot recompute the per-race counts yet. Those still rest on whoever holds the election's tally key |
| **Voter information** | An AI assistant for questions about what's on the ballot, designed to be isolated from voter identity, ballots and the chain | Nobody can reach it yet, and its neutrality guardrail is defined but not applied |
| **Governance** | Nothing | Planned: a place to read and compare bylaws, policies and decision records |

That's a lot of "not yet" in one table. Good. You should be able to see
exactly what exists before you decide what to believe.

## What it's meant to look like

Here's the design for the workspace an organization's administrator would
land on: what's waiting on a person, which deadlines are close, and where
the proof for each election lives.

{{< mockup src="/img/mockups/ballot-foundry.webp" alt="The Ballot Foundry workspace home as designed: pending reviews, recommended next steps marked synthetic demo, recent activity and notifications, with a sidebar for Elections, Governance, Proof, Intelligence and Settings." width="1280" height="1024" >}}
The workspace home. The organization, the elections and every figure on it are made up, and the screen says so itself where it reads "synthetic demo."
{{< /mockup >}}

## Assurance

No independent security assessment, audit or certification has been
completed. The reviews so far are internal. Until someone outside has tried
to break it and written down what they found, treat every security property
on this page as a design goal.

## Source

The code carries the MIT License. The repository is private for now.

The product's own site keeps the per-capability status current, limits
included: [ballotfoundry.org](https://ballotfoundry.org/).

More to come...
