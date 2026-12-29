# 0025 — Adopt Keel's file-over-app rule and keep a checked state register

**Status:** Accepted
**Date:** 2026-12-18
**Supersedes:** —
**Superseded by:** —

## Context

Record 0002 made the data folder the only truth and put everything else on this Mac, as derived state. The owner then made "file over app" permanent (the owner's decision of 2026-12-17): the data folder alone is complete, portable and readable without Unicord; anything outside it is rebuildable from it or safe to lose, with a decision record saying which; hand edits stay first-class; no derived value is stored as truth; no account, server or format only Unicord reads; and weakening any of it is a Rules-gated change.

Two gaps remained. The principle was prose in `AGENTS.md` §4 and record 0002, which classed four of the local folder's nine paths and the widget snapshots, and said nothing of what macOS keeps for the app, the files of other programs Connect edits, or the updater. Nothing checked that a new piece of state got a class or a record. And the owner wanted every app on Keel to enforce the rule the same way, so its words and its check could not be Unicord's alone.

Keel v0.1.1 ships the shared rule (`repo/rules/file-over-app.md` in its vendored tooling), the register's schema (Keel's `spec/state-register/`) and two verbs of its conventions runner: `rule-text`, which refuses an `AGENTS.md` whose copy of the rule differs by a byte, and `state-register`, which checks a register against its schema, the decisions index, the repository's files and the call sites in the code. The register is optional in the shared rule (the owner's amendment of 2026-12-17); Unicord keeps one.

The alternatives were:

- **Keep the prose and review by hand.** Nothing would stop a new preference, cache or container file from arriving without a class, and the prose would drift from the shared rule.
- **Adopt the rule text without a register.** It is what the shared rule allows; but Unicord's principle is that nothing outside the folder is authoritative, which only a complete list of what is outside it can show.
- **Adopt the rule, a register and the check**, with every piece classed by a decision record.

## Decision

- **The rule.** `AGENTS.md` §4 carries the block of Keel's `file-over-app.md` byte for byte, between its marker lines, in place of the principles it restates (files are the truth, invalid stays visible, and the clauses on hand edits and derived values). `scripts/conventions.rules` holds `rule-text AGENTS.md file-over-app`, so a difference fails `make conventions`. A Keel release that changes the text fails the check until the pull request that vendors it copies the new block, under the Rules gate.
- **The classes.** Unicord allows only `rebuildable` and `disposable`. No piece of state outside the data folder is `authoritative`: Unicord executes nothing from the folder, holds no secret, and keeps no record the files cannot reconstruct or do without (`PLAN.md` §7.1). Allowing another class is a change to the shared rule and to this record.
- **The register** is `spec/store/state-register.json`, in Keel's schema: every piece of state Unicord keeps outside the data folder, every file of another program it changes, and everything it registers with the system or the system keeps for it, each naming the record that classed it. Record 0026 classes the pieces. The register starts with every piece the plan and the specs already define, most before their code exists; after that, a piece is added, moved or reclassified only in the pull request that adds or changes the code for it, with its entry and its record, under the Data-destroying and Rules gates.
- **What the register leaves out.** Paths inside the data folder are the person's files, carried with the folder, whatever Unicord does there: the trash under `.unicord/trash/`, trackers kept under `local.nosync/`, and a writer's temporary file beside its target. The format's layout describes them (record 0004). The widget snapshots that a process with `UNICORD_LOCAL` set writes under that folder's `snapshots/` are the widget snapshots entry, moved there for development (`spec/store/local.md`), and the invariant test counts them as that entry.
- **The check.** `scripts/conventions.rules` holds `state-register spec/store/state-register.json spec/decisions/ scripts/state-apis.txt` over the Swift sources of the modules and the app, tests and the eval left out. `scripts/state-apis.txt` lists the Swift calls that create persistent state (defaults, scene and window storage, the Caches folder, a shared or ubiquity container, the keychain, SQLite, the login item directly or through Keel's `KeelMacEdge`, the notification prompt, scheduled notifications, the URL cache and cookie stores and the shared session that uses them, the command-line link, the agent hosts' configuration files). The local folder's root is resolved in one place and is no entry of its own, so its call is not listed; what is written under it is the inventory's to find. Each such call carries a `// state: <entry>` tag on its line or alone on the line above, naming an entry whose `writers` match its file.
- **The invariant test.** The check sees only calls in Unicord's code; a framework can keep state with no call there. The test of invariant I1 (`PLAN.md` §12.2) reads the register and follows Keel's invariant test (`scripts/keel/README.md`): it inventories what a run against a disposable data folder and a disposable local folder left outside the data folder and fails on anything the register does not list; it deletes each entry's state and checks the rebuild or the loss its class allows; it copies the data folder alone to fresh local state; and once an uninstall exists, it checks that the data folder is byte for byte unchanged by it. A new entry fails the test until it has a case.

## Consequences

- **Buys:** one rule in both products, word for word, and a check that refuses its drift; a new piece of state cannot arrive unnamed in Unicord's code; the owner reviews a short list instead of reconstructing it from prose; an uninstall and a lost Mac are specified before they are built.
- **Costs:** `AGENTS.md` gives about forty of its lines to the block, so the rest of the file was tightened to stay within its cap; every state-creating call needs a tag; the register must be kept true in every pull request that touches state, including ones that only move it; a Keel release that changes the rule's text needs this repository's Rules sign-off.
- **Limits:** the check is static, and the pattern list can miss an API; the invariant test is what catches state created by a framework or through a call no pattern names. The register states, for each piece, whether altering it is detected; where it is not, `PLAN.md` §7.1 accepts it.
- **Forecloses:** authoritative state outside the data folder, and state outside it with no register entry.
- **Plan and spec changes:** `PLAN.md` §2.3 names the register as the one list and I1 its test; `spec/store/README.md` links it; `spec/store/local.md` points at it and lists the updater's folder record 0026 places there.
