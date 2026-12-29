# 0010 — Work on main with topic branches, merge commits and release tags

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Unicord is built mostly by agents working in parallel, each on one ticket, and reviewed by one owner. The branch model decides how much ceremony each change carries and how much history survives.

One common model merges topic branches into a `dev` branch and promotes `dev` into `main`, which adds a promotion pull request on top of the topic merges. The alternatives were that model, or a single persistent `main` with short topic branches and releases cut as tags.

The owner's process decision of 2026-12-16 made the development repository private, with checks run locally before each commit, Linux CI on pull requests and macOS CI on release tags. A free private repository has no branch protection.

## Decision

- **`main` is the only persistent branch.** Every change reaches it through a topic branch and a pull request. Topic branches are named `<type>/<short-title>`, lowercase and hyphenated, and created from a freshly fetched `origin/main`; each agent works in its own git worktree.
- **Commits** follow `<type>(<optional-scope>): <imperative summary>`, under 70 characters, with the types of `AGENTS.md` §9. Hooks are never skipped, and pushed history is never rewritten: no force push, rebase or amend of anything pushed. A branch picks up newer work by merging `origin/main`.
- **Merging** uses a merge commit, never a squash or a rebase merge, through `scripts/merge-pr.sh`, which merges only when every check passed and the branch is clean, then deletes the branch. Nothing is pushed to a branch once its merge has started.
- **Releases** are annotated `v<version>` tags on `main`.
- **Guards.** The pre-commit hook refuses a commit on `main`, except the repository's first commit, and runs `make check`; the commit-message hook checks the subject. With no branch protection, every check is treated as required by rule, and the merge script enforces it.
- **Identity.** Commits use the owner's name and personal address, set per repository (the owner's commit-identity decision of 2026-12-17).

## Consequences

- **Buys:** no promotion pull requests and no second branch to keep in step; every commit an agent made stays in history, with the merge commit marking the pull request; a tag names exactly what shipped.
- **Costs:** `main` must be releasable at every merge, because there is no integration branch to catch a bad change; enforcement rests on hooks, CI and the merge script rather than on the host, so a hook skipped by hand would go unnoticed until CI.
- **Forecloses:** a `dev` branch, squash merges, and release branches unless a later record adds them.
- **Plan and spec changes:** none. `AGENTS.md` §9 and §10 state the procedures.
