+++
title = "EGAD!"
date = 2026-07-24T00:00:00Z
lastmod = 2026-12-07T00:00:00Z
draft = false
flashUpdated = true
aliases = ["/projects/egad/", "/projects/cairn/"]
tags = ["egad", "cairn", "claude-code", "agentic-tooling", "developer-tooling", "architecture"]
summary = "Engineering Governance for Agentic Development — an agentic engineering control plane that connects intent, architecture, execution, evidence, and delivery across AI coding harnesses. Formerly Cairn."
description = "EGAD! is the agentic engineering control plane formerly known as Cairn: tracker truth, provenance-aware memory, governed execution, independent review, and evidence-backed delivery."
repo = "https://github.com/eventually-consistent-code-org/cairn2"
programmingLanguage = "TypeScript"

# Product record. This frontmatter is the only place these facts live.
product_id = "egad"
visibility = "public"
status = "available"       # TODO(owner): confirm. Distributed today as Cairn 2.9.3.
category = "engineering"
headline = "AI writes the code. EGAD! proves the work."
featured = true            # the one flagship on the home page
sort_order = 10

[cover]
image = "img/egad-logo.webp"
alt = "EGAD! — Engineering Governance for Agentic Development; glossy blue glass shield and blue-to-purple exclamation mark"
hiddenInList = true

[primary_action]
label = "Read the quick-start"
url = "/products/egad-quickstart/"

+++

<div style="text-align:center;margin:1.4rem 0 2rem;">
  <p><strong>AI writes the code. EGAD! proves the work.</strong></p>
  <small>By Eventually Consistent Code</small>
</div>

Ever watched an agent close an issue and wondered whether it actually finished the work? Or watched two agents do brilliant work against entirely different assumptions, only to find out at merge time that neither had the whole picture?

Writing code isn't the bottleneck it used to be. Knowing what to build, keeping that intent intact across agents and sessions, and proving the result is the harder problem. That's the problem EGAD! is built to solve.

EGAD! is an **agentic engineering control plane**, formerly known as Cairn. It sits alongside the coding tools you already use, keeps the plan and the tracker in agreement, records decisions with provenance, bounds execution, and makes verification a real gate instead of an instruction an agent can forget.

> **Transition status — December 7, 2026:** EGAD! is the new product identity and platform direction. The current distributed software is still Cairn 2.9.3; its package names, commands, configuration and installation instructions remain Cairn until a compatible release changes them. Core and the six capability areas below describe how the platform is being organized and extended, not seven independently released products.

