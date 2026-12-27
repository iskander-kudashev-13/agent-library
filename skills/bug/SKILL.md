---
name: bug
description: Takes a bug described in plain language and returns a checked fix. Use when someone reports unexpected behaviour, an error or a broken feature, or says "bug", "it doesn't work", "it broke".
---

# /bug: from a complaint to a checked fix

Made for testers and product people. They describe what they see, and the `bugfixer` agent finds the cause.

```
/bug <what happens>
/bug saving the form returns a 500
/bug a double click counts the task twice
```

## Helpful details
What happens, what should happen, how to reproduce it, when it started, the error text. Ask only for what is missing and matters.

## Flow
1. Run the `bugfixer` agent with the description.
2. If the cause is visible only on the server, collect facts with `prod-logs` first.
3. Run `code-reviewer` if the fix touches money, access or data.
4. Show the result. Push only when asked (`ship`).

## Answer
```
Cause: <plain language>
Fixed: <what changed>
How to check: <steps>
Not checked: <if anything>
```
