# <Project> — brief for coding agents

What it is, in two sentences. Who uses it. What it must never do.

## Rules that do not bend

Keep this list short. If a rule matters, enforce it in code as well.

1. Only deterministic code moves money. An LLM can propose an action, never execute it.
2. Only code calculates numbers. The LLM explains them.
3. Every external action has an idempotency key and a log entry.
4. Secrets live in environment variables, never in the repo.

## Order of work

| Agent | When |
|---|---|
| planner | Any non-trivial task, before code |
| architect | A real choice between approaches; writes an ADR |
| tester | After a change to money, metrics or access |
| code-reviewer | Before committing such a change |
| security-auditor | Before a deploy that changes who can do what |

Hard rule: anything that moves money needs both `tester` and `code-reviewer`.
Skip the agents for typos, formatting, docs, and edits inside one function.

## Checks before commit

`<typecheck>` · `<lint>` · `<test>`

## Which document wins

1. `docs/decisions.md`
2. `docs/adr/`
3. Module specs
4. Everything else

## Stop and ask

- The task needs a decision about customer money or privacy.
- The task contradicts the docs.
- The next step deploys, spends real money or cannot be undone.
