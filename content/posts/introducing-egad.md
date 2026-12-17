+++
title = "EGAD! I Built a Platform and Forgot to Look Up"
date = 2026-12-07T00:00:00Z
draft = false
flashNew = true
tags = ["egad", "cairn", "agentic-tooling", "ai", "architecture", "engineering-governance", "meta"]
products = ["egad"]   # shows this post on the EGAD! product page
summary = "Cairn grew from a little workflow plugin into an agentic engineering control plane, and I was so buried in the minutiae that I almost missed it. A fresh review of the product changed how I saw it, what I want to build next, and what I'm calling it: EGAD!"

[cover]
image = "img/egad-logo.webp"
alt = "EGAD! — Engineering Governance for Agentic Development; glossy blue glass shield and blue-to-purple exclamation mark"
hiddenInList = true

+++

Ever get so far into building something that you forget to look at what you've actually built?

That's where I found myself with Cairn. I'd spent months down in the weeds, one issue after another, worrying about tracker reconciliation, context budgets, whether a verification gate was checking the right commit, whether the memory system could prove that what it remembered was still true. All important stuff, and all stuff I genuinely enjoy working on. But somewhere along the way I was so focused on the minutiae that I couldn't see the forest for the trees…

I was still describing Cairn as a plugin for AI coding agents. It wasn't just a plugin anymore.

So I did something I probably should have done a couple of months ago. I stopped asking the AI how to fix the next thing in Cairn and started asking what Cairn actually *was*. I brought in other LLMs, had them look at the project from different angles, challenged the architecture, the feature set, the positioning, and the gaps. The conversation stopped being about how to make the next command better and started being about the problem the entire system was solving.

And somewhere in that conversation, the obvious finally became obvious.

## What I thought I was building

If you've followed the blog, you know how this started. I liked GSD for planning, Beads for keeping track of work, and context-mode for keeping the agent's context window from turning into a dumpster. I wanted the tools to agree with each other, and I wanted the issue tracker the rest of the world looks at to know what my agent was doing.

[Cairn started as the glue between those things](/posts/wiring-gsd-and-beads/). Then I rebuilt it around a real MCP server, because telling a model to remember to do the right thing and writing code that checks whether it did are two very different propositions.

Planning grew into requirements and architecture decisions. Tracker sync grew into reconciliation and a work ledger. Memory grew provenance and a way to tell me when a fact had gone stale. Verification grew into a gate that asks whether the code delivers what the phase promised. Review grew into a council that puts competing models in the room and checks their findings against the source. Execution grew into something you could run unattended, within a budget and a boundary you set.

And I kept calling it a work harness, because that's what I'd called it the last time I looked up.

The [October design-review post](/posts/the-community-is-the-design-review/) was a little preview of this problem. Six articles by other engineers changed my roadmap in one evening. I'd been looking at the code every day; they hadn't looked at it at all, and yet the questions they were asking surfaced things my own test suite couldn't. A test suite can tell you whether the machine you built behaves the way you told it to. It can't tell you whether you're building the right machine.

## Meet EGAD!

**Engineering Governance for Agentic Development.**

*AI writes the code. EGAD! proves the work.*

It's an agentic engineering control plane, and that's a very deliberate choice of words. I spent a good part of my career working on infrastructure where the control plane and the data plane were distinct things. The workloads can be running beautifully and the control plane can still tell you that they're running the wrong version, in the wrong place, against the wrong policy. That's a useful distinction in AI-assisted development, too.

Your coding agent is doing the work. EGAD! is there to keep the work aligned with the intent, the decisions, the tracker and the evidence. The goal isn't to write a better coding model, or to build another IDE. The goal is to make the tools that already write code for us behave like part of an engineering system.

And yes, I like the name. EGAD! seemed an appropriate expression for the moment you realize you've built a rather different animal than the one you set out to build. There's a shield in the new visual identity, which feels a lot closer to what this thing does than a stack of trail markers, much as I still love the old Cairn logo.

## The receipts, not the pitch deck

