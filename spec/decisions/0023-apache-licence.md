# 0023 — License under Apache-2.0 from the start

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** 0017 in part (the licence)
**Superseded by:** —

## Context

Record 0017 licensed Unicord under the Functional Source License, FSL-1.1-ALv2: source-available, with each version becoming Apache 2.0 two years after its release, and a rule that Unicord is described as "source-available", never "open source". The rest of 0017, the private development repository and the public mirror exported by script, is unaffected here.

On 2026-12-17 the owner's openness decision replaced the licence: Unicord is licensed under plain Apache-2.0 from the start. Keel is Apache-2.0 too, so the two share one licence. Unicord has no releases yet, so no released version is relicensed.

The alternative was keeping FSL-1.1-ALv2. It would have kept a competing commercial copy disallowed for two years, at the cost of a licence that differs from Keel's, and of the rule against calling the product open source.

## Decision

- **Licence.** Unicord is licensed under the Apache License, Version 2.0. `LICENSE.md` at the repository root keeps its name and holds the licence's verbatim text.
- **Notice.** A root `NOTICE` holds exactly two lines: the product name, `Unicord`, and `Copyright 2026 Nemanja Gemovic`. Third-party notices stay in their own file, never in `NOTICE`.
- **The export** ships `LICENSE.md` and `NOTICE` in the public tree; `scripts/conventions-test.sh` checks that both arrive there.
- **Wording.** Unicord may be described as open source. The rule that it is "source-available", never "open source", is dropped.

## Consequences

- **Buys:** one licence across Unicord and Keel; anyone may use, change and redistribute the format's reference implementation under well-understood terms; nothing to track per release about when a version changes licence.
- **Costs:** a competing commercial copy is allowed from the first release; the patent grant and the attribution `NOTICE` must be kept accurate as contributors and third-party code arrive.
- **Forecloses:** returning to a source-available licence for any version already released under Apache-2.0.
- **Plan and spec changes:** `PLAN.md` §1.6 and §15.1, the public mirror's ticket, `AGENTS.md` §3 and `README.md` name the new licence in the same pull request.
