+++
title = "EGAD! Quick-Start (Current Cairn Release)"
lastmod = 2026-12-07T00:00:00Z
flashUpdated = true
aliases = ["/projects/egad-quickstart/", "/projects/cairn-quickstart/"]
date = 2026-07-24T00:00:00Z
draft = false
# Structured data: a tutorial, not the source itself — TechArticle instead of SoftwareSourceCode.
schemaType = "TechArticle"
# A guide that belongs to a product. type = "doc" keeps the article layout.
doc_for = "egad"
type = "doc"
tags = ["egad", "cairn", "claude-code", "agentic-tooling", "tutorial", "developer-tooling"]
summary = "Get started with the current Cairn engine behind EGAD! — install, connect your tracker, and run a verified first phase."
repo = "https://github.com/eventually-consistent-code-org/cairn2"


[cover]
image = "img/egad-logo.webp"
alt = "EGAD! — Engineering Governance for Agentic Development; glossy blue glass shield and blue-to-purple exclamation mark"
hiddenInList = true

+++

> **December 7, 2026 — EGAD! transition:** The platform formerly known as Cairn is now EGAD! (Engineering Governance for Agentic Development). The installed release is still Cairn 2.9.3. Use the existing `cairn` namespace, package and config paths below until the renamed release is available. The planned EGAD! lifecycle starts with `init` rather than `new`; the migration table is on the project page. See the [platform overview](/products/egad/) and [relaunch post](/posts/introducing-egad/).

What does it actually take to get an AI agent planning your project in the
tracker your team already uses? Less than you'd think — but there are a few
steps that happen *outside* Claude Code, and most guides skip them. This one
doesn't. Fifteen minutes, start to finish, and the finish line is a real
project: plan in git, issues in your tracker, agent ready to work.

If you haven't read [the EGAD! platform overview](/products/egad/) yet, start there
for the why. This page is the how — and the code lives at
[github.com/eventually-consistent-code-org/cairn2](https://github.com/eventually-consistent-code-org/cairn2)…

## Step 1 — install the plugin

From Claude Code 2.1.275 or later (per the current product README):

```
/plugin install cairn --marketplace eventually-consistent-code-org/cairn2
```

Then restart Claude Code so the MCP server connects. There's no build
step: the server's `dist/` is committed to the repo and the plugin
installer pulls its four runtime dependencies (including the native
SQLite binding) for your machine. You do need Node 20+ on the path —
that's the one prerequisite.

Why it used to be harder: earlier releases shipped source only, so the
plugin's `.mcp.json` pointed at a `server/dist/index.js` that didn't exist
until you built it. Committing `dist/` and gating its freshness in CI
closed that whole class of dead-install bugs. If you ever see the server
fail on a missing native binding after a Node upgrade, the error names the
exact rebuild command — run it once, forget it.

## Step 2 — tell cairn where your tracker lives

Don't run a tracker at all? You can skip credentials entirely — cairn
ships a zero-dependency **local backend** that stores issues as plain
files in your repo, dependency graph included:

```json
{
  "tracker": {
    "type": "local",
    "config": { "prefix": "proj" }
  }
}
```

No accounts, no tokens, merge-clean by construction — and when the team
grows, one `tracker_migrate` command promotes the whole store (history,
comments, links, estimates) to any hosted backend below.

Otherwise, drop a `cairn.json` in your project root. If you use GitHub
Issues, the whole thing is four lines:

```json
{
  "tracker": {
    "type": "github",
    "config": { "repo": "you/your-project" }
  }
}
```

Auth happens outside the file: cairn reads `GITHUB_TOKEN` from your
environment, and if that's not set it quietly falls back to `gh auth token`
— so if you've ever run `gh auth login`, you're already done.

One deliberate design choice worth knowing: **cairn.json refuses to hold
secrets.** If a key or value looks like a credential, the config loader
throws. Tokens live in environment variables; the config only names *which*
variable to read. Your tracker config is safe to commit.

### The other hosted backends

| Backend | Minimal config | Env var(s) | Where the token comes from |
|---|---|---|---|
| GitLab | `project: "group/name"` | `GITLAB_TOKEN` | User Settings → Access Tokens, `api` scope |
| Jira | `baseUrl`, `projectKey`, `transitions: {in_progress, closed}` | `JIRA_EMAIL` + `JIRA_API_TOKEN` | id.atlassian.com → Security → API tokens |
| Asana | `projectGid` | `ASANA_TOKEN` | My Settings → Apps → Personal access tokens |
| Azure Boards | `orgUrl`, `project` | `AZURE_DEVOPS_PAT` | User settings → Personal access tokens, Work Items scope |
| ClickUp | `defaultListId` + `folderId` *or* `spaceId` | `CLICKUP_TOKEN` | Settings → Apps → API token |
| Linear | `teamId` | `LINEAR_API_KEY` | linear.app/settings/api → Personal API keys |

The plugin ships `templates/cairn.json.example` with copy-paste blocks for
all eight. For Jira, the `transitions` map deserves a sentence: it names your
workflow's transition labels (say, "In Progress" and "Done") so cairn can
move issues through *your* board instead of guessing. Export the env vars
in your shell profile — `export JIRA_EMAIL=you@company.com` and friends —
before starting Claude Code.

## Step 3 — your first project

Open Claude Code in your project and run:

```
/cairn:new my-project
```

Cairn interviews you — what you're building, what done looks like, three to
ten requirements, how the phases should break down. It also asks one
question about *you*: *vibe mode* (cairn drives end-to-end, the default) or
*engineer mode* (you claim issues and write code; cairn pairs, gates, and
never merges its own PRs).

When the interview ends, two things exist:

- **In git:** `.cairn/plans/PROJECT.md` (vision + requirements), a
  `roadmap.md` phase table, and a directory per phase holding `CONTEXT.md`
  for locked decisions and `PLAN.md` for the task breakdown.
- **In your tracker:** a phase (epic, milestone, or list — whatever your
  backend calls it) per roadmap row, and a real issue per requirement,
  each wired into its phase's `PLAN.md` frontmatter.

Your manager can open the board right now and see the whole project. That's
the point.

From there, the loop is three commands:

```
/cairn:plan 1    # research the phase, write the task breakdown
/cairn:work 1    # claim issues, do the work, close with evidence
/cairn:verify 1  # goal-backward check before anything ships
```

Watch the issues as `work` runs: claim comments with base commits, progress
notes at real milestones, close comments with commit ranges and test
evidence. The paper trail writes itself — because if it isn't in the
tracker, it didn't happen…

## The rest of the loadout

Cairn plays well with others — here's what actually runs alongside it in my
own sessions, and one line on why each earns the slot:

- **[superpowers](https://github.com/obra/superpowers)** — process
  discipline as skills: brainstorming before building, systematic debugging
  before guessing, TDD before "trust me."
- **[context-mode](https://github.com/mksglu/context-mode)** — context-window
  economy: heavy command output and file analysis stay in a sandbox instead
  of eating your session. The one job cairn deliberately doesn't do.
- **caveman** — token-diet output modes; the agent talks like a smart
  caveman and your budget thanks you.
- **remember** — lightweight session history that survives `/clear`;
  cheap insurance alongside cairn's own continuity.
- **[context7](https://context7.com)** — live library documentation on
  demand, so the agent stops confidently citing an API from two majors ago.

None of them are required. All of them compound — cairn owns the plan, the
tracker, and the memory; these keep the process sharp and the context
lean…
