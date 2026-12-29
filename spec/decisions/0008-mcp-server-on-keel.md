# 0008 — Serve both MCP protocol eras from Keel's hand-rolled server

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

`unicord mcp` must speak MCP over stdio to the hosts agents use (record 0003). Two protocol eras are live: the handshake era, where a client sends `initialize` at revision 2025-06-18 or 2025-11-25, and the stateless era, where it sends `server/discover` at 2026-07-28 and every result says `resultType: "complete"`. Hosts move between them at their own pace, so the server answers both from one handler. The server must answer its first request within 50 ms (`PLAN.md` §12.3), and the CLI must make no network request.

The server lives in Keel as `KeelMCP`, because every generic utility does (record 0020); Unicord's `UnicordMCP` keeps only what is about Unicord. The open choice was whether `KeelMCP` is hand-rolled, porting an earlier app's server design and adding the stateless era, or wraps the official MCP Swift SDK, which reached 1.0.0 on 2026-12-16. The plan's default was hand-rolled, unless evidence showed the SDK serves both eras with less code and no startup cost.

The `mcp-dual-era` spike built both, with the same three tools, registry, annotations, argument validation, result envelope and text mirror from one shared file, so only the transport and the eras differed. It ran with Swift 6.4 and the macOS 27 SDK, targeting macOS 15.0, and with Swift 6.2 on Linux. Its evidence stays with the spike, outside this repository (record 0030); what follows is what it observed.

- **Both servers** passed all 7 golden transcripts (46 steps) on macOS and Linux, in both eras, and the SDK's own `Client` passed against both, in automatic mode (connecting through `server/discover`) and in handshake mode.
- **Startup**, spawn to first answer, 200 runs, release builds, quiet macOS: hand-rolled 2.7 ms median and 3.2 ms p95 for `initialize`, 6.2 MiB peak memory; SDK 6.2 ms and 7.2 ms, 12.2 MiB. On Linux: 5.1 ms against 11.4 ms median. Both stay inside the budget; the SDK roughly doubles time and memory.
- **Code.** The transport and eras are 306 lines hand-rolled against 77 on the SDK: about 230 lines saved. In return the SDK resolves 9 packages, compiles about 100,000 lines of library Swift plus C (libyaml, and BoringSSL on Linux), links networking code the stdio server never uses, and lengthens a clean release build from 6 s to 61 s on macOS and from 3 s to 91 s on Linux. Its stripped macOS binary is 9.1 MB against 154 KB. Its tools-version floor is Swift 6.2.3.
- **Behaviour.** The SDK runs handlers concurrently and answers out of order; when its input ends it drops requests still running (16 of 21 answered in one probe); after a broken pipe it keeps running unless wrapped. The hand-rolled server handles one message at a time, answers every request it read before exiting, and exits at once on a broken pipe.
- **Not verified by the spike:** the three agent hosts (the owner's step, on disposable configurations), a macOS 15 machine, and the SDK's own test suite.

## Decision

- **Go with the default.** `KeelMCP` is hand-rolled, porting that design and adding the stateless era. It has no third-party dependency.
- **One handler, two eras.** It answers `initialize` at 2025-06-18 and 2025-11-25, with the orientation text as `instructions`, and `server/discover` at 2026-07-28, with `resultType: "complete"` on every result, `ttlMs` and `cacheScope` on `tools/list` and `server/discover`, and `-32022` for an unsupported version. It serves `initialize`, `notifications/initialized`, `ping`, `server/discover`, `tools/list` and `tools/call`; anything else is `-32601` (`PLAN.md` §8.1).
- **What `KeelMCP` holds:** the stdio loop (newline-delimited JSON-RPC 2.0, logs on stderr), both eras, faults and negotiation, `tools/list` from a registry with annotations and cursors, argument validation through `KeelJSONSchema`, the `structuredContent` mirror as one text block, and guidance assembly.
- **What `UnicordMCP` keeps:** the binding of tools to `UnicordService` operations, the per-call log, the pass that makes text from files inert, and `index_rebuilding` during a cold rebuild.
- **The SDK is a test client only.** Its `Client` drives conformance runs from a separate package, as the spike's harness did, so it never enters Unicord's or Keel's package graph.
- **Spike code is thrown away.** Its transcripts and transport checks seed Keel's JSON-RPC conformance corpus, written there. Two flaws in its stdio loop are not ported: a newline search over the whole buffered line after every read, quadratic in the line's length, and a line limit checked once per read.

## Consequences

- **Buys:** a server about twice as fast to its first answer as the SDK's, with no native code, networking code or third-party release pace in the CLI; answers in arrival order, one message at a time; behaviour both eras share, proven against an independent client.
- **Costs:** about 300 lines of transport and era code to own and keep current as the protocol moves; each new protocol revision is Keel's work before Unicord can serve it.
- **Unverified:** host behaviour. The golden transcripts of each host are recorded by the owner once the CLI ships `unicord mcp`, and kept as `spec/mcp` fixtures.
- **Forecloses:** wrapping the SDK, unless a later record supersedes this one with new evidence.
- **Plan and spec changes:** none. `PLAN.md` §8.1 already names this outcome as its default. The tool list and its annotations are a separate record, written with `spec/mcp`.
