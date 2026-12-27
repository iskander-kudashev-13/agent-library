---
name: manual-deploy
description: Builds and releases a Docker image by hand when CI is unavailable. Use for "build the image", "deploy without CI", "CI is down".
---

# /manual-deploy

A fallback for when CI cannot run. If CI works, use `ship`. The registry, image name, services and folders belong in the project's own notes.

## Who does what
- **Dev:** the agent builds, checks and pushes the image.
- **Production:** the agent builds and checks. A person pushes the image and runs the deploy, unless they ask for it in the current message.

## Steps
1. **State.** `git status --short` and `git log --oneline -1`. Docker builds from the working folder, so uncommitted changes go into the image. Say so. For production, build only from the release branch.
2. **Build** for the server's platform, not the laptop's:
   ```bash
   docker build --platform linux/amd64 -t <registry>/<image>:<sha8> .
   ```
3. **Check that your change is inside.** Look for a string that did not exist before. Zero matches means the wrong sources: stop.
4. **Write down the rollback point**: the digest that runs now. Do this before pulling the new image.
5. **Push** and note the digest.
6. **Update** only the services that use this image. Leave the rest alone.
7. **Compare digests** on the server and from the push. Then check health and the first log lines.

## Rollback
Point the tag back to the previous version and restart the same services. Know this command before you deploy.

## Common mistakes
- Built but not pushed: the server pulls the old image and "the change did not arrive".
- No `--platform`: the container fails with `exec format error`.
- Only a moving tag such as `latest`: there is nothing to roll back to.
- A registry token written to a file in the repo.
