---
name: client-spec
description: Writes a handover spec for the client team after a backend change. Use for "write it up for mobile", "what does the client need to do", or after any change to a field, endpoint, enum, event or push.
---

# /client-spec

A backend change is not delivered until the client uses it. The client developer must be able to do the work from this document alone, without reading backend code or asking questions.

File: `docs/client-specs/<feature>_<YYYY-MM-DD>.md`. One change, one file. A later change gets a new file.

## Required sections
1. **Header.** What changed and what the user will see, in one line. Then:
   - Backend: ready and deployed / ready and waiting
   - Breaks existing clients: no / yes
   - Works without client changes: yes / partly / no
2. **What changed.** A short before and after table.
3. **Contract.** For every endpoint: method, path, auth, full JSON request and response with realistic values, each new field with type and meaning, response codes and what the client does on each, validation rules.
4. **Backward compatibility.** Say it directly. Silence here means nobody can plan the release.
5. **What to do on the client.** Numbered steps, each with `file:line` in the client repository.
6. **How to check.** "Do this, see that", including one negative case: what must stop happening.
7. **Backend links.** `file:line`.

## Rules
- Write in the client's language. Leave out backend internals unless they change what the UI does.
- Explain why when it affects the work.
- If the client has to guess or rebuild a value from another field, the contract has a hole. Fix the backend instead of describing a workaround.
- List enum values in full.
- Use made-up ids and names in the examples, never real users' data.

Last check: can someone build this without asking a single question?
