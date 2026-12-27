---
name: prod-logs
description: Investigates a production service through logs and metrics. Use for "is the service healthy", "why a 500", "what is failing", "trace this request".
---

# /prod-logs

Read-only. Needs an MCP server for your logs and metrics. Its name and how to reach it belong in a local file, not in this repo.

## 1. Pick the right question first
Do not start from raw log lines: they fill the context and explain little.

| Question | Start with |
|---|---|
| Is everything OK? | Top errors and key metrics |
| What is failing a lot? | Errors grouped by endpoint |
| Why did this request fail? | Trace by correlation id |
| Why doesn't it work for this user? | That user's activity |
| Did the business drop? | Product metrics |

## 2. Go from the general to one case
Top errors, then the worst endpoint, then one correlation id, then the full story of that request.

## 3. Rules
- **Compare errors with product metrics.** A spike of 5xx matters if sign-ups or messages fell at the same time.
- **Empty is not healthy.** If a metric that always exists is empty, collection is broken. Say so and draw no conclusions from it.
- **Ignore scanners.** A 404 on another CMS's paths is a bot.
- **Mind the period.** Say what the retention is and what you could not see.
- **Do not invent a cause.** If the logs do not show it, say so and suggest what to log.
- **Logs contain personal data.** Do not copy it into tickets, commits or reports.

## 4. From the log to the code
Take the exception and the endpoint, find the handler, check the guess against the real schema, and only then propose a fix.

## Answer
Healthy, degraded or incident. What is failing, since when, how many users it affects, the cause or the best guess marked as a guess, and the next step.