[Read the relaunch story](/posts/introducing-egad/) · [Quick-start](/products/egad-quickstart/) · [Source and documentation](https://github.com/eventually-consistent-code-org/cairn2)

## From a work harness to a control plane

Cairn started as glue for GSD, Beads, and context-mode. The idea was simple: the agent's plan and the work your team sees shouldn't be two different realities. Over time that grew into a typed MCP server, tracker adapters, goal-backward verification, a durable memory system, review councils and execution controls.

The thing that makes it a platform isn't the number of commands. It's the shared state and the contracts between those mechanisms. Your tracker owns work-item truth; git owns plans, decisions and evidence; the deterministic server owns state transitions and checks. The agent owns judgment inside that boundary.

| Layer | Responsibility |
|---|---|
| Agent and harness | Research, reasoning, code, interaction and judgment |
| EGAD! control plane | Lifecycle policy, deterministic state transitions, verification, reconciliation and evidence |
| Git | Versioned intent, plans, design decisions, memory and verification artifacts |
| Issue tracker | Work items, status, dependencies and collaboration |
| Local cache | Rebuildable search and derived state |

That split is why the platform can outlive a context window, a particular model, or the tool that happens to be writing code.

## One platform, seven capability labels

The new design brings the existing engine and six specialized capability areas together under one platform. They share one lifecycle and one evidence trail.

### EGAD! Core — govern the lifecycle

Core is the shared deterministic engine behind all six capability areas. It coordinates work contracts, ownership, knowledge, policy, assurance and intelligence through a portable MCP interface and thin harness adapters. The existing Cairn server supplies the foundation; the target design makes the boundaries explicit: versioned work contracts with acceptance criteria, ownership and authorization recorded separately from model judgment, and evidence tied to the work and revision it actually covers. A tracker remains the source of work-item truth, git remains the source of versioned artifacts, and no cache becomes an authority by accident.

### EGAD! Assurance — prove it

The foundation exists today: goal-backward verification, plan-to-tracker drift checks, typed test evidence, audit records and independent peer review with source-grounded findings. The direction is to make the proof of delivery easier to inspect and to bind governance decisions to the work they actually cover. A closed ticket is not a passing test, and a passing test isn't automatically proof that a requirement was satisfied.

### EGAD! Architect — decide before you build

The current planning engine already records requirements, research, decisions, phase plans and design artifacts in git. The design and UAT specialists connect design decisions and requirements to the implementation. The next step is a more coherent architecture and design experience: make dependencies, trade-offs, decision history and implementation traceability visible at the level of the whole project, not just the next task.

### EGAD! Intelligence — know what you know

Provenance-aware memory already records source commits and flags stale facts. Research, observations and retrospectives feed planning and execution. The direction is to turn those signals into useful engineering intelligence without treating an inference as a fact: what changed, what is at risk, what decision needs revisiting, and what prior evidence actually supports the answer.

### EGAD! Command — control the work

Tracker-aware planning, workspaces, dependency graphs, bounded headless runs, explicit authorization and cost accounting already give the engine a practical control surface. The next design brings the work and its governance into a clearer command experience across projects and harnesses. Workers operate within declared scope and budgets; an authorization to do one thing is not a blank check to do everything.

### EGAD! Replay — reconstruct what happened

Today's foundation includes session continuity, durable checkpoints, git history, tracker comments, and execution records. The proposed Replay experience makes the chain from intent through decisions, execution, reviews and evidence inspectable after the fact. Recovering a session and explaining an engineering decision are related problems, but not the same problem. The aim is an evidence timeline, not a promise that an LLM can be made deterministic.

### EGAD! Bench — measure what works

The current engine records measured work durations, usage and verification data, and has a behavioral evaluation suite. Bench is the planned home for comparing workflows and measuring their effectiveness against explicit tasks and evidence. Measure the quality, cost and reliability of a result instead of deciding which model wins because its answer sounded better.

## What's already there

The [product README at the reviewed commit](https://github.com/eventually-consistent-code-org/cairn2/blob/bfc5bc39e922486ec00f21dc323ca780ca73df64/README.md) documents:

- 39 live verbs and 87 typed MCP tools.
- Eight tracker backends: GitHub, GitLab, Jira, Asana, Azure Boards, ClickUp, Linear and a local file backend.
- Eight coding harnesses: Claude Code, Grok Build, Copilot CLI, Codex, Gemini CLI, Cursor, OpenCode and Zed.
- Five external review seats spanning four model labs, with findings checked against source.
- Confluence and Docusaurus documentation connectors.
- 4,130 passing tests reported in the generated README; live-backend suites require credentials.

These are a snapshot of the Cairn codebase, not a promise of feature parity across every harness. See the [live repository README](https://github.com/eventually-consistent-code-org/cairn2) for current counts and the capability matrix.

The existing lifecycle is deliberately small:

```text
/cairn:new       # establish intent, requirements, roadmap and tracker
/cairn:plan 2    # research and plan the phase; reconcile drift
/cairn:work 2    # claim and execute the work; attach evidence
/cairn:verify 2  # verify backward from the phase goal
/cairn:ship      # close the lifecycle under the applicable gates
```

## The new vocabulary (planned)

The EGAD! transition rationalizes the commands around familiar engineering actions instead of trail metaphors. The planned namespace is `egad`, and the core lifecycle becomes `init → plan → work → verify → ship`. Of the 39 existing verbs, 20 retain their names and 19 change. The following is the approved migration design, not a released command reference.

| Cairn | EGAD! | Cairn | EGAD! |
|---|---|---|---|
| `backtrack` | `revert` | `basecamp` | `hub` |
| `distill` | `digest` | `draft` | `design` |
| `fast` | `fix` | `map` | `graph` |
| `mark` | `note` | `medic` | `doctor` |
| `new` | `init` | `outlook` | `projects` |
| `probe` | `spike` | `resync` | `sync` |
| `route` | `roadmap` | `scout` | `research` |
| `summit` | `finish` | `survey` | `assess` |
| `trace` | `debug` | `tune` | `config` |
| `waypoint` | `checkpoint` | | |

Existing projects should not have to lose their history to gain a new identity. Compatibility and migration are part of the release work. Until then, use the commands the installed version actually exposes.

## Where it runs

EGAD! inherits Cairn's portable architecture: a typed MCP server, generated agent instructions and thin harness-specific adapters. It is not another editor or another model. Keep the coding agent that works for you.

Hook parity is not universal: Claude Code has the richest integration, Cursor has partial hook support, and several other harnesses use the shared MCP and verb surface without those hooks. The current guards are not an operating-system sandbox, and a verification result does not replace human responsibility for security, production release or regulatory compliance.

## Try the engine today

The source remains public and MIT-licensed at [eventually-consistent-code-org/cairn2](https://github.com/eventually-consistent-code-org/cairn2). The repo URL and existing release identifiers are intentionally preserved during the rebrand.

For Claude Code 2.1.275 or later, the current README documents:

```text
/plugin install cairn --marketplace eventually-consistent-code-org/cairn2
```

[Start with the quick-start](/products/egad-quickstart/), read the [architecture](https://github.com/eventually-consistent-code-org/cairn2/blob/main/docs/ARCHITECTURE.md), or take a look at the [council review](https://github.com/eventually-consistent-code-org/cairn2/blob/main/docs/case-study-council.md).

The promise is simple: the AI can be brilliant. The engineering process should still hold when it isn't.
