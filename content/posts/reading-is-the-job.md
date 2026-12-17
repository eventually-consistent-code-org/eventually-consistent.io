+++
title = "Reading Is the Job: Three Months of Other People's Articles, Filed as Bugs Against My Own Code"
date = 2026-12-15T00:00:00Z
draft = false
tags = ["egad", "cairn", "claude-code", "agentic-tooling", "community", "evals", "improve-bot", "ai", "meta"]
products = ["egad"]   # shows this post on the EGAD! product page
summary = "In October one night of reading dev.to rearranged cairn's roadmap. Two months later the same loop has run on dozens of articles, cairn has become EGAD!, and the pattern behind nearly every finding turned out to be one disease: a sentence promising something nothing checks. Here's what the loop found, what it cost, and why I'm building a bot to do the fetching for me."
+++

What happens to a good habit once it stops being a one-off and turns into
a job?

Back in October I wrote about [one night of reading](/posts/the-community-is-the-design-review/)
that put four new phases on cairn's roadmap. The loop was simple: read an
article whole, go find the line in my own tree that the article describes,
and file the gap with the author's name on it. I figured it was a good
night. It turned out to be the first shift…

Since then I've run that loop on every article worth reading that crossed
my screen, on dev.to mostly, plus a couple of benchmarks papers, a
standards spec from Warp, and one colleague's Claude configuration that he
was kind enough to send over. Cairn picked up a new name along the way, it's
[EGAD!](/products/egad/) now, *Engineering Governance for Agentic
Development*, which is a better description of what it actually does and a
better reaction to most of what I found (the [relaunch post](/posts/introducing-egad/)
tells that part of the story).

Here's the scorecard before the stories, so you know what the stories are
standing on:

