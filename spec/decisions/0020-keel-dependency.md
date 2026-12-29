# 0020 — Depend on Keel at an exact signed tag, one product per need

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Unicord and the owner's other Mac apps need many of the same generic pieces: a strict YAML reader, atomic writes and a folder lock, file watching, settings with comment-keeping write-back, an MCP server, JSON Schema validation, agent-host configuration, an updater, a fixture loader, an offscreen snapshot renderer and a design system. The owner's code-sharing decisions of 2026-12-17 created Keel, a public shared repository of Swift packages, contracts with conformance corpora, and tooling, and put every generic Swift utility there from the start, never incubated inside Unicord. Keel is public under Apache-2.0, supports macOS 15 where it can, and stays 0.x, with breaking changes bumping its minor version, while its API settles. Its releases are tags signed with the owner's SSH signing key.

Keel's own record on consumer pins weighed a version range, a branch or revision, a local path and an exact version, and chose the exact version.

## Decision

- **The dependency.** `Package.swift` depends on Keel's public repository as a SwiftPM git dependency, `exact:` one annotated, signed `v<version>` tag, with `Package.resolved` committed. A path dependency on a local checkout, a branch, a revision or a range is never committed; trying an unmerged Keel change uses an uncommitted edit.
- **One pin for everything.** Keel's products, the conformance corpora Unicord's tests run through `KeelFixtures`, and the tooling vendored into `scripts/keel/` with its `SHA256SUMS` all come from the same tag. Vendored files are never edited here, and `make conventions` refuses one whose hash differs.
- **Which module imports which product** is the Keel column of `PLAN.md` §2.2, its single home, enforced by `make conventions`. The rules behind it: the pure modules import only Keel's pure products, which also build on Linux; Keel's Darwin-only products (`KeelDesign`, `KeelMacEdge`, `KeelUpdater`) are imported only by `apps/macos`; every test target loads fixtures through `KeelFixtures`.
- **A missing utility is a Keel change first.** Generic code is never written inside Unicord; a Unicord ticket that needs it waits until the Keel change is merged, tagged and pinned.
- **A bump is a pull request of its own.** It names the Keel versions it crosses, applies each Breaking entry of Keel's `CHANGELOG.md` in between, and passes `make check`. Unicord's gates apply to what the bump changes: Distribution for `KeelUpdater`, the login item in `KeelMacEdge` and the vendored release and update scripts, and the gate of any contract whose meaning changes.
- **Contracts are linked, not copied.** Unicord's specs follow Keel's conventions and schemas (fixture manifests, the diagnostic object, settings-catalogue entries, the tool surface and error registries, crash points) and link to them. A Keel corpus case Unicord fails is a bug in Unicord, never an edit to the corpus.

## Consequences

- **Buys:** generic code is written, tested and reviewed once for both apps; every Keel change reaches Unicord as a reviewed diff; CI and the public mirror resolve Keel with no credential.
- **Costs:** a Unicord ticket that needs a new utility waits for a Keel pull request and tag; a Keel bug is fixed in Keel and reaches Unicord only through a bump; Keel's 0.x minors may break, and each bump carries the migration; Keel must never name Unicord, so what links the two plans lives only in Unicord's private plan.
- **Forecloses:** copying Keel code into Unicord, floating version ranges, and local path dependencies in committed manifests.
- **Plan and spec changes:** none. The pull request that adds the dependency to `Package.swift` also adds the import boundaries to `scripts/conventions.sh`.
