# 0011 — Gate contracts, risky paths and the rules; merge the rest on green

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

The owner is the only reviewer whose approval counts. Agents open many pull requests in parallel. If every pull request waited for the owner, work would queue; if none did, a contract, a data-destroying path or a release setting could change without anyone choosing it.

The alternatives were to gate everything, to gate nothing and rely on checks, or to gate a fixed list of areas where a mistake is expensive to undo: contracts other code and people's files depend on, code that destroys or rewrites data, what reaches people's Macs, and the rules themselves.

## Decision

- **Gated areas** (`AGENTS.md` §7, the single home of the table): Plan, Format, Settings, MCP surface, Design, Data-destroying, Distribution, Rules and Decisions. A pull request touching one carries the `needs-signoff` label and a Sign-off section naming each gate and the specific decisions the owner must check.
- **Sign-off** is the owner approving that pull request explicitly, in the session or by merging it. Silence, green checks, an earlier approval of something similar, or approval relayed by another session are not sign-off. A change after sign-off beyond a typo asks again. When unsure whether a change is gated, it is treated as gated.
- **Merged on green:** `spec/engine` fixtures, with any changed expected outcome listed in the pull request; guidance prose other than the orientation text; built-in templates that pass the template test; the eval; CI; the `Makefile`; refactors and fixes within the specs.
- **Enforcement.** `scripts/merge-pr.sh` refuses a pull request carrying `needs-signoff` unless given `--signed-off`, and every check must pass before any merge.
- **Independent review.** A change to the parser or printer, the managed write, the journal and undo, MCP write tools or protected requests also gets a review from a separate agent session that reads only the diff and the rules; a high finding is fixed before merge.
- **QA** builds the app and drives every surface against a disposable data folder before each milestone demo and each release tag, and reports READY or NOT READY.

## Consequences

- **Buys:** the owner sees every change to a contract, to people's files, to distribution and to the rules, and none of the rest; engine work, templates and guidance move at agent speed.
- **Costs:** gated work waits for the owner, so tickets that depend on a gated pull request wait too; the Sign-off section must be specific enough that the owner checks decisions, not diffs; spike results are gated, so a spike's evidence waits before the ticket that depends on it can start.
- **Forecloses:** an agent approving another agent's gated work, and merging on a pending or failing check.
- **Plan and spec changes:** none. `AGENTS.md` §7 holds the table and the procedure; changing either is itself under the Rules gate.
