---
name: council
description: Trigger this if the user says 'council'.
---

# Council

Before auditing, address outstanding PR comments, fix known issues, and run
checks (skip fixes to code being replaced).

Run three read-only delegates in parallel, one from each of three different
providers, all at `xhigh` effort: the latest Claude Fable, the latest GPT
Astra (Codex provider), and Google's latest Gemini Neon (Antigravity provider).
Follow any model or effort choices the user names.

In T3 Code, resolve the newest version of each model with
`orchestrator_capabilities` and start each with `delegate_task`, setting
`xhigh` in `target.options` under the effort key it lists for that model
(Astra: `reasoningEffort`, Neon: `thought_level`). If you cannot reach three
providers or run a required model at `xhigh`, report it instead of
substituting.

Keep delegates read-only through the brief, not the harness: leave
`interactionMode` and `runtimeMode` unset so they inherit yours. Never pass
`interactionMode: "plan"` or a narrower `runtimeMode`; those can stop a
delegate for approval on Bash, MCP, and database calls. If you are in Plan mode
or a supervised runtime mode yourself, tell the user the delegates may stop
for approval. When the task needs data, tell delegates they may run read-only
database queries without asking.

For code reviews or `council N`, ask each delegate for a score out of 10. Tell
them to flag low-value or redundant tests and not deduct points for missing
permanent tests on narrow fixes or UI polish when proof is provided.

## Running rounds

- Verify each delegate's findings against the code as results arrive, but do
  not edit files until all delegates finish the round.
- Fix real bugs and run fresh rounds until every delegate hits `N/10` (or is
  satisfied).
- Fight scope creep: never add tests or helpers just to chase nits or higher
  scores. If the PR size starts to grow meaningfully from review changes, stop
  immediately and check with the user.

## Reporting

Report all results in the thread. If a PR is open, edit the PR description (do
not post a comment) to place this table before the final attribution line:

```markdown
## Council review

Rounds: 2

| Delegate | Round 1 | Round 2 |
| --- | --- | --- |
| Claude Fable | 7/10 | 9/10 |
| GPT Astra | 8/10 | 10/10 |
| Gemini Neon | 7/10 | 9/10 |
```

Write `no score` if a delegate omits one; never invent a score.
