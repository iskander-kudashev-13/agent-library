---
name: fullstack-feature
description: Builds a feature that spans the backend and one or more clients in separate repositories. Use for "show this in the admin panel", "add it to the front end", or any task that needs both new data and a screen.
---

# /fullstack-feature

List your repositories, stacks, locales and check commands in `CLAUDE.md`. If two repositories have similar names, say which one is live.

## Order of work
Data first, then the interface. The other way round, you redo the layout when the contract changes.

1. **Look at the real data** before writing code. Specs and READMEs get out of date, and a "filled" field can be empty everywhere.
2. **Agree on the contract**: endpoint, fields, types, empty and error states. Check the current usage with `contract-scout`.
3. **Backend**: read model, service, response type, handler, tests.
4. **Client**: types, API call, hook, component, translations in every locale.
5. **Check** both sides, then `verify-ui` on the real screen.
6. **Commit** in each repository. Check the current branch first.

After step 2 the two sides can be built in parallel by separate agents.

## Where this path breaks
- **An empty list becomes `null` in JSON** and the whole screen crashes. Return `[]`, and guard on the client too.
- **Tests pass but the build fails.** Run the production build, not only the tests.
- **A failure hides in long output.** Check the exit code.
- **Ids have different types in different stores.** The join returns nothing and reports no error.
- **A missing translation** shows a raw key to the user.
- **"No data" looks like "no problems".** If a check did not run, show that as its own state.
- **A number from another source** goes next to the main one, never silently in its place.

## Release
Release the backend first if the client needs new fields. Removing a field goes the other way round.
