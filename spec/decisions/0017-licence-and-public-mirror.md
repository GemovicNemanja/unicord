# 0017 — License under FSL-1.1-ALv2 and publish through an exported mirror

**Status:** Superseded
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** 0023 in part (the licence), then 0030

## Context

Unicord's file format is meant to outlive the app, so its specification and the code that reads it should be readable by anyone. At the same time, the repository where work happens holds things that are not for the public: the plan with its tickets and owner decisions, planning research, agent rules, spike evidence captured on the owner's Mac, and private process scripts.

The owner's openness decision of 2026-12-16 chose source-available under the Functional Source License, with a public mirror exported from the private repository by script. The owner's process decision of the same day made the development repository private. On 2026-12-17 the owner settled when the mirror goes public, and decided that update releases live on the mirror's GitHub releases (record 0018).

The alternatives were an open-source licence, which allows a competing commercial copy; a closed source tree, which hides the format's reference implementation; or a public repository where work happens, which would publish every plan, ticket and agent rule.

## Decision

- **Licence.** Unicord is source-available under the Functional Source License, FSL-1.1-ALv2, in `LICENSE.md` at the repository root. Each version becomes Apache 2.0 two years after its release. Unicord is described as "source-available", never "open source".
- **Work happens in the private repository.** The public mirror is never worked in.
- **The export.** `scripts/public/export.sh` writes the public tree: this repository's tree minus the paths `scripts/public/manifest` keeps private, with every marked private block removed, `ARCHITECTURE.md` derived from `PLAN.md` and `ENGINEERING.md` from `AGENTS.md`, and `public/` laid on top with the mirror's own README, contributing guide and CI. `make public-check` runs the export on every `make check`.
- **What is public:** the product source, the specifications (the file format included), the decision records and the templates. **What stays private:** `PLAN.md`, `planning/`, the agent rules and guide, `spikes/`, the hooks, the private CI and the private process scripts.
- **When.** The mirror is exported privately until v1 ships and goes public with the first release.
- **Releases** are tags and GitHub Releases on the public mirror (record 0018).
- **Keel is separate.** Keel is public from the start under Apache-2.0; Unicord depends on it, not the other way round (record 0020).

## Consequences

- **Buys:** anyone can read the format's specification and the code that implements it, and build tools that read Unicord's files; a competing commercial copy is not allowed during the two years; the private repository keeps its plan, tickets and evidence.
- **Costs:** every file must be written knowing it may be published, so decision records carry their evidence instead of relying on links into `spikes/`, which lead nowhere in the mirror; the export and its manifest are code to maintain; a private block marked wrong leaks or drops content, which `make public-check` checks only as far as its tests reach.
- **Forecloses:** an open-source licence for released versions before their two years pass; contributions made directly in the mirror.
- **Plan and spec changes:** none.
