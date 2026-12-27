---
name: feature-readme
description: Writes or updates the README of one feature from its code. Use for "document this feature", "update the README", after creating a feature or after changing its behaviour.
---

# /feature-readme

The reader is a developer who did not write this feature and has to fix it safely in six months.

## Main rule: write from the code, not from the feature's name
Before the first line:
1. Read every file of the feature.
2. Find the ways in: routes, scheduled jobs, event consumers.
3. Find what it calls: clients, shared services, other features.
4. Take the data model from real structures and indexes.

Every statement must rest on a line of code. An invented detail is worse than a missing one, because people will look for it.
If the code does not answer a question, write that it does not.

## Sections
Use only those that have content, in this order:

1. **Why it exists**: the problem and the product decisions
2. **What it does**: the user's path, step by step. Say what the backend does and what the client does.
3. **Technical flow**: entry point, service, storage, external calls, with real names
4. **Entry points**: route or job, auth, where the user id comes from, schedule
5. **Data model**: fields, indexes (unique ones above all), state machine
6. **Concurrency and safety**: idempotency keys, transactions, locks. Required if money moves.
7. **Configuration**: variables, flags, defaults, what happens when a flag is off
8. **Pitfalls**: the most valuable section. Edge cases, assumptions about other systems, past bugs and why the code looks odd.
9. **Key files**

A simple feature needs 60 to 100 lines. Prefer facts and numbers to adjectives.

## Before you finish
Check that every file, function, field and flag you named exists.
