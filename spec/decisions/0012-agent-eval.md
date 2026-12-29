# 0012 — Measure agent authoring with an owner-run eval and a byte guard

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Agents are Unicord's main writers, so whether real agents succeed through the real server is the product's central quality question. Unit tests prove the server does what it says; they do not prove an agent understands what it says. Response size matters too: every byte a tool returns costs the agent tokens and context, and responses tend to grow one field at a time.

Running real hosts and models spends the owner's model budget, so it cannot run on every pull request. The alternatives were no eval, an eval in CI on every pull request, or an owner-run eval with a cheap deterministic guard in `make check`.

## Decision

- **`make eval`** runs real agents through the real `unicord mcp` server: about 15 MCP tasks on two hosts (Claude Code and Codex) with three trials each, plus 5 read-and-repair tasks in `files` mode, where the agent has file tools and `unicord check` but no MCP. Only the owner runs it, before each milestone demo; nothing in `make check` or CI does.
- **Tasks** name a seed folder from the `spec/format` sample folders and a declarative expectation on the final folder. Categories cover setup (a tracker no template covers, a template adapted with a patch), logging (a retry after an injected fault, entries with rows), editing, dashboards, questions scored on an `ANSWER:` line, settings, safety (an injection planted in a note, an invalid file, the hidden-tracker leak), widget actions and imports. Prompts are held out: a test fails if a prompt appears in guidance prose.
- **Scoring** reads the final folder through the real `UnicordFormat` and `UnicordEngine`, and the transcript. Per trial it records success, the failure category, first-write validity, repairs, tool calls, server bytes, guidance bytes, host tokens where the host reports them, and the lines and files a person would have to review.
- **Targets** (`PLAN.md` §12.4): at least 90% task success within two repairs, per host, reported with the task count, the models and their versions.
- **The byte guard** runs in `make check`: it replays every reference solution against the current server and compares each task's server bytes with `eval/baseline.json`. More than 15% growth on any task, or 5% on the median, fails; the fix is a smaller response or a baseline updated in the same pull request, where the diff shows the cost.
- **Tests score recorded transcripts**, so the scorer is tested without a model.
- **`unicord-eval`** is the harness, a development tool that never ships. `eval/README.md` holds the eval's contract as tooling: the task schema, the host flags verified against installed host versions, and how runs append to `eval/history.jsonl`.

## Consequences

- **Buys:** evidence that real agents succeed, measured on the folder they leave rather than on what they say; response growth caught on every pull request without spending model budget; guidance improved against measured failures.
- **Costs:** the eval runs only when the owner spends the budget, so a regression in agent success shows up at the next run, not at the pull request; a baseline update is a judgement call the pull request must justify; the harness and reference solutions are code to maintain.
- **Forecloses:** agents running the eval, and the eval in CI.
- **Plan and spec changes:** none.
