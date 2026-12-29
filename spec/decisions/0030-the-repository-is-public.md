# 0030 — Work in one public repository

**Status:** Accepted
**Date:** 2026-12-29
**Supersedes:** 0017
**Superseded by:** —

## Context

Record 0017 kept the work in a private development repository and published a filtered mirror of it
by script: the plan, the agent rules, the hooks, CI, the planning research and the spike evidence
stayed private, and the mirror was to go public with the first release. Record 0023 had already
replaced 0017's licence with Apache-2.0, which stays in force.

GitHub Actions on a private repository draw on a monthly allowance of minutes; on a public
repository they cost nothing. A mirror keeps the work, and so its CI, in the private repository, so
only a public working repository gets free CI. A mirror also costs an export, a manifest, private
blocks in shared documents and a check that every citation of a derived document resolves.

Making the old private repository public was the other way. It would have published every earlier
commit, pull request, review comment and CI log, and rewriting that history cannot hide them all,
because GitHub keeps old commits reachable through pull request refs.

## Decision

- **One public repository,** `GemovicNemanja/unicord`, is where all work happens: the plan, the
  rules for contributors and agents, the specifications, the code, the templates, the hooks and CI.
  The private development repository is archived and stays private.
- **History starts fresh:** the public repository begins with one root commit of the development
  repository's tree.
- **What stays private:** the planning research and the spike prototypes with their raw evidence.
  The plan and the decision records carry what a reader needs from them; a citation of an owner
  decision stays a number, and the spike evidence that decided a record is summarised in it.
- **Merged records edited once, for publication.** This record's adoption is the one time merged
  records change: what would lead nowhere, or say more than a public record needs, is taken out, and
  no decision changes.
- **Every commit's address is public,** so every author and committer uses a GitHub no-reply
  address. The pre-commit hook and the pull request check refuse any other.
- **The private check** (`scripts/check-private.sh`, `make private-check`, in `make check` and CI)
  refuses, in the files and in every commit not yet on `main`, addresses outside the reserved example
  domains and GitHub's no-reply ones, home folder paths, SSH host aliases, private keys, files over
  5 MB, broken links and citations of sections that don't exist; CI also runs gitleaks over every
  commit, and the pre-push hook reads every commit and ref name a push would publish. Words that must
  never appear sit in a local list git never tracks, because a tracked list would publish the words
  it hides; only a local run checks them.
- **Hooks are copies.** `make setup` copies `.githooks/` into the clone's git folder
  (`scripts/hooks.sh`) instead of pointing git at the tracked folder, so checking out a branch never
  changes what runs. Code from outside is read on GitHub or as a diff, and never checked out, built or
  run on a Mac that holds signing keys or signed-in tools.
- **Outside contributions** are issues and discussions; pull requests from outside are not
  accepted (`CONTRIBUTING.md`). Security reports go through GitHub's private vulnerability
  reporting (`SECURITY.md`).
- **Releases** are tags and GitHub Releases on this repository (record 0018).

## Consequences

- **Buys:** free CI on every pull request; one place for the code and the rules that govern it; no
  export, manifest or private blocks to maintain.
- **Costs:** everything written here is public the moment it is pushed, a branch name, a CI log and
  a pull request comment included, so every contributor reads their own diff before each push; the
  private words can only be checked locally; the build number, the commit count, restarts with the
  fresh history.
- **Forecloses:** private passages in shared documents; work that cannot be public happens outside
  this repository.
- **Plan and spec changes:** `PLAN.md` throughout, chiefly §0, §1.4, §1.6, §2.8 to §2.10, §12.6, §13
  and §15.1 (owner decision 107), and `AGENTS.md`: its opening, its non-negotiables, §3, §7, §9 to
  §12 and its length cap.
