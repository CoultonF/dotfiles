---
name: sol-loop
description: Use when the user says "sol loop".
---

# sol-loop

Have two second-opinion models review your code in a loop before (or after)
opening a PR.

Make the smallest possible changes to satisfy the reviewers. Push back on scope
creep. If the PR size starts to grow meaningfully from review changes, stop
immediately.

## Reviewers

Each round, run two reviewers in parallel with the same brief: OpenAI's latest
GPT Sol and Google's latest Gemini Neon (Antigravity provider), unless the
user names other models. Neither may start subagents.

- **T3 Code:** call `orchestrator_capabilities` and pick the latest of each; do
  not hardcode an ID. Start each with `delegate_task` (`role: "review"`,
  `mode: "async"`) at `high` effort, set explicitly in `target.options` (Sol:
  `reasoningEffort`, Neon: `thought_level`, as `orchestrator_capabilities`
  lists them), since a model's default effort may be lower. If a model lacks
  `high`, tell the user and use its highest level below it. Use a new
  `clientRequestId` per reviewer per round.
- **Outside T3:** use native subagents set up to run those models and keep
  their IDs.
- If no route runs Sol, report the blocker. If no route runs Neon, tell the
  user and continue with Sol alone. Never substitute a model.

Do not edit scoped files while either review runs. Check one reviewer's
findings while the other runs. Timeout, error, or no reply is not approval.

## Budget

- Up to 3 rounds (up to 5 for security, auth, permissions, data loss, or
  concurrency, or if the user asks).
- Stop early if a round only has nits, or if your edits are only docs,
  comments, formatting, or deleting redundant tests.

## 1. Scope

Check `git status --short` and keep unrelated changes out of scope (stop and
ask if they overlap). Find the base commit (`git merge-base HEAD
origin/<base-branch>` after `git fetch origin`, or `HEAD` for uncommitted work
only). Run the relevant checks before sending for review.

## 2. Review brief

Send this brief to both reviewers in round 1, with id prefix `S` for Sol and
`N` for Neon:

```
Review only. Do not edit, commit, push, comment on PRs, or start subagents.
Id prefix: <S|N>
Repo: <abs path>
Base: <sha> (diff with `git diff <base> [-- <paths>]`, plus untracked files in `git status --short`)
Intent: <1-2 sentences>
Out of scope: <scope>
Checks: <results; note missing or pre-failing>

Read surrounding code. Find real bugs, broken callers, or mismatches with intent.
Skip style unless it hides a bug. Favor the smallest change.
Flag unneeded code, guards, or low-value tests (say whether to delete, trim, or fold).
Do not ask for tests on rare edge cases, UI polish, or nits. Only ask for a test if you name the realistic regression and why existing checks miss it.

Severity: blocker (intent is broken), should (real bug callers will hit), nit (everything else).
Reply format:
VERDICT: APPROVE or CHANGES
<prefix>1 [blocker|should|nit] <file>:<line> <issue>. Fix: <suggestion>
```

## 3. Handle findings

Verify each finding and its severity yourself. Rare edge cases, other paths,
or bare "add a test" asks are nits no matter how they are labeled. Agreement
between the reviewers is not evidence; check the code.

- **Agree:** Make the smallest fix (prefer deleting or narrowing code over
  adding helpers, caches, or options) and prove it works. Keep a permanent test
  only if it clears the repo's testing bar.
- **Disagree:** Reply with concrete evidence (`file:line`, test, or output).
- **Nit or out of scope:** Decline in one line and note it as a follow-up.

Re-run checks and `git diff --shortstat <base>`. If the PR grew meaningfully
from review changes, stop immediately and check with the user before doing more.

## 4. Follow-up rounds

Run another round only if a blocker or `should` is still open, or if behavior
code changed after the last review. Run both reviewers again, even one that
approved, if behavior code changed since its approval.

Send each reviewer a fresh review task (or follow up the saved subagent) with
the original brief, what you fixed or disputed from both reviewers (with
evidence), and the diff since the last round. Ask each to check only open
findings and changed code, and mark each old ID as `resolved` or
`still open: <reason>`.

## 5. Finish

- **Approved:** Every reviewer that ran approves, and no blocker or `should`
  is open on the current diff.
- **Stuck or out of rounds:** Summarize both sides in 2-3 lines each and let
  the user decide. Hitting the round limit is not approval.

Do not push during the loop. Push after approval only if asked. When pushing to
a PR, add above the model blurb, naming only the reviewers that ran:

`Reviewed with sol-loop: <N> rounds with <Sol display name> and <Neon display name>. Verdict: approved.`

Summarize: rounds, models and effort used, diff size before/after, what each
reviewer changed, declined findings, and whether you pushed.
