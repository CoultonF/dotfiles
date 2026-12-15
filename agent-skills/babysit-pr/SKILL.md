---
name: babysit-pr
description: Monitor a pull request through review and CI. Use when the user asks to monitor, watch, or babysit a PR.
---

# Babysit PR

## Waiting

Never write your own polling or `sleep` loop. Use one watcher per PR:

- **In T3 Code:** Handle current checks and comments first, then call
  `watch_pull_request` and end your turn. Call `unwatch_pull_request` before
  handing off, blocking, or asking the user a question.
- **Outside T3 Code:** Run `scripts/pr-wait <pr> [--repo owner/name] [--until ready|green|any-change]`
  from this skill's directory (exit 0 = ready/merged, 1 = needs action, 2 = bad
  input).

After pushing a rebase, check the admin merge after a rebase below before you
start or resume a watcher.

If a wake needs no action, end your turn silently (never post "still waiting").
If watching fails on GitHub rate limits, check
`gh api rate_limit --jq .resources.graphql` and use REST endpoints
(`gh api repos/<owner>/<repo>/pulls/<n>` and `.../commits/<sha>/check-runs`)
when GraphQL is low.

## Reviews and CI

- Act only on checks and comments newer than the latest push. Verify every bot
  finding against the code before changing anything, and separate real breaks
  from CI flakes.
- Read `.macroscope/check-run-agents/*.md` if present before replying to
  Macroscope findings.
- CodeRabbit is advisory: fix real bugs it catches, but never wait for it or
  hold a merge on it.
- Dismiss false positives or low-value asks with a written reason and resolve
  the thread (`leaving-pr-comments`).
- Keep the PR small: prove each fix, keep a permanent test only if it clears
  the repo's testing bar, and prefer deleting or narrowing code. If review
  fixes start growing the PR meaningfully, stop immediately and check with the
  user.

## Base branch and merge

- Run `git fetch` and check `main` before calling the PR ready or merging
  (`watch_pull_request` alerts on conflicts, not `BEHIND`). Rebase if `BEHIND`,
  `DIRTY`, or if new base commits touch this PR's files, then wait for green
  unless the exception below applies.
- If another PR makes this one obsolete, unwatch, report it, and ask before
  closing unless closure was authorized.
- Merge only if explicitly requested; otherwise unwatch and report that the PR
  is ready.

### Admin merge after a rebase

Do not wait for checks to run again just because you rebased. When merging is
authorized, every required check passed on the head from before the rebase,
and the rebase likely had no impact on the PR, merge right away with
`gh pr merge --admin`. Check this right after you push the rebase.

`<old-base>` is the merge base of the pre-rebase head and the target branch.
`<new-base>` is the commit you rebased onto. The rebase likely had no impact
when all of these hold:

- `git range-diff <old-base>..<old-head> <new-base>..<new-head>` shows the PR's
  own commits unchanged, apart from context lines. No fixes or other commits
  came with the rebase, and you resolved no conflicts in the PR's files.
- The base commits the rebase brought in (`git log --stat <old-base>..<new-base>`)
  do not touch the PR's files, and a quick look at their diffs shows no change
  to code, interfaces, schemas, config, or tests the PR depends on.
- No check has failed on the rebased head so far. A failure blocks the merge;
  fix it as usual.
- Everything else in the merge gate holds: reviews and bots are done, and
  GitHub reports no conflicts.

Judge this yourself from those diffs; it takes a minute, not a review agent.
If the incoming commits do overlap the PR, or you are unsure, wait for green.
Note the admin merge and why the rebase had no impact in your report.