Before I get into what's next, here's what was already sitting under my nose. As of this review, the [Cairn repository's generated README](https://github.com/eventually-consistent-code-org/cairn2/blob/bfc5bc39e922486ec00f21dc323ca780ca73df64/README.md) reports 39 verbs, 87 typed MCP tools, eight issue-tracker backends, eight coding harnesses, and 4,130 passing tests (the live-backend tests need credentials). Five external review seats represent four model labs. It can publish docs to Confluence and Docusaurus. The whole thing is backed by a TypeScript server, with git holding the plans, the tracker holding work truth, and the local cache being just that — a cache.

Those aren't disconnected products or a list of integrations I threw on a slide. They are mechanisms that share a lifecycle. The tracker says an issue closed; the verification artifact says whether the promised outcome was demonstrated; memory records why a decision was made and can flag it when the underlying code changes. One system can disagree with another, and the discrepancy becomes something you can investigate rather than something the agent quietly papers over.

The current version on the product repo is still Cairn 2.9.3. EGAD! is the relaunch of the identity and the direction of the platform; the implementation and migration are the next body of work. I'm not going to put a new name on a feature that doesn't exist yet and tell you it shipped. That would rather defeat the point of a product about evidence…

## The new shape of the platform

What came out of the review was a way to organize the thing around the engineering problems it solves, rather than a list of commands you have to learn.

**EGAD! Core** is the engine all of this runs on. The work contract is the thing I want to make explicit: the intent, acceptance criteria, who's allowed to change what, and the evidence that says the work is done. The agent still makes decisions, but the server owns the state transitions and the checks. Git holds the decisions, the tracker holds work truth, and ownership and policy don't get rewritten just because the model got creative. That's the foundation the rest of the platform builds on.

**EGAD! Assurance** is the proof side of the house. Did the work meet the requirement, did the tests actually run against the thing we're about to ship, and can someone else inspect the evidence? The goal-backward verification, review and drift checks that Cairn already has are the foundation; I want to make the proof of a release easier to understand, easier to challenge, and harder to confuse with a status update.

**EGAD! Architect** is where intent becomes design. Requirements, design alternatives, decisions, dependencies, and the code that implements them belong in the same conversation. We've already got deep planning, design sessions, and design and UAT agents. What I'm after now is making architecture a first-class view of the project, not a document that gets written once and goes stale in a folder nobody opens.

**EGAD! Intelligence** is the memory and insight layer. I don't just want an AI that remembers what we did last week; I want it to know where that fact came from, whether it's still valid, and whether a change we made this morning invalidated the assumption behind it. The provenance-aware memory in Cairn is the starting point. The next step is surfacing useful engineering signals across the work without confusing a model's hunch with a measured fact.

**EGAD! Command** is the operational side: what work is ready, who's doing it, what they're authorized to touch, what the budget is, what needs a human decision, and what happens across multiple projects. The current workspaces, tracker graph, and budgeted headless execution give us a real base to build from. More autonomy isn't the objective. Useful autonomy inside a boundary is.

**EGAD! Replay** is one I'm particularly excited about. Have you ever returned to a project and wondered not just *what* changed, but why that decision was made? Git can tell you the first part, the issue tracker might tell you the second, and the agent's chat history may or may not exist. We already have continuity, checkpoints, tracker history and evidence. Replay is the direction for bringing those together into a reconstructable engineering story. Not magically replaying the same thoughts through an LLM, but being able to follow the actual work.

**EGAD! Bench** is about measurement. If we're going to throw different tools, models and workflows at engineering problems, let's measure what actually happened: what passed, what didn't, what it cost, how much rework it took, and what the evidence says. Cairn already records usage and measured durations and has behavioral evaluations. I want Bench to build on that so we can compare outcomes rather than argue about which model feels smarter.

That's Core and six capability areas of one platform, not seven new applications you need to install. The current mechanisms are real; the unified experiences and new features are the roadmap. And as part of the rebrand I'm going to clean up the command vocabulary, too. The trail metaphor made sense for Cairn, but I shouldn't have to teach an engineer an entirely new language to ask for a design, a graph or a revert. Short, familiar verbs, with compatibility for existing workflows as the migration lands. The new core loop is `init`, `plan`, `work`, `verify`, `ship`; of the 39 current verbs, 20 stay as they are and 19 get more intuitive names — `new` becomes `init`, `draft` becomes `design`, `map` becomes `graph`, and `outlook` becomes `projects`. The [full migration matrix](/products/egad/#the-new-vocabulary-planned) is on the project page.

Here's a concrete example of why I'm excited about the combination. Say I'm building an authentication service with two agents working on separate pieces. Architect holds the decisions and requirements, Core records the work contracts and ownership, Command coordinates the execution, and Assurance checks that the result actually satisfies the goal. Intelligence can flag a remembered security assumption whose source changed, Replay can help me understand how we arrived at the result, and Bench gives me a way to measure whether the workflow paid off. That's the target design — not a demo I'm claiming is already shipped — and it's a much more interesting proposition than making another agent run a checklist.

## The thing I almost missed

There's a lesson here that has surprisingly little to do with AI.

When you're heads-down building, your feedback loop gets very narrow. An issue comes in, you fix it, the tests pass, you move on. You get pretty good at solving the problems in front of you. The danger is that those problems keep getting defined by the last version of the thing you thought you were building.

Other tools can break that loop. Not because one LLM is going to swoop in with some divine insight the others couldn't produce, but because the framing changes. One might question the trust boundary, another the usability, another the category you're competing in. Give them different jobs. Have them challenge each other's claims. Go back to the code, the docs, the actual behavior and decide whether any of them have a point.

That's important. If I just ask three models whether my software is awesome, odds are I'll get three very polite explanations of how awesome it is. That's not a review, that's an expensive ego massage. Ask them what's wrong with the premise, what's missing, what you could delete, what somebody else does better, and what evidence would change their minds. Then do the engineering part yourself.

It's the same reason I read other people's posts, and the same reason I used to enjoy a good architecture review with colleagues. Somebody who doesn't have six months of context rattling around in their head will ask a question that seems painfully obvious the second they ask it. That distance is valuable.

I needed a little of that distance myself.

## What's next

The old source is still there, the existing issues and history aren't going anywhere, and you can run the current engine right now. I'm using EGAD! as the name for the next chapter, with the compatibility work and feature additions to follow in releases. The [new project page](/products/egad/) lays out the platform, what's available today and what we're building toward; the [quick-start](/products/egad-quickstart/) still uses the actual installed commands. The [repository](https://github.com/eventually-consistent-code-org/cairn2) is public, MIT-licensed, and where the work lives.

I'm excited about this one, not because I came up with a new logo or a clever acronym, but because for the first time in a while I can see the whole thing.

The irony isn't lost on me. I spent months building tooling to make sure an AI agent never loses sight of the goal, and I managed to lose sight of mine…

More to come…

-John Reed
