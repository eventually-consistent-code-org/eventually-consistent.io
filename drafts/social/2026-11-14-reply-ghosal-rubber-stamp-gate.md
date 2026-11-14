# dev.to comment reply — to Debashish Ghosal, "Our Agent Gate Blocked Every Bad Change. So Everyone Started Rubber-Stamping It."
# https://dev.to/debashish_ghosal/our-agent-gate-blocked-every-bad-change-so-everyone-started-rubber-stamping-it-3kok
# Top-level comment on the article. Posting is John's click.
# Verified 2026-11-14 against cairn2 main: ship.md step 5 (one push/hold question, summary leads with commit count), ship.md:57 / plan.md:103 / peers.md:286 (one batched question), review.md scope signals and tests seat (review.md:51), verify.md:21 (evidence cites the declared command). Filed as cairn2 #587, #588, #589, #590.

"Don't estimate. Time it." is the line that got me, because I went and looked and I measure everything about the agent and nothing about me…

I build cairn, a work harness for coding agents, and I read your four fixes against it this morning. Scorecard, honestly: the evidence one I mostly have, a task can't close without the command it declared and what came back, and a missing one is a flag, not a green word. The other three I don't. The question I get asked before a push opens with "N commits to origin/main," which tells me how much there is and nothing about whether auth or a migration moved. The harness already works out what a diff touches, it uses that to pick which reviewers to seat, and then never tells the human. Blast radius computed and not shown is a pretty good definition of the problem you're describing.

Where I'd push back a little is per-change over per-batch. I went the other way on purpose, one question per gate and never a second ask, because the failure I was running from was twelve prompts in a row and a finger that learns to hit yes by the fourth. Too many asks and one ask that's too big end up at the same reflex. What I wrote down today is the middle: routine things stay in the one batch, and anything that trips a danger signal (credentials, a migration, public surface, the harness's own config) leaves the batch and gets asked alone, first, with a cap on how many of those a run can ask before it just stops and reports.

Your near miss, the test the agent wrote for its own change, I only catch by judgment, a reviewer seat that looks for tests that can't fail. So that's filed too: a test added in the same work as the code it covers isn't evidence until it's been run against the parent commit and seen to fail. If it passes there too, that's the finding.

And the timer. Seconds between the question showing up and the answer, next to the size of what was approved, reported and never blocking. It's a proxy and I know it, a fast yes from someone who watched the whole run is fine, but nine seconds on three hundred lines is at least a place to look. It doesn't fix the part you said you can't fix, people trusting a gate because it's good, it just makes the drift visible before the bad morning instead of after…

-John Reed
