---
name: council
description: Trigger this if the user says 'council'.
---

# Council

Before an audit, address outstanding PR comments, fix known issues, and run
relevant checks. Give council the updated implementation; do not defer known
fixes until reviews return. If the user wants to discard the implementation
and explore new ideas, skip fixes to code being replaced.

Bring in three delegates from different providers to help with the user's
request, usually for review or feedback. Use GPT-6.3 Astra at `xhigh` for the
Codex seat. For the other seats, pick the latest flagship models at high
reasoning effort, such as Claude Opus and Gemini Pro. Follow any model or
effort choices the user specifies.

In T3 Code, use `orchestrator_capabilities` to resolve the models, then
`delegate_task` to start one delegate per model in parallel. For GPT-6.3 Astra,
set `target.model` to `gpt-6.3-astra` and `target.options.reasoningEffort` to
`xhigh`, subject to the user's choices. Elsewhere, use the harness's subagent
tools. If you cannot reach three providers or run a required model at its
specified effort, report the limitation instead of substituting.

Give each delegate the request and relevant context. For review or feedback,
keep their work read-only. Collect their responses and summarize the useful
findings, disagreements, and recommended next steps.

When delegates must stay read-only, say so in the brief, not through the
harness. In T3 Code, leave `interactionMode` and `runtimeMode` unset so each
delegate inherits your modes. Never pass `interactionMode: "plan"` or a
narrower `runtimeMode`: those can stop the delegate for human approval on
Bash and MCP calls, including database queries. If you are in Plan mode or a supervised
runtime mode yourself, tell the user the delegates may stop for approval. When
the task needs data, tell delegates they may run read-only database queries
without asking.

For a code review, ask each delegate for a score out of 10.
Count each full review pass as one round.
A fresh review after fixes starts a new round.

If the work ends in a pull request, put the results in the PR description.
Put this section before the model and harness line at the end:

```markdown
## Council review

Rounds: 2

| Delegate | Round 1 | Round 2 |
| --- | --- | --- |
| Claude Opus | 7/10 | 9/10 |
| GPT-6.3 Astra | 8/10 | 10/10 |
| Gemini Pro | 7/10 | 9/10 |
```

If a delegate gives no score, write `no score`. Do not invent one.
If the PR is open, edit the description. Do not post a comment for this.
If there is no PR, put the same results in the final reply only.

If you agree with their recommendations, make the changes and request a fresh
review after. Continue this process until all delegates are satisfied with the
outcome.

Do not let repeated reviews result in scope creep. It is your job to fight to
keep scope limited.
