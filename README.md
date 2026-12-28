# Agent library

This is the setup I use to build products with [Claude Code](https://claude.com/claude-code): skills, subagents, hooks, database access and the rules I give agents.

I decide what each piece must do and where it must stop. Claude Code writes most of the text and code. I work in Russian, so nine skills, three subagents and the hooks are in Russian. This page explains every piece in English. This is a cleaned-up copy: most project-specific parts are rewritten in general form, with no private project details, server addresses or credentials.

**Want to see it applied?** Look at [Agent Treasury](https://github.com/iskander-kudashev-13/agent-treasury), a public project built this way. Claude Code co-authored 69 of its 70 commits.

## How I work

1. **Rules live in the repo.** Each main project has a `CLAUDE.md` with its limits, order of work and checks.
2. **The agent that writes code is not the one that checks it.** Testers do not change product code. Reviewers have no edit tools.
3. **Access depends on risk.** Reading data is free. Writing to production needs my OK.
4. **"Done" needs proof:** a test run, a screenshot or a row count.

For anything bigger than one edit, [`orchestrate`](skills/orchestrate/SKILL.md) decides how much of this chain a task needs, and which agent and model do each part.

```
planner → architect (if there is a real choice) → code → tester → code-reviewer → commit → ship
```

## What is here

### Skills

**From a request to a release**

| Skill | What it does | Why I made it |
|---|---|---|
| [`task-tracker`](skills/task-tracker/SKILL.md) | Takes my tasks from the tracker: investigate, fix, test, one commit per task | The same steps for every ticket |
| [`bug`](skills/bug/SKILL.md) | Turns a complaint in plain language into a checked fix | Testers can report a bug without knowing the code |
| [`fullstack-feature`](skills/fullstack-feature/SKILL.md) | One feature across the backend and client repositories | The two sides drift apart when built separately |
| [`verify-ui`](skills/verify-ui/SKILL.md) | Opens the changed screen, runs a [probe script](skills/verify-ui/probe.js), reads the console, looks at a screenshot | The agent said "done" when the screen was still broken |
| [`ship`](skills/ship/SKILL.md) | Checks, commit, push, CI wait in the background, smoke test, one report | I kept asking "is it deployed yet?" |
| [`manual-deploy`](skills/manual-deploy/SKILL.md) | Builds and releases an image when CI is unavailable, with a rollback point | CI could not run in one of my projects |

**Running the agents**

These four are the newest. I built them after going through my own session logs, so they have far less use behind them than the rest.

| Skill | What it does | Why I made it |
|---|---|---|
| [`orchestrate`](skills/orchestrate/SKILL.md) | Rates each part of a task by difficulty and risk, then picks the agent, model, effort and skills | I wanted one step that rates the difficulty and hands out the work |
| [`skill-scope`](skills/skill-scope/SKILL.md) | Shows 15–30 fitting skills in full on a project. The rest stay available by name | With hundreds installed, the descriptions no longer fit and get cut |
| [`next-stage`](skills/next-stage/SKILL.md) | Writes the state to a handoff file and starts the next big task in a clean session | Long sessions get compacted again and again and lose details |
| [`worktree-cleanup`](skills/worktree-cleanup/SKILL.md) | Sorts old git worktrees and removes only merged, clean ones, after my OK | Parallel agents left more than 150 of them |

How `orchestrate` rates a part. The level is the worse of the two columns:

| Level | Difficulty | Risk | Who does it |
|---|---|---|---|
| 0 | One edit | Visible at once | The main session |
| 1 | Find, collect, compare | Changes nothing | `scout`, small model |
| 2 | Clear work with an example to follow | Caught by a test or a screenshot | `builder`, medium effort |
| 3 | Unclear cause, new contract, several modules | Money, access, migrations, production | `builder-hard`, strongest model, separate review |

**Production**

| Skill | What it does | Why I made it |
|---|---|---|
| [`db`](skills/db/SKILL.md) | Reports from production data, and careful writes | I need answers from data without risking it |
| [`prod-logs`](skills/prod-logs/SKILL.md) | Goes from grouped errors to one request, then to the code | Raw logs fill the context and explain little |

**Documents and media**

| Skill | What it does | Why I made it |
|---|---|---|
| [`client-spec`](skills/client-spec/SKILL.md) | Handover spec for the client team after a backend change | A change is not delivered until the client uses it |
| [`feature-readme`](skills/feature-readme/SKILL.md) | README of one feature, written from its code | Agents and people read it before they change the feature |
| [`sd-writer`](skills/sd-writer/SKILL.md) | System design documents in plain language with Mermaid diagrams | First drafts were wordy and full of code details |
| [`app-motion-graphics`](skills/app-motion-graphics/SKILL.md) | Push videos, banners and in-app animation made from HTML and CSS | The same visual style in every app, easy to translate and re-render |

How `db` handles a write:

1. Preview with the read-only server: same `WHERE`, row count, first rows.
2. Run one transaction. If the row count differs from the preview, roll back.
3. Never change balances with a direct `UPDATE`, unless I explicitly say so. Use the path that keeps an audit log.
4. Report what changed and how to undo it.

### Subagents

General versions of the roles I use. In each project I add its own rules, paths and commands.

| Agent | Role | Limit |
|---|---|---|
| [`planner`](agents/planner.md) | Reads the code and writes a plan | Writes no code |
| [`architect`](agents/architect.md) | Compares options and records the decision as an ADR | Writes only documentation |
| [`tester`](agents/tester.md) | Writes and runs tests | Reports bugs with a test, does not fix them |
| [`code-reviewer`](agents/code-reviewer.md) | Looks for blockers, above all where money moves | Changes nothing |
| [`security-auditor`](agents/security-auditor.md) | Checks the threat model before a deploy | Writes only a report |
| [`bugfixer`](agents/bugfixer.md) | Finds the root cause and makes the smallest fix | No refactoring around the bug |
| [`contract-scout`](agents/contract-scout.md) | Reads a client in another repository and returns only the API contract | Does not edit the client |
| [`ledger-auditor`](agents/ledger-auditor.md) | Proves that balances add up: double entry, idempotency, concurrency | Changes nothing |
| [`numbers-reviewer`](agents/numbers-reviewer.md) | Compares a declared number with an exact calculation and a simulation | Changes nothing |

Three more are the workers for `orchestrate`. They have a fixed model and effort:

| Agent | Role | Limit |
|---|---|---|
| [`scout`](agents/scout.md) | Finds code and collects facts | Read-only by instruction. Does not guess at causes |
| [`builder`](agents/builder.md) | Clear work that follows an existing example | Hands the task back if it touches money, access or migrations |
| [`builder-hard`](agents/builder-hard.md) | Risky or unclear work | Does not review itself, does not deploy |

### Hooks

A rule can get lost in a long session. A hook runs every time. These three run after an edit and give the agent a note without blocking it.

| Hook | What it does |
|---|---|
| [`typecheck-changed.sh`](hooks/typecheck-changed.sh) | Runs `tsc` on the package that was just edited |
| [`remind-ledger-audit.sh`](hooks/remind-ledger-audit.sh) | Asks for an accounting audit after a change to wallet code |
| [`remind-feature-readme.sh`](hooks/remind-feature-readme.sh) | Reminds the agent to update the feature's README |

A fourth one comes with `next-stage`: [`stage-hook.sh`](skills/next-stage/stage-hook.sh) runs after the context is compacted. From the second time on, it reminds the agent to finish the task and move the next one to a new session.

### Database access over MCP

[`db-mcp.sh`](mcp/db-mcp.sh) starts a Postgres or MongoDB MCP server in `read` or `write` mode. I register the two modes as separate servers. Read mode is read-only, with at most 1,000 rows per Postgres query. The script contains no hosts or passwords. It reads them from a local file outside the repo.

### Template

[`templates/CLAUDE.md`](templates/CLAUDE.md) is a short starting point for a new project, based on the rules I repeat most often.

## How I use it, by type of work

| Work | What runs |
|---|---|
| Several tasks or a whole plan | `orchestrate`, then `next-stage` when the stage is done |
| New feature | `planner`, then code, `tester`, `code-reviewer`, `ship` |
| Change that moves money or access | The same, plus `architect`, `security-auditor` or `ledger-auditor` when needed |
| Backend and frontend together | `fullstack-feature`: agree on the contract first, then build both sides |
| Bug report | `bug`, with `prod-logs` if the cause is only visible on the server |
| My tickets | `task-tracker`, one commit per task |
| Independent parts | Agents in separate git worktrees, merged afterwards |
| UI change | `verify-ui` before "done", and again after a deploy |
| Question about data | `db` in read mode |
| Handover to another team | `client-spec` |
| Push or event graphics | `app-motion-graphics` |

### In numbers

From my local Claude Code logs, 21 August to 28 December 2026, 98 sessions:

- **568 subagent launches**, 53 of them in separate git worktrees. Among them: `code-reviewer` 100, `tester` 56, `planner` 29, `architect` 29.
- **About 1,700 browser tool calls**.
- **Databases:** 708 calls to read servers, 47 to write servers.

## What I use from others

These are not my work, so I link to them and do not copy them.

- [dotnet/skills](https://github.com/dotnet/skills): .NET build, test and diagnostics plugins
- [dotnet-claude-kit](https://github.com/codewithmukesh/dotnet-claude-kit): .NET architecture and review
- [VoltAgent subagents](https://github.com/VoltAgent/awesome-claude-code-subagents): language, domain and QA specialists
- [Claude Code plugins](https://github.com/anthropics/claude-plugins-official): Go and Rust language servers
- [promo-video-skill](https://github.com/AKCodez/promo-video-skill): product videos
- MCP servers: Context7 for library docs, Playwright for the browser, Figma for designs

I also have many general-purpose skills installed from public collections. They are not listed one by one.

## Try it

```bash
git clone https://github.com/iskander-kudashev-13/agent-library.git
cd agent-library
mkdir -p ~/.claude/skills
cp -R skills/verify-ui ~/.claude/skills/
```

- **`ship`** needs the `gh` CLI and `jq`. Describe your project in `.claude/ship.md` using the [template](skills/ship/templates/ship.md).
- **`db`** also needs `mcp/db-mcp.sh` in `~/.claude/mcp/`. Start from [`mcp.example.json`](mcp/mcp.example.json) and [`myapp.env.example`](mcp/myapp.env.example).
- **Hooks** go into a project's `.claude/hooks/`, with [`settings.example.json`](hooks/settings.example.json) as the config. Change the paths they watch. `remind-ledger-audit.sh` calls the `ledger-auditor` agent.
- **`orchestrate`** needs `scout`, `builder` and `builder-hard` in `~/.claude/agents/`.
- **`skill-scope`** and **`worktree-cleanup`** need Python 3.9 or newer. `worktree-cleanup` also needs `lsof`, and `gh` for `--prs`.
- **`stage-hook.sh`** needs `jq`. Add it to the project settings as a `SessionStart` hook with the matcher `compact`.
- **`prod-logs`** and **`task-tracker`** need your own MCP server or API access. This repo has none.
- **Subagents** go into `.claude/agents/`. Add your project's rules, paths and commands.

Read a skill before you install it: it tells an agent what to do on your machine.

## License

[MIT](LICENSE)