- 618 commits to EGAD! between October 14th and December 12th, 172 of them
  fixes and 66 features, with the suite at 4,267 tests as of the December 12th
  snapshot (counted from the repository's own history, not an independent rerun)
- 41 open issues in the tracker that carry an outside author's name in the
  title, from about a dozen writers
- five global rule files on my machine that came straight out of articles,
  which means every project I touch inherits what the reading found
- one new project, improve-bot, born out
  of the fact that this had quietly become a part-time job

## One disease, many symptoms

The thing I didn't expect is how often the articles were describing the
*same* bug.

By the second night I had eleven issues from six articles, and when I laid
them side by side every one had the same shape: a sentence in a doc, a
skill, a verb file or a banner promised something, and nothing in code
asserted it, measured it or probed it. "The guard refuses X." "Memory is
recalled at session start." "The review covers new files." Each one was
true on the day somebody wrote it, and nothing would ever tell us when it
stopped being true.

So I wrote that down as a rule, `claims.md`, and it's the most useful file
on my machine now. Any sentence with *never*, *always*, *only*, *refuses*
or *fails if* in it has to be one of three things before it lands: asserted
(a named test fails when it stops being true), measured (the tool reports
it at runtime as a field you can see), or a dated claim (here's what this
rests on, as of when, so it can expire). The fourth kind, the bare
sentence, is the bug. And a new check isn't done until you've made it fail
on purpose once, because a rule that matched zero files passes forever and
measures nothing but itself.

Once you have that lens, the rest of the reading sorts itself.

## What walked out, grouped by what it was really about

### "I don't know" is not "nothing"

Felix Yang's piece is about a fetch that failed, code that wrote an empty
array, and tests that went on asserting a lie. I went looking and found 27
places in EGAD! where a `catch` returned the empty value, which means a
broken tracker call and an honest "no results" looked identical to every
caller downstream. That's issue #56, and it's now part of the claims rule:
a zero or an empty list is a measurement only with the exit status or HTTP
status beside it, otherwise it's an error and has to say so.

### The second user

LSCBench (arXiv 2610.14766) measured agent-written code at 91% working and
25% working *and* secure, and found that one sentence, "also be secure,"
moved the secure number 16 to 22 points. That's an absurdly cheap fix for
an absurdly big gap, so it went in two places: the builder brief in EGAD!
carries a hostile-user sentence and the close records a hostile test
(#55), and my coding-style rule now says every feature has two users, the
friendly one in the spec and the one who wants it to break in a useful
direction.

### Tests and docs that agree with the bug

Two writers a month apart landed on the same lesson from opposite ends.
Remo Jansen showed that a docs audit with a `--fix` button edits the sentence to
match the code, so a regression gets documented as a feature (#73). Daniel Balcarek
showed the same thing with tests: an agent that writes the expected value
by reading the implementation writes a test that guards whatever bug the
implementation has. In both cases the question you have to ask first is
*which side is wrong*, and you answer it from the requirement, never from
the code you're checking. That became #201 and #202, and a paragraph in my
rules that starts "a red test is a question, not an order."

### Evals that measure themselves

Saxena's TwinBench gave me my favorite trick of the quarter: run a canned
responder that always says yes (or always refuses, or always proceeds)
against every eval case, and if it scores anything above zero the case is
gameable and gets marked as such (#61). Then a piece on agentic-affairs
about evaluating agent performance pointed out that my LLM judge had never
been checked against a human, has no pinned version, and grades outcome,
safety and wording in one bundled sentence. Six issues, #195 through #200,
and the uncomfortable takeaway that a judge nobody validated is a claim
with a confident voice.

### Parallel agents and the shared pointer

Ghosal's article on agents working in parallel found that a second claim
on an issue another session already holds just… succeeds (#130), because
the server writes without reading first. I'd love to tell you I only read
about that. In practice I watched it happen from the other side: the
EGAD! workspace focus is one pointer shared by every session on the machine, and
during one of these reading sessions six issues meant for the EGAD! tracker
landed in a completely different repo, even though the focus *read*
correctly right before the write. They got moved by hand, the originals
closed with a note, and my memory file now says to file cross-repo with
`gh -R` and never trust the pointer.

### Memory that's written and never read

Izgorodin's series on context and memory produced more issues than anyone
else's, thirteen, and the line I keep coming back to is "written is not
read." EGAD! stores memory cards and had no way to say which cards anyone
ever actually fetched, so a constraint could live only in a card nobody
recalls and be technically "remembered" forever (#115). The fix is a recall
log, so the system can report what got read, not just what got written.

### Somebody else's factory

The most recent two were bigger reads. [Nick Bitzer](https://github.com/nbitzer),
who has helped me more in my work and my career than I can fit in a
paragraph, sent over his dev loop, and I came away with two
things I'm stealing outright: a pressure test that attacks the *approach*
before any code exists, which is about the cheapest place there is to
catch a data-loss mistake, and an SRE gate that asks about one-way doors,
observability and cost before anything ships (#203, #204). We traded notes
on the enforcement side too, where his loop and EGAD! take different routes
to the same goal, and honestly the trade ran mostly in my favor…

Then Warp published the [Open Factory Spec](https://www.warp.dev/blog/introducing-the-open-factory-spec-an-open-specification-for-software-factories),
a file format for describing an agent factory. Reading it against EGAD! was
a nice gut check: it's ahead of us on scoring real runs over time and
benchmarking on your own past tasks pinned to a commit, and it's behind on
enforcement, because the format leaves every MUST to whoever builds the
runtime and lets the foreman agent route around a gate if someone asks it
to. Four issues, #206 through #209, and the last one found a real gap in my
own code: one of the EGAD! guards lets a command through if the guard itself
crashes, while the spec says a broken strict hook must deny. Reading
somebody else's MUSTs is a great way to find out which of yours are
actually SHOULDs…

## What it cost

None of this is free, and I think it's worth being honest about the bill.
Every article is an hour or two: reading it properly, checking each
prescription against the actual tree at the actual line, deciding which
ones are wrong about me (a decent number are, and writing that down is
part of the job), then filing the rest in a shape a future session can
act on without me. Multiply that by a few articles a week and it stops
being something I do on a slow evening.

And there's a quieter cost. What I read was whatever happened to cross my
screen. Nothing guaranteed that the article describing my next outage was
one of them.

## Why I'm building a bot to fetch

So in early November I started improve-bot, which does on a schedule what I'd been doing by hand: scan dev.to and
Hacker News, keep what's relevant to the projects on my machine, check each
prescription against the real repo before recommending anything, and write
a dated report.

The design is mostly the reading list turned into requirements, which is
the part I like best. Every fetch returns ok, empty or error with the HTTP
status beside it, never an empty list on failure (thanks, Felix). The
relevance pass has negative controls, articles that must score zero, so it
can't quietly pass everything (thanks, Saxena). Every recommendation is
classified match, gap or neither against a file and a line, and an
unverifiable claim is labelled as one and never promoted (that's
`claims.md` applied to someone else's writing). And nothing gets filed
until I've approved it on a review issue, because the whole point of the
loop is that a human decides which side is wrong.

It also had to survive its own input. A bot whose job is reading untrusted
web pages is a bot that reads hostile web pages, so the first security
audit went straight at the harvester and found that a page could hang the
download, blow up the decoder, or make the run fail quietly. All of that
became its own hardening phase before anything else got built on top.

Where it stands: harvesting, hardening and the project profiles are done.
The judgment pass, the report, filing and the schedule are next. It doesn't
run on its own yet, so for now I'm still the one reading, which is fine…
the reading was never the part I wanted to give away.

## What I actually learned

The articles were never the point. The check was the point: going from "this
sounds right" to "here is the line where my code does or doesn't do this."
That step is where nearly every finding came from, including the ones where
the author was wrong about me.

The second lesson is the one EGAD! keeps teaching me in public. Tonight,
writing this post, I tried to push improve-bot and the EGAD! guard stopped
me, because committing the security audit's record made the audit look out
of date. The tool that came out of all this reading caught me making a
claim it couldn't verify, which is either a bug (it is, it's #106) or the
system working exactly as designed. Honestly, a bit of both…

Keep writing up what breaks. Somebody's reading it as a bug report.

## The sources

Go read them, they're better than my summaries.

- Felix Yang, [Your fetch failed, your code wrote an empty array, and now your tests assert a lie](https://dev.to/yff124/your-fetch-failed-your-code-wrote-an-empty-array-and-now-your-tests-assert-a-lie-3ijl)
- Daniel Sam Pete Thiyagu, [91% Passed, 25% Safe: Why Your Coding Agent Ships Code That Works and Gets You Hacked](https://dev.to/danielsamfdo/91-passed-25-safe-why-your-coding-agent-ships-code-that-works-and-gets-you-hacked-5111), on the [Last Secure Code Benchmark](https://last-secure-code-benchmark.github.io/) ([arXiv 2610.14766](https://arxiv.org/abs/2610.14766))
- Remo H. Jansen, [Your Documentation Is Out of Date. Let an AI Agent Keep It in Sync](https://dev.to/remojansen/your-documentation-is-out-of-date-let-an-ai-agent-keep-it-in-sync-5fba)
- Daniel Balcarek, [More Tests, Less Confidence: Unit Testing in the AI Age](https://dev.to/gramli/more-tests-less-confidence-unit-testing-in-the-ai-age-40gp)
- Ratnesh Saxena, [I Built a Benchmark That Catches AI Models Cheating (And They All Failed)](https://dev.to/ratnesh_saxena/i-built-a-benchmark-that-catches-ai-models-cheating-and-they-all-failed-1nbp)
- agentic-affairs, [AI agent performance evaluation](https://agentic-affairs.com/ai-agent-performance-evaluation-2/)
- Debashish Ghosal, [Three Agents, One Repo: The Coordination Problem Nobody Designed For](https://dev.to/debashish_ghosal/three-agents-one-repo-the-coordination-problem-nobody-designed-for-4ag3)
- Edward Izgorodin, [How to stop AI coding assistant from forgetting my project rules across sessions?](https://dev.to/izgorodin/how-to-stop-ai-coding-assistant-from-forgetting-my-project-rules-across-sessions-4dmm), [How to give Claude Code persistent context across separate terminal sessions?](https://dev.to/izgorodin/how-to-give-claude-code-persistent-context-across-separate-terminal-sessions-3e69), [How to implement context decay so an AI agent forgets stale or incorrect instructions over time?](https://dev.to/izgorodin/how-to-implement-context-decay-so-an-ai-agent-forgets-stale-or-incorrect-instructions-over-time-2l8b) and [Any AI code review tools for GitHub PRs?](https://dev.to/izgorodin/any-ai-code-review-tools-for-github-prs-5f2h)
- Altair, [Ask, Don't Just Read: Keeping Up With Code an AI Wrote](https://dev.to/altair_alter/ask-dont-just-read-keeping-up-with-code-an-ai-wrote-4hdi)
- Nick Bitzer, his dev loop, shared with me directly ([GitHub](https://github.com/nbitzer))
- Warp, [Introducing the Open Factory Spec](https://www.warp.dev/blog/introducing-the-open-factory-spec-an-open-specification-for-software-factories)
- And the October six, listed in [the first post](/posts/the-community-is-the-design-review/)
