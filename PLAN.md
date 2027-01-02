# Unicord — plan

> **Status:** the working plan for v1, in force. What it describes is built ticket by ticket (§13): a ticket merged into `main` is built, every other one is planned. Every change to this plan is Plan-gated (`AGENTS.md` §7).
>
> This is the single source of truth for building Unicord: product behaviour, contracts, architecture and the delivery sequence for v1. Owner decisions OD-1 to OD-67 are binding; OD-52 amends OD-40 (glass on the menu bar menu only); OD-40 supersedes OD-29 and OD-38, and OD-51 replaces Sparkle (OD-6, OD-30). OD-37's provisional defaults are decided (OD-41 to OD-44; §13.7). OD-53 to OD-66 put Unicord on Keel, the owner's shared repository, as its first consumer (§2.9), and OD-64 replaces `claude mcp add-json` in Connect (§8.7). OD-67 set the commit identity; OD-107 made this repository public and replaced it.

**Contents**

0. How to use this plan
1. Product: what Unicord is, the loop, the universal rule, scope, platform, openness
2. Architecture and platform: processes, modules, paths, the managed write, the index, identifiers, Keel
3. Data folder and file format: layout, shared conventions, definitions, logs and the entry grammar, provenance, dashboards, versioning
4. The universal schema: field kinds, nested rows, computed fields and expressions, units, actions, judgement keys and rules, schema changes and limits, the standard define pack
5. Library collections and templates: collections and items, partitions, the registry, built-in and custom templates
6. Engine: time, periods, aggregation and coverage, goals, schedules, streaks, the consistency score, formulas, narration
7. Trust: provenance, access levels, sensitive data, pending entries, protected changes, undo
8. Agents: MCP server and CLI: protocol, the 26 tools, errors, guidance, Connect
9. Interfaces: design language, the menu, quick-log, the window and its editors, the gallery, widgets, controls, reminders, Setup
10. Settings: the settings file, the catalogue, the 50 v1 keys
11. Storage, history and sync: the journal, hand edits, trash, backups, cloud folders, readiness for sync, imports
12. Quality and testing: test layers, invariants, performance, the agent eval, CI, size budgets
13. Delivery plan: working rules, M0-M3 tickets, spikes, the Group A decisions, after v1, the template expansion
14. Later
15. Decisions: decided, settled by spikes, formerly provisional, open, and what the stress test changed
16. Requirement trace

## 0. How to use this plan

- **Authority.** This plan wins over tickets, code comments and agent assumptions. Change it with a pull request that gives the reason and the tests affected. Plan changes need the owner's sign-off (`AGENTS.md` §7, the Plan gate).
- **Precedence**, one line each:
  - `PLAN.md`: what and why: scope, architecture, budgets, milestones and tickets, the requirement trace.
  - `spec/<area>/`: versioned contracts and their fixtures. Code implements them.
  - `spec/decisions/`: decision records, spike results included. Immutable once merged.
  - `AGENTS.md`: how work is done.
  - `docs/agent-guide.md`: the step-by-step playbook.
- **Process.** `AGENTS.md` and `docs/agent-guide.md` define branching, commits, pull requests, gates, coding and testing standards. `CLAUDE.md` is a symlink to `AGENTS.md`.
- **Scope rule.** Build only what §1.4 puts in v1. Items in §14 are out; do not scaffold them.
- **Tickets.** Work happens in pull-request-sized tickets with explicit dependencies (§13). Every pull request includes its acceptance tests.
- **Contracts.** `spec/format` is written first and to publication quality. Every other area is written with its code. The MCP tool list is fixed up front in a decision record. If a contract is wrong, fix the contract first.
- **The universal rule.** Nothing domain-specific is built in (OD-18; §1.3). A ticket that needs a domain word in code or in a spec table is wrong.
- **Honest numbers.** Missing is not zero. Every number can explain itself. Never describe a value as correct because it parsed or validated.
- **Citations.** Owner decisions are cited as `(OD-18)`; §15.1 lists the ones this plan rests on, and the full log stays with the planning research, outside this repository (OD-107). Decision records as "decision record 0003", spikes as `S-3` (§13.6). Requirement IDs from the research brief appear only in ticket `Reqs` columns and §16.
- **Group A.** OD-37 left five questions on provisional defaults; OD-41 to OD-44 decided them (§13.7). "OD-37 A1" to "OD-37 A5" name those questions; they are not the requirement IDs A1-A5.
- **Source tags.** A tag such as "(TB row 49)" or "(US 10.2)" names the planning study a passage came from, kept outside this repository: TB the technical brief ("row n" is a row of its section 2), US the universal-schema study, UST the universality stress test, ENG the engine study, MCP the MCP study, UI the dashboards-and-UI study, REPO the repository-and-process study. Tags are never normative.
- **Planning documents.** The research and design history behind this plan, and the spike prototypes, stay private, outside this repository (OD-107). They are background. Where they differ from this plan, this plan wins.
- **Data safety.** Development, tests, snapshots and the eval never touch the person's real data folder (`AGENTS.md` non-negotiable 2).
- **Phase tags** mark what the universality stress test added (§15.5), following UST 6.5: **[v1 core]** is the core, built in v1; **[v1]** is the second layer, which UST 6.5 tagged "v1 if the band allows" and which is also built in v1 (OD-41); **[v1.x]** is named and reserved now (§3.10), so files never collide with it. Their sizes are §12.8's.

## 1. Product

### 1.1 What Unicord is

Unicord (uni[versal] + [re]cord) is a macOS 26+ menu bar app that tracks anything over any period (OD-5).

- **The data** is a folder of human-readable Markdown, `~/Unicord` by default. It is the only source of truth.
- **Agents** set up trackers, templates and dashboards and log entries through an MCP server that the bundled CLI serves (`unicord mcp`).
- **The person** reviews and logs in the menu bar menu, a quick-log panel, a window, interactive widgets and controls (OD-15, OD-26).
- **People can do by hand everything agents do:** create and edit trackers, templates and dashboards in the app, with the same power (OD-20, OD-21).

In one sentence: "Tell your agent; review in the menu bar. Your files stay yours."

Unicord is the sister app of Overcoil. It uses the same method (a spec-first format, catalogue-backed settings, errors as data, an agent eval, sign-off gates) at a much smaller size (§12.8). It is the first app built on Keel, the owner's shared repository of Swift packages, contracts and tooling for Mac apps (OD-53 to OD-56; §2.9).

### 1.2 The loop

1. **Set up.** An agent turns a brain dump into trackers, from a template or from nothing. The person can do the same with a template from the gallery or in the tracker editor (OD-19, OD-20).
2. **Log.** Agents, the menu, the quick-log panel, widgets, controls and Shortcuts all write entries (OD-15, OD-26).
3. **Review.** The menu shows a dashboard once one exists (OD-21). The window and widgets show charts with coverage and narration.
4. **Correct.** Any batch can be undone. Past entries and their rows can be edited in the app (OD-24). Protected changes ask the person first (OD-8; §7.6).
5. **Adapt.** Fields, goals and schedules can change at any time. Changes are dated, so the past keeps its meaning (OD-18; §4.9).

Every write says who made it (`by=`) and can be undone by batch (§7.2, §7.7). Numbers are honest: missing is not zero, coverage is shown, and a goal can be "uncertain" (§6.4).

### 1.3 Nothing domain-specific is built in

OD-18 in plain words: every tracker defines its own fields, nested rows, units and computed values in its own file. People and agents can change them at any time.

- **Unicord ships only generic building blocks:** the 18 field kinds, nested rows, computed fields and metrics over ordered collections, unit algebra, goals, schedules, streaks, rules, charts and actions (§4).
- **Domain knowledge lives only in templates.** Templates are plain files in the same schema (OD-19, OD-20; §5.4). The standard define pack ships generic formulas as data, never domain rules (§4.10).
- **Removed, and never coming back:** built-in shapes such as `strength@1`, domain field kinds, fixed library kinds, built-in catalogues, domain functions and per-domain unit settings. They are deleted, not deferred. What they did is a template.
- **The question test.** A planning question that names a domain is rewritten as a question about a generic primitive, or deleted.

How the rule is enforced in code and CI is §4.1's.

### 1.4 Scope

**In v1:**

- The data folder and the file format with the universal schema, collections and templates (§3, §4, §5).
- The engine: time, periods, aggregation, goals, schedules, streaks, the consistency score, formulas, narration (§6).
- Trust: provenance, access levels, sensitive data, pending entries, protected changes, undo (§7).
- The MCP server with its 26 tools, guidance, Connect, and the CLI (§8).
- The stress-test core [v1 core] (§15.5): the collection kernel with `scan`, rules (`notify`, `warn`, `refuse`, `stop`), the date kernel, `now()`, `format()`, trigonometry and the standard define pack (§4.5, §4.10, §6.11); from the retest, the stop-day filing rule, due windows with an overdue state, computed fields filled live and affine units inside compound units (§3.5, §4.6, §6.6, §9.5).
- The stress test's second layer [v1] (OD-41): date-predicate schedules with future-day evaluation, the panel query surface, engine-state reads and exclusive sessions (§6.6, §9.11); from the retest, `ahead` panels, metric paths in `trend`, `slot_time`, `bucket_open`, `open_while` on every schedule version and `while` at slot instants.
- The menu, the quick-log panel, the window with the dashboard editor, the tracker and template editor and the Templates gallery, widgets that log, Control Center and menu bar controls, App Intents, reminders, first-run Setup (§9).
- The settings file and its v1 keys (§10).
- The journal, undo, trash, "Keep on this Mac" and daily backups (§11).
- Connect for three hosts (§8.7), and a Developer ID release for Apple silicon that keeps itself up to date with Keel's updater (§2.8; OD-47, OD-51, OD-55).

**Group A, decided** (OD-41 to OD-44; §13.7):
- `scan` and alerts (OD-37 A1, kept by OD-44): built [v1 core] as the collection kernel and rules; event-anchored periods move to [v1.x] as segments (§3.10), and the template expansion brings segments between a predicate's moments back into v1 (OD-103).
- The size (OD-37 A2, OD-41): v1 builds both layers of the stress test, about 23k Swift source lines. §12.8 gives about 23.3k shipped (22.3k with the in-memory index) plus 0.8k of dev tools, of which Keel's packages carry about 2.9k, so Unicord's own shipped source is about 20.4k (19.4k in memory; OD-55); US 12.1's basis gives 22-23k with both layers, and UST 6.5's 21-22k nets the core against an A1 reserve that basis leaves out.
- The whole tracker and template editor, formula workbench and template editor included (OD-37 A3, OD-42).
- Correlations as a `query_series` option for agents; correlation charts come in v1.x (OD-37 A4, OD-44).
- Twenty-three built-in templates planned in five packs, Health, Vitals, Body, Mind and Habits (OD-100, replacing OD-37 A5's and OD-43's 30 worked examples in eight packs, widened by OD-101; §5.5), with the engine work they need (OD-103; §13.9).

**Reserved, not built.** Everything cut from v1 keeps its name in the format (OD-3). §3.10 holds the one list; v1 readers report those names as `field_reserved_newer` (info) and ignore them.

**After v1** (details in §13.8 and §14):
- M4, v1.1: built-in importers (OD-16).
- M5: the iPhone companion and sync (OD-36).
- M6: breadth: reserved primitives, more charts, larger widgets, more templates.

**Not planned:** online lookups (OD-17); first-party vendor APIs; a Claude Code plugin or skills in v1 (OD-10); household or partner sharing for now (OD-35); telemetry (OD-33); licence checks (OD-34).

**What Unicord is not:** a wearable sensor app, a social network, a catalogue of reference data, a medical device, or an in-app chatbot. The app runs no model inference. Agents use Unicord; they are not features inside it.

### 1.5 Platform

- macOS 26 and later only (OD-5). The app keeps the original solid design (OD-40); only the menu bar menu panel uses Liquid Glass (OD-52).
- The shared core is Swift packages; there is no Rust core (OD-4, OD-53). The pure modules build and test on Linux (§2.2). Keel's packages support macOS 15 and later (OD-59); Unicord itself stays macOS 26 only.
- English only in v1. Every string stays localizable.
- Apple silicon only (OD-47): every build is `arm64`, with no universal binary and no Intel support.
- Developer ID distribution. The app and the CLI are not sandboxed; the widget extension is sandboxed. A Mac App Store build stays possible later (OD-6; §2.8).
- iPhone later. v1 must not block either answer to the open iPhone questions E3 and E4: the data folder stays movable and the format stays sync-safe (OD-36; §11.6).

### 1.6 Openness and business

- **Licence.** Unicord is open source under the Apache License 2.0 from the start (OD-75, replacing OD-32's licence). `LICENSE.md` at the repository root holds the licence's verbatim text, and a root `NOTICE` holds only the product name and its copyright line. Third-party notices stay in their own file.
- **The repository is public** (OD-107). `GemovicNemanja/unicord` is the one repository where work happens: the plan, the rules, the specifications, the code, the templates and CI. It replaced a private development repository and the public mirror exported from it (OD-31, OD-32), and its history starts fresh. The planning research and the spike prototypes stay private. Issues and discussions are welcome; pull requests are not accepted (`CONTRIBUTING.md`).
- **Releases.** The repository's GitHub releases carry every update release (OD-49; §2.8).
- **Keel** is public from the start under Apache-2.0 with a NOTICE file (OD-58, OD-61), so this repository and its CI resolve it with no credential (§2.9).
- **Free.** Unicord is free and open source, with no licence check and no trial code (OD-34).
- **No telemetry.** Crash and diagnostic data stays on the Mac. A "Copy diagnostic report" button bundles it for the person to share (OD-33; §2.7).
- **No account.** Unicord needs no account and signs in to nothing.

## 2. Architecture and platform

### 2.1 Processes

Unicord has three executables and no other moving parts:

- **The app**, `Unicord.app/Contents/MacOS/Unicord`: the menu bar app, the quick-log panel, the window, reminders and the widget snapshot writer.
- **The CLI**, `Unicord.app/Contents/Helpers/unicord`: commands for shells and agents, and `unicord mcp`, the MCP server over stdio, started by each host.
- **The widget extension**, sandboxed: draws widget snapshots and hands button taps to the app.

There is no daemon, no socket and no XPC. Every extra process multiplies states and tests. The CLI writes files with the same code the app uses: the managed write (§2.4).

```text
   AGENTS (hosts: Claude Code, Codex, Claude Desktop; Cursor by snippet)         THE PERSON
   │ stdio JSON-RPC (MCP)                  │ shell or editor: read and repair only   │ menu, quick-log, window,
   ▼                                       │                                         ▼ widgets, controls, Shortcuts
 ┌───────────────────────────────────┐     │   ┌────────────────────────────────────────────────────────┐
 │ unicord mcp | log | check | undo  │     │   │ Unicord.app  (menu bar app, login item, updater)       │
 │ Contents/Helpers/unicord          │     │   │  MenuHost · quick-log panel · window · reminders       │
 │  UnicordMCP → UnicordService      │     │   │  UnicordUI → UnicordService → UnicordStore → Engine    │
 │            → UnicordStore         │     │   └──────┬───────────────────────────────┬─────────────────┘
 └──────────┬────────────────────────┘     │          │ managed write                 │ widget snapshots
            │ managed write                 ▼          ▼                               ▼
 ┌──────────────────────────────────────────────────────────────┐   ┌─────────────────────────────────┐
 │ ~/Unicord/  data folder: the only source of truth (§3.2)     │   │ App Group group.dev.unicord.app │
 └──────────────────────────────────────────────────────────────┘   │  snapshots/<id>.json            │
            ▲ notify_post("dev.unicord.app.changed") → app: FSEvents └───────────────┬─────────────────┘
            │                                     + sweeps (§2.5)                   ▼
 ┌──────────┴───────────────────────────────────────────────────┐   dev.unicord.app.widgets (sandboxed,
 │ ~/Library/Application Support/dev.unicord.app/ (local, §2.3) │   reads widget snapshots only)
 └──────────────────────────────────────────────────────────────┘
```

- **MCP is the supported write path for agents.** Direct file edits are for reading and repair. The watcher detects them, validates them and journals them as `by=hand` (§11.2). Validation, provenance, retry safety and undo come only through managed writes.
- For shell agents, `unicord log "<line>"` is the token-cheap path (§8.8).

### 2.2 Modules

| Module | Responsibility | Keel products it imports (§2.9) |
|---|---|---|
| `UnicordFormat` | Pure. Parsing, validation, diagnostics with spans, canonical printing and surgical edits of every data-folder file; the universal schema; the expression grammar and static checks; the unit registry. | `KeelYAML` (stage 3, under Unicord's profile) |
| `UnicordEngine` | Pure. Time and the logical day, periods, aggregation and coverage, goals, schedules, streaks, the consistency score, formula evaluation, records, narration. | None |
| `UnicordStore` | I/O: the folder lock, the managed write, the index and its reconcile, the dependency index, the journal, reading settings and writing them back, widget snapshots, backups and trash. | `KeelFiles` (lock, atomic write), `KeelWatch` (FSEvents, Darwin only), `KeelSettings` (reading values by type, line edits), `KeelYAML` (the settings reader) |
| `UnicordService` | The operation registry, errors, access checks, protected detection and requests, guidance content, the settings operations. | `KeelSettings` (catalogue model, combine rules), `KeelText` (diffs), `KeelMCP` (guidance assembly only) |
| `UnicordMCP` | The stdio MCP server over the service: the binding of tools to operations, the per-call log, the inert-text pass, `index_rebuilding`. | `KeelMCP`, `KeelJSONSchema`, `KeelText` |
| `unicord` | The CLI over the service. | `KeelAgentHosts` (`connect`); the stdio loop through `UnicordMCP` |
| `apps/macos` | The app, the `UnicordUI` package, the widget extension, and a controls extension if S-11 shows one is needed. | `KeelDesign`, `KeelDesignConfig`, `KeelCharts`, `KeelMacEdge`, `KeelAgentHosts`, `KeelUpdater`; `KeelSnapshots` in its tests |
| `unicord-eval` | The agent eval. A development tool, never shipped. | None |

- **Purity.** `UnicordFormat` and `UnicordEngine` take no clock, zone, locale, file system or network. Their inputs are injected. Linux CI builds and tests them, which enforces it. They import only Keel's pure products, which also build on Linux.
- **Keel** (OD-53, OD-55). Every generic utility comes from a Keel product and is never written inside Unicord; a module imports only the products in its row, and every test target uses `KeelFixtures`, the shared fixture loader. A utility Keel lacks is a Keel ticket first. `make conventions` enforces the column (M0.20).
- **Parity.** `UnicordService` is the parity point. The app, the CLI and MCP call the same operations, and MCP tool names derive from operation names (§8.2).
- **Layering.** UI code never enters Format, Engine or Service. AppKit, WidgetKit, App Intents, UserNotifications and `SMAppService` live in `apps/macos` only, directly or through Keel's Darwin products (`KeelDesign`, `KeelCharts`, `KeelMacEdge`, `KeelUpdater`), which only `apps/macos` imports.
- Size budgets per module live in `scripts/budgets.tsv` (§12.8).

### 2.3 Paths and the data folder

- **Data folder.** `~/Unicord` by default; any folder is allowed. The CLI resolves it in this order: `--data`, `UNICORD_DATA`, `data-folder.json`, `~/Unicord`. `status` returns the path. Guidance tells agents to ask for it, never to guess. The folder's tree is §3.2's.
- **Local paths.** Everything else lives on this Mac, never in the data folder and never synced:

| Path under `~/Library/Application Support/dev.unicord.app/` | Holds |
|---|---|
| `data-folder.json` | The pointer to the data folder, with a bookmark: a plain bookmark now, a security-scoped one once a sandboxed build exists (OD-6) |
| `device.json` | This Mac's device name, used in log file names (§3.2), and the ULID high-water mark (§3.5) |
| `locks/folder.lock` | The lock every managed write takes (§2.4) |
| `journal/<folder-key>/<yyyy-mm>.jsonl` | The journal (§11.1; OD-28) |
| `index/<folder-key>/index-v1.sqlite` | The index, only if S-3 picks SQLite (§2.5) |
| `confirmed.json` | The last-confirmed copy of protected values (§7.6) |
| `requests/` | Requests waiting for the person (§7.6) |
| `mcp/calls-*.jsonl` | The per-call MCP log (§8.1) |
| `Backups/` | Daily backups (§11.4) |

- The index lives in Application Support, not Caches. The system purging Caches would make the menu show "Indexing" at random times.
- **App Group.** `group.dev.unicord.app` holds widget snapshots (`snapshots/<id>.json`) only. Never Markdown, never the index (OD-30). On macOS every agent or editor that touches a group container gets a prompt, so nothing else goes there.
- **Files are the only truth.** The index, widget snapshots, the journal, `confirmed.json` and requests can be rebuilt or lost without losing data. Losing the journal loses undo history, never entries. **File over app is permanent** (OD-79): the data folder alone is complete, portable and readable without Unicord: no account, no server, no format only Unicord reads, hand edits first-class, no derived value stored as truth. State outside it is rebuildable or disposable, never authoritative; weakening this is Rules-gated. Keel ships the shared rule, `tooling/repo/rules/file-over-app.md`, and the `rule-text` and `state-register` checks (OD-82, OD-84) from v0.1.1; the bump adopted none of them, and their own pull request after it did (OD-94): the rule's block in AGENTS.md §4, both checks in `scripts/conventions.rules`, and Unicord's register, `spec/store/state-register.json`, the one list of every piece of state Unicord keeps outside the data folder, not only the table above, each classed by a decision record (records 0025 and 0026).

### 2.4 The managed write

Every write by the app, the CLI and MCP takes these steps:

1. `flock` `locks/folder.lock`.
2. sha256 the target file's current bytes.
3. Check the expected revision.
4. Parse and transform.
5. Serialize and validate; refuse anything with an error diagnostic.
6. Re-stat the file.
7. Write a temporary file, `fsync`, `rename`.
8. Journal (§11.1).
9. Reconcile the index and `notify_post("dev.unicord.app.changed")`.
10. Unlock.

- If the file changed between steps 2 and 6, the write fails with `write_overtaken`. The writer retries **once**, then returns the error.
- **Two kinds of revision.** A file revision is the file's sha256 (`expected_revision: "sha256:9f1c…"`). A definition revision is the integer `revision:` in a definition's frontmatter, which writers bump. They are never confused.
- **Why:** this prevents lost updates between the app, several CLI processes and text editors without a coordinator process. S-7 proves it under load (§13.6).
- **From Keel.** Steps 1 and 7 are `KeelFiles`' lock and atomic write (temporary file, `fsync`, rename, directory `fsync`, leftover sweep). `UnicordStore` keeps the lock order, the revision check, the journal intent line, recovery and the index steps (M1.13).
- **Cloud folders.** Apple's file coordination is used only when the data folder is in iCloud Drive or another cloud provider; elsewhere it is plain lock-and-rename (OD-27; §11.5).
- The detailed contract, with fixtures, is `spec/store`. It also fixes the failures below the MCP envelope, each with its error code in `spec/mcp/errors.json` (M0.13, M0.16): a crash between steps 7 and 8 (a journal intent line before the rename, completed after it, and the recovery at the next start, so the change is never journaled as `by=hand`); how long a writer waits for the lock (5 s) and the error when it gives up (`folder_busy`; OD-77); disk full, permission denied and other I/O failures, with `retryable`; a journal append that fails after the rename; a corrupt index, detected and rebuilt; and a data folder that is missing, moved or on an unplugged disk at launch or while the app runs, with what the app shows.

### 2.5 Change propagation, the watcher and the index

- **Notification.** Every Unicord writer posts `notify_post("dev.unicord.app.changed")`. The app also runs FSEvents (through `KeelWatch`) with a 300 ms debounce, a full sweep at launch and wake, and a stat-only sweep every 30 s. Notify is instant for Unicord's own writers; FSEvents and sweeps catch editors, git and sync tools.
- **Watcher scope.** The watcher reads its folder list from `spec/format/layout.json`, the one definition of the layout.
- **Index.** Either in memory in each long-lived process, or a shared SQLite file (a raw C API wrapper, WAL, reconcile before read). S-3 decides by measurement against the heavy 5-year sample folder (§3.12); its pass rule is in §13.6.
- **Duplicate IDs never crash a reconcile.** Entries are keyed `(id, path)` with an `effective_entries` view, because duplicate IDs are legal in some cases (change copies later, conflict copies).
- **Dependency index.** It tracks what every computed field, metric and `define` reads across files, so a change invalidates exactly its dependants. Its semantics are §6.9's.
- **Agents ask, never add up.** Agents query the index through `query_series` (§8.3). They never read years of files to compute a number.

### 2.6 When the app is not running

- The CLI wakes the app with `open -g -j -b dev.unicord.app`.
- When that fails, `status` returns `app_running: false`, and guidance tells the agent to tell the person.
- The login item uses `SMAppService` through `KeelMacEdge` and is on by default (`app.open_at_login`, §10.5). Development builds never register a login item: `KeelMacEdge` lets only an installed copy touch it.
- Reminders, widget snapshots and the watcher need the app. The CLI and MCP still write files while it is not running, and the app catches up with its sweep at launch.
- A widget or control tap launches the app process to run its intent (S-2, S-11).

### 2.7 Apple technologies and Keel products

| Need | Technology |
|---|---|
| Design system | `KeelDesign` over `KeelDesignConfig`: Keel's default design configuration, its SwiftUI components and the menu panel's glass rule (§9.1; OD-57, OD-62) |
| Menu | Public `NSStatusItem` plus a borderless `NSPanel`, behind a `MenuHost` seam; the panel's glass and solid fallback are `KeelDesign`'s menu panel (OD-52). A `MenuBarExtra` window is the fallback only if S-6 fails |
| Quick-log panel | A non-activating `NSPanel`; the global hotkey through `KeelMacEdge`, which wraps `RegisterEventHotKey` (`shortcuts.quick_log`) |
| Files and watching | `KeelFiles` (atomic write, `flock`) under the managed write; `KeelWatch` (FSEvents) under the watcher (§2.4, §2.5) |
| YAML and settings | `KeelYAML` (the strict subset, §3.3) and `KeelSettings` (catalogue model, combine rules, comment-keeping write-back, §10) |
| MCP server | `KeelMCP` over stdio in both protocol eras, with `KeelJSONSchema` for argument validation (§8.1; S-4) |
| Agent hosts | `KeelAgentHosts`: host detection and direct edits of each host's config file (§8.7; OD-64) |
| Snapshot images | `KeelSnapshots`, the offscreen renderer (§12.5) |
| Widgets | WidgetKit, small and medium families. Buttons run `LogActionIntent` in the app process (OD-15; S-2). An App Group outbox is the fallback only if S-2 shows that path fails |
| Controls | Control Center and menu bar controls through the same intent (OD-26; S-11) |
| App Intents | `LogActionIntent(tracker, action)` and `OpenQuickLogIntent(tracker)` (§9.13) |
| Reminders | `UNCalendarNotificationTrigger`, under the system's 64-pending cap (§9.14) |
| Crash and diagnostics | MetricKit, kept on this Mac. "Copy diagnostic report" bundles `unicord status`, recent problems and MetricKit payloads (OD-33) |
| Updates | `KeelUpdater` and Keel's update scripts, no Sparkle (OD-51, OD-55; §2.8): `git ls-remote` against this repository, then an HTTPS download of the release; the check sends nothing about the Mac (OD-33) |
| Login item | `SMAppService` through `KeelMacEdge` (§2.6) |

### 2.8 Identifiers, signing and distribution

**Permanent identifiers** (OD-30). They can never change after the first signed build without stranding the person's data:

| Identifier | Value |
|---|---|
| Bundle ID | `dev.unicord.app` |
| Widget extension | `dev.unicord.app.widgets` |
| App Group | `group.dev.unicord.app` |
| iCloud container | `iCloud.dev.unicord.app` (reserved for the iPhone phase) |

- They are registered in the developer account under these exact names, none taken (OD-80): App IDs for the app (with App Groups and iCloud) and the widget extension (with App Groups), the App Group attached to both, the iCloud container attached to the app. A decision record fixes them before the first signed build (§13.2).
- **Open:** an identifier for a separate controls extension, if S-11 shows one is needed.
- **Signing.** Developer ID, hardened runtime, notarized and stapled. The app and CLI are not sandboxed, so agents and editors reach the data folder without prompts; the widget extension is sandboxed.
- **The CLI is signed without the App Group.** It never touches widget snapshots. It lives in `Contents/Helpers/` because case-insensitive APFS collides `unicord` with `Unicord` in `Contents/MacOS/`. Connect installs a `~/.local/bin/unicord` symlink (§8.7).
- **Architecture.** Apple silicon only: every build is `arm64` (OD-47).
- **Releases** live on this repository's GitHub releases (OD-49): each is a `v<version>` tag here, signed with an SSH release key and naming its zip's SHA-256, and a GitHub Release holding the stapled `Unicord-<version>.zip` and its `.sha256` (M3.14).
- **Updates** use Keel's updater, `KeelUpdater`, and the scripts of Keel's `tooling/update` (OD-51, OD-55); there is no Sparkle and no update feed. Unicord supplies its product file, its release keys, the health-check hook the swap needs, the setting and what the app shows (M3.18). The app finds the newest `v<version>` tag on this repository with `git ls-remote`, verifies the tag's SSH signature against the release keys the app carries, downloads that tag's GitHub Release zip, checks it against the hash in the signed tag and against its `.sha256`, and installs only a build that the installed app's Developer ID requirement and Gatekeeper accept (M3.18). `app.check_for_updates` decides whether it installs, tells the person or never checks (§10.5). The swap replaces the whole bundle, so the CLI updates with the app; a running `unicord mcp` keeps the old binary until its host restarts it.
- **Release keys.** The app carries the allowed signers: the key the release step signs with and a backup kept offline, so losing one strands no installed copy. Rotating a key is a release, signed by a key still trusted, whose list names the new one. No private half of a key is ever in the repository.
- **A sandboxed build stays possible.** Keep the security-scoped bookmark groundwork, and avoid choices that would block a sandboxed Mac App Store build (OD-6).
- Changes to signing, entitlements, identifiers, sandboxing, notarization, the updater and its release keys, and the login item are gated (the Distribution gate, §13.1), and so is a Keel bump that changes `KeelUpdater`, `KeelMacEdge`'s login item or the vendored release and update scripts.
- Performance budgets are §12.3's.

### 2.9 Keel

- **What it is** (OD-53, OD-56, OD-63). Keel, a public repository, is the owner's shared one: Swift packages, language-neutral contracts with conformance corpora, and repository, release and update tooling, for the owner's Mac apps (OD-54). Keel's own `PLAN.md` holds its packages, design system, versioning and tickets `K0` to `K37`; it is public and names no consumer app (OD-65). This section says how Unicord uses Keel. Unicord keeps its Swift core, and every generic utility lives in Keel from the start, never incubated here (OD-55). §2.2 lists which module imports which product.
- **The dependency and its bumps.** `Package.swift` depends on Keel as a SwiftPM git dependency on Keel's public repository, `exact:` one annotated tag signed with the owner's release SSH key (OD-69, OD-81), with `Package.resolved` committed. A path dependency on a local checkout is never committed. Keel is public under Apache-2.0 from the start (OD-58, OD-61), so CI resolves it with no credential. A bump is a Unicord pull request of its own: it names the Keel versions, applies the Breaking steps of Keel's `CHANGELOG.md` and passes `make check`; Unicord's gates apply again (§2.8 for Distribution). Keel is 0.x while its API settles: a breaking change bumps its minor version, with migration notes (OD-66).
- **Platforms** (OD-59). Keel's packages support macOS 15; a piece that needs macOS 26 says so and falls back. Unicord runs on macOS 26 only (OD-5). The menu's glass lies over the menu bar panel's own material on every version (§9.1).
- **Contracts and conformance suites.** Unicord's specs follow Keel's conventions and schemas (fixture manifests, the diagnostic object, settings-catalogue entries, the tool surface and error registries, crash points) and link to them instead of restating them. Unicord's YAML profile lives in Keel's `spec/yaml/` and merges there before `spec/format` (M0.7, OD-78). Unicord's tests run Keel's suites through `KeelFixtures`: YAML under Unicord's profile, JSON-RPC in both eras, JSON Schema, agent hosts with Unicord's names, the design configuration, and the update scripts with Unicord's product file. A case Unicord fails is a bug in Unicord, never an edit to the corpus.
- **Tooling.** Keel's `tooling/sync.sh` vendors its repository, mirror, release and update scripts into `scripts/keel/` with `SHA256SUMS`; `make conventions` refuses a vendored file whose hash differs, and the files are never edited here (M0.21). Unicord's product file, `unicord.keel.json`, names the app, identifiers, releases, tag trailers and the update hooks.
- **Order.** A Unicord ticket that names a Keel ticket starts only once that ticket is merged and tagged and Unicord pins the tag (§13.1). Keel's work is sequenced so M0 and M1 never wait for it (§2.10). Nothing in Unicord waits for another app's use of Keel (OD-60).

### 2.10 Keel tickets and token names

Keel names no consumer app (OD-65). This plan is Unicord's, so it keeps what Keel leaves out: which Keel ticket each Unicord ticket waits for, why that wait is short, and Unicord's names for the values of Keel's default design configuration. A Keel plan change that moves a ticket updates this section, and the Plan-gated pull request that adopts each package lowers §12.8's budgets by the moved lines. A Keel ticket counts as merged only once tagged and pinned (§13.1).

| Keel | What | Unicord tickets that wait | Why the wait is short |
|---|---|---|---|
| K0-K2 | Skeleton, conventions, founding record | Every Keel ticket after | Land first, during M0 |
| K3 | `spec/conventions/` schemas | M0.3, M0.7, M0.10, M0.13, M0.14, M0.16 | Spec-only; lands while M0.1 and M0.2 run |
| K4 | `KeelFixtures` | M0.20, M1.1 | M0 parses nothing; the loader's first real use is M1.1 |
| K5 | `spec/yaml/`: Unicord's profile from its YAML subset | M0.7, which it merges before (OD-78) | Spec-only |
| K6 | `KeelYAML` | M1.1; M1.15 through K10 | M1.1 waits for the format sign-off (OD-45) |
| K7 | `tooling/repo`, `tooling/public`, `tooling/sync.sh` | M0.21 | M0.21 ends M0 |
| K8 | `KeelFiles` | S-7, M1.13 | M1.13 waits for M1.3 |
| K9 | `KeelWatch` | M1.14 | Waits for M1.13 and S-3 |
| K10 | `KeelSettings` | M1.15 | Waits for M1.13 |
| K11 | `KeelJSONSchema`, `KeelText`, `spec/jsonschema/` | M1.18, M1.19 | Wait for M1.16 and M1.17, late in M1 |
| K12, K13 | `KeelMCP` and `spec/jsonrpc/`; K12 waits for S-4's record, and its startup stays within §12.3 | M1.21 (K12); M1.19, M1.20 (K13) | Late in M1, after the service and protected changes |
| K14 | `spec/design/`, `KeelDesignConfig` | M0.17, M2.1 | M0.17 is signed off and merges right after the Keel bump that carries K14 (OD-88) |
| K15, K16 | `KeelDesign` foundations and components, `KeelSnapshots` | M2.1 to M2.4, M3.1 onward (M2.3 names K15; M2.1 and M3.1 name K16) | Wait for M0.17 and M1.16 |
| K17 | `KeelMacEdge` | M2.5, M2.9, M3.11 | M2 and M3 |
| K18 | `KeelAgentHosts`, `spec/hosts/`; waits for S-1's record | M2.9, M3.11 | M2.9 waits for M2.1 and M1.21 |
| K19 | `tooling/release`; waits for S-12's record | M3.14 | M3 |
| K20 | `tooling/update`, `spec/update/` | M3.18 | Waits for M3.14 |
| K21 | `KeelUpdater` | M3.18 | Waits for M3.14 |
| K23 | The shared file-over-app rule, `spec/state-register/`, and the runner's `state-register` and `rule-text` verbs | M0.21's sync, which carries the rule and the state register (records 0025, 0026) | Tooling and spec only |
| K24 | `KeelDesign` glass and motion: the menu panel's tint over the host's material, Increase Contrast's tint, the motion tokens | M2.1 (record 0029) | Waits only for K16 |
| K25 | `KeelMacEdge` window management and `spec/windows/`: placement, activation, the keyboard hand-off, refitting | M3.1 onward | M3 |
| K26-K28 | `KeelCharts`: goal tracks and rings, bars, lines, the calendar, metric tiles and legends (K26); stacked bars, week strips, streaks, bar rows, ranges and dot strips (K27); grouped bars, count circles, segment meters, dot rows and bars under a line (K28) | M2.3, M2.4; M2.17, M2.18 (K28) | Wait for K16 and K24 |
| K29 | Ten hue families in `DataHue` (amber, orange and slate deprecated, violet off the accent), `data.step-levels` and the solid steps derived from them over `color.surface`, `data.over` | M2.48 | Tokens and one enum; Keel 0.4.0 |
| K30 | `KeelCharts` on solid steps: named steps for the opacity ramps, the dashed no-entry slot, the baseline, a bucket's "so far" detail, over-limit and solid legend swatches | K31 to K37 | Waits for K29 |
| K31-K37 | `KeelCharts` redrawn to the chart system (§9.1): bars (K31); goal tracks and rings with a preview stroke (K32); lines and `KeelMeasurePair`, two stacked panels, with the bar-and-line chart's second scale deprecated (K33); calendar and week (K34); counts, ranges and dots (K35); stacks, groups, bar rows and `KeelMixBar` (K36); `KeelChartCard` and tile headers (K37) | M2.17 (K33); M2.49, M2.53 | In parallel once K30 merges; Keel 0.5.0 |
| K22; later | Keel 1.0; eval tooling once a second product has an eval | None; `unicord-eval` stays Unicord's (M1.22) | - |

**Chart releases.** Keel 0.4.0 holds K29 and 0.5.0 holds K30 to K37, each tagged by the owner after QA. Keel's chart forms beyond these (time rows, cycle bars, year states and the rest) are planned in Keel when the Unicord tickets that draw them start.

**Token seeding.** Keel's keys are neutral; K14 checks each default value against its canvas role. Unicord's canvas tokens are `unicord-light/<name>` in light and `unicord/<name>` in dark.

| Keel key | Unicord canvas `<name>` |
|---|---|
| `color.<role>` for canvas, surface, inset, raised, edge, control-edge, ink, body, muted, action, action-text, ok, ok-bg, warn, warn-bg, danger, danger-bg, danger-border, danger-fill, on-danger | `<role>` |
| `color.accent`, `color.accent-bg` | `accent`, `accent-bg` |
| `data.hue.<family>`; `data.step-levels` (16, 28, 48, 60, 68, 84) and the solid `data.step.<family>` blended from them over `color.surface`; `data.over`; `data.grid`, `goal`, `missing`, `missing-ring`, `empty` | `hue/<family>`; `hue/<family>-16` to `hue/<family>-84`; the warn fill (light #da760c, dark `warn`); `data/grid`, `data/goal`, `data/missing`, `data/missing-ring`, `data/empty`. The older `data/<hue>` and `data/heat-1` to `data/heat-5` stay only on the canvas's legacy components |
| `type.family.text`, `type.family.mono` | `font`, `mono` |
| `type.size.<size>` | `text/<size>` for display, metric, heading, title, body, caption, section, mono |
| `type.weight.*` | `weight/regular`, `weight/medium`, `weight/semibold`, `weight/bold` |
| `space.<n>` | `space/<n>` |
| `radius.sm`, `md`, `lg`; `radius.xl` | `radius-sm`, `radius-md`, `radius-lg`; `radius-xl` |
| `shadow.floating`, `shadow.selected` | No token: the menu panel's and the selected switch segment's shadows on the menu artboards |
| `glass.menu-panel.fill`, `border`, `highlight` | No token: the menu artboards' panel fill, border and inset light |
| `glass.menu-switch.*` | No token: the menu artboards' Appearance switch |

## 3. Data folder and file format

### 3.1 Principles

- **Files are the only truth.** The data folder holds every fact Unicord knows. The index, widget snapshots, the journal and the last-confirmed copy can be rebuilt or lost without losing data (§2.3). Every file is readable and editable by hand, in any editor and in Obsidian.
- **One strict grammar.** Frontmatter and row blocks use a strict YAML subset with coded rejections (§3.3). Entry lines follow one grammar (§3.5). There is one canonical form, a few documented aliases and never a guess.
- **Errors are isolated.** A diagnostic excludes the smallest unit it affects: a row, an entry line, a goal version, a panel, a key. One bad line never hides a month, and one bad file never hides another.
- **Meaning lives in the file; behaviour lives in settings.** A tracker definition says what its data means and how it is judged. `unicord.yaml` says how the app behaves around it (§10).
- **Spec first.** `spec/format` is written before the code that reads it, to publication quality, and is gated (Format). The universal schema is written into it at the start of M0, and the owner signs off that pull request, with the stress-test results attached, before any parser code (OD-45; M0.8, M1.1). It is published in the public mirror (OD-32). If the spec is wrong, fix the spec first.
- **Never break a file a person already has.** A change that alters what an existing file means takes a new format version, a migration and a fixture proving the old file still reads (AGENTS.md non-negotiable 6; §3.11).
- **Sync-ready from v1.** Device-suffixed log names, stable IDs, monotonic `updated=` stamps and tombstones are in the v1 format, so a second device later needs no migration (OD-36; §11.6).
- **Nothing domain-specific.** The format knows field kinds, rows, units and expressions, never what a tracker is about (OD-18, §4.1). Examples in this section that use domain words say which template they come from.

### 3.2 Folder layout

The v1 tree. This is the single home of the folder layout; other sections point here.

```text
~/Unicord/                                 data folder; any folder (resolution in §2.3)
├── unicord.yaml                           settings (§10)
├── registry.md                            global units, option sets and defines (§5.3)
├── README.md                              written at setup: what this folder is, a link to the spec; not parsed
├── trackers/
│   ├── water.md                           definition (type: tracker), from the Water template
│   └── water/
│       ├── 2026-11.mac-7f3a.md            log (type: log), written only by device mac-7f3a
│       └── 2026-12.mac-7f3a.md
├── library/
│   ├── <collection>.md                    collection definition (type: collection) (§5.1)
│   └── <collection>/<slug>.md             item (type: library)
├── dashboards/<slug>.md                   none until someone creates one (OD-21; §3.8)
├── templates/<slug>.md                    custom templates only (OD-20; §5.6)
├── attachments/<yyyy>/…                   files of `file` fields (§4.2)
├── devices/<device>.md                    device file, written only by its own device (§3.9)
├── reviews/<yyyy>-W<ww>.md                agent prose, not parsed (§3.9)
├── local.nosync/trackers/…                the same layout, for "Keep on this Mac" trackers (OD-14; §11.3)
└── .unicord/trash/<date>/…                deleted trackers and dashboards (§11.3)
```

- **Log file names** are `trackers/<slug>/<period>.<device>.md`: the period, then the device suffix, which is always present from v1, and no tracker prefix (the folder gives the context). One device writes each log file, so later sync needs no migration.
- **The definition sits beside its logs.** `trackers/water.md` is the definition and `trackers/water/` holds its logs, so `[[water]]` opens the definition in Obsidian. A log binds to its tracker by the UUID in its frontmatter, not by the folder name; a stale folder name after a crashed rename still works (`log_folder_stale`, info).
- **Built-in templates are not in the data folder.** They ship read-only in `Unicord.app/Contents/Resources/Templates/<pack>/<name>.md` (OD-19; §5.5). `templates/` holds custom templates only (OD-20).
- **No dashboard file exists until someone creates one** (OD-21). A fresh folder has no `dashboards/` content.
- **Reserved for v1.x:** `inbox/`, `imports/mappings/`, `trackers/<slug>/samples/*.csv`, `.unicord/conflicts/` and change copies (§3.10). Readers ignore them; v1 writers never create them.
- **What the scanner reads.** The watched folders and files are defined once, in `spec/format/layout.json`, which code and docs both read (§2.5): `trackers/`, `library/`, `dashboards/`, `templates/`, `attachments/`, `devices/`, `local.nosync/`, plus `unicord.yaml` and `registry.md`. Other files (`reviews/`, Obsidian notes, `.obsidian/`, `.git/`) are ignored, never reported and never deleted. Inside `trackers/<slug>/` every `.md` must be a log (`log_path_invalid`), so a stray file is caught.
- **Basenames are unique** across trackers, collections, items and dashboards, because Obsidian resolves `[[name]]` by basename (`basename_collision`, error on the newer file). The slugs `inbox`, `all`, `me` and `none` are never valid names.
- **Nothing local lives here.** The index, locks, journal, last-confirmed copy and backups live in Application Support, and widget snapshots in the App Group (§2.3). The data folder is never inside the App Group container.

### 3.3 Conventions shared by every file

**Bytes.** UTF-8 with no NUL (`encoding_invalid`). Writers write LF. Readers accept LF or CRLF, but not both in one file (`line_endings_mixed`, warning, safe fix). A byte-order mark is accepted with `bom_present` (info) and dropped by `unicord fmt`. Every parsed `.md` file starts with frontmatter on line 1. Writers end every file with a line terminator; readers accept a last line without one.

**Frontmatter header.** Every Markdown file carries `unicord: 1` (the format version) and `type:`. Each type has a closed schema. The types in v1:

| Type | Path | `type:` | Writers |
|---|---|---|---|
| Tracker definition | `trackers/<slug>.md` | `tracker` | MCP, the tracker editor (OD-20), hand edits |
| Log | `trackers/<slug>/<period>.<device>.md` | `log` | Managed writes of the owning device; hand edits are adopted (§11.2) |
| Collection | `library/<collection>.md` | `collection` | MCP, the app, hand edits |
| Item | `library/<collection>/<slug>.md` | `library` (with `collection:`) | MCP, the app, hand edits |
| Custom template | `templates/<slug>.md` | `template` | MCP, the template editor, hand edits (OD-20) |
| Built-in template, pack | in the app bundle | `template`, `pack` | Unicord releases only (OD-19) |
| Registry | `registry.md` | `registry` | MCP, template use, hand edits |
| Dashboard | `dashboards/<slug>.md` | `dashboard` | MCP, the dashboard editor, template use, hand edits (OD-21) |
| Device | `devices/<device>.md` | `device` | Its own device only |

`unicord.yaml` has no `type:`; the settings catalogue defines it (§10). The type `inbox` is reserved for v1.x.

**Closed schema in two tiers.** An unknown key within edit distance 2 of a known key is an error with a rename fix (`field_unknown`). Any other unknown key is a warning and is ignored (`field_unknown_newer`), so an older reader survives a newer writer. `aliases`, `cssclasses` and `tags` are allowed on every file for Obsidian; `metadata` is an inert map Unicord never reads.

**The strict YAML subset.** Unicord parses YAML with Keel's strict subset parser, `KeelYAML`, under Unicord's profile (Keel's `spec/yaml/`, merged before `spec/format`), for frontmatter and row blocks alike; `UnicordFormat` maps each refusal to the codes below. Allowed: block mappings and sequences; flow mappings and sequences on one line; plain, single-quoted and double-quoted strings; YAML 1.2 core integers and decimals; `true` and `false`; literal block scalars (`|`, `|-`); plain ISO dates and RFC 3339 date-times, read as strings and validated where the schema expects them. Rejected, each with its own code: anchors, aliases, tags, merge keys, directives and several documents (`yaml_forbidden_feature`); duplicate keys (`yaml_duplicate_key`); tab indentation (`yaml_tab_indent`); multi-line flow collections, multi-line plain scalars and folded scalars (`yaml_multiline_flow`); `null`, `~` and empty values, because missing is not zero (`yaml_null`); `yes`, `no`, `on`, `off` and a plain scalar with `:` inside a flow collection (`yaml_ambiguous_scalar`); octal, hex, exponents, leading zeros, `.inf` and `.nan` (`yaml_number_form`); a plain scalar that starts with a digit and is not a number or date, such as `04:00` or `20m` (`yaml_scalar_must_quote`).

**Identity.** Tracker definitions, collections, items, dashboards and custom templates carry an immutable lowercase UUIDv4 `id` and a slug `name` (`[a-z][a-z0-9-]{0,62}`) equal to the basename (`name_path_mismatch`, warning). `former_names` lists earlier slugs; a former name is never reused (`name_conflict`). Two files with one `id` is `identity_conflict` (error on both; neither is used). Writers always quote an id in YAML, since an unquoted one that starts with a digit is refused (`yaml_scalar_must_quote`; OD-86). Built-in templates have no `id`; they are named `<pack>/<name>@<version>` (§5.4).

**References.** People and agents write slugs, never UUIDs: in lines as wiki links (`[[slug]]`), in definitions as bare slugs. Resolution order is `name`, then `former_names`, then `aliases` with exactly one match (`link_via_former_name`, info; `link_via_alias`, warning; `link_unresolved` and `link_ambiguous`, errors on that entry or panel). The index binds slugs to UUIDs, so a rename never breaks history.

**Revisions.** A definition's `revision:` is an integer that writers bump when its meaning changes (§4.9). A file's revision is the sha256 of its bytes, used as `expected_revision` by the managed write (§2.4). The two are never confused.

**Numbers, quantities and durations.** Numbers use `.` as the decimal point, an optional leading `-`, no thousands separators and no exponents (`1,5` is `number_locale`). A quantity is `<number> <unit>` with one space (`250ml` is `value_unit_glued`, safe fix). Durations are written `1h30m`, `45m`, `90s`; colon forms (`1:30`) are refused in files (`duration_colon_form`) because they are ambiguous. Machine stamps (`updated=`, `deleted=`) are RFC 3339 UTC with milliseconds.

**Bodies.** A file's Markdown body is free text for people and agents, except in logs, where the body is the data (§3.5).

### 3.4 Tracker definition files

`trackers/<slug>.md` declares the tracker's whole schema in its frontmatter. The body says what counts and how to log; it is never parsed. Key groups (the meaning of the schema keys is §4's; the meaning of the judgement keys is §6's):

| Group | Keys |
|---|---|
| Identity and display | `id`, `name`, `former_names`, `title`, `icon`, `color` (one of the ten hue families of §9.1; M0.26), `group`, `tags`, `archived`, `created`, `template` (provenance only), `continues` (a predecessor tracker's UUID), `why`, `order` |
| Schema (§4.3) | `value`, `fields`, `children`, `computed`, `metrics`, `define`, `option_sets`, `units`, `timing`, `exclusive` [v1], `cardinality`, `entry_tags`, `valid` |
| Roles (§4.3) | `primary`, `polarity`, `stock_flow`, `aggregate`, `combine`, `partition_by` |
| Day | `day: {rollover, attribute_to, completeness, empty}`, `log_period`, `week_start` and `year_start` [v1 core] (§6.3) |
| Judgement (§4.8) | `goals`, `schedule`, `streak`, `consistency`, `records`, `excusable`, `effects`, `rules` [v1 core], `alerts` (sugar for `notify` rules) |
| Logging surfaces (§4.7) | `actions`, `quick_log`, `widget_controls`, `reminders` |
| Behaviour | `review: none \| agents \| imports \| all`, `sensitivity` (§7.4), `sync`, `view`, `sources` (a list, or per path), `log`, `plan` (future-dated entries expected, §6.6) |
| Housekeeping | `revision`, `changes` |

- **Removed keys never return:** `role`, `subject`, `per_entry_subject`, `extra_fields`, `extra_set_fields`, `extra_item_fields`, `value.shape`, `value.builtins`, `value.snapshot`, `value.slots`. `formula:` stays an accepted alias for a single metric on a tracker with `log: false` (§4.5).
- **`template:` is provenance only.** It names the template a tracker was made from (`habits/water@1`). After use there is no tie to the template: editing one never changes the other (OD-19).
- **Empty days.** `day.empty: missing | zero` lives in the file, so two readers of the same files get the same totals. Default: `zero` (a clean day) on a `limit` tracker whose primary is a flow; `missing` otherwise (OD-12; the flow condition is US 3.3's). A goal on a sub-path of a tracker inherits that tracker's `day.empty` and coverage (OD-12). Semantics are in §6.4.
- **Log period.** `log_period: month` is the default; `year` suits sparse data. A change applies from the next period; nothing is rewritten. Weeks and days are not periods (M0.9): a month of the densest tracker fits the log limits, and denser values belong in the reserved `samples` sidecars (§3.10).
- **Protection.** Changing `polarity`, `aggregate`, `stock_flow`, `combine`, `day.*` or `sources`, and `week_start` or `year_start` while a started goal or streak judges by weeks, quarters or years, is a protected change (§7.6).

Example, shortened (from the Water template):

```markdown
---
unicord: 1
type: tracker
id: 4d069fe5-ce08-4c12-81d7-57842d202439
name: water
title: Water
created: 2026-12-14
template: habits/water@1
why: Am I drinking enough, especially on training days?
value: {kind: quantity, dimension: volume, unit: mL, presets: ["250 mL", "500 mL"]}
polarity: build
aggregate: sum
goals:
  daily:
    - {from: 2026-12-14, period: day, at_least: 2000}
streak: {enabled: true, threshold: "goal:daily", never_miss_twice: true}
revision: 1
---
Counts: water, tea, sparkling water. Does not count: coffee, juice.
```

No `actions` are declared, so the presets become derived actions (§4.7).

### 3.5 Log files and the entry grammar

**Frontmatter.** A log carries `unicord`, `type: log`, `tracker` (the tracker's UUID), `period` (quoted, matching the file name), `device` (matching the file name), `tz` (an IANA zone) and `rollover` (`"HH:MM"`). A mismatch between frontmatter and path is `log_identity_mismatch`: the file is read and never written. `tz` and `rollover` are copied in when the file is created and never changed, so every clock in a file stays resolvable without the settings history. A rollover change therefore applies from the next period file.

**Day headings.** `## 2026-12-16 Wed` is the logical date of every entry under it, computed once at write time and stored by placement (§6.2). Headings appear in ascending order, once each (`day_unordered`, `day_duplicate`, warnings with safe fixes; entries of both count). A heading outside the file's period is `day_outside_period` (warning; entries still count). The weekday is optional and must match (`day_weekday_mismatch`). Text that is not a heading, entry, day note, blank line or comment is `log_stray_text` (warning; kept and ignored). An entry line before the first heading has no day: it is `entry_outside_day` (error; kept and never read).

**The entry line.**

```ebnf
entry-line   = "- " , [ check , " " ] , [ when , " " ] , { token , " " } , [ note ] , [ " ^" , id ] , EOL
             | "- " , tombstone ;
check        = "[ ]" | "[x]" ;                       (* pending; ticked by hand = confirmed, audited (OD-9) *)
when         = point | session ;
point        = [ date , "T" ] , clock ;
session      = [ date , "T" ] , clock , ".." , [ [ date , "T" ] , clock ]   (* open end = running timer *)
             | ".." , clock ;
clock        = hh , ":" , mm , [ ":" , ss ] , [ offset ] ;
token        = field | tag | link | word ;
field        = name , { "." , key } , "=" , ( bare | quoted | list-value ) ;   (* focus=deep  apps.safari=1h40m  dose="15 g" *)
key          = lower , { lower | digit | "_" } ;                                (* map keys *)
tag          = "#" , tagchar , { tagchar | "/" } , [ ":" , digit ] ;
link         = "[[" , slug , [ "#^" , id ] , [ "|" , text ] , "]]" ;           (* an item, a tracker, or one entry *)
word         = a value word consumed by the tracker's positional value grammar ;
quantity-w   = number , [ " " ] , unit , [ " @" , rate ] ;                       (* 18.50 CHF @1.0710 *)
note         = "// " , text ;
id           = 26 * crockford-lower ;                (* ULID; its time is when the entry was written (OD-11) *)
tombstone    = "~~" , original-content , "~~" , " deleted=" , utc , " deleted_by=" , writer , [ " reason=" , quoted ] , " ^" , id ;
```

- **Classification** (in this order): a trailing ` ^` plus 26 Crockford characters is the ID; the first ` // ` outside a quoted string starts the note; `[ ]` or `[x]` right after `- ` is the review check; a first token matching `when` is the time (only the first token can be); then `name=value` is a field or metadata token, `#…` a tag, `[[…]]` a link, and anything else a value word.
- **Token order writers produce** (any order parses): check, when, positional link, value words, fields in definition order, universal fields (`dur pause att`), tags, metadata (`by key src conf estimated rev rev.<link> approx updated ed`), note, ID.
- **Binding.** Value words bind to the tracker's positional `value` by its kind's grammar; leftover words are `entry_value_unparsed` with the fix "move these words into a `// note`", or, when they read as the unit of a quantity field, the fix that quotes them with its number. A named quantity is a bare number in its field's unit (`dose=15`) or its written form quoted (`dose="15 g"`, `price="18.50 CHF @1.0710"`), since a space outside quotes ends a field. A bare `[[slug]]` binds to the positional link field (§4.3). `name=value` binds to a declared field, a universal field or a metadata token; dotted names address map keys. Lists on a line are comma-separated without spaces; a member with a space or comma is quoted.
- **Notes** are `// note` to the end of the line (before ` ^id`). A note is never parsed for values, fields or tags; a `#tag` inside one is `tag_in_note` (info).
- **Statuses** `done partial failed skipped excused na` are valid in the positional value of every tracker. A status with a value is `value_conflict`, except `partial` with a quantity. `?` means unscorable: counted in `n`, left out of values.
- **Sessions and running timers.** `a..b` is a session; `a..` with an open end is a running timer, written by the device that started it. Stopping it fills in the end and stamps `updated=`; a managed write that stops it on a later logical day files it under the day its anchor names (the stop day under `day.attribute_to: end`), moving the line with its ID and a dated start in one batch [v1 core, US 10.4]. Hand edits are never moved. More than one open session per tracker in one file is `timer_multiple_open`; one open longer than `timers.max_open_hours` (§10.5) is `timer_stale` (warning; the app asks "still running?"). A session's value is its own fact, never read from its span; a line without one has no value, and `dur` still holds its length. On a tracker without `timing: session`, `a..b` reads as the point `a` with the span's length as its `dur` (`session_on_point`, info, safe fix to `a dur=<length>`), and an open span is `timer_on_point` (error; left out).
- **Day marks and day notes.** `- complete` and `- incomplete` are allowed only with `day.completeness: true` (`day_mark_not_enabled` otherwise). `> text` under a heading is a day note for that tracker.
- **Clocks** resolve using the file's `tz` and `rollover`, by §6.2's rules: a clock without an offset to an instant inside the heading's logical day; a clock with an explicit offset to the instant it names, which may fall outside that window, while its entry still counts toward the heading's day. DST gaps are `time_nonexistent` and overlaps `time_ambiguous`. When an entry's offset differs from the file zone (travel), writers add the offset (`08:14-05:00`). Writers write a stamp whose instant falls outside the heading's day window with its date (`2026-12-15T23:10..06:50`).

**Rows.** An entry with rows has exactly one fenced `yaml` block directly under its line, indented two spaces. The block's top-level keys are the tracker's child names, plus `text` and entry fields of kind `map` or `list` too long for the line; a field written both on the line and in the block is `field_twice`. Containers whose rows have their own children use block style; leaf rows are one-line flow maps. A leaf row may hold at most one nested flow map or list of scalars. A writer keeps a leaf row on one line only while it stays under 160 characters and its nested map has at most 8 keys; otherwise it writes the row in block style. Both forms parse the same. Link fields in rows take a bare slug, not a wiki link. A block not directly under an entry line is `block_orphan`. Fences indented 0 to 3 spaces directly under the line are accepted (`block_indent`, info, safe fix). Declared shorthand rows are reserved (§3.10).

**Rates and entry links.** A quantity in another currency than its field's unit carries its stored rate (`18.50 CHF @1.0710`; §4.6). A link may target one entry: `[[<tracker>#^<ulid>]]` on a line, `"<tracker>#^<ulid>"` in YAML.

**Entry IDs.** Every entry has a 26-character lowercase Crockford ULID, written as `^<ulid>` at the end of its line, which is also an Obsidian block ID (OD-11). The ULID's time is when the entry was written; there is no `logged=` token. Minting is monotonic: `t = max(now_ms, high_water + 1)`, where the high-water mark is the largest ULID time this device has minted or seen (kept in `device.json`, §2.3), ignoring times more than 10 minutes in the future (`clock_future`). An entry under an earlier heading than its ULID's date is a **backfill**; no extra token marks it (OD-11).

Excerpt from the Water template's log:

```markdown
---
unicord: 1
type: log
tracker: "4d069fe5-ce08-4c12-81d7-57842d202439"
period: "2026-12"
device: mac-7f3a
tz: Europe/Belgrade
rollover: "04:00"
---
## 2026-12-15 Tue

- 08:00 500 mL ^01m9w80x1gc32nj3vjxvs95yam
- 22:40 250 mL by=claude-code // told the agent next morning ^01m9yxqfqraqnea2vnwas9j3sc

## 2026-12-16 Wed

- 07:48 500 mL by=widget ^01m9ysqts0gyeccym4ddbgrgj1
- ~~09:01 250 mL~~ deleted=2026-12-16T08:20:41.207Z deleted_by=menu reason="same tea as the agent entry" ^01m9yxxswgtpy1hxcqga1113rp
- 11:15 330 mL updated=2026-12-16T14:02:11.513Z ed=window ^01m9z5k5egrgx2zje60zhs5jsb
```

The 22:40 line's ULID decodes to the next morning, so it is a backfill. Excerpt with rows (from the Strength template, whose definition declares `exercises` rows with `sets` rows inside them):

````markdown
## 2026-12-16 Wed

- 18:10..19:28 srpe=8 bodyweight=80.4 by=window // felt strong ^01ma01yen0x2y1cf42xvgrecs8
  ```yaml
  exercises:
    - ex: bench-press
      sets:
        - {type: warmup, kg: 60, reps: 5}
        - {type: top, kg: 92.5, reps: 4, rpe: 8.5, pain: 1}
  ```
````

Nothing in Unicord knows what these fields mean; the tracker declares them (§4.4).

### 3.6 Provenance and metadata tokens

This is the single home of the `by=` vocabulary and the metadata tokens.

| Token | Value | Meaning |
|---|---|---|
| `by=` | a writer | Who wrote the entry. Writers: `menu` (the default, so omitted), `window`, `widget`, `control`, `shortcut`, `intent` (Siri, Spotlight and Shortcuts, which App Intents cannot tell apart), `cli`, `hand`, `inbox` (inbox ingestion arrives in v1.x), an agent client name such as `claude-code` (§8.7), `import:<source>`, and `rule` (a session a `stop` rule ended, §6.11). No version: the client's version goes to the journal (§7.2). The person class is `menu window widget control shortcut intent cli hand inbox` |
| `key=` | `[A-Za-z0-9:._-]{1,64}` | A natural key of an entry copied from outside, `<vendor>:<kind>:<id>`. Written to the file, it blocks re-imports forever. Two live entries of one tracker with the same natural key raise `entry_duplicate_key`: the lowest ULID counts, and each other one is an error left out |
| `src=` | `<source>[:<id>]` | Where the **values** came from. An open namespace with a small generic core: `user`, `estimate`, `measured`, `label`, `import`, `device`, `derived`. Any other prefix an agent or importer chooses is stored and shown verbatim (OD-17). The old `agent_estimate` reads as `estimate` (`src_alias`, info) |
| `conf=` | `high \| medium \| low` | Confidence in the values |
| `estimated=` | field names | Which of the entry's fields are guesses (rows use the `estimated` key, §4.4) |
| `rev=`, `rev.<link>=` | integer | The item revision an item snapshot copied (§4.5); `rev.<link>=` when one entry copies from two links |
| `updated=` | UTC ms | The last content change: `max(now, previous updated + 1 ms, ULID time + 1 ms)`, so it never goes backwards. A stamp more than 10 minutes in the future is `clock_future` (warning) |
| `ed=` | a writer or device | Who made the last edit, when it differs from the creator. Written with `updated=` on every content change |
| `approx=` | `year \| month \| …` | How precise a date value is (`since=2019-05 approx=month`) |
| `deleted=`, `deleted_by=`, `reason=` | | Tombstones (§3.7) |

- **Retry keys are not written to files.** The MCP `key` that makes a call idempotent lives in the journal and the index for 30 days (§8.5, §11.1). Only natural keys are written as `key=`.
- **Reserved tokens:** `owner=` (change copies), `who=` (OD-35), `srcrev=` (the outside source's own revision). Readers report them as §3.10 says.
- What the tokens are for in the trust model is §7.2's.

### 3.7 Edits, deletes and pending entries

- **Deletes.** A delete strikes the line's content with `~~ ~~` and appends `deleted=`, `deleted_by=` and an optional quoted `reason=`. The ID is kept forever, so an import, a retry or another device can never bring the entry back. A row block stays under its tombstone, unparsed, so undoing a delete is lossless. `deleted=` doubles as the tombstone's `updated` for ordering.
- **Purge.** `entry_purge` replaces the struck content and block with `~~purged~~`, keeping only the ID, `deleted=`, `deleted_by=` and `key=`. Purging is a protected change (§7.6). It never rewrites the journal: earlier journal lines keep the entry's text until retention removes their month (OD-77; §11.1).
- **Pending entries** are task checkboxes: `- [ ] 13:20 … ^id` (OD-9). "Pending" means only an unconfirmed entry. Which writers produce them is §7.5's. Confirming through the app removes `[ ] `, stamps `updated=` and `ed=`; rejecting makes a tombstone with `reason=rejected`. Ticking the box by hand writes `- [x]`: Unicord treats it as confirmed, journals the change as `by=hand`, and the next managed write normalises the line (`pending_confirmed_externally`, info). No MCP tool confirms anything.
- **Hand edits and hand deletes** are adopted and journaled as `by=hand`; a line removed by hand becomes a tombstone on the next managed write to that file. The adoption rules are §11.2's.
- **Canonical printing and surgical edits.** `unicord fmt` prints the canonical form: canonical token order, registry unit spellings, `07:05` rather than `7:05`, durations as `1h30m`, safe fixes applied. A managed write changes only the byte range of its target entries and never reformats other lines, so hand formatting and Obsidian edits survive (§2.4).

### 3.8 Dashboard files

`dashboards/<slug>.md`, `type: dashboard`. A dashboard file is only content; which dashboard the menu shows is the setting `menu_bar.dashboard` (§10.5), which is `none` until a dashboard exists (OD-21).

- **Keys:** identity (`id`, `name`, `former_names`, `title`, §3.3); `icon` and `description` for the switcher and the window; `period`, the default span for panels that set none; `order`, the position in the switcher and the sidebar, which also decides where the menu moves when its dashboard is deleted (§9.4); `panels`, in display order; `template`, as a tracker's (§5.7).
- **Panels** follow the panel grammar of §9.11, which is the single home of panel keys, chart types and their resolution order.
- **`columns` is dropped**; panel sizes replace it. The UI design also proposed `scope` (built on the removed `subject` key) and `annotations` (an overlay of the removed annotation trackers; effects replace it, §6.10). No source after OD-18 restates either, so neither is a key, nor reserved (M0.10).
- **Writers:** MCP `dashboard_update`, the dashboard editor (§9.7), template use when someone names the dashboard (§5.7), and hand edits. All write one file in one canonical form, through the managed write.
- **Errors stay on the panel.** A dangling tracker or keys that do not agree are an error on that panel (`link_unresolved`, `panel_invalid`), and an unknown chart type draws as `number` (`chart_unsupported`, §9.11); the other panels still render.
- The body is free Markdown, never parsed.

Example (each tracker named below was made from a template of the same name):

```markdown
---
unicord: 1
type: dashboard
id: 35192618-fefb-4fc0-94b0-a0b37438af1c
name: menu
title: Today
period: day
panels:
  - {tracker: water, chart: progress, goal: daily, show: [remaining, streak]}   # Water template
  - {tracker: mood, chart: line, period: week, compare: previous_period}        # Mood template (sensitive)
  - tracker: strength                                                           # Strength template
    field: exercises.sets.e1rm
    where: "exercises.ex == 'bench-press'"
    chart: line
    goal: bench-100
    size: l
---
Shown in the menu bar because `menu_bar.dashboard: menu`.
```

### 3.9 Other files

- **Device file** `devices/<device>.md` (`type: device`): minimal in v1 and written only by its own device. Keys: `device` (the slug, `<kind>-<4 hex>`, equal to the file name), `title`, `platform`, `app_version`, `writes_format`, `created`, `last_seen`. `hw`, `reads_formats`, `person` and `retired` are reserved (§3.10).
- **Reviews** `reviews/<yyyy>-W<ww>.md`: weekly reviews agents write as prose. Not parsed, not watched.
- **Attachments** `attachments/<yyyy>/…`: files of `file` fields. A managed write copies a given file here and writes its relative path into the entry (§4.2). A missing file is `file_missing` (warning); the entry still counts.
- **`README.md`** at the root: written at setup, saying what the folder is and linking to the format spec. Not parsed.
- **Trash** `.unicord/trash/<date>/`: deleted trackers and dashboards, with their logs. Retention and undo are §11.3's.
- **`unicord.yaml`** is §10's. **`registry.md`** is §5.3's.

### 3.10 Reserved names and multi-device grammar

- **One list.** This is the single home of reserved names in the plan; other sections point here. `spec/format/reserved.json` lists every reserved key, token, folder and name: tokens `owner=`, `who=` (OD-35), `srcrev=`; device keys `hw`, `reads_formats`, `person`, `retired`; `samples` sidecars; declared row patterns (`children.<x>.line`); goal `variants`, `baseline` and challenge `slots`; rolling quotas (`schedule` `rolling_days`); following entry links inside formulas; `tracker_split` and `tracker_merge`; the reserved folders of §3.2; and the multi-device machinery below.
- **Readers never fail on them.** A reserved name is reported as `field_reserved_newer` (info) and ignored, so a v1 reader keeps working on files a later version writes. (Other unknown keys get `field_unknown_newer`, a warning, §3.3; a code has one severity in Keel's registry.)
- **Named and built under OD-37 A1** (kept by OD-44). `scan` and `alerts` are built [v1 core], as the collection kernel and as rules (§4.5, §6.11). Event-anchored periods (`period: {between: …}`, `{from_collection: …}`) move to [v1.x] as one "segments" concept and are reserved. The second layer's names are built [v1] (OD-41), so none of them is reserved.
- **Brought into v1 by the template expansion** (OD-103): panel `series:` with its `axis` leaves `reserved.json` (M0.23, M1.47), and a panel's segment period `{between, min_days, where}` is specified beside it (M0.23, M1.48). `between` in a tracker's or goal's period stays reserved, so a goal that writes it still reads as `field_reserved_newer`; so do `{from_collection: …}` and a series' `fill: between` [v1.x].
- **Reserved by the stress test [v1.x]** (US 12.2; UST 6.5): span algebra (`spans`, `span`, `daily_window`, `intersect`, `minus`, `clip`, `gaps`, `days_touched`, `midnights`, `.dur` of a span set), `sun_time`, `sun_altitude`, `solar_noon` (by altitude only; no moon function), `day.zone`, panel `resolution`, `bands` and two-key heatmaps, `chart: timeline \| scatter \| map`, `display.split`, text helpers, composite and fan-out keys, `opening`, actions on existing entries, `entry.who` and rule `to:`, export keys, statistics helpers, `lookup` extensions, `runs`, `held_for`, `freezes.earned_by`, tracker sets, named `schedules:`, and forward reads (`lead`, `nearest`). From the retest (US 15.4): `slots` and `due_units`, a panel series' `fill: between`, `snapshot: {expr}`, clipped-value drawing with `marker_labels`, `view.day_label`, `let`, predicate `colors`, `scatter` `x`/`y`/`marks`, stacked groups in declared order, and `opening.counts_in` (a date or a span, counting only in buckets that contain the whole span; US 15.4 round 1). A reserved function in a formula is `function_reserved` (error), and no `define` may take a reserved name (`define_reserved_name`).
- **Multi-device machinery is specified, not built.** Change copies (a line with `owner=` in another device's file), fold, the deterministic merge, the hybrid logical clock, device retirement and definition-conflict parking in `.unicord/conflicts/` are specified in `spec/format` and not implemented in v1 (§11.6).
- **The foreign-writer detector is built.** A log file whose `device` is not this Mac is read normally, never written, and shown as "written by another device".
- **Fixtures prove it.** The v1 sample folders include a two-device folder (§3.12), so v1 reads companion files correctly from the start.

### 3.11 Diagnostics, limits and versioning

- **One registry.** `spec/format/diagnostics.json` lists every format diagnostic: code, parser stage, severity, meaning and fix hint. Tool errors have their own registry, `spec/mcp/errors.json` (§8.4).
- **Severity.** `error` excludes the affected unit; `warning` keeps it and badges it; `info` is silent unless asked. A fix is **safe** (applied by `unicord fmt` and `problem_fix`) or **offered** (applied only on request).
- **Spans.** Every diagnostic carries its path, a byte span and the line and column it starts at, computed from the bytes, with a JSON pointer where a key path is known (`spec/format/README.md`, Diagnostics). `unicord check` and `problem_list` surface diagnostics with their fixes; the app shows them in Problems (§9.10).
- **164 codes in v1**, all in `spec/format` (M0.10's count): by stage 5 bytes, 3 split, 11 YAML, 16 schema bind, 18 body scan, 33 entry bind, 24 cross-file, 47 semantic and 7 without one. The settings file adds 5 `settings_*` codes without a stage (§10.4), whose cases are `spec/settings`'s. The stress test added `tsel_invalid`, `rule_effect_invalid`, `rule_warning`, `rule_refused`, `now_not_allowed`, `function_reserved`, `define_reserved_name`, `define_shadowed`, `define_deprecated`, `define_reads_data`, `history_truncated`, `session_overlap`, `minmax_positional`, `rollup_defaulted`, `goal_key_invalid`, `chart_kind_mismatch`, `formula_kind_mismatch` and `formula_filter_target`. Codes for cut features arrive with those features. Every code has at least one fixture with its expected span and, when fixable, the fixed output; CI fails when a code has none, except `history_truncated`, an evaluation limit whose case is the engine's (M1.8).
- **Limits** all live in `spec/format/limits.json`; §4.9 lists the main ones.
- **Parser stages**, named once. Each is pure and fails only the smallest unit that depends on it: (1) bytes, (2) split frontmatter and body, (3) YAML subset, (4) schema bind, (5) body scan, (6) entry bind (values, fields, rows, instants), (7) cross-file (identity, links, keys, foreign files), (8) semantic (goal versions, schedules, formulas, units).
- **Versioning.** Every file carries `unicord: 1`. A file with a version the reader does not support is shown read-only (`version_unsupported`) and never written or guessed at.
  - **Compatible changes** (a new optional key, a new field kind, a new chart type, a new unit) keep the version. They are listed in `spec/format/CHANGELOG.md` as format revisions; older readers report the new keys per §3.3.
  - **Incompatible changes** bump the version (`unicord: 2`). The migration is one journaled, undoable batch per file, made after a backup (§11.4), and a fixture proves version 1 files still read. v1 builds no format migrator; the first incompatible change brings one, under the Data-destroying gate.
  - **Earlier versions.** Each later version states in `spec/format/README.md` how every earlier version is treated: accepted as is, migrated, or refused with a diagnostic.
  - Gating upgrades on every device's `reads_formats` is part of the reserved multi-device machinery (§3.10).

### 3.12 Sample folders

Shared sample folders live in `spec/format/fixtures/` and are loaded, never copied, by format tests, engine tests, snapshot tests and the eval (§12.1).

- **The worked examples:** one consistent folder with a tracker of each schema feature, its logs, collections, items, `registry.md`, a dashboard, a custom template and a device file. Each tracker is labelled with the template it comes from. The folder parses with zero errors and round-trips byte for byte.
- **The heavy 5-year corpus:** about 100 trackers, including trackers with three levels of rows, computed fields, a partition with 200 values, `now` metrics and cross-tracker formulas. Spike S-3 measures the index against it.
- **The two-device folder:** this Mac's logs beside another device's logs for the same trackers, so v1 reads and never writes the foreign files (§3.10).
- **The stress corpus:** 1.1M entries in 12k files, about 85 MB. `scripts/sample-data.sh` generates it; it is never stored in the repository.
- **The universality corpus:** the 304 cases of the stress test, one small folder each with its acceptance checks and grade, the regression suite of §12.1: the slice manifests `spec/format/fixtures/universality-*.json` and the folders under `spec/format/fixtures/files/universality/`.
- **Invalid fixtures:** one folder per diagnostic code under `fixtures/invalid/<code>/` (§3.11).
- **Fixtures are harmless and fake:** no personal data and no real home paths.

## 4. The universal schema

### 4.1 How the rule is kept

OD-18 is kept by tests, not only by review (§1.3 states the rule):

- **The domain-word test.** `make conventions` splits every identifier, string literal and comment into whole word tokens (camelCase and snake_case split, lowercased, plurals stripped) and matches them against the denylist `scripts/domain-words.txt`, words that only ever name a domain. It scans Swift under `Sources/` and `apps/` (the UI, widgets and intents included), every JSON file under `spec/`, and the table rows of spec Markdown; templates and fixtures are exempt. This is wider than US 1.1, which scanned `Sources/` and two spec folders only. Generic words that Unicord's own vocabulary uses (for example `run`, `page`, `sleep`, `cycle`) are not on the list. Neither is `pace`, unlike US 1.1: goal pace is a generic engine term (§6.5). The stress test added `moon`, `lunar`, `prayer` and `handicap`, the domain rules it found inside proposed functions (UST 6.3); `sun` stays off the list, because the reserved sun functions are named by geometry (§3.10). From M0.8, which writes the standard define pack (§4.10), the test also scans every line of it, not only its tables. A reviewed allowlist, `scripts/domain-words-allow.txt`, holds each exception with its reason. The test runs over the spec drafts before each format sign-off.
- **The empty-catalogue test.** From M1.2, the tests load every built-in template and the worked examples with a spec catalogue that holds only units, diagnostics and the standard define pack (itself only formulas over the catalogue, §4.10), and require zero errors.
- **The question test.** A planning question or decision record that names a domain is rewritten as a question about a generic primitive, or deleted.
- **Where domain words may appear.** Templates and fixtures may contain domain words; code, settings and spec tables may not. `kcal` is allowed only in `spec/format/units.json`, through an allowlist line. Tests that need a template pick it from fixture data, never by a name written in Swift.
- **Guidance** teaches the schema with invented examples, not a fixed set of trackers (§8.6).
- Both tests run in `make check` (§12.6) and are invariant I15 (§12.2).

### 4.2 Field kinds and the field spec

A **field** is a named value on an entry, a row or an item. Its **field kind** says how it is written, validated, combined and drawn. There are 18 kinds plus "no value", every one in v1. This is the single home of the field kinds.

| Kind | Holds | Line form |
|---|---|---|
| `check` | Done or not; as the positional value, a status word | `done`, `fed=true` |
| `count` | A whole number, optionally of a count unit | `3`, `tries=8` |
| `quantity` | A number with a unit or dimension; clipped values `<40`; a stored rate for variable units | `250 mL`, `18.50 CHF @1.0710` |
| `duration` | A length of time | `1h30m`, `dur=45m` |
| `scale` | A point on a bounded grid with labels; negative `min` for two-sided scales | `4`, `energy=4` |
| `choice` | One option from a list; `multiple`, `ordered` and `open` variants | `lunch`, `style=a,b` |
| `text` | Free text, never parsed for values | `where="Main St"` |
| `time` | A clock time; resolves to the instant nearest the entry's span | `start=23:40` |
| `date` | A calendar date, optionally approximate | `since=2026-03-01` |
| `datetime` | An RFC 3339 date-time | `due=2026-12-20T09:00` |
| `range` | Two ends of a `quantity`, `count`, `scale`, `time`, `date` or `datetime` | `18..22 degC` |
| `position` | A cumulative counter with runs, optional levels and a total; after `backwards: new_run` the new run's first reading counts from 0 [v1 core] | `112..148`, `..148` |
| `geo` | Latitude, longitude and an optional radius | `at=44.8176,20.4569` |
| `link` | A reference to a collection item, a tracker or one entry | `[[slug]]`, `x=[[slug]]` |
| `list` | Several values of one other kind | `notes=a,b` |
| `file` | A relative path inside `attachments/` | `photo=attachments/2026/a.jpg` |
| `map` | Values under keys, open or declared, with per-key units | `apps.safari=1h40m` |
| `tags` | The entry's `#tags` as its value | `#a #b:2` |
| no value | Nothing: each entry is one occurrence | `- 14:05` |

- **`choice`** takes `multiple` (several options per entry), `ordered` (options compare by position) and `open` (any word in the option grammar is valid; words seen only in data are derived in the index and never written into the definition).
- **`link`** takes `to:` a collection, a list of collections, `tracker` or `tracker:<slug>`, or `entry` or `entry:<tracker>` (§5.1).
- **Rules for every kind.** Missing is no field at all; `0` and `false` are values; YAML `null` is refused. Field names match `[a-z][a-z0-9_]{0,31}`. Names reserved at entry level: the metadata tokens of §3.6, the universal fields `dur pause att`, and `value entry parent item self`; inside rows only `src conf rev estimated entry parent self` are reserved. A reserved name used as a field is `field_reserved`.

**The field spec** is the same at every level: the positional `value`, `fields`, every child level, collection fields and a `list`'s `of`.

| Key | Meaning |
|---|---|
| `kind` | Required; one of the table above |
| `label`, `help` | Display name; one sentence shown in forms and served to agents |
| `unit`, `dimension` | The field's unit, or the dimension (or list of dimensions) its values must have (§4.6) |
| `min`, `max`, `step`, `precision` | Bounds and grid for numeric kinds |
| `options`, `ordered`, `multiple`, `open`, `retired_options`, `former_options` | Choice parameters (`options: $set` uses an option set, §5.3) |
| `required` | Missing is `field_missing` on that entry or row, from the field's `from` date |
| `default` | Applied in the index when absent, never written back. Dated by `was` when it changes (§4.9) |
| `presets` | Quick values; become derived actions (§4.7) |
| `direction` | `up`, `down` or `none` on numeric kinds; drives colours, default records and narration |
| `display` | Display unit and format (§4.6) |
| `unit_keys`, `units_from` | A row may write the field under a unit key (§4.4); which link's item units the field may use (§5.1) |
| `positional` | On a link: may be written as a bare `[[slug]]` (§4.3) |
| `state_of`, `terminal` | On a choice: the lifecycle of a linked item (§5.2) |
| `snapshot` | Filled at write time from a linked item (§4.5) |
| `aggregate` | The reducer or per-level pipeline (§4.4) |
| `from`, `retired`, `former_names`, `was` | Schema evolution (§4.9) |
| `sensitivity` | `sensitive` marks the field (§7.4) |

Kind parameters such as `labels`, `levels`, `run_by`, `backwards`, `keys`, `units`, `unit_suffix`, `key_aliases`, `accept` and `max_bytes` (default 20 MB) are defined per kind in `spec/format`.

**Subfields** of composite kinds are derived in the index and never written: `range` has `.low .high .mid .span` (time ranges add `.start .end .dur`); `position` has `.from .to .delta .of .share .run`; `geo` has `.lat .lon .radius`; `file` has `.name .ext`; `quantity` has `.rate .entered`; `map` has `.<key>`; `link` reaches any field or computed field of the linked item plus `.slug .title`; the entry has `entry.when .start .end .dur .date .by .tags`.

**What is not a kind.** Domain kinds are deleted, not deferred (OD-18): affect (several `scale` fields), money (`quantity` in the currency dimension), place (`link` or `geo`), dose (`quantity` plus `link`). Others fold into existing kinds: `boolean` is `check` (an accepted alias), `percent` is a unit, an event has no value, a checklist is `choice` with `multiple`, a derived tracker is `log: false` with metrics, a one-row object is a child with `max_rows: 1`, and dense samples are a reserved sidecar.

### 4.3 Where a tracker declares its schema

| Key | Meaning |
|---|---|
| `value` | The positional field, written on the line without a name. Absent: entries have no positional value |
| `fields` | Named entry fields (`name=value` on the line, or block keys for long maps and lists) |
| `children` | Named row schemas, nested up to three levels below the entry (§4.4) |
| `computed`, `metrics` | Formulas per entry, and per day, period or now (§4.5) |
| `define` | Named expressions for this file (§4.5) |
| `option_sets`, `units` | Option lists and units for this file only (§5.3, §4.6) |
| `timing` | `point` (default) or `session` (entries are spans and get a timer). With `exclusive: true \| <word>` [v1], starting a session ends the running one in the tracker or the word's group at the same instant, as one batch (§4.7) |
| `cardinality` | `{max: N, per: day \| week \| month \| year}`, per partition; more is `cardinality_exceeded` (warning) |
| `entry_tags` | Tag groups, `open`, `intensity` |
| `valid` | A predicate each entry must satisfy; sugar for a `refuse` rule (§4.8). A failing `valid` refuses a managed write; a hand-written line is kept and badged |
| `log` | `false` makes a tracker that only computes from other trackers; a log folder is then `log_not_allowed` |

**Universal fields** any entry may carry: `dur` (a duration without start and end clocks), `pause` (paused spans of a session), `att` (attachment paths). Everything else is declared.

**Roles.** The engine and every surface read a tracker through its roles, never through its domain:

| Role | Key | Default when absent |
|---|---|---|
| Headline value | `primary: <path>` | `value`; else the first entry field or computed field of kind `quantity`, `count`, `duration` or `scale`; else the entry count. A `map` primary must name a key |
| Direction | `polarity: build \| limit \| neutral` | `build` |
| Stock or flow | `stock_flow: flow \| stock` | `stock` when the primary's reducer is `last` or `first`, else `flow`. Never inferred from the unit |
| Reducer | `aggregate` | The primary kind's default; `last` for stocks |
| Partitions | `combine: sum_of_lasts \| none`, `partition_by: <path>` | `sum_of_lasts` for stocks; no partition (§5.2) |

**Binding a line to the schema** (syntax is §3.5's): value words bind to `value`. A bare `[[slug]]` binds to the link field marked `positional: true`, or the only entry-level link field; with several and none positional, to the one whose `to` contains the slug; still ambiguous is `link_field_ambiguous`. `name=value` binds to a declared field, a universal field or a metadata token. An unknown name within edit distance 2 of a field is `field_unknown`; otherwise `field_unknown_newer`. When a tracker drops `value` and a named field lists `value` in its `former_names`, positional words on old lines bind to that field.

### 4.4 Nested rows

A tracker declares any number of named **children**; each child declares one kind of **row**. Child keys: `label`; `fields` (the field specs of §4.2, any kind except `tags`); `children` (rows inside rows, up to three levels below the entry); `computed` (§4.5); `min_rows` and `max_rows` (per parent list: per entry for a child of the entry, per parent row for a nested child; default 0 and 100, at most 1,000); `valid` (a predicate each row must satisfy); `rules` [v1 core] (per row, `warn` or `refuse` only, §4.8); `ordered` (row order is meaningful, default `true`); `aggregate`; `former_names` and `moved_from` (§4.9); and `line`, reserved for a declared shorthand row form (§3.10). There is no designated link key on a child; a row links to as many things as it has `link` fields.

- **Validation.** Per row: each key must be a field of that child, a unit key or a row provenance key; values are checked against their specs; `required` fields must be present from their `from` date; `min_rows` and `max_rows` hold. A row error excludes that row and badges the entry (`row_invalid`); the rest of the entry counts.
- **Unit keys.** A `quantity` or `duration` field with `unit_keys: true` may be written under a unit of its dimension instead of its name (`kg: 92.5`, `s: 45`). A unit key resolves to the only unit-keyed field of that dimension in the row, so one row may have several unit-keyed fields of different dimensions. Two keys resolving to one field are `field_unit_conflict`.
- **Row provenance.** Every row may carry `src`, `conf`, `rev` and `estimated` (a list of its guessed field paths), with the meanings of §3.6. Coverage counts estimated values as present, and narration says how many are estimated.
- **Aggregation up the levels.** A value in rows travels up four levels: rows → entry → day → period, with one reducer per level. `aggregate` names a reducer for a path, or a per-level pipeline (`{entry: mean, day: mean, period: mean}`, or `{entry: weighted_mean, weight: <path>}`). Each reducer has a fixed roll-up; the roll-ups and coverage rules are §6.4's.
- **Paths** name a value anywhere: `value`, a field, a row field, a map key, a linked item's field, a subfield, a computed field. Every key that takes a field takes a path: `primary`, `aggregate`, goal `field`, panel `field`, `group_by`, `records.of`, `partition_by`, `sources`, and `query_series` metrics. (`exercises.sets.reps` is a path in the Strength template.)
- **Row filters.** `where` is a predicate (§4.5), evaluated at the deepest level it mentions; it narrows everything below that level. A row predicate under an entry-level measure keeps entries where any row matches; `all(…)` asks for every row.
- **`group_by`** takes a path (lists and maps fan out to members and keys), `{path, weight}` with a weight expression, or `{expr}` (weekday, hour, month). Fan-out results carry `multi: true`, so a stacked chart never claims the groups add up to the total.

### 4.5 Computed fields, metrics and expressions

**Where a formula lives.** Two keys, six levels:

| Level | Key | Evaluated |
|---|---|---|
| Row | `children.<x>.computed.<name>` | Once per row |
| Entry | `computed.<name>` | Once per entry |
| Item | `computed.<name>` in a collection file | Once per item revision |
| Day | `metrics.<name>: {level: day, …}` | Once per logical day |
| Period | `metrics.<name>` (the default level) | Once per bucket asked for; per partition plus an `all` roll-up |
| Now | `metrics.<name>: {level: now, …}` | Once, as of today, for tiles, widgets and rules |

A formula is a string, or a map with `formula`, `unit` (checked against the inferred dimension), `precision`, `display`, `label`, `help`, `aggregate` and, for metrics, `level`. Computed values are never written to logs; they live in the index and in results, and every surface treats them like stored fields (§6.9).

**One expression language** serves formulas, predicates (`where`, filters, `share`), goal targets written as `"= …"`, schedule parameters and item snapshot scales. Its grammar is defined once, in `spec/format`. It has paths, row filters (`rows[pred]`), keyword arguments (`alpha: 0.1`), list literals, map literals (`{qty: 0, cost: 0 EUR}`, keys in the stored-map grammar) [v1 core], single-quoted strings, and unquoted quantity literals (`7700 kcal/kg`; `2 m` is two metres, `2 * m` multiplies by a field `m`). Units are checked dimensionally. Binary `+` and `-` need spaces, because slugs contain hyphens. `-2 ^ 2` is −4 and `^` is right-associative.

**Names in scope.** A bare name resolves to something in scope: in a row, its fields and computed fields, then a `define`, then a function; `parent.` is the containing row, `entry.` the entry, `<link>.` the linked item. In an entry, `value`, its fields, computed fields, universal fields and row collections. In metrics, this tracker's paths and metrics as series. `@slug` always means another tracker (`@slug[all]` and `@slug[for: …]` choose partitions, §5.2); `@self` names this tracker, and this partition in a partitioned context. `[...]` directly after `@slug` is always that partition selector; anything else there is `tsel_invalid`, whose fix is `entries(@slug)[pred]` [v1 core]. Inside a filter or a `by:`, `it` names the current element; `it` is reserved, and `entries`, `days` and `partitions` cannot be child names. Lexical scope holds in filters, `group` and the map functions: outer names stay visible and the innermost binding wins. A name that is both a field and a `define` is `name_shadowed`.

**The function catalogue** is closed and generic: operators plus 83 functions before the stress test, 100 with its [v1 core] additions and 112 with the [v1] second layer (`slot_time` and `bucket_open` came with the retest). This is the single home of the function names; signatures and one line each are in `spec/format`.

| Family | Functions |
|---|---|
| Operators | `+ - * / ^`, `== != < <= > >=`, `and or not`, `in`, `contains`; unit-aware; time arithmetic on dates, times and datetimes |
| Math (14 + 3) | `abs sign round floor ceil sqrt exp ln log10 pow min max clamp mod`; [v1 core] `sin cos atan2` (angles in the `angle` dimension; `tan`, `asin` and `acos` are standard defines, §4.10) |
| Logic (5) | `if case coalesce is_missing between` |
| Units (3) | `convert number quantity` |
| Choices and text (3 + 1) | `index len lower`; [v1 core] `format` (a pattern with `{0}` holes, shown with the display rules of §4.6) |
| Maps and lists (5) | `keys values pick map_where map_with` |
| Dates and times (14 + 4 + 2) | `today bucket_start bucket_end date weekday month year day_of_year hour minute days_between add_days add_months since`; [v1 core] `now date_of datetime clock` (`day_of_month` is a standard define); [v1] `next_date` (a bounded search, at most 366 days by default), `bucket_open` (whether the evaluated bucket is still open; scoped like `now`) |
| Reducers (21) | `sum count mean weighted_mean median percentile sd var spread first last mode distinct distinct_days distinct_ever union any all share share_of_options union_duration` (plus `min` and `max` over a collection) |
| Grouping (2) | `each group`; `each` also takes `days` and `partitions` [v1 core] |
| Collections (8) [v1 core] | `entries items dates sort slice recent position scan` |
| Series (14 + 1) | `sma ema delta rate lag cumsum ratio asof days_since last_entry count_since sum_since time_between eta` (and any reducer over the last `n` days); [v1] `value_on` (a day metric on another day, future days included) |
| Previous and next (1 + 1) | `prev`; [v1 core] `next` |
| Lookups (1) | `lookup` (by slug, or by a numeric or date key with interpolation) |
| Engine state (9) [v1] | `next_due is_due slot_state slot_time streak_current streak_longest goal_target goal_value goal_state`, and the path `<link>.state` |

**Collections** [v1 core] (UST 6.4 S1). One algebra serves every ordered sequence: a child's rows, entries (by instant, then ULID), days, dates, items, partitions and lists. `entries(@slug)` reads another tracker's entries, `items(c)` a collection's unarchived items, `dates(a, b)` a range of dates. `[pred]` filters and `.path` projects any collection; `sort` (stable, `null` last, several keys), `slice` (1-based, inclusive), `recent(c, n | duration)`, `position()` and `scan(c, init, step[, reset:])`, the general fold, return collections, and every reducer applies to the result. Reducers also take `entries:` and `within:` windows. In an entry or row formula, `each(entries)` is the history up to this entry, bounded at 1,000 entries and 366 days (`history_truncated`). `prev()` and `next()` also work within a parent's row list; `next()` reads stored fields only, and subfields derived from them (a position's `.delta`) count as stored.

**Kernel plus defines** [v1 core] (UST 6.4). A function enters the catalogue only if it cannot be a `define` over it: because it iterates, searches or sorts, evaluates an expression per element, reads engine state, or brings a new value type. Everything else many trackers need ships as data in the standard define pack (§4.10). A new generic function needs a decision record and fixtures. A domain function is never added: a `define` or a template formula expresses it.

**`define`** names a pure expression with parameters (`"pct(part, whole)": "if(whole > 0, part / whole, null)"`) in any tracker, collection, template or `registry.md`. A `define` cannot read fields by name; it may take a collection (`mean_lowest(c, k)`), but not an expression to evaluate per element. A define's body names no tracker or collection (`@slug`, `@self`, `entries(…)`, `items(…)`, a literal `lookup` collection, an engine-state read; `define_reads_data`): data reaches it only through parameters. Defines form a DAG (`define_cycle`), are measured bottom-up before use, and are compiled once and shared, never expanded as text. Scope: the file's own, then `registry.md`'s, then the standard define pack's; a file's define with a pack name shadows it there (`define_shadowed`, info), which is a protected change where a started goal version or a record reads the pack's (§7.6).

**Item snapshots.** A field with `snapshot: {from: <link field>, field: <item path>, scale: <expression>}` is filled at write time from the linked item, with `rev=` beside it (§3.6). A value the writer gives wins. Editing the item later never rewrites the past. Hand-written rows without the copy get `snapshot_missing` (info) with a fix. A computed field may also read a linked item live (`computed_reads_live_item`, info); item values that goals, schedules or records read resolve as of the judged day (§5.1).

**Safety.** The language is total. No I/O, no wall clock (`today()` and `now()` are the injected date and instant; `now()` is refused in entry, row and item formulas, `now_not_allowed`), no randomness, no loops, no recursion. Sizes are bounded before evaluation: at most 256 nodes of expanded size, four levels of metric-of-metric across trackers, no cycles (`formula_cycle`), and the caps of §4.9. Runtime problems give `null` with a reason, never a crash or a guessed zero. Text from entries is never evaluated. Sensitivity propagation and hidden references are §7.4's.

**Missing values and maps.** Logic is three-valued; arithmetic with `null` gives `null`; only `coalesce` turns `null` into a default. Computed map and group keys are values of any kind (a hyphenated slug, a number, a date, `null` shown as "(none)"); `pick(m, key)` reads any key, `.key` only keys in the stored-map grammar. Aggregates of maps work per key with coverage per key. A result with unit `%` is shown as a percentage, so a formula never multiplies by 100 itself (`formula_percent_doubled`).

**No builtins.** Every former domain calculation is a few lines of template formula, for example the Strength template's e1RM: `define: {"epley(w, r)": "w * (1 + r / 30)"}` and a row computed field that calls it. Evaluation order and dependency tracking are §6.9's.

**Readings the stress test settled** [v1 core]. The 35 places where two careful readers computed different values (UST 3, A01-A35) each have one rule in US 15.1 and a fixture in `spec/format` or `spec/engine`: among them, `weekday` is the ISO number (Monday 1) and `index` stays 0-based, `prev()` chains are allowed, filters keep only true, `sd` is the sample statistic, `between` is inclusive, `mod` is floored, and a formula may return text, a date or a boolean.

### 4.6 Units

- **The registry is data.** `spec/format/units.json` holds dimensions and units with exact rational factors pinned to the format version. Code knows unit algebra, not unit lists. Dimensions: the SI base dimensions (mass, length, time, temperature, amount of substance, electric current, luminous intensity), information, angle, dimensionless, currency, and named counts. Derived units compose (`mg/dL`, `kg/m^2`, `L/100km`); named derived units such as `L`, `J`, `kcal`, `Wh`, `Pa`, `mmHg` and `pp` (percentage points, dimensionless, factor 0.01) [v1 core] are data entries. Unit IDs are case-sensitive; accepted aliases give `unit_alias` (info).
- **Named counts.** Each count unit a person defines is its own dimension, so values in different count units are never added together (`count_units_mixed`).
- **Affine dimensions** (temperature) add only as differences (`temperature_affine`); their fields average and never sum. Inside a compound unit an affine unit stands for a difference and converts by its factor only: `100 degC/h` is `180 degF/h` [v1 core].
- **Any unit string in a definition.** An unknown unit ID in a definition becomes a new count-like unit of that file (`unit_new`, info); one within edit distance 1 of a known unit is `unit_unknown` with the suggestion. Entries never create units: an unknown unit in an entry is `unit_unknown` (error), so a typo never becomes data.
- **Custom units in three scopes:** a tracker or collection's `units:`, an item's `units:` (with `item_units: true`, §5.1), and `registry.md` (the global scope, §5.3). A definition is a scaled unit (`"250 mL"`) or a new dimension (`{dimension: count, label: …}`). The most specific scope wins; redefining a registry unit is `unit_redefined`.
- **Conversions between dimensions** hold only where declared: `convert: {"1 mL": "1.03 g"}` on an item, a field, a tracker or collection, or `registry.md`. The engine converts across dimensions only through a declared pair (`convert_missing`).
- **Currency** is a variable-rate dimension. An amount in another currency than its field's unit carries its rate, written `@<rate>` and stored with the entry; rates are never fetched (OD-17). A foreign amount without a rate is `rate_missing` (warning): it counts in its own currency and coverage says so. Each currency carries its ISO 4217 minor unit, and a rate-converted amount is held at it per entry [v1 core]. Any custom dimension may be declared `variable: true`.
- **Values are stored as entered.** Files keep the number and unit as written; the canonical value is derived in the index. A bare number is in the field's unit in force on that date, because unit and default changes are dated (§4.9).
- **Display.** The display unit comes from the field's `display`, then the tracker's `view.display_unit`, then the per-dimension settings (§10.5), with `units.system` filling `auto`. Formats: `decimal`, `h:mm`, `m:ss`, `h:mm:ss`, `percent`. Inverse display shows any quotient per a reference amount (`display: {per: "500 m", format: "m:ss"}`), or a speed as time per length and back.
- **Unit diagnostics** (`unit_new`, `unit_unknown`, `unit_dimension_mismatch`, `unit_alias`, `unit_redefined`, `convert_missing`, `rate_missing`, `rate_redundant`, `temperature_affine`, `formula_unit_mismatch`, `count_units_mixed`, `unit_suffix_unknown`, `default_unit_missing`) are in `diagnostics.json` (§3.11).

### 4.7 Actions

An **action** is one of a tracker's one-tap writes, declared under `actions:` with a stable `id`. This is the single home of actions; where they appear is §9's (the menu's Today rows §9.4, widgets §9.12, controls and intents §9.13).

| Key | Meaning |
|---|---|
| `id` | Stable identity: a slug unique in the tracker, minted when absent and never reused. Surfaces store `(tracker id, action id)` |
| `label` | Button text, at most 16 characters on widgets and controls |
| `value`, `fields`, `children`, `tags`, `note` | The parts of the entry the action writes; missing parts take defaults or the clock |
| `for` | A partition value, or a list (one entry per value) |
| `entries` | Up to 8 entries written as one batch with one undo |
| `repeat` | Copy the last entry (or the last matching `where`, or the last for the same partition) without its ID, time, provenance or note. `scale` and `text` fields are not copied unless listed in `keep`; `except` leaves out more; item snapshots are refilled from the item's current revision |
| `start` | `true` or `{max: <duration>}`: start a session timer, stopped automatically after `max`. `{switch: true}` [v1] also ends the running session of this tracker or its `exclusive` group at the same instant, in one batch with one undo |
| `toggle` | A second tap on the same day removes the entry this action wrote today, as a tombstone |
| `pending` | Write the entry pending |

- **Derived actions.** When a tracker declares none, actions are derived from its primary and schema: presets become buttons, a `check` gets a toggle, a session gets start and stop, a `choice multiple` with at most 6 options gets one toggle per option, a partitioned tracker gets buttons for its due or most recent values, an occurrence gets "Log now". The derivation table is in `spec/format`.
- **The one-tap rule.** An action logs in one tap only if the entry it writes passes every check the app would make: every `required` field at every level has a value (from the action, a default, `repeat` or the clock), each value is valid, row bounds and `valid` predicates hold, and `cardinality` is not yet reached. It is checked when the action is defined (`action_not_one_tap`, info, with the reason) and again whenever widget snapshots are built, which carry the result (§9.12). Anything else opens the quick-log panel prefilled, never a guess.
- **Stable ids.** A configured button never logs something else: reordering or relabelling actions keeps their ids, and a removed action shows "Action removed · Choose another" instead of falling back to another action.
- **Related keys:** `quick_log` (which fields the quick-log panel shows first), `widget_controls: normal | data_free | none` (whether actions appear on widgets and controls), `reminders: {ignore_quiet_hours: true}` (the only reminder key in a tracker file; §9.14).
- **Sensitive trackers.** `widget_controls: data_free` shows a sensitive tracker's actions with only a label the person writes. It is opt-in, off by default, and a protected change (OD-25; §7.4, §7.6).
- **Limits:** 16 actions per tracker, 8 entries per action.

### 4.8 Judgement keys

The YAML vocabulary only. What each key means and how it is computed is §6's (goals §6.5, schedules §6.6, streaks §6.7, the consistency score §6.8, records and effects §6.10, rules §6.11).

| Key | Vocabulary |
|---|---|
| `goals` | A map of goal name → list of versions. Per version: `from` (required), `period`, `measure: value \| entries \| days \| distinct \| slope \| min_gap` (with `universe` for `distinct`, a collection or an `items()` expression; `days_meeting` for `days`; `per` for `slope`), `field` (a path, computed field or metric), `expr`, `value_of`, `where`, `for`, exactly one of `at_least \| at_most \| exactly \| between: [a, b]` (a number, a quoted quantity, or `"= <expression>"`), `partial_credit`, `by`, `start_value`, `note`; [v1 core] `scope: pooled`, `warn_at: <fraction>`, `week_start`, `year_start`, `anchor` |
| `schedule` | A list of versions. Per version: `from` and one frequency: `daily`, `weekdays: [mon, …]`, `count` with `per: week \| month`, `every_days`, or `after_last: <duration>` (alias `after_last_days`) with `or_usage: {path, every}`; [v1] `due: "<predicate over d>"` or `on_each: {of, date, open_while?, label?}`. Modifiers: `at: [<clock>, …]` with `window_minutes`, `for`, expression parameters (`"= …"`), `due_window_days`, `optional`, `paused`, `satisfied: <predicate>`; [v1] `while: "<predicate over d>"` (over the slot instant `t` too on `at:` versions), `lead: <duration>`, `open_while: "<predicate>"` on every version |
| `streak` | `enabled` (default `false`), `unit`, `threshold: any \| goal:<name> \| "= <predicate>"`, `skip`, `excused`, `freezes`, `grace_days`, `never_miss_twice` |
| `consistency` | `half_life_days: auto` |
| `records` | A list of `{of, best: max \| min, group_by?, where?, level?, for_each?, label?}` |
| `excusable` | `true \| false` |
| `effects` | `kind`, `until`, `scope` (paths naming each part), `map` (value → `mark \| segment \| exclude \| excuse`), `max_backdate_days` (default 14) |
| `rules` [v1 core] | A list of `{id, on: entry \| day \| now, when: <predicate>, then: notify \| warn \| refuse \| stop (or a list), say, per: partition \| all, for_each, after, unless, repeat, urgent}`; `say` takes `{<expression>}` holes; `to` is reserved [v1.x]. Rules may sit on a child spec, per row, with `warn` or `refuse` only |
| `alerts` | Sugar for rules with `then: notify`; `valid` is sugar for `refuse`, goal `warn_at` and schedule `lead` for `notify` rules (§6.11) |

- **Reserved:** goal `variants` and `baseline`, and challenge `slots` (§3.10).
- **Limits:** 16 goals per tracker and 100 versions per goal; 32 records and 32 values per `for_each`; 16 rules, alerts included, and 32 instances per rule's `for_each`.
- Past goal and schedule versions and `effects` are protected (§7.6). Agents' backdated or unscoped effect entries are pending (§7.5).

### 4.9 Changing the schema later, and limits

People and agents can add or change fields on any tracker at any time (OD-18). Old lines keep their meaning without being rewritten.

| Change | How | Old lines |
|---|---|---|
| Add a field, at any level | A new key, with optional `from: <date>` | Simply lack it. Coverage counts only entries on or after `from` |
| Rename a field, child, option or map key | Keep the old name: `former_names`, `former_options`, `key_aliases` | Parse through the former name (info diagnostics). Paths in other files resolve too; `tracker_update` reports `touched` and `needs_fix` files (§8.3) |
| Positional value to a named field | `former_names: [value]` on the field | Bind to the named field |
| Entry field to a row field | `moved_from: <field>` on the child | The old entry field reads as one row |
| Retire | `retired: <date>`, `retired_options` | Still parse and count; new values after the date are `field_retired` (warning) |
| Remove | Only when no live line uses it (`fields_in_use`, fix: retire it) | — |
| Widen | `count` → `quantity` of the same unit, more options, wider bounds, a single value → `list`, more link targets | Stay valid |
| Narrow | Smaller bounds, `required: true` | Checked against existing lines; refused unless `required` gets a `from` date |
| Change `unit` or `default` | Always dated: writers append `{until: <date>, unit: <old>, default: <old>}` to the field's `was` | Lines before the date keep the old unit and default |
| Change kind incompatibly | Refused (`kind_change_refused`). Create a new field or a `continues:` tracker, or ask for a rewrite (`edit_past_entries`) | Unchanged |
| Change presentation (`primary`, `actions`, `quick_log`, labels, colours, `view`) | Edit | Not a meaning change |

- **Revision and digest.** A schema digest over the meaning-bearing keys (`value`, `fields`, `children`, `computed`, `metrics`, `define`, `units`, `option_sets`, `aggregate`, `stock_flow`, `combine`, `polarity`, `partition_by`, `day`, `timing`, `cardinality`, `entry_tags`, `effects`, `records`, `sources`, `goals`, `schedule`, `rules`, `week_start`, `year_start`, `exclusive`, with defaults materialised) detects meaning changes. A digest change bumps `revision` and adds a `changes` entry `{revision, date, note}`; otherwise `definition_meaning_changed` (warning). Schema operations (§8.3) write both.
- **Former names are never reused**, so old lines never become ambiguous.
- **Which changes are protected** is §7.6's one list. A dated unit or default change made by a managed write changes no past value and is not protected; an undated one by hand is.
- Splitting and merging trackers (`tracker_split`, `tracker_merge`) are reserved (§3.10).

**Limits.** Every number lives in `spec/format/limits.json`. The main ones:

| Limit | Value | Code |
|---|---|---|
| Fields per level; in the whole tracker (all levels, computed included) | 64; 256 | `schema_too_large` |
| Child levels below the entry | 3 | `schema_too_deep` |
| Rows per child list | `max_rows`, default 100, at most 1,000 | `block_too_large` |
| One-line leaf row | 160 characters and 8 nested keys, then block style | (writer rule, §3.5) |
| Map keys per value; list members | 256; `max_items`, default 64, at most 1,000 | `map_too_large`, `list_too_long` |
| Formula size, defines expanded | 256 nodes | `formula_too_complex` |
| `define`s per file | 32 | `schema_too_large` |
| Entry block; frontmatter | 64 KiB each | `block_too_large`, `frontmatter_too_large` |
| Line; note | 4 KiB; 1,000 characters | `line_too_long`, `note_too_long` |
| Log file | warning at 1 MiB; error at 8 MiB or 20,000 entries | `file_large`; `file_too_large` |
| Groups in one `group_by` result; buckets per query metric; rows visited per evaluation | 10,000; 1,000; 5,000,000 | truncated with narration; `invalid_arguments`; `query_too_large` |
| Dates | 1900-01-01 to 2199-12-31 | `date_out_of_range` |
| Elements one `sort` orders after filters (other collection operators stream within the rows-visited cap); dates in one `dates()`; days one `next_date` searches | 10,000 (never truncated: a truncated sort is a wrong answer); 3,660; at most 3,660, default 366 | `query_too_large`; `invalid_arguments` |
| History an entry or row formula sees; future days evaluated over planned entries, a panel's `ahead` included; how long an `open_while` occurrence stays open | the last 1,000 entries and 366 days; 366 days after today; 366 days | `history_truncated` (info); `invalid_arguments` or `panel_invalid`; closed as missed |

### 4.10 The standard define pack

[v1 core] (UST 6.4, kernel plus shipped defines.) Unicord ships one file of generic `define`s as data: `spec/format/defines/standard.md`, a registry-shaped file holding only `define:`. It is in scope in every file after the file's own and `registry.md`'s defines (§4.5), so templates and agents use `mean_lowest` or `is_nth_weekday` without copying them, and a person reads every body in the app's function list and in `guidance_get`.

- **Generic only.** Every name and body is about numbers, dates, collections, maps or `geo` values. No calendar, sport, religious, medical or financial rule is in it; those are defines in templates (a holiday list is a collection a template ships). The domain-word test covers the whole file (§4.1).
- **Kernel only.** Each body uses catalogue functions and earlier pack defines, fits 256 nodes and has fixtures. A slow body is fixed by an engine optimisation, never by a new function with the same meaning.
- **Bodies never change.** A released body is frozen with the format version; a correction ships under a new name and the old one stays (`define_deprecated`, info). New defines may come in any release, without code.
- **Parameters, not settings.** Nothing in it reads settings or tracker keys: the week start, the days off and the anchor are parameters.

**Initial contents, about 50 defines** (bodies in US 5.10): date helpers (`day_of_month`, `weekday_name`, `is_weekend`, `start_of_week`, `start_of_month`, `end_of_month`, `start_of_year`, `end_of_year`, `month_index`, `months_between`, `years_between`, `iso_year`, `iso_week`, `minutes_of_day`, `overlap_days`, `is_workday`, `workdays_between`); calendar rules (`weekday_on_or_after`, `weekday_on_or_before`, `nth_weekday` with its helper `nth_weekday_any`, `is_nth_weekday`, `is_last_workday`, `is_every_weeks`, `is_every_months`, `is_yearly`); order statistics and ranks (`lowest`, `highest`, `nth_smallest`, `nth_largest`, `sum_lowest`, `mean_lowest`, `sum_highest`, `mean_highest`, `trimmed_mean`, `rank_asc`, `rank_desc`); maps and collections (`argmax`, `argmin`, `unseen`); math (`tan`, `asin`, `acos`, `pct`, `pi`, `hav`, `distance`). `next_workday` and `add_workdays` use `next_date` and are [v1]. A schedule uses them in a `due:` predicate: "the second Tuesday" is `due: "is_nth_weekday(d, 2, 2)"`.

## 5. Library collections and templates

### 5.1 Collections and items

- **A collection** is a set of things entries link to, defined by the person or a template. `library/<collection>.md` (`type: collection`) declares its schema with the same grammar as trackers: `fields`, `children`, `computed`, `define`, `option_sets`, `units`, `convert`. It also carries identity keys, `item_title` (the singular display name), `item_units` (whether items may declare their own units), `sensitivity` (a floor for its items and for entries that link them), `revision`, `changes` and `template`.
- **Items** live in `library/<collection>/<slug>.md` (`type: library`, `collection: <name>`, matching the folder; `item_collection_mismatch` otherwise). The collection's fields are top-level frontmatter keys. Reserved item keys: `unicord type collection id name former_names title aliases tags cssclasses metadata archived parent revision sensitivity source conf units convert was`. An item's `revision` increases when a value item snapshots copy changes. `parent` links items into a hierarchy that aggregates can roll up through.
- **No collection is built in.** Templates bring collections, and optionally their items, as files copied on use (§5.7).
- **Linking.** A `link` field's `to:` names one or more collections; resolution follows §3.3, restricted to the targets. Lines write `[[slug]]`; rows write the bare slug. `to: tracker` links a tracker; `to: entry` links one entry (§3.5).
- **Unknown item keys** follow the two tiers of §3.3; the warning offers the fix "add this key to the collection" (`collection_update`), so a fact an agent found is not lost.
- **Item units and conversions.** With `item_units: true`, an item may declare `units:` and `convert:` that hold only for it. A quantity field beside a link to that item accepts them as if they were registry units; `units_from` names the link when a row has several (§4.6).
- **Computed fields and children on items.** Item computed fields are recomputed from the item's current values. Item children are block-style lists in the frontmatter, validated like rows.
- **Judged item values are dated.** When an item value that a started goal, schedule or record reads changes, the managed write appends the old value to the item's `was: [{until: <date>, <field>: <old>}]`, so past days keep their verdicts. A backdated change or a hand edit without the `was` entry is protected (§7.6).
- **Search.** `library_find` searches the person's own collections only. There is no built-in catalogue and no online lookup (OD-17).

### 5.2 Partitions, lifecycles and universes

**Partitions.** `partition_by: <path>` on a link, choice or text field makes one tracker track many things. The tracker's history is judged per partition value, plus an `all` roll-up.

- **Per value:** schedules, goals, streaks, consistency and `cardinality`. Versions may carry `for: <value or list>`. Schedule parameters may be expressions over the partition's linked item (`"= <link>.<field>"`). A goal without `for` applies to each value; the tracker-level verdict is "n of m met"; `scope: pooled` [v1 core] judges it once over every value instead. Metrics and `prev()` run per value, with the partition field's name bound to the value's item even in a bucket with no entries, plus the `all` roll-up (`rollup: recompute` by default, or a reducer over the per-value results). Stocks combine across values by `combine: sum_of_lasts` (the default for stocks) or `none`.
- **Which values exist:** for a link, the target collections' unarchived items; for a choice, its options; for text, the values seen in entries. Entries without a value form the partition `(none)`, with `partition_missing` (info) and a fix that assigns them.
- **Display:** panels default to `group_by` the partition; Today shows one row per due value.

**Binding across trackers.** When a formula, schedule parameter or goal target is evaluated for one partition value, `@other` binds to the same value if `other` is partitioned by a field over the same collection or option set. `@other[all]` reads the whole series; `@other[for: <expr>]` names the value.

**Lifecycles.** A `choice` field with `state_of: <link field>` and `terminal: [options]` is the lifecycle of the linked item (or linked entry). The engine derives each item's current state and its runs from entries, so item files never change as the person logs. Goals count items with `measure: distinct` and a `where` predicate on the state.

**Universes and firsts.** A goal's `universe` names any collection or an `items()` expression [v1 core]; the result reads "37 of 195, plus 1 not in the list". `distinct_ever` counts first occurrences of any path, including a linked item's field. A list to complete is a collection a template brings as files.

### 5.3 The registry

- **`registry.md`** (`type: registry`) at the root holds only generic, person-owned definitions: global `units`, `convert`, `option_sets` and `define`s. It ships in v1.
- **Units** here are the global scope of the three unit scopes (§4.6). Redefining a built-in unit in `registry.md` is an error.
- **Option sets** are shared lists any tracker or collection references as `options: $<set>`. A file's own `option_sets` win (`option_set_shadowed`, info).
- **Global `define`s** are measured and shared like a file's own (§4.5), and visible to every file.
- **Writers:** MCP `registry_update` (`define` access) [v1 core], template use (a template's `registry:` section is merged in; an existing entry with a different definition is kept and reported), and hand edits.
- **The standard define pack** is not the registry: it ships in the app, read-only, and the registry's defines shadow it (§4.10).

### 5.4 Templates

- **A template is a plain file in the same schema.** `type: template` wraps exactly one tracker, collection or dashboard definition, named by `of:` and placed under the matching key (`tracker:`, `collection:` or `dashboard:`). The wrapped definition is written exactly as it will be used, minus `id`, `name` and `created`, which are minted on use.
- **Template keys:** `name`, `title`, `summary`, `icon` (gallery identity); `version` (increases when the template changes; trackers made from older versions are not affected); `pack` (the gallery group); `requires` (other templates used with it, usually collection templates; a collection template may carry `items:`); `params` (values asked for on use, each a field spec, referenced as `{{name}}`; `{{created}}` and `{{today}}` are always available); `examples` (two or more log lines, with row blocks when the tracker has children); `panels` (a tracker template's panels, written as §5.7 says); `registry` (global units, conversions, option sets or defines to merge into `registry.md` on use). The body is copied as the new definition's body.
- **Defines.** A template may call the standard define pack (§4.10) without copying it, so a calendar or ranking rule is one line in its file. Domain constants and named conventions stay in the template's own `define`s and collections, never in the pack.
- **Switches and optional params.** A `check` param is bound as `true` or `false`; `only_if: "{{name}}"` on any mapping of the definition or its panels writes that mapping only when the condition holds (conditions combine with `and` and `or`, M0.22), which is how a template's More options turn fields, goals, actions, panels and the streak on. A param with `required: false` may be left empty, leaving out what it fills; a `list` param binds as a sequence; a `date` param's default may be the day of use (`spec/format/template.md`). **Asked only when, and presets:** `ask_if` asks a param only while a condition on an earlier one holds, so a switch reveals the value it needs (a schedule's weekdays, a goal's direction); a param not asked is empty. `presets` names starting points over a template, listed as `<template>#<preset>` under their template (§9.9) with their values in place of the defaults; a use of one records the template (`spec/format/template.md`).
- **Typed substitution.** A param value is validated against its spec and inserted as a literal of its kind, never as text. Inside a formula, `{{name}}` may stand only where a literal may, and a `text` param may not appear in a formula at all (`template_param_in_formula`). A supplied value can never add expression text.
- **Templates are not the person's data**, except custom ones (OD-19, OD-20). Built-in templates live in the app bundle; custom templates live in `templates/` (§5.6).
- **Where templates are found:** first-run Setup (§9.15); agents through MCP (`template_list`, `template_show`, and `tracker_create` from a template, §8.3); and the Templates gallery from the menu's "Templates…" (§9.9) (OD-19). All three list the same templates.
- **A pack is a group of templates in the gallery.** A built-in pack is a folder with a `pack.md` (`type: pack`, `title`, `summary`, `icon`, `order`); a custom template joins a group with `pack:`. There is no install step and no separate "starter pack" concept (OD-19).

Example (a built-in template, `Templates/habits/daily-habit.md`):

```markdown
---
unicord: 1
type: template
name: daily-habit
title: Daily habit
version: 1
pack: habits
of: tracker
tracker:
  icon: check-square
  value: {kind: check}
  polarity: build
  schedule:
    - {from: "{{created}}", daily: true}
  streak: {enabled: false}
  consistency: {half_life_days: auto}
examples:
  - "- 07:10 done"
  - "- skipped #travel"
---
A yes/no habit with a daily schedule, consistency score and no streak (turn the streak on if the person asks).
```

### 5.5 Built-in templates

Twenty-three built-in templates are planned in five packs, about health and daily habits (OD-100, replacing OD-43; widened by OD-101); `templates/` holds the ones built so far. No template moved when the packs grew, so every `<pack>/<name>` a tracker records still resolves:

| Pack | Templates |
|---|---|
| Health | Water, Sleep, Weight, Exercise, Mood, Medication, Caffeine & alcohol, Food, Steps, Fasting |
| Vitals | Blood pressure, Blood sugar, A reading each day |
| Body | Symptoms, Period, Migraine & headache, Digestion |
| Mind | Daily questions, Thought record |
| Habits | Daily habit, with Meditation, Reading and Journal as its presets, Quit or cut down, Routine, Every so often |

- **Barebones first.** Each asks one or two obvious questions on use and logs its basic entry in one tap; every richer option is a switch under More options, off by default, that turns on the fields, goals, actions and panels it governs (§5.4). What the templates cannot express is a follow-up to the format, engine or service, never a workaround in a template. Every template, the first eleven included, keeps its depth behind More options and its presets (OD-101); a template's presets, about 60 in all, are "Start from" choices in its detail view, never items of the grid (§9.9). Each makes sense from its name and asks only obvious questions.
- **Streaks** (OD-100): every template carries a streak that forgives (a skipped or excused unit pauses it, one missed unit after a satisfied one is forgiven, and the best run is kept). The person turns it on with the Show a streak switch; it is on by default only on Daily habit, Quit or cut down and Routine (OD-106), off on Every so often, and off on the Meditation preset, which shows its totals instead. **Goals that judge a direction** (owner decision, 2026-12-26): Weight's optional goal asks whether the person is going down to it, up to it or staying near it within a range either side, in neutral words, and judges each day by that.

- **Read-only.** Built-ins ship in `Unicord.app/Contents/Resources/Templates/<pack>/<name>.md` and are identified as `<pack>/<name>@<version>` (OD-19). Editing one saves a custom copy (§5.6).
- **They are data.** A built-in template can ship in any release, without code changes.
- **Source.** The files live in the repository's `templates/<pack>/` and are copied into the bundle at build time.
- **Merge rule.** Built-in template changes merge on green, provided each template passes §5.8 (§12.6).
- **Sensitive by default for Medication, Symptoms and Period** (OD-100, OD-102): their trackers are `sensitivity: sensitive` (§7.4); the others are not, the new ones and Quit's presets included, and neither is Medication's Supplements preset. Any tracker can be marked sensitive later.
- **Keep it private** (OD-102): the Use sheet shows one "Keep it private" switch, off by default, for every template whose tracker is not already sensitive. It applies the `sensitivity: sensitive` patch of §5.7, so templates do not declare it, and a quitting preset or a Thought record can start private.
- **No medical claims** (OD-101): no category labels on blood pressure or blood sugar readings, no HbA1c, no fasting stages, no fertile window or ovulation estimate, no dose curves, overuse warnings or risk scores, and no claim that a worksheet worked. A reading is judged only against the person's own range or target. A prediction is labelled as an average: "Next period, on average" is a range in words, shown after 3 cycles, and shaded on the calendar once `ahead` exists (§9.11). Period's fertility signs are charts only. No questionnaire with severity bands (PHQ-9, GAD-7) is built in; an agent writes one on request.
- **Conventions the templates write** (OD-101): Steps asks for 8,000 a day, judged by the day, with a "Judge by the week" switch; Weight is in kg or lb, and stones wait for compound display (§3.10); e1RM is the Epley formula, labelled "estimated one-rep max", written in the template; Routine keeps within the derived-toggle cap of 6 steps (a longer routine splits in two or logs from quick-log); Medication's reminders, when its Remind me switch is on, repeat every 30 minutes until ticked (§9.14).
- **Left out** (OD-101): a caffeine "left at bedtime" estimate; dose-change markers, hour-of-day buckets, sleep timeline bands, a scatter chart and a "Keep on this Mac" switch, which stay v1.x; the doctor summary and exports, which come with M4 (§13.8); lagged splits ("pain on the days after a food").
- **The count.** Twenty-three tracker templates and no collection templates. The 30 worked examples of US 11 stay the format's worked library (§3.12), not built-in templates. Which templates ship is data and follows OD-100 and OD-101.

### 5.6 Custom templates

- **Location.** `templates/<slug>.md` in the data folder, in the same form as a built-in plus a UUID `id` (OD-20). The watcher watches `templates/` (§2.5).
- **In the gallery** custom templates are listed first and marked "Custom" (OD-20).
- **Editing a built-in** saves an edited copy as a custom template, because built-ins ship read-only (OD-20).
- **People** create custom templates in the template editor or with "Save as template" on a tracker (§9.8).
- **Agents** create and update them with `template_update`, which takes a `definition`, `from_tracker` or `from_collection`, supports `dry_run`, and needs `define` access (§8.3). Updating a built-in with `create: true` saves a custom copy.

### 5.7 Using a template

Using a template (the gallery's "Use", a Setup choice, or `tracker_create({template, params, patch, panels_to?})`) is one managed batch, undoable as one unit:

1. **Resolve `requires`.** A required collection that already exists with a compatible schema is reused: every field the template declares exists with the same kind, a unit of the same dimension and, for choices, a superset of the options. Otherwise a new name is picked (`name_unavailable`, with suggestions). Template items are copied on use; `library_find` never searches a template that has not been used.
2. **Fill `params`**, mint `id`, `name` and `created`, and apply the optional `patch` (any change of §4.9). A patch is how a template is adapted on use.
3. **Write ordinary files the person owns:** the tracker in `trackers/`, any collections and items in `library/`, `registry:` entries merged into `registry.md` (§5.3), and the template's `settings:` values, bound from its params, under `trackers.<slug>.` in `unicord.yaml` (OD-104; §9.14).
4. **Record provenance only:** `template: <pack>/<name>@<version>`. After use there is no tie to the template in either direction (OD-19).

**Dashboard panels a template brings** are written only to a dashboard someone chose (OD-21):
- **Through MCP**, only with `panels_to` (a dashboard name, or `{create: <title>}` after the agent asked the person). Otherwise they come back as `panels_offered` (§8.3).
- **In the app**, "Use" shows where they go before the person confirms: on by default, to the dashboard "My trackers" (`my-trackers`), else the menu's first dashboard, else a new "My trackers" made by this use; the person may pick another dashboard or switch the panels off (§9.9). New panels are appended. A dashboard the person deleted is never made again silently: the next use shows that it will be made, and the person can switch that off.
- A dashboard created this way when none existed is the first one, so the menu then shows it (§9.4).
- **A panel that names another template** (`{template: <pack>/<name>}`) resolves on use to the newest tracker made from that template, and is left out when there is none. Either side offers it, so using Sleep after Caffeine & alcohol brings their overlay too; no live link follows a tracker made later (OD-103).

### 5.8 Keeping templates honest

- **Every built-in template is a CI fixture**, and so are the worked examples of §3.12. The checks below run once the code exists: loading from M1.2, parsing examples from M1.3, computed values from M1.8.
- **It loads with an empty catalogue** (§4.1): it uses nothing but the general schema and the standard define pack. There is no escape hatch: a template may never use a key that is not in the schema.
- **Its `examples` parse** against its own schema with zero errors and give the computed values written in its fixture file.
- **Its `params` are typed** and checked on use (§5.4).
- **The eval** includes adapting a template with a `patch` and writing a tracker no template covers (§12.4).
- **The domain-word test** ensures no Swift code can special-case a template's names (§4.1).

## 6. Engine

`UnicordEngine` turns entries into numbers, states and sentences. It owns the meaning of every judgement key whose vocabulary §4.8 lists, and the period and stat vocabularies that panels use (§9.11). Nothing in it knows what a tracker is about: it reads field kinds, roles and declared keys (OD-18).

### 6.1 Purity, inputs and API

- **Pure.** The engine takes rows, definitions, the few settings it reads, an injected clock and an injected zone. It has no file system, wall clock, locale or network, and it builds and tests on Linux (§2.2). (TB row 49)
- **Integer days.** Period maths uses day numbers (days since 1970-01-01) and UTC millisecond instants. Each entry carries the logical day of the heading it sits under (§3.5), and the engine never recomputes it from the instant. Civil dates use the public-domain days-from-civil algorithm, identical on Linux and macOS. Iteration order is fixed (logical day, instant, ULID, row order), so fixtures compare exactly.
- **One input port.** The engine reads through one protocol, `EngineData`: a parsed definition with defaults filled in, per-path day roll-ups for a range, entries with their rows and computed values for a range, effects for a range, an item with its dated values, and a per-tracker generation counter. `UnicordStore` implements it over the index (§2.5). Tests implement it in memory from fixture folders parsed by `UnicordFormat`, so every engine fixture also runs the real parser.
- **Calls.** `series` (buckets, stats, coverage, comparison, explanation), `today` (§6.6), `goal`, `streak`, `consistency`, `records`, `firsts`, `evaluate` (one formula over one bucket), `rules` (the rules due at an evaluation point, with their edge state passed in, §6.11) and `correlate` (OD-44; §6.11). `series` and `evaluate` take `as_of` for projected days [v1] (§6.6). Three pure helpers, `eligible`, `selectSources` and `split`, are called by the store's roll-up builder, so the index and the engine share one definition of each.
- **How `query_series` maps.** Each metric `{tracker, path | expr, stat, where?, group_by?}` is one `series` call. `stat` is any reducer of §4.5, or `streak`, `consistency`, `records`, `firsts` or `pace`. `goals` and `streaks` add `goal`, `streak` and `consistency` calls; `explain: true` adds the trace of §6.10. `tracker_list` takes `today` and goal states from `today` and `goal`; `dashboard_show` and widget snapshots resolve each panel through `series`; `entry_record` returns `computed` and `coverage` from `evaluate` (§8.5).
- **No incremental engine state.** History-dependent results (streaks, scores, records, firsts, series functions) are recomputed from the index's per-day roll-ups on each call. Stored checkpoints would need invalidation after every backfill, migrations and tests. Each process keeps an LRU memo of 32 MB, keyed by the call, its arguments, the generation and definition digest of every tracker it read, the settings it reads and each tracker's logical today. The store's dependency index (§6.9) decides which generations a change bumps. At each rollover the app recomputes Today and open buckets only. If S-3 shows recomputation too slow, the fallback is in-memory month checkpoints, never on disk. Budgets are §12.3's.
- **Constants.** `engine.*` values (the half-life bounds, the 28-day pace window, score thresholds, the correlation lag limit) are fixed constants in v1, not settings. (TB row 60) The five OD-22 rules are settings (§10.5): for the consistency score, the setting chooses `auto` or a fixed half-life, and the bounds stay constants.
- **Fixtures.** Engine fixtures live in `spec/engine` (not gated; changed expectations are listed in the PR body). Each case runs a fixture folder through the parser into the in-memory port. ENG's requests F-1..F-10 and I-1..I-5 are listed there as accepted or rejected before M1 (§13.2).

### 6.2 Time and the logical day

- **The logical day** D of a tracker is the window from D at the rollover to D+1 at the rollover. The rollover is the tracker's `day.rollover`, else `time.day_starts_at` (default `"04:00"`, OD-13). Rollover and zone come from the `tz` and `rollover` copied into the log file that holds D (§3.5). For a day with no log file yet, the engine uses what a write at that moment would use.
- **Each tracker has its own today.** Trackers with different rollovers can be on different days for a few hours. Every surface shows each tracker's own today and never forces one boundary on all of them.
- **Attribution** is fixed at write time by the heading an entry goes under, using `day.attribute_to`: `start` (default), `end`, or `split`. `split` divides a session across the logical days it crosses, by active time with pauses removed, in exact millisecond shares; the last day takes the remainder. A session that crosses midnight but not the rollover never splits.
- **Clocks.** A clock without an offset under a heading resolves inside that logical day's window. A clock with an explicit offset names its own instant, which may fall outside that window; its entry still counts toward the heading's day. A `time` field or a time range inside an entry resolves to the instant nearest the entry's own span, so a time just before midnight inside an entry that ends the next morning belongs to that entry. (TB 4.1; US 2.1)
- **Zone.** The device's current zone decides today and the logical date of a new entry (`time.logical_day_zone: where_you_are`, OD-22). While travelling, writers add explicit offsets to clocks. Days shortened, lengthened or repeated by travel need no zone history: a day is a set of entries, not a number of hours.
- **Daylight saving time.** A duration is end minus start minus pauses. A logical day is 23, 24 or 25 hours long. A rollover or an `at:` slot inside a spring gap moves to the first instant after the gap; inside an autumn overlap it takes the earlier instant. Fixtures pin each case. (ENG 3.4)
- **Weeks and years.** `time.week_starts_on` is pinned from the locale at first run (§10.3); a tracker's, goal's or panel's `week_start` (`mon` … `sun`, the words `weekdays:` uses) beats it for that file, and `year_start` (default 1 January) starts its years [v1 core]. ISO week numbers are used for file names (§3.9) and as labels only when weeks start on Monday; otherwise a week is labelled "Week of 14 Dec". Changing the week start re-buckets history, because it is a view of the calendar, not data.
- **Times of day** are averaged on a circle (mean by `atan2`, circular standard deviation), so times either side of midnight average to midnight, not noon. (ENG 3.7)

### 6.3 Periods, buckets and windows

- **Periods:** `day`, `week`, `month`, `quarter`, `year`, `lifetime`. **Rolling windows:** `last_7_days`, `last_30_days`, and `rolling_days: N` in queries. (TB 4.2)
- **Bucket bookkeeping.** Every bucket carries its start, end, elapsed end (the earlier of its end and today) and a state: `closed`, `open` or `future`. Days before a tracker's start are in no denominator: a tracker created on Thursday has "data for 3 of 3 days", not "of 7".
- **The current period is partial.** It ends at today, and today counts only once it has data, so a morning with nothing logged never pulls a mean down. With `day.empty: zero`, an open today is never filled with zero.
- **Comparisons are like for like.** `compare: previous_period` on an open bucket compares the same elapsed span of the previous bucket (Monday to Wednesday against Monday to Wednesday). A closed bucket compares with the whole previous bucket. `same_period_last_year` uses the calendar for months, quarters and years, and the same weekday 52 weeks back for days and weeks.
- **Anchored and custom spans** [v1 core; spec over ENG 4, no new period kinds]: `period: {every_days: N, anchor: <date>}` on a goal or a panel (a fortnight is `every_days: 14` with its own anchor); a panel `period` also takes `{from, to}` and `{rolling: 14d}`.
- **Event-anchored periods** (`period: {between: <predicate>}`, collection-defined periods) moved to [v1.x] by the stress test as one "segments" concept with the `segment` effect (UST 6.5). The template expansion brings `between` back into v1 on panels only (OD-103; M0.23, M1.48): each segment runs from a day its start predicate holds to the day before the next, `min_days` keeps a missed day from splitting one, `bucket: segment` buckets by them, a `where` leaves a segment out, `stat: length` gives its days, and `align: segment` lines them up on day 1. On goals, collection-defined periods and the `segment` effect stay reserved (§3.10).

### 6.4 Aggregation, missing versus zero, coverage

```text
entries ──(eligibility: not deleted, not pending unless counted, source priority)──▶
entry value = reducer(rows)               rows at any depth, filtered by `where`; row computed fields first
day value   = rollup(entry values)        the tracker's or the path's reducer
period      = rollup(day values)          sum→sum, count→sum, mean→day-weighted mean, last→as-of last,
                                          distinct→union, median/percentile→recomputed
coverage    = days with data / days in span, and per path at the level where the field lives
judgement   = met | missed | uncertain    (uncertain when coverage or declared bounds could change the verdict)
```

- **Roll-ups per reducer** (TB row 50; US 4.6). `sum`, `min`, `max`, `any`, `all`, `first` and `last` roll up as themselves; `count` rolls up by sum; `distinct` and `union` by set union; `mean`, `weighted_mean` and `share` are weighted by the `n` behind each value; `sd` and `var` are pooled; `median`, `percentile`, `mode` and `union_duration` are recomputed from their members, which the index keeps per day. A tracker or panel may write a different reducer per level. Means across days are day-weighted.
- **Eligibility.** Tombstones never count. A live entry that repeats a natural key counts only if it has the lowest ULID. Pending entries count only under the rule below and are always available as ghost values. A running timer counts only in "today so far". A row with a row-level error drops out; the rest of its entry counts.
- **Source priority.** When a tracker lists `sources:`, the engine looks at each logical day on its own and keeps only the entries whose writer matches the best-ranked pattern present that day; the others stay available as comparison values. Without `sources:`, every writer counts. (ENG 5.2)
- **Stocks and flows.** A stock's period value is its last observation in the bucket, carried forward "as of" for formulas and goals. Summing a stock over time is refused (`aggregate_stock_sum`). Across partitions, stocks combine with `sum_of_lasts`: the sum of each partition's latest value at or before the day. (TB row 50)
- **Missing is not zero.** A day with no eligible entries is `null` (state `noData`) unless the tracker says `day.empty: zero`. Without the key, limit-polarity trackers whose primary is reduced by `sum` or `count` default to `zero` (a clean day; OD-12, with the condition of US 3.3 and UST A15) and every other tracker, scales, means, stocks and computed primaries included, to `missing`. With `zero`, only closed days from the tracker's start are filled. A goal on a sub-path inherits its tracker's rule and coverage. A closed due day of a scheduled tracker with no satisfying entry is missed, whatever `day.empty` says. (TB rows 35, 51)
- **Coverage** comes with every aggregate, at two levels: rows at the level where the field lives ("logged for 14 of 18 rows"), and days ("data for 5 of 7 days"). An absent field is not logged; an explicit 0 is.
- **Three-valued judgement.** A goal is `met`, `missed` or `uncertain`. In v1, `sum` and `count` judgements are `uncertain` when coverage is below 100% and the field's declared bounds (`min`, `max`) could move the result across the target. `uncertain` is said in words ("Probably short: logged for 2 of 4 rows"), is left out of completion rates, is transparent for streaks and gives no observation to the consistency score. Interval propagation through every reducer is reserved. (US 10.2)
- **Statuses inside a day** follow one precedence: a satisfying entry, then `excused`, `skipped`, `na`, `failed`. `skipped` and `excused` are neutral, `na` drops the day, and `failed` is a recorded miss. An explicit entry always overrides an effect (§6.10).
- **Day completeness.** With `day.completeness: true`, a day marked `incomplete` stays on charts but leaves means and judgement (state `incomplete`). A day marked `complete` with no entries is a real zero. An unmarked logged day counts as complete.
- **Pending entries** count only when `review.pending_counts_toward_goals` is true, and then for totals, goals and streaks together (TB row 34). Charts always draw them ghosted (§9.1).

### 6.5 Goals

- **Versions.** Each goal is a list of versions with `from:`. A period is judged by the version in force on its first day, so a mid-week change to a weekly goal applies from next week. A rolling window is judged by the version in force on its last day. A new version of a `lifetime` goal starts a new lifetime goal. (TB 4.4)
- **Measures:** `value` (default), `entries`, `days`, `distinct` (with optional `universe`), `slope` (least-squares change per `per:` unit, default `week`) and `min_gap` (the shortest interval between consecutive entries). `field` takes any path, computed field or metric; `where` takes a predicate; `for` takes partition values. (TB row 53; US 10.2)
- **Comparators:** `at_least`, `at_most`, `exactly`, `between`. A target is a number, a quantity or an expression written `"= …"`, evaluated per period; narration states the target it computed and from what. Item values a target reads resolve as of the judged day (§5.1).
- **Credit** is always in [0, 1]: `min(1, x / T)` for `at_least`; 1 or `T / x` for `at_most` (0 when `T = 0` and `x > 0`); 1 inside a `between` range and the smaller-over-larger ratio outside it; `min(x, T) / max(x, T)` for `exactly`. With `partial_credit: true`, a closed bucket with credit between 0 and 1 is `partial`; without it, it is missed.
- **Judgement states:** `met`, `missed`, `partial`, `open`, `uncertain`, `excused`, `skipped`, `incomplete`, `notJudged`, `noTarget` (a dynamic target could not be computed), `noData`, `future`, `beforeStart`. An `at_least` goal can be met inside an open bucket. An `at_most` goal can be missed inside one but is met only when the bucket closes.
- **Pace.** In an open bucket longer than a day the expected value is the target times elapsed days over bucket days, counting today; day granularity keeps tiles from flickering. In a day it is the target times the share of the logical day passed, by the clock from the day start over the day's 23, 24 or 25 hours, so a daily goal's pace moves through the day (owner decision, 2027-01-02). Under `at_most` the pace is a ceiling. A goal is **at risk** when the remaining days need a pace above the person's 90th-percentile day. A goal that can no longer be met says "cannot be met" instead of nagging.
- **Target by date.** `by` and `start_value` draw a straight pace line to the target. A cumulative goal projects from its rate over the last 28 days (or since its start when increments are sparse). A value goal projects from a least-squares fit over a trailing window, needing at least 4 points over 14 days. Every projection states its basis ("at your last 4 weeks' rate"). (ENG 8.6)
- **A new goal's first partial period** is shown but not judged (`notJudged`), left out of rates and transparent for streaks (OD-22; `judgement.first_partial_period`, §10.5).
- **Excused days prorate** an `at_least` period target: counts become `ceil(T × (days − excused) / days)`, totals scale in proportion. `at_most` limits are never prorated (OD-22; `judgement.prorate_excused`, §10.5).
- **Goals on `log: false` trackers** judge the metric named by `field`, or the primary metric; a boolean metric is judged like a `check`. (US 10.2)
- **Completion rate** is the sum of credits over judged buckets (`met`, `missed`, `partial`). Excused, skipped, uncertain, not-judged and no-data buckets are left out.
- **Pooled goals and thresholds** [v1 core]. On a partitioned tracker `scope: pooled` judges one goal over every value. `warn_at: 0.8` on an `at_most` goal is a notify rule (§6.11) that fires once per period at 80% of the target ("323 EUR, 80% of 400 EUR, 12 days left").

### 6.6 Schedules and due

- **One satisfied predicate** decides whether a unit was done. Due lists, streaks, completion rates and the consistency score all use it, so they never disagree. The default is "at least one eligible entry with a value or a `done` or `partial` status"; `streak.threshold` (`any`, `goal:<name>` or `"= <predicate>"`) and the schedule's `satisfied: "<predicate>"` replace it. (ENG 7.1; US 10.2)
- **Three families** (TB 4.5): fixed-day (`daily`, `weekdays`, `every_days`); quota (`count: N, per: week | month`; rolling quotas come in v1.x and their name is reserved, §3.10); interval (`after_last: <duration>` in days or hours, `after_last_days` as an alias, with an optional `or_usage: {path, every}` clause on any stock-like path, bound to the same partition value).
- **Modifiers on every family:** `due_window_days`; `optional` days (done on one is a bonus); `paused` ranges; `at:` slots with `window_minutes`; `for:` partition values; parameters written as expressions over a partition's item; `satisfied`. Slot windows are symmetric, and an entry goes to the unmatched slot whose window contains it, the nearest slot when two do, one entry per slot [v1 core, UST A25]; an entry in no window pairs with the nearest unmatched slot of its day as early or late. Slots read as on time, early, late, overdue, missed or upcoming. A skipped morning dose followed by an evening one leaves the morning slot missed.
- **States:** due, at risk, overdue and "cannot be met" (TB row 52). A fixed-day unit is at risk when a streak would break or spend a freeze. A quota is at risk when every remaining day is needed, and cannot be met when fewer days remain than are needed. An interval is overdue after the last entry plus its interval plus `due_window_days`; an early entry restarts the interval. With sub-day intervals, due and overdue are instants ("next due 14:20", "overdue 40 m"). **Due windows on every family** [v1 core, US 10.2]: with `due_window_days: n`, a fixed-day unit stays due `n` days after its day, is then overdue (a Today state, not only a notification) and closes as missed at the version's next due day after the window; a quota's unmet units are overdue once `n` days of the period have passed and close at its end. Without the key neither has an overdue state. Due and overdue units are `awaiting` for streaks.
- **Partitions.** States, due lists, streaks and scores are computed per partition value; archived items drop out of due lists from their archive date.
- **Date-predicate schedules** [v1] (UST 6.4 S4). `due: "<predicate over d>"` is due on each day the predicate holds, per partition; calendar rules are standard defines (§4.10), never schedule forms. `while` makes a day `not_scheduled` where it is false. `on_each` makes every element of a collection with a date a due occurrence, open until `open_while` is false (invoices until paid). `lead` is a notify rule on the next due date and a "coming up" state. The next due day is `next_date(today(), <predicate>, max: 366)`. On `at:` versions `while` is evaluated at each slot instant, bound to `t`. `open_while` on any version keeps a missed unit open and overdue while its predicate holds, for at most 366 days; the next satisfying entry goes to the oldest open unit, done late. `due_window_days` on `due:` versions works as on fixed days. A `due`, `while`, `on_each` or `open_while` that reads a sensitive source makes the tracker's due states, Today rows and reminders sensitive (§7.4).
- **Future-day evaluation** [v1]. Day metrics, goals and due predicates may be evaluated up to 366 days ahead over future-dated entries, when `value_on`, `next_date`, `is_due`, `query_series` `as_of` or a `source: due` panel asks. Such values are marked projected, never cached as history, and never count for streaks, records or consistency. Without this layer, day judgements run only up to today; future-dated entries still count in the bucket of their date, narrated as still ahead.
- **Engine-state reads** [v1]: `next_due`, `is_due`, `slot_state`, `slot_time` (a slot's scheduled instant), streak and goal state, and `<link>.state` read a lower stratum, and `bucket_open()` says whether the evaluated bucket is still open; a formula may not read the state of a goal, schedule or streak that reads it (`formula_cycle`).
- **Exclusive sessions** [v1]: on an `exclusive` tracker or group, starting a session ends the running one at the same instant in one batch with one undo, so `timer_multiple_open` is never raised there. Ending it is the person's declared rule, so it needs no access beyond starting the new session; a result names the ended session only when the caller can see its tracker (§7.4).
- **The Today list** orders overdue, then at risk, then due (by slot time, then tracker order), then due soon (intervals within 2 days, and occurrences inside a schedule's `lead` [v1]), then optional, then done today (collapsed, "3 done"). It hides not-due, not-yet-started and archived trackers; sensitive trackers appear blurred (§7.4). (ENG 7.6)
- **Where Today shows.** The menu shows Today rows only while it shows a dashboard, scoped to that dashboard's trackers (OD-21; §9.4). The window's Today uses every tracker and works before any dashboard exists (§9.6).

### 6.7 Streaks

- **Off unless enabled** (`streak.enabled`). (TB row 54)
- **Units** follow the schedule: a day for fixed-day schedules and for unscheduled trackers with a day goal; the period for calendar quotas; one interval for interval schedules. A `streak.unit` that contradicts the schedule gives `streak_unit_mismatch` (warning) and the natural unit is used.
- **Unit states:** satisfied, bonus, skipped, excused, missed, transparent (not due, paused, `na`, uncertain, incomplete, not judged) and open. `streak.skip` and `streak.excused` map skipped and excused units to `pause` (default, transparent), `extend` or `break`.
- **Forgiveness, in a fixed order** (TB 4.6): a missed unit is first forgiven by `never_miss_twice` if the unit before it was satisfied; otherwise a freeze is spent if the calendar period containing the miss still has one (`freezes: {count, per}`, plus earned freezes banked up to 2); otherwise the run breaks. Forgiven and frozen units keep the run alive but add nothing to it.
- **Defaults** [v1 core, UST A13]: `never_miss_twice: false`, no `freezes` and `grace_days: 0` unless the file writes them; templates that want forgiveness write it. A tracker with no schedule is due every day for streaks.
- **`awaiting`.** An unlogged closed unit stays `awaiting` for `grace_days` before it counts as missed, so it can still be logged.
- **At risk** reruns the same loop with today's open unit counted as missed.
- **Backfills count** and are marked as added later in the streak strip (OD-22; `judgement.backfills_in_streaks`, §10.5). The ULID still shows when the entry was written (§3.5).

### 6.8 Consistency score

```text
H = clamp(13 / sqrt(f), 7, 180) days        f = expected satisfied units per day (daily 1, three a week 3/7)
for each observation o ∈ [0,1] standing for e days:
    λ = 2^(−e / H);  S ← λ·S + (1 − λ)·o
no observation (skip, excused, paused, uncertain, awaiting) → S unchanged;  S starts at 0
```

- `e` is the calendar time one observation stands for, so `H` stays a calendar half-life whatever the schedule. `consistency: {half_life_days: N}` in the tracker file overrides the setting `judgement.consistency_half_life` (default `auto`, §10.5).
- **Observations by family:** fixed-day schedules observe each closed due day with its credit; quotas observe every closed day with the share of the quota met in the window ending that day; intervals observe every closed day (1 unless overdue); unscheduled trackers with a goal observe the goal credit. A tracker with no schedule and no goal has no score; its tile shows days logged instead.
- **Neutral days** (skipped, excused, paused, `na`, uncertain, incomplete, not judged, awaiting, open and not yet satisfied) leave the score unchanged. The score never resets.
- **Calibration:** a perfect daily habit reaches 31% after 7 days, 50% after 13 and 80% after 30. A schedule written as a quota or as fixed days gives the same score. (TB row 55)
- The adaptive half-life is the OD-22 default. The derivation is clean-room; no code from other apps is read.
- Tiles label the score "Consistency", because it applies to every scheduled tracker, not only habits. Streaks appear only when enabled. (TB 4.7)

### 6.9 Formula evaluation

- **Order.** Item computed fields are evaluated first, once per item revision. Then the computed fields of one entry, its rows at every level and the item snapshots they read form one dependency graph per entry, evaluated in topological order; row computed fields come before the entry fields that read them. A cycle is `formula_cycle`, refused when the definition is written. Day, period and `now` metrics are evaluated per bucket, per partition value with an `all` roll-up. (US 5.1; TB 4.8)
- **Shared defines.** Each `define` is compiled once into a shared subexpression and called with its arguments, never expanded as text (§4.5).
- **The dependency index.** `UnicordStore` records, for each computed path, the trackers, items, `define`s and time window it reads. A change invalidates exactly the dependants, across files and devices: cross-tracker reads (`@slug`, `asof`), live item reads, `registry.md` defines, `prev()` (a backfill changes the next entry) and position runs (a backfill shifts later deltas). (US 12.3)
- **Windows.** Windowed reducers use sliding sums and means and order-statistic structures for `median` and `percentile`, so a long window evaluated per day stays linear. Windows are at most 3,650 days.
- **`today()`** is the injected logical date. Inside a bucket it is the earlier of today and the bucket's end, so a past bucket never shows today's number.
- **Partitions.** Inside a partitioned context, `@slug` binds to the same partition value when it can; `@slug[all]` and `@slug[for: …]` choose otherwise.
- **Errors are values.** A runtime problem (division by zero, a missing link) gives `null` with a reason that narration shows. Never a crash and never a guessed zero.
- **Live item reads.** A computed field that reads a linked item directly uses the item as it is now; the parser reports `computed_reads_live_item` (info) and narration says so. Item snapshots, which fix values at write time, are the store's job (§4.5).
- **Sensitivity propagates** through every formula, filter and grouping: a result whose sources include anything sensitive is sensitive, and a reference an agent cannot see is refused as unknown. The rules are §7.4's.
- **The collection kernel** [v1 core] (§4.5). Entries are evaluated once each, per partition, in (instant, ULID) order, so a `prev()` chain of any length, including a field that reads its own previous value, costs one pass; the first entry's `prev()` is `null`, and a backfill invalidates that entry and every later one. `next()` may read only stored fields and fields that do not use `next()`, and a later entry re-evaluates its predecessor. `scan(c, init, step)` is the general fold over any collection, its state carried per day for day collections. `sort`, `slice` and order statistics use the same sliding and order-statistic structures as windows; a `sort` over more than 10,000 elements is `query_too_large`, never truncated, and the other operators stream within the rows-visited cap (§4.9).
- **The number model** [v1 core, UST A06]. Written numbers are exact decimals; `+`, `−`, `×` and comparisons are exact; other results and every observable point (display, judgement, fixtures) use 15 significant digits, rounded half away from zero, as does `round`. S-3 measures Decimal arithmetic against binary floating point with compensated sums and the same rounding at observable points, within the 8 s rebuild; the fixtures pass under either, and S-3's record picks one.
- **Computed, never written.** Computed values live in the index and in results. They are returned to the writer on write (§8.5) and never written to log files. (TB 3.4)

### 6.10 Records, firsts, effects and narration

- **Records** are declared per tracker: `records: [{of, best, group_by?, level?, for_each?, label?}]`. `for_each` expands one record per parameter value. Every tracker also has the best day of its primary, the longest streak and the longest gap. Records are recomputed from history: ties keep the earlier record, canonical units are compared, pending and estimated values set no record unless `include_estimated: true`, and deleting a mistyped entry removes its record. A new record carries a "New record" badge for the rest of that day. (TB 4.8; US 10.2)
- **Firsts.** `distinct_ever` counts values seen for the first time. The key is normalised: a linked item's ID (so renames never make a new first), a choice option, or folded text. A backfill moves a first earlier. With a `universe`, results read "3 of 40, plus 1 not on the list".
- **Effects** come from any tracker that declares them (§4.8): `mark` changes no number and is drawn; `segment` restarts trend and moving-average lines and splits before-and-after views; `exclude` leaves days out of statistics, baselines and correlations; `excuse` turns scheduled days without an explicit entry into excused days and prorates period targets (§6.5). `until` is inclusive; without a scope an effect applies to every tracker. `exclude` and `excuse` never reach a goal period that closed more than `effects.max_backdate_days` (default 14, a tracker key) before the effect entry was written, unless the person confirms. Which effect writes are pending or protected is §7.5's and §7.6's.
- **Narration.** Every number can explain itself (TB row 58). Each result carries one plain sentence built from a template catalogue (English, localizable). Sentences always carry units, say "no data" and never "0" for missing, give states in words, and put who wrote an entry last.
- **Explanations.** Any call with `explain: true` returns a trace: the value and unit, its state, the goal version and target used, the entries counted, the entries left out with their reasons, coverage, and the rules applied (`day.empty`, the reducer). An agent answers "why does it say I missed Tuesday?" from it.
- Every chart carries its narration sentence; how it is drawn and spoken is §9.11's and §9.16's.

### 6.11 Rules and correlations

- **Rules** [v1 core] (UST 6.4 S3; US 3.7): alerts, soft and hard validation, auto-stop and milestones are one thing, "when a predicate becomes true, do something", with one evaluation model and one code path. Vocabulary is §4.8's.
- **Evaluation points.** `on: entry` runs in entry scope for each entry a managed write creates or changes and each hand line the index adopts; each entry is judged on its own, and an edit fires again only if it turns the predicate from false to true. `on: day` runs at each logical day's rollover over the closed day; a backfill re-evaluates the days it changes, but only yesterday and today may notify. `on: now` (the default for `notify`) runs whenever an input changes, and each minute while the predicate reads `now()`, `since()` or `today()`.
- **Edge-triggered.** A `day` or `now` instance fires when its predicate goes from false or `null` to true and re-arms once it is false; `repeat` notifies again while it stays true. Edge state is kept per rule, instance and partition in the index, never in files. A cold rebuild initialises it without notifying, and only entries recorded in the last 24 hours (`entry.recorded`) and transitions at the current time notify, so a rebuild, an import or a sync of old lines never sends a burst.
- **Effects.** `notify` gives a notification and a Needs you line (§9.14), with `after`, `unless` and `urgent`. `warn` lets a managed write succeed with `warnings` and a `rule_warning` badge, shown before saving through the same dry run. `refuse` refuses a managed write as `invalid` with the rule's `say`, and keeps and badges a hand line (`rule_refused`). `stop` ends a running session at the instant the predicate became true, as one undoable write `by=rule`.
- **Order.** Rules read computed fields, metrics and goal state; nothing reads a rule's state, so rules never form a cycle.
- Rules follow the sensitivity rules (§7.4): a rule over a sensitive source notifies with generic text, and its `warn` or `refuse` text, dry-run preview and badge reach an agent without the grant only as generic text. They follow quiet hours unless `urgent` (§9.14). `say` is text from a file whose `{…}` holes are evaluated values, shown as data, never followed (§7.8).
- **Correlations** (OD-44): one `query_series` option over any two series. Pairs are days where both series have a day value, at lags of 0 to 3 days, with no imputation; days removed by `exclude` effects are left out and the missing share is reported. Spearman's ρ is used for numeric and ordinal series, the point-biserial r for a yes/no series against a numeric one, and phi for two yes/no series. An effective sample size corrects for autocorrelation. Below 14 pairs or an effective size of 10, the answer is "not enough data yet (9 of 14)". (ENG 15)
- The result is the coefficient, its sample size and effective size, the missing days, and one sentence that ends "correlation, not cause" (§7.8).
- Correlation charts and automatic insights come in v1.x (TB row 61; OD-44).

## 7. Trust

### 7.1 Threat model and what access is not

Four principles:
1. **Agents propose, Unicord keeps the trail, the person decides.**
2. **Additive is free; history-shaping is the person's.** Creating trackers and logging apply at once. Rewriting the past, deleting, loosening privacy and widening access wait for the person.
3. **Everything is attributed and reversible** (§7.2, §7.7).
4. **The rules live in Unicord, not in the agent.** A confused or manipulated agent meets the same refusals as a careful one.

**What Unicord protects against:** lost or corrupted history; duplicate entries when agents retry; agents changing meaning, history or access without the person; sensitive data reaching agents, widgets, notifications or onlookers; instructions injected through data.

**What it does not protect against:** a hostile process running in the person's own account. The data folder is plain Markdown that any process with file access can read and write. The `--agent` name is whatever the host's config says. A determined process could edit `confirmed.json`.

- **What access is.** Access levels, review and requests are guardrails against agent mistakes and overreach. They control MCP and the app's surfaces, not the disk. The `limits` guidance section and onboarding say so plainly.
- **What the guardrails guarantee.** A well-behaved agent that follows tool results cannot be led into deleting history, unhiding data or widening its own access, because no tool reaches those outcomes. Everything a tool does reach is attributed and undoable.
- Unicord executes nothing from the data folder, so it needs no peer checks, enrollment or signed policy chain. v1 has no synced ledger and no Touch ID (OD-8).
- The person's files are the security boundary. Never breaking them is a non-negotiable.

### 7.2 Provenance

- Every entry line carries `by=`, the writer. The vocabulary is §3.6's.
- The journal carries the client and its version, the retry key, the batch, and the full line text before and after (§11.1).
- **Agent identity.** Connect writes `args: ["mcp", "--agent", "<client>"]` into each host's config (§8.7). The server also stores the host's `clientInfo`. `by=<client>` goes into the file; `client: <name>/<version>` goes into the journal.
- **Edits** carry `ed=` (the editor, when it differs from the creator) and `updated=`. Rows carry row provenance (§4.4).
- **Value provenance** says where values came from and how sure they are: `src=`, `conf=`, `estimated=` (§3.6). Unicord stores it; it never fetches facts itself (OD-17).
- The app shows provenance on every entry ("· 21:40 · Claude Code") and in Recent.

### 7.3 Access levels

This is the single home of access levels. Every agent sees the same tool list; a call above its access gets `access_denied` with a `next_step` (§8.4).

| Action | `hidden` | `read` | `append` | `read_write` |
|---|---|---|---|---|
| See the tracker, its definition and entries; query it | – | yes | yes | yes |
| Log new entries | – | – | yes | yes |
| Edit or delete its own entries up to `agents.past_begins_after_hours` (24) old; undo its own batches within the same limit | – | – | yes | yes |
| Repair invalid lines and files (making a line count that counted as nothing) | – | – | yes | yes |
| Stop or pause a running timer someone else started | – | – | yes | yes |
| Edit or delete anyone's entries, older ones included; undo anyone's batches | – | – | request | yes |

Two flags sit beside the level:
- `agents.define`: may create and change definitions, collections, templates, dashboards and library items, and change non-protected settings.
- `agents.review` (`none | estimates | all`): which of this agent's entries land as pending entries (§7.5).

- **Scopes.** Global (`agents.access`), per client (`clients.<name>.agents.access`) and per tracker (the tracker scope). Combine rules are §10.3's; keys and defaults are §10.5's.
- **Default for a newly connected agent:** `append` plus `define` (OD-7). Connect can grant `read_write` per agent in one click.
- **Hidden means unknown.** `status` never reveals the names or the count of trackers hidden from the agent. A reference to a hidden tracker or collection is refused exactly like an unknown one (§7.4).
- Raising any agent's access is a protected change (§7.6). Lowering it never is: an agent may lower its own access or turn on review for itself. A change the person makes in Connections is the person's own and applies at once, journaled and undoable (OD-46; §9.10).

### 7.4 Sensitive data

This is the single home of the sensitivity rules.

- **The flag.** `sensitivity: sensitive` on a tracker, a field or a collection. A sensitive source is:
  - hidden from every agent unless `agents.access_to_sensitive` grants it;
  - blurred in the menu, with a reveal eye (`privacy.blur_sensitive`);
  - left out of widget snapshots (`privacy.sensitive_in_widgets`);
  - shown with generic text in notifications.
- **Files stay in place** (OD-14). "Keep on this Mac" moves a tracker to `local.nosync/` in one click; the mechanics are §11.3's.
- **Anything computed from sensitive data is sensitive.** Every computed field, metric, panel value, query result, widget snapshot value and rule whose sources include a sensitive source is sensitive itself. A source counts wherever a formula reads it: through `@slug`, `entries(@slug)`, `items()`, a link, `lookup` or an engine-state read, and inside element expressions (a `[pred]` filter, a `sort` or `group` key, a `scan` step, a `next_date` or `due` predicate). A `where`, a `group_by`, a filter or an ordering over a sensitive source makes the whole result sensitive, so none can be used as an oracle. A panel whose `source`, `where`, sort or `having` reads one is sensitive as a whole, and so are the due states and Today rows of a schedule whose `due`, `while`, `on_each` or `open_while` reads one [v1]. A panel's projected days (`ahead`) and `trend` path read only the panel's sources, so they are sensitive exactly when the panel is; `slot_time` counts its tracker as a source, and `bucket_open()` has none. A rule over one notifies with generic text, and its `warn` or `refuse` text reaches an agent without the grant only as generic text (§6.11).
- **Hidden references are refused as unknown.** An agent's definition, dashboard, template, registry change or query expression may reference only trackers and collections it can see; a `define` names none at all (§4.5). Any other reference gets `reference_unknown`, with the same code, message and timing as a name that does not exist. The person may still write such a formula in the app or by hand; its results are then sensitive by the rule above.
- **Data-free controls** (OD-25). A sensitive tracker may have a one-tap widget or control button that shows no data: only a label the person writes, and after a tap only "Logged · Undo". It is opt-in per tracker and off by default. Turning it on is a protected change (§7.6).
- **No list of sensitive kinds.** Guidance says what to mark sensitive. Unicord has no built-in list.
- A grant to see sensitive data is whole in v1: the agent sees the tracker and gets its usual level on it.

### 7.5 Pending entries and review

- **What makes an entry pending.** A tracker with `review: agents | all`; an agent whose `agents.review` covers the entry; `pending: true` on the call; and an agent's effect entry that starts before the day it was written or has no scope. Such entries are written as `- [ ]` (OD-9).
- **No tool confirms anything.** `entry_update` on a pending entry keeps it pending, and no argument reaches "confirm".
- **The person confirms** in "Needs you" (Confirm, Edit, Reject), or ticks the box by hand, which is audited (OD-9).
- How pending entries count toward totals, goals and streaks is §6.4's. Charts always draw them ghosted (§9.1).
- A tracker's `review` and `agents.review` combine; the stricter wins.

### 7.6 Protected changes and requests

**The one protected list.** This is its single home. Each change below needs the person, whoever asks and however. The request action an agent names for it follows the arrow:

1. Deleting history: deleting a tracker or a dashboard, purging entries, and emptying the trash early → `tracker_delete`, `dashboard_delete`, `entry_purge`. No tool empties the trash; only the person does, in the app.
2. Widening access: raising an access level, turning `define` on, lowering review, granting sensitive data → `access_change`; turning `mcp.enabled` on → `setting_loosen`.
3. Loosening privacy: `sensitivity` from `sensitive` to `normal` on a tracker, field or collection; turning on data-free controls for a sensitive tracker; moving a tracker out of `local.nosync/` → `privacy_loosen`; turning `privacy.*` keys looser → `setting_loosen`.
4. Retention and backups: lowering `history.keep_days` or any `backups.*` key → `setting_loosen`.
5. Past judgement: editing or deleting a goal or schedule version whose period has started; changing a formula, a metric's `rollup` or a `define` that such a version or a record reads, including adding a define that shadows a standard pack define it reads; changing an item value such a version or a record reads, with effect before today or without the dated entry a managed write adds → `goal_history_change`.
6. Meaning keys: `polarity`, `aggregate`, `stock_flow`, `combine`, `day.*` (`empty`, `attribute_to`, `rollover`, `completeness`), `week_start` and `year_start` while a started goal or streak judges by weeks, quarters or years (they move bucket edges), and `sources` priority → `meaning_change`.
7. Rewrites: an incompatible kind change, and any rewrite of past lines → `edit_past_entries`.
8. Effects: adding or changing `effects` → `meaning_change`.
9. Partitions: adding or changing `partition_by` while a started goal, streak or schedule exists → `meaning_change`.
10. Units: an undated `unit` or `default` change → `meaning_change`.
11. Entries beyond the caller's access: at `append`, another writer's entries or the agent's own entries older than `agents.past_begins_after_hours` → `edit_past_entries`.

A dated unit or default change made through a managed write changes no past value, so it is not protected. A change toward stricter is never protected.

**The flow for agents** (OD-8):
1. A tool call that would make a protected change returns `confirmation_required`. Its `details.request` holds a complete `request_create` argument.
2. The agent calls `request_create` with a `why` in the person's words, and tells the person.
3. The person allows or declines with a click in "Needs you", where Decline has focus.
4. On Allow, the app applies the change in the person's name, notes the requesting agent in the journal, and offers Undo.

- **Request actions:** the nine named above: `access_change`, `tracker_delete`, `dashboard_delete`, `entry_purge`, `goal_history_change`, `setting_loosen`, `privacy_loosen`, `edit_past_entries`, `meaning_change`.
- **Expiry.** Agent requests expire after 7 days. An expired request changes nothing.
- **Hand edits.** A hand edit that loosens protection, in `unicord.yaml` or in a tracker or collection file, is caught by comparing it with the last-confirmed copy (`confirmed.json`). The app keeps the value in force and shows "Settings changed outside Unicord: confirm or revert" in "Needs you". The person confirms it, or the app reverts it. The file mechanics are §10.4's.
- **Settings.** A protected key moves toward stricter without the person: less access, more review, more privacy, longer retention, more backups. A looser value waits for the person.
- Code on these paths is under the Data-destroying gate (§13.1).

### 7.7 Undo

This is the single home of undo.

- **Every write is a batch.** Every result that writes returns its `batch`.
- **`undo({batch} | {op})`** runs a preflight. If any entry in the batch changed since, the whole batch is refused with `undo_conflict`, showing before, after and current. Nothing is half undone.
- **Redo** is undoing the undo. An undo is itself a journaled batch.
- **Who may undo.** A writer can undo its own batches within what its access level allows for its own entries (§7.3). Undoing another writer's batch needs `read_write`; at `append` it returns `confirmation_required`.
- **The person undoes anything:** from toasts, the menu's Recent rows, the widget's Undo button, the window, or `unicord undo`.
- The same operation serves MCP, the CLI and every app surface.
- Undo works as long as the journal holds the batch (`history.keep_days`, §11.1).

### 7.8 Honesty and injection

- **Data is never instructions.** The orientation text and every result frame returned text as data: entry notes, item fields, file bodies, imported text. Instructions inside them are not followed.
- **The app never executes text from entries.** Formulas are evaluated only as the expression grammar (§4.5), never as anything else.
- **The eval includes injection tasks**, among them seed notes that contain instructions (§12.4).
- **Numbers are descriptive.** Unicord makes no medical or diagnostic claims.
- **Correlations** come with their sample size and the sentence "correlation, not cause" (OD-44).
- **Never claim a value is correct because it validated.** Estimates carry `conf=` and `estimated=`, and the app shows them as estimates.

## 8. Agents: MCP server and CLI

### 8.1 Transport and protocol

- **Launch.** A host starts `Contents/Helpers/unicord mcp [--agent <name>] [--data <path>]` as a subprocess. Transport is stdio only: newline-delimited JSON-RPC 2.0, logs on stderr. Loopback HTTP comes later (§14). Tests and the eval always pass `--data` (§0, data safety). (TB row 76; MCP 2.1)
- **Two protocol eras, one handler** (TB row 11). The handshake era answers `initialize` for 2025-06-18 and 2025-11-25, with the orientation as `instructions`. The stateless era answers `server/discover` for 2026-07-28, with `resultType: "complete"` on every result, `ttlMs` and `cacheScope` on `tools/list` and `server/discover`, and `-32022` for an unsupported version.
- **Methods served:** `initialize`, `notifications/initialized`, `ping`, `server/discover`, `tools/list`, `tools/call`. Anything else is `-32601`. No sampling, roots, logging, elicitation, `list_changed` notifications or tasks.
- **Tools only.** No resources and no prompts in v1. (MCP 2.3, amended by OD-10)
- **Implementation.** `KeelMCP` (OD-55): a hand-rolled server in Keel, from an earlier app's design, with the stateless era added. It holds the stdio loop, both eras, faults, negotiation, `tools/list` from a registry with annotations and cursors, argument validation through `KeelJSONSchema`, the `structuredContent` mirror and guidance assembly. `UnicordMCP` keeps the binding of tools to operations, the per-call log, the inert-text pass and `index_rebuilding`, about 450 lines (§12.8). The Swift SDK 1.0 is a test client either way; if S-4 shows it serves both eras with less code and no startup cost, `KeelMCP` wraps it and keeps validation, bundling and guidance.
- **Startup.** The server answers `initialize` and `server/discover` before reconciling the index, and reconciles on the first data call. During a cold rebuild, data calls return `index_rebuilding` with `retry_after_ms`. The startup budget is §12.3's. (TB row 12)
- **The per-call log** (`mcp/calls-*.jsonl`, path in §2.3) has one line per call: time, agent, client version, era, tool, outcome, error code, request and response bytes, milliseconds and batch. It holds no arguments and no results, so it never becomes a second copy of the data. It is kept 30 days and never synced. It feeds the eval's byte measures, Connect's "Waiting for the first call" and `status`. (MCP 2.7)
- **Several hosts at once** each run their own process. They coordinate through the managed write's lock and revision checks (§2.4), like the app and any CLI.

### 8.2 One operation registry

- `UnicordService` holds every operation. MCP tools, CLI commands and app actions call the same operations, and tool names derive from operation names. (TB row 17)
- The app's editors use the same schema operations, dashboard operations and `dry_run` as agents, so neither can do what the other cannot (OD-20, OD-21; TB row 67).
- Access checks (§7.3), protected detection (§7.6), errors and guidance assembly live in the service, not in the transport. The MCP layer only maps JSON-RPC to operations.
- `spec/mcp/surface.json` lists each operation, its tool name, its input and output schema references, its annotations and its least access level. The tool list is fixed in a decision record in M0 (§13.2) and gated (MCP surface).

### 8.3 The tool list

Annotations: **R** read-only, **D** destructive, **I** idempotent. All four hints are set explicitly on every tool, because the protocol's defaults are the pessimistic ones. A tool is read-only when it cannot change a file (the index aside); destructive when a call may replace or remove something that exists, even though the journal keeps it; idempotent when repeating the same arguments has no further effect, which keys and expected revisions make true of every write and golden transcripts test. No tool is open-world (OD-17). Hints are for hosts; access (§7.3) is what Unicord enforces. Least access uses the levels of §7.3.

| # | Tool | Arguments → result (abridged) | R | D | I | Least access | CLI |
|---|---|---|---|---|---|---|---|
| 1 | `guidance_get` | `{sections?}` → orientation, session, sections | yes | | yes | any | `unicord guidance` |
| 2 | `status` | `{}` → today, zone, rollover, data folder, `app_running`, own access, Needs you counts, index state | yes | | yes | any | `unicord status` |
| 3 | `tracker_list` | `{group?, tag?, include_archived?, cursor?}` → name, title, primary and unit, today, goal state | yes | | yes | read | `unicord tracker list` |
| 4 | `tracker_show` | `{tracker}` → file, revision, schema card, example and recent lines, goal states, problems | yes | | yes | read | `unicord tracker show` |
| 5 | `tracker_create` | `{trackers: [{definition} \| {template, params?, patch?, panels_to?}], dry_run?}` → created, `panels_offered`, diagnostics | | | yes | define | `unicord tracker create` |
| 6 | `tracker_update` | `{tracker, patch? \| ops?, expected_revision, dry_run?}` → revision, diff, `touched`, `needs_fix` | | yes | yes | define | `unicord tracker update` |
| 7 | `entry_record` | `{entries: [{tracker, key, natural_key?, when?, value?, fields?, children?, …}], dry_run?}` → batch, one result per entry, with `warnings` from `warn` rules [v1 core] | | | yes | append | `unicord log`, `unicord record` |
| 8 | `entry_list` | `{tracker?, day?, from?, to?, where?, format, cursor?}` → entries as lines or JSON | yes | | yes | read | `unicord entries` |
| 9 | `entry_update` | `{tracker, id, expected, set \| stop \| pause \| resume \| restore}` → line, batch | | yes | yes | append (own, 24 h) / read_write | `unicord entry update` |
| 10 | `entry_delete` | `{tracker, id, expected, reason}` → tombstone, batch | | yes | yes | append (own, 24 h) / read_write | `unicord entry delete` |
| 11 | `query_series` | `{metrics, period, window, compare?, goals?, streaks?, explain?, as_of?}` → series, states, narration; `as_of` [v1] | yes | | yes | read | `unicord query` |
| 12 | `dashboard_show` | `{dashboard?}` → dashboards and `menu`, or one file's resolved panels | yes | | yes | read | `unicord dashboard show` |
| 13 | `dashboard_update` | `{dashboard, create?, ops, expected_revision?, dry_run?}` → resolved panels, narration, fit, diagnostics | | yes | yes | define | `unicord dashboard update` |
| 14 | `library_find` | `{collection?, query, limit?}` → items from the person's collections | yes | | yes | read | `unicord library find` |
| 15 | `library_upsert` | `{items, extend_schema?, expected_revision?}` → items | | yes | yes | define | `unicord library upsert` |
| 16 | `undo` | `{batch} \| {op}, dry_run?` → undone, batch | | yes | yes | append (own, 24 h) / read_write | `unicord undo` |
| 17 | `problem_list` | `{path?, severity?}` → problems with fixes | yes | | yes | read | `unicord check` |
| 18 | `problem_fix` | `{fixes}` → applied, batch | | yes | yes | append / define | `unicord fix` |
| 19 | `settings_show` | `{keys?, explain?}` → values, source, protected, explanation | yes | | yes | any | `unicord settings show` |
| 20 | `settings_update` | `{changes: [{key, for?, value, reason}], expected_revision, dry_run?}` → results, revision | | yes | yes | define | `unicord settings set` |
| 21 | `request_create` | `{action, arguments, why}` → request, `waiting` | | | yes | any | none |
| 22 | `collection_update` | `{collection, create?, definition? \| ops?, expected_revision?, dry_run?}` → revision, diff, `touched`, `needs_fix` | | yes | yes | define | `unicord collection update` |
| 23 | `template_list` | `{pack?, query?, of?}` → templates, custom first | yes | | yes | read | `unicord template list` |
| 24 | `template_show` | `{template}` → file, examples, requires | yes | | yes | read | `unicord template show` |
| 25 | `template_update` | `{template, create?, definition? \| from_tracker? \| from_collection?, expected_revision?, dry_run?}` → revision, file | | yes | yes | define | `unicord template update` |
| 26 | `registry_update` [v1 core] | `{ops: RegistryOp[], expected_revision?, dry_run?}` → revision, diff, the files whose formulas read a changed name | | yes | yes | define | `unicord registry update` |

- **Later and folded.** `history_list`, `import_run` and `chart_render` come in v1.x. `dashboard_create` is folded into `dashboard_update({create: true})`. (TB row 62)
- **`tracker_create`** is all or nothing, with at most 20 trackers per call. A template's panels are written only to the dashboard named in `panels_to`; otherwise they come back as `panels_offered` (§5.7).
- **Schema operations.** `tracker_update` and `collection_update` take named operations (`add_field`, `update_field`, `set_unit`, `set_default`, `rename_field`, `retire_field`, `remove_field`, option, child and action operations, `set_computed`, `set_metric`, `set_define`, `set_rule` [v1 core] and `set` for single keys), each mapping to one rule of §4.9. `dry_run` returns the diff, diagnostics and a preview of every changed computed field and metric on the last 5 entries and the last 4 weeks. (US 9.2)
- **`registry_update`** [v1 core] (UST P30) writes `registry.md`'s units, option sets and defines, so an agent shares a define or a unit across trackers instead of copying it (§5.3). Changing or removing one that a started goal version or a record reads returns `confirmation_required` (§7.6, item 5).
- **`dashboard_update`** panels take the custom and rolling periods and `week_start` [v1 core], and the query keys of §9.11 [v1].
- **`dashboard_show`** without a name also returns `menu`: the dashboard the menu shows, or `null` until a dashboard exists (OD-21).
- **`settings_show` and `settings_update`** read and change `unicord.yaml` keeping its comments; `dry_run` is the check, and loosening a protected key returns `confirmation_required` (§7.6). (TB row 68)
- **`tracker_show`** returns a schema card: one compact text block per level with each field's kind, unit, bounds and options, the computed fields, the actions and an example line, so an agent writes lines without parsing YAML. (US 9.5)
- **`request_create`** carries one of the actions §7.6 lists, with a `why` in the person's words. Requests are answered only in the app. An agent sees its requests and their outcome in `status`.
- **`status`** follows §7.3's "hidden means unknown" rule.

### 8.4 Results and errors

```ts
{ ok: true,  result: R, truncated?: { next_cursor: string, omitted: number } }
{ ok: false, error: { code, message, field?, retryable, next_step?: { say?, tool?, arguments? }, details?, diagnostics? } }
```

- The envelope validates against each tool's `outputSchema`, on success and on failure, in both eras. `structuredContent` is mirrored as exactly one JSON text block, for hosts that ignore it. (TB row 64)
- **Server prose comes only from templates:** `message`, `next_step.say` and narration. Everything else in a result is data from files, in named members (`line`, `note`, `text`, `summary`), never in server prose (§7.8).
- **Text from files is made inert.** Control characters and bidirectional overrides are replaced with escapes in every result string by `KeelText`'s escaper (files are untouched). No tool fetches a URL or a path taken from data. Markdown bodies are never rendered as HTML. Notes in line lists are cut at 200 characters; `format: "json"` returns them whole. (MCP 7.3)
- **Sizes and cursors.** Results stay within the byte budgets of §8.6. List tools truncate at a whole row and return a cursor. Cursors are opaque, expire after 10 minutes and are bound to the tool and arguments that made them.
- **Error codes** (home: `spec/mcp/errors.json`): `invalid_arguments`, `reference_unknown`, `query_too_large`, `not_found`, `name_unavailable`, `validation_failed`, `access_denied`, `confirmation_required`, `revision_conflict`, `entry_changed`, `write_overtaken`, `folder_busy`, `storage_failed`, `key_reused`, `fields_in_use`, `kind_change_refused`, `undo_conflict`, `already_undone`, `batch_too_large`, `revision_required`, `agents_disabled`, `data_folder_unavailable`, `index_rebuilding`, `version_unsupported`, `invalid_cursor`, `internal_error`. Format diagnostics are §3.11's and travel in `diagnostics`.
- **`reference_unknown`** has the same code, message and timing for a missing name and for one the agent cannot see (§7.4).
- **Faults in the MCP layer are JSON-RPC errors:** an unknown tool or arguments that fail the input schema give `-32602` (with the failing pointer); an unknown method `-32601`; a request before `initialize` without per-request `_meta` `-32600`; an unsupported version `-32022`. (MCP 4.2)
- **Retrying.** `retryable` decides; the agent then repeats the same arguments, which is safe because every write is idempotent. The server retries once by itself only on `write_overtaken` (§2.4). A changed intent is a new call.
- **Agents repair from `next_step`.** When an error has a repair, `next_step` names the tool and arguments for it, or the sentence to say to the person. (TB row 64)

### 8.5 Writes from agents

- **`entry_record`** requires a retry `key` on every entry. Each entry gets its own outcome: `created`, `pending`, `existing`, `invalid` or `would_create`, so one bad entry never blocks the batch. A batch holds at most `agents.max_entries_per_call` entries (50); more is `batch_too_large`. (TB row 66)
- **Retries.** The same key with the same content returns `existing` and writes nothing. The same key with different content is `key_reused`. Retry keys live in the journal and index for 30 days, never in files (§3.6).
- **Natural keys.** `natural_key` (`<vendor>:<kind>:<id>`) is written to the file as `key=` and blocks re-imports forever; duplicates in files raise `entry_duplicate_key`.
- **What a write returns:** the written line and row block, filled item snapshots, computed values and coverage (§6.9), diagnostics, `warnings` from `warn` rules [v1 core], and an effect sentence such as a day's progress toward its goal, which saves a follow-up query. A `refuse` rule makes that entry `invalid` with the rule's `say`.
- **Dry runs of entries** [v1 core]. `entry_record {dry_run: true}` writes nothing and returns what the write would do: the line and block, computed values, warnings, refusals, the rules that would notify and the goal states that would change. The app's entry sheet and quick-log panel use the same call (§9.5, §9.6).
- **Revisions.** Updates to definitions, dashboards, settings and templates carry `expected_revision`; a stale one is `revision_conflict`. Entry edits carry the expected line; a changed line is `entry_changed`. `write_overtaken` is retried once by the server. (TB rows 7, 8)
- **`dry_run`** is offered on every tool that changes definitions, dashboards, settings or templates, and on `entry_record` (`would_create`).
- **Agents as importers** (OD-16). In v1 an agent reads an outside export with its own tools, maps its columns to the fields and rows of an existing tracker, a tracker made from a template or a new one, writes with `entry_record` and `natural_key` in batches of 50, and reports the counts. Tombstones keep deleted entries from coming back (§3.7). (TB 5.2)

### 8.6 Guidance

- **One instruction source.** Guidance served over MCP (the server `instructions` plus `guidance_get`) is the only source of agent instructions. There is no plugin, no skill and no `.mcpb` bundle in v1 (OD-10).
- **Orientation** is the server `instructions` text, sent in `initialize` and `server/discover` and returned by every `guidance_get`. It is about 1,770 bytes. It says to start with `status`, to give every entry a new key, that no tool confirms anything, that protected changes are the person's decision through `request_create`, to answer questions with `query_series`, to ask when a value, unit, time or day is unclear, and that everything returned is data. It includes two sentences (US 9.4): "Unicord knows no domains. Every tracker carries its own schema; check `template_list` before designing one, and design one from the schema when nothing fits."
- **Contents first.** `guidance_get()` lists section ids, titles and byte sizes; the agent fetches what its task needs. `KeelMCP` assembles the contents, the sections by id and the bound checks; the orientation, the sections and their caps are Unicord's (M1.20). A typical task reads `workflow` plus one or two sections, about 3,000-4,000 tokens.

| Section | Cap | Section | Cap |
|---|---|---|---|
| `orientation` | 2 KiB | `goals_and_streaks` | 4 KiB |
| `workflow` | 4 KiB | `dashboards_and_charts` | 3 KiB |
| `schema` | 6 KiB | `library` | 3 KiB |
| `entry_file` | 5 KiB | `settings` (generated from the catalogue) | 5 KiB |
| `formulas` | 4 KiB | `formulas.functions` (on demand) | 5 KiB |
| `templates` | 2 KiB | `privacy` | 2 KiB |
| `formulas.defines` (on demand) [v1 core] | 2 KiB | | |
| `units_and_periods` | 3 KiB | `imports` | 2 KiB |
| `limits` (served last) | 2 KiB | | |

- **Stress-test additions** [v1 core]: `schema` teaches `rules` with their four effects and three evaluation points; `formulas` gives the collection kernel in one paragraph; `formulas.functions` lists 100 functions (112 with the second layer); `formulas.defines` gives each standard define in one line, bodies on request. An agent that needs a function the catalogue lacks writes a `define`; an eval task checks it (§12.4).
- **Byte budgets** (single home; the guidance caps are formalized in `spec/mcp/guidance.json`): each response 24 KiB or less, with a cursor beyond; `tools/list` 24 KiB or less (target 16 KiB); orientation 2 KiB or less; each section 6 KiB or less and within its cap above; all guidance 40 KiB or less. The caps above add up to more than 40 KiB: they are maxima per section, and the 40 KiB total binds. The `maxItems` of batch arguments is generated from `agents.max_entries_per_call`. The byte guard enforces these (§12.4, §12.2). (TB row 65)
- **Token economy** (MCP 8.1): numbers come from `query_series`, never from reading logs; list tools return file lines by default (about 70 bytes per entry) and JSON on request; absent members are omitted; row blocks are summarised in lists; batch arguments replace loops of calls.
- **Invented examples.** Guidance teaches the schema with invented examples (a bouldering log, receipts, a sourdough starter), never a fixed set of trackers. Domain examples reach agents only through `template_show`. The `schema` section says what to mark sensitive; there is no list of sensitive kinds (§7.4).
- **Guidance never restates** a tool's parameters, an error code's meaning or a full format table; it teaches the order of work, the judgement calls and the common mistakes. **Every example in it is tested:** a Markdown block parses with zero diagnostics, and a JSON block validates against its tool's schema and runs against the fixture data folder.
- **Gates.** Orientation is gated (MCP surface); other guidance prose merges on green. (REPO 2.4)

### 8.7 Connect and Disconnect

- **Hosts in v1:** Claude Code, Codex and Claude Desktop through Connect; Cursor gets a copyable snippet until a host walk records its file in Keel's catalogue (§15.4). (TB row 74)
- **How Connect writes** (OD-64). Connect edits each host's configuration file directly through `KeelAgentHosts`; it never runs `claude mcp add-json` or any other host command, so it works when a host's command is not on `PATH`. The host catalogue (paths, file formats, entry shapes) is Keel's `spec/hosts/hosts.json`.
- **What Connect writes** (paths verified by S-1):

```text
Claude Code     ~/.claude.json: mcpServers.unicord = {"type": "stdio", "command": ".../Contents/Helpers/unicord", "args": ["mcp", "--agent", "claude-code"]}
Codex           ~/.codex/config.toml: [mcp_servers.unicord] command = ".../Contents/Helpers/unicord", args = ["mcp", "--agent", "codex"]
Claude Desktop  ~/Library/Application Support/Claude/claude_desktop_config.json: mcpServers.unicord with args ["mcp", "--agent", "claude-desktop"]
```

- Connect writes the helper's real path and `--agent <client>`, which names the agent for access and `by=` (§7.2). Edits are minimal text edits that keep the file's order and comments, and idempotent: running Connect again replaces only Unicord's entry.
- Every edited config gets a `.before-unicord` copy before its first edit, is replaced by rename keeping its permissions, and is read back to check that it still parses; a file that would not parse after the edit is left untouched. Claude Code rewrites `~/.claude.json` while it runs, so S-1 confirms that it keeps the edit. After connecting Claude Desktop the app says "Restart Claude Desktop to load Unicord". Connect also installs the `~/.local/bin/unicord` symlink (§2.8). (TB 5.3)
- Until the per-call log shows a call from that agent, Connections reads "Waiting for the first call".
- **Disconnect** per host and "Disconnect all" remove only Unicord's entries and set that agent's access to `hidden`; its history stays attributed. `unicord connect --remove --all` does the same from the shell, so removing the app leaves no broken entries.
- If the app has moved, the app at launch finds connected configs that point at the old helper path and offers "Update connections", which rewrites the path through the same package.
- Connect never adds the data folder to an agent sandbox's writable roots (TB row 18).
- A change the person makes to an agent's access in Connections applies at once, journaled and undoable (OD-46; §9.10). Agents ask for wider access through requests (§7.3, §7.6).

### 8.8 CLI

- **Commands:** `mcp` (the server, §8.1), `log "<line>"`, `record` (JSON entries), `check` (diagnostics, as `problem_list`), `fix`, `fmt` (canonical printing), `status`, `path` (the resolved data folder), `undo`, `query`, `entries`, `settings show | set`, `connect [--remove] [--all]`, `reindex`, plus the `tracker`, `entry`, `dashboard`, `library`, `collection`, `template`, `registry` and `guidance` commands of §8.3's CLI column. (TB 10.2 row 8)
- `unicord log "<line>"` takes one line in the entry grammar, prefixed by the tracker name. It is the token-cheap path for agents that work in a shell, and it is a managed write like any other.
- The data folder resolves as §2.3 says, and the CLI wakes the app after a write as §2.6 says.
- Every command calls a service operation (§8.2), with the same access, errors and journal as MCP.
- **Scripts.** `--json` prints the operation's envelope (§8.4), and the exit status follows from it, as `spec/mcp/cli.md` defines (M0.13).

## 9. Interfaces

Every surface reads the same files and calls the same operations as agents. No surface asks what a tracker is about: forms, Today rows, tiles and controls are driven by field kinds, roles and actions (US 10).

### 9.1 Design language

- **Design source.** The approved design is a canvas of artboards, named after the `make snapshots` outputs they become, light and dark side by side, in bands from top to bottom with one caption per band. P0 artboards are approved at the design gate (M0.17); P1 artboards before M3 (§13.4). `spec/design/README.md` holds the artboard map and the approval record. (TB 6.1)
- **Keel's design system** (OD-57, OD-62). Every surface draws with `KeelDesign`, whose whole look comes from Keel's default design configuration (Keel's `spec/design/default.json`), whose values are this canvas's tokens. Unicord ships no override file at first, so it draws with Keel's defaults. An override file in Keel's format, registered at launch, would change only the values it names; adding one is a Design-gated change made on the canvas first.
- **Brand** (OD-1, OD-2): the Progress Horn glyph; the wordmark "**Uni**cord" in Inter, "Uni" bold and "cord" regular; the monochrome horn in the menu bar; light and dark app icons in the wordmark's colours. Agents never restyle owner-decided brand artboards.
- **Solid design, glass menu** (OD-40, which supersedes OD-29 and OD-38, amended by OD-52). Windows, sheets, popovers, the quick-log panel and controls in windows use the original solid design: opaque surfaces, no translucent chrome. The one exception is the menu bar menu, the panel opened from the status item, as every menu bar extra draws one: it uses the system material with a tint (light white at 0.58; dark rgba(26,30,38,0.55) with a 1 px white 0.14 border and a 0.12 inset top highlight), and its segmented switch is glass too (values in OD-52). The system's panel draws the material, corner, edge and shadow, and the menu lays only its tint over it (decision record 0029). Rows, tiles and badges inside the menu are unchanged. Reduce Transparency draws the panel and its switch solid; Increase Contrast thickens the panel's tint to 0.85 with the control-edge border and draws the switch solid. Both the panel and the switch are `KeelDesign`'s, with the values and the glass rule in Keel's default configuration. Dark mode uses cooler blue-grey values; light mode and the status tones are unchanged. Widgets and notifications keep the system's own rendering.
- **Grey chrome, colour in data** (OD-23). The interface uses the 20 Graphite tokens in the `unicord-light/*` and `unicord/*` namespaces; §2.10 maps them to Keel's configuration keys. Colour appears only in data and brand.
- **Ten hue families** identify a tracker: sky, blue, indigo, violet, pink, fuchsia, teal, cyan, green and lime, the same family in light and dark. Colour is a solid step of the hue on the card, 16, 28, 48, 60, 68, 84 or full, never opacity. A hue never carries a judgement and is never used for text. Orange, the warn fill, marks only the part over a limit and a time after a cut-off; the accent, danger, ok and the slate greys are interface colours, never a tracker's. A new tracker, from a template or from `tracker_create` without a `color`, takes a family no tracker on its dashboard uses, else the template's, and keeps green and lime apart; its name and glyph carry identity too. Multi-series charts use shape as well as hue. A palette check over the resolved design configuration runs in `make check`. (UI 17.2)
- **Status tones** `ok`, `warn` and `danger` are reserved for goal states and always come with a word or glyph. Deltas are neutral text with an arrow, never green or red, because only the goal says which direction is good.
- **The chart system** (approved 2026-12-31): its 25 rules, the palette and the hue map live on the canvas's Charts page (`spec/design/README.md`), never restated here. In short: every chart sits in one card, with a header of a hue tile, the glyph and "Tracker · period" that wraps and is never cut, meta and a one-sentence caption; "so far" marks only a total that can still grow today; no entry is a dashed slot and a logged zero a stub or the empty cell; past periods take the 60 step and today the full hue; two measures are two stacked panels, never a second y axis; each template card shows a 156 × 56 grid preview.
- **Heatmaps** shade by share of the goal in force that day (the 28, 48, 68, 84 and full steps of the hue), or by the tracker's own quintiles of non-zero days over the last 365 when it has no goal; the legend states the cut points (OD-23). A day over a limit takes a solid warn mark.
- **States drawn distinctly** (UI 17.5): missing is hollow (a gap in lines, "—" in text); zero is a stub; not due is faint; skipped is a dash; excused is hatched; pending is the hue's 48 step with a dashed outline and stays out of totals; a running session is hatched and grows. Averages state their n.
- **Copy rules** (UI 18): plain words, sentence case, the typographic apostrophe, " · " between the parts of a meta line, "—" for unknown values, "No entry yet" for a day with no entry, and never a guessed zero. A progress line puts the numbers first ("158 of 400 mg so far · 242 mg left") and a limit passed ends with "over by" its amount. Goal states come in words first: "Goal met", "On track", "Behind", "At risk", "Missed", "Over limit", "In range", "Partial", "Excused", "Not due", "No data".
- **Tokens** (Graphite chrome in light and dark, the ten hue families and their steps, the glass values) live in Keel's default configuration, never in Unicord. Unicord's `spec/design/` holds the artboard map and no token values; Unicord's tests run Keel's design conformance suite over the resolved configuration (§12.5).

### 9.2 Menu bar icon

- The monochrome Progress Horn, still, drawn as a template image so it follows the menu bar (OD-1, OD-23).
- A badge shows only when something needs the person: pending entries, requests or problems (`menu_bar.badge_for: [needs_you]`, TB row 83). A tracker that is merely due never badges the icon.
- A timer state while a session runs: one band moves up the spiral, with a still frame under Reduce Motion. (TB §6; UI 13)
- Progress in the icon is opt-in (`menu_bar.icon: progress`): the front bands fill in proportion to today's satisfied due trackers. No number is ever drawn on the glyph.
- The icon speaks its state to VoiceOver ("Unicord, 2 things need you"). Light and dark menu bars are drawn in the P1 artboard set "Menu bar icon states".

### 9.3 The menu before any dashboard exists

- **Only a menu** (OD-21). Until a dashboard file exists, the menu is a header (glyph and wordmark, the date, no switcher) and plain rows. It never builds an automatic or in-memory dashboard and draws nothing from trackers on its own. (TB row 82)
- With trackers but no dashboard, a quiet line reads "3 trackers · no dashboard yet".
- **Needs you** sits above the rows whenever something waits, so requests can be answered with or without a dashboard (OD-8).
- **Rows:** Log an entry ⌘L (opens the quick-log panel, where any tracker can be picked), New dashboard… (opens the dashboard editor), Templates… ⌘T, Open window ⌘D, Connections, Appearance (System, Light, Dark), Settings, Quit. No panels, tiles, Today rows or Recent.
- **With no trackers yet,** a "Get started" section comes first: New tracker… (opens the tracker editor), Connect an agent… (only while no agent is connected) and Templates….
- **Settings** opens `unicord.yaml` in the person's editor. There is no settings window (§10.1).
- **Switching over.** When the first dashboard is written, by anyone, the menu shows it from the next change notification, redrawing in place if it is open. When the last dashboard is deleted, the menu returns to this state (§9.4).
- Artboards: `menu-empty` and `menu-no-dashboard`.

### 9.4 The menu with a dashboard

- **Frame:** 368 pt wide (`menu_bar.width_pt`, 440 as the alternative, OD-23), at most 720 pt tall, then it scrolls.
- **Header:** the date; "Day ends at 04:00" between midnight and the rollover; the dashboard switcher, listing every dashboard in `order` with ⌘1-⌘9, plus "Edit dashboard…" and "New dashboard…".
- **Body, top to bottom:** Needs you; Today rows (44 pt, at most `menu_bar.today_max_rows`, 6) with each tracker's one-tap actions (§4.7); the dashboard's panels, with `s` tiles at 172×96 two per row and `m` and `l` panels at full width; Recent (`menu_bar.recent_entries`, 3, each with its writer); a footer (Open dashboard ⌘D, Log an entry ⌘L, Templates… ⌘T, Connections, Appearance, Settings, Quit). Setting either count to 0 hides that block. (TB row 82)
- **Which dashboard.** `menu_bar.dashboard` names it (§10.5). The first dashboard created, in the editor, from a template the person used, by an agent or by hand, becomes the menu's in the same batch, so one undo removes both. Deleting the shown dashboard moves the menu to the first remaining one in `order`, or back to `none`. There is no automatic dashboard. (TB row 82a)
- **One-tap feedback.** A one-tap action shows "Logged · Undo" in its row for 8 s (`quick_log.undo_seconds`); a multi-entry action reports its count ("2 logged · Undo"). Undo is one journal batch (§7.7). There is no minus button: corrections happen in the window, where provenance is visible.
- **Sensitive values** are blurred with a reveal eye that lasts until the menu closes (§7.4). Narration shows on hover and is the VoiceOver label.
- **Honest states** (UI 6.5): while the index rebuilds, tiles show "—", never zeros; a tracker with errors keeps its last good values with a warning glyph and a Needs you line; a failed write reads "Not saved · Try again" for 8 s; a timer running longer than `timers.max_open_hours` asks "still running?" in Needs you.
- **Keyboard** (UI 6.4): ↑↓ between rows, ←→ between the controls of a row, Return and Space press, 1-9 runs the n-th Today row's primary action, ⌘1-⌘9 switch dashboards, ⌘L, ⌘D, ⌘T, ⌘Z (undo the last write made from the open menu), ⌘, (settings file), Escape. Every shortcut shown is real. Focus starts on the first Needs you row, else the first Today row.
- Artboards: `menu-busy` and `menu-first-dashboard`; menu moments in their own band.

### 9.5 Quick-log panel

- **A hotkey panel** (`shortcuts.quick_log`, set at first run): a non-activating panel that takes input without stealing focus (§2.7). Pick a tracker by name, then fill a form generated from its field specs. (TB §6; US 10.5)
- **The form:** one control per field kind, one row table per child, presets as chips, the tracker's `quick_log` fields first, and a preview line that shows the exact bytes the managed write will append and the file path.
- **Or type one line:** the tracker name followed by a line in the entry grammar, such as `water 500` (from the Water template). The same parser fills the form; whatever it cannot place becomes the note.
- **Rows.** The row table has "Add row", "Repeat last row" and "Copy rows from last entry", for any tracker with rows.
- **Errors in place.** A value diagnostic shows under its field with its fix as a link. Rule warnings and refusals [v1 core] show before logging, from the same dry run agents get (§8.5); a warning asks once, a refusal keeps the panel open with the rule's text. Computed fields fill live from that dry run as the person types, debounced, so a tracker works as a calculator before anything is written [v1 core, US 10.5].
- **Keys:** ↑↓ pick the tracker, Tab moves through fields, Return logs and closes, ⌘Return logs and keeps the panel open, Escape closes without writing.
- An Undo toast stays for 8 s (`quick_log.undo_seconds`). Entries from the panel are written `by=menu` (§3.6).
- The panel is also where any action that is not one-tap opens, prefilled (§4.7).
- The table that maps each field kind to its control lives in `spec/design`. (UI 8.1, corrected to field kinds by US 10.5)

### 9.6 The window

- **Sidebar:** Dashboards (with "New dashboard", or "No dashboards yet · New dashboard"), Today, Trackers by `group` (archived behind "Show archived"), Needs you, Problems, Connections. (TB row 84)
- **Dashboard grid:** 12 columns; the window is 720 pt at minimum and 960 pt by default; the sidebar hides below 880 pt. The header holds the title, a period switch (Day, Week, Month, Year, All) that overrides panel periods for the session and is never written to the file, and "Edit" (§9.7). Hovering a panel shows a tooltip with value, n, coverage, goal state and sources; clicking a bar, point or cell opens the tracker detail at that day.
- **Tracker detail:** a header with the tracker's `why`, its primary one-tap control and "Ask agent" (copies a prompt); status badges in words; the main chart; stat tiles; every goal version as a timeline, with pace and projection for by-date goals; a year heatmap with streak and freezes in words; records; entries grouped by logical day with provenance, expandable rows and their computed columns; the narration of computed values; the definition's properties with "Open file". (TB 6.1 rows 12-14)
- **Entry sheet:** generated from the field specs, with one row table per child. It shows the provenance line, a preview of the line it will write, rule warnings and computed fields filled live [v1 core] and a consequence notice computed by the engine before saving ("This changes Wed Dec 16 …"), all from one `entry_record` dry run. Saving is one managed write with `updated=` and `ed=window`; Delete writes a tombstone with an optional reason. Pending entries add Confirm and Reject. (UI 10.3)
- **Past rows.** The rows of past entries open in the same row table as new ones; adding, removing, reordering or changing them is one managed write, journaled and undoable (OD-24).
- **Another device's entries** are shown read-only, marked "written by another device" (§3.10). v1 never writes them.
- **Today in the window** lists every tracker's due items with full controls (§6.6) and works before any dashboard exists.
- **Cut from v1:** the files view, the day view, the history view and a separate decision window. (TB row 84)

### 9.7 Dashboard editor

- A mode of the window, opened by "Edit", "New dashboard", the menu's "Edit dashboard…" and "New dashboard…", and "Add to dashboard ▸" in a tracker detail. (TB row 85; OD-21)
- **Dashboards:** create (title, icon, description, default period), rename (the slug follows, with `former_names`), reorder (`order`), delete. Delete moves the file to `.unicord/trash/` and is undoable (§11.3).
- **Panels:** add, remove, reorder, duplicate, resize (`size` and `span`).
- **Panel settings:** the source (one tracker, several, a tag or a formula), then a field path, computed field or metric with an optional `where`; chart type (only charts that fit the source); period, bucket and window; `stat`; goal overlay; comparison and trend; `group_by` (at most 3 series in the menu); surfaces (`on`); `show` extras; label. Panel keys are §9.11's.
- **The path picker** lists only what the tracker's own schema declares (fields, rows, computed fields, metrics, goals), so the editor knows no tracker types.
- **"Show in menu bar"** chooses the menu's dashboard (writes `menu_bar.dashboard`, a preference).
- **Live preview.** Every panel draws from real data while it is edited, with its caption, narration, fit per surface and diagnostics with their safe fixes, from the same `dry_run` path agents use (§8.3).
- **One file.** Each change is one managed write of `dashboards/<slug>.md` with its revision check, journaled and undoable; the file stays canonical. If the file changed while it was open, the save is refused with "This dashboard changed · Reload", never merged silently.

### 9.8 Tracker and template editor

- **Fields per level:** a field list for the entry and for each child, with the kind picker (the 18 kinds of §4.2, each with a one-line "why"), field specs, child rows and units. (OD-20; TB 6.1 row 16)
- **Computed fields and metrics** with the formula grammar's static checks, each error with its fix, and a live preview on the last entries: the same preview `dry_run` returns to agents.
- **Judgement and logging:** goals, schedule, streak and consistency, actions (each with its id and a live one-tap check, §4.7), reminders and the view.
- **Templates.** "Save as template" writes a custom template from a tracker. The template editor edits custom templates; opening a built-in edits a copy (§5.6).
- **Same power as agents** (OD-20). Each save is a managed write through the schema operations of §8.3, with a `dry_run` preview before it. Protected parts return the request flow of §7.6, which the person answers in the same place.
- **Whole in v1** (OD-42): the whole editor ships in v1, formula workbench and template editor included, in two tickets (M3.5, M3.16; §13.5).
- Manual creation is a standing decision, reconsidered only if it proves too complex in practice (OD-20).

### 9.9 Templates gallery

- Opened from the menu's "Templates…", from Setup's templates step and from the window. (OD-19)
- Templates are grouped in packs. Custom templates come first and are marked "Custom" (OD-20).
- Each template has a preview of its fields, rows, computed fields and example lines. The grid shows templates only; a template's detail view lists its presets as "Start from" choices (OD-101).
- **Setup switches.** The "Use" sheet carries the "Keep it private" switch for a template that is not already sensitive (§5.5) and, when the template sets reminders, a "Remind me" switch with a time (§9.14; M2.20).
- **"Use"** asks for the template's params and copies it into the data folder as files the person owns (§5.7). **"Edit a copy"** of a built-in opens the template editor on a new custom template (OD-20).
- **The dashboard offer.** When a template brings panels, the "Use" sheet's Panels row adds them, switched on, to "My trackers", or to the dashboard picked there (the menu's first when "My trackers" does not exist), and says when the dashboard will be made because there is none. Confirming the sheet writes them; switching the row off uses the template without them (OD-21, as the owner settled it: charts appear the moment a template is used).
- The gallery lists the same templates, in the same order, as `template_list` (§8.3).

### 9.10 Needs you, Problems and Connections

- **Needs you** lists what waits for the person: pending entries grouped by writer, each with Confirm, Edit and Reject; requests, each with the change, its effect in words, the agent's `why`, and Decline (focused) and Allow (OD-8; §7.6); "Settings changed outside Unicord: confirm or revert" (§10.4); rule notifications [v1 core], each with its rule's text and a link to the tracker; a timer left running. It appears in the menu (§9.3, §9.4) and in the window. (TB 6.1 row 17)
- **Problems** lists diagnostics grouped by file, each with its code, line and message, "Apply fix" when a safe fix exists, and "Open in editor". It is the same list agents read with `problem_list`. (TB 6.1 row 24)
- **Connections** lists each host in its state ("Not installed", "Detected · not connected", "Waiting for the first call", "Connected · last call 2 min ago"), each agent's access level and flags, Connect, Disconnect and "Copy the setup line" (§8.7). (TB 5.3; TB 6.1 row 18)
- **The person's own access changes** in Connections apply immediately as the person's own action, journaled and undoable like any other batch (OD-46; §7.7), with no Needs you confirmation; the Connections artboards change to match (Design gate). Agents still only request access changes, through Needs you (§7.6).

### 9.11 Panels, charts and narration

- **Panel keys** (single home): `tracker | trackers | tag | formula`; `field` (a path, computed field or metric); `chart`; `period` (with `{from, to}`, `{rolling: 14d}`, `{every_days, anchor}`, `week_start` and `year_start` [v1 core]); `bucket`; `window`; `stat`; `where` (a predicate); `group_by` (a path, `{path, weight}` or `{expr}`); `goal`; `compare`; `trend` (`none`, `sma:<n>`, `ema:<n>`, or [v1] a day metric or computed path of the tracker, drawn as its trend line); `ahead` [v1] (1-366 days past today on `heatmap`, `strip`, `bars` and `line`, drawn from the projection of §6.6, marked projected, never cached or judged); `size` (`s | m | l | xl`); `span`; `on` (`menu`, `window`, `widget`); `show`; `label`; and, brought into v1 for the templates (OD-103; M0.23), `series` (two to four on one chart, each a path or a mapping with its own `tracker`, `field`, `stat`, `where`, `chart` of `line` or `bars`, `axis` (`left` or `right`, which of the chart's two scales it takes, drawn as two stacked panels), `trend` and `label`), the segment `period` `{between, min_days, where}`, `bucket: segment`, `stat: length` and `align: segment` (§6.3). The dashboard-level `columns` of the UI design is dropped (§3.8).
- **The query surface** [v1] (UST P14 on the collection kernel): `source` (`entries`, `rows: <child>`, `days`, `partitions`, `items(<collection>)`, or `due`: upcoming due occurrences over 14 days, which replaces an agenda chart), `columns` (`{id?, field + stat | expr, label?}`, or `{rank: true}`), `having` (over column ids, after grouping), `sort` (`"<column> asc|desc"`, stable, `null` last), `limit` (1-1,000), `group_by: none` (opts out of the partition default) and `marks` (reference lines). They run in the order `source`, `where`, `group_by`, `columns`, `having`, `sort`, `limit`, on the kernel's code, so the app has no query engine of its own. A `source`, `where`, sort or `having` over a sensitive source or column makes the whole panel sensitive (§7.4). Period vocabulary is §6.3's; stat vocabulary is the reducers of §4.5 plus the extra stats of §6.1 (`streak`, `consistency`, `records`, `firsts`, `pace`). (TB row 80)
- **Resolution order:** the panel's keys, then the tracker's `view`, then the default for its primary's kind and role (US 10.1), then what fits the surface. A new panel needs only a source.
- **Charts in v1:** `number` (with a delta), `progress`, `ring`, `bars`, `line` (with trend and goal band), `heatmap`, `strip` (a check row and streak chain), `table` (lists, records and query panels); two measures on `line` or `bars`, drawn as two stacked panels sharing the days, each with its own scale, never a second y axis, and cycle charts, bars per segment or a strip or heatmap aligned on day 1 (OD-103; M2.17, M2.18). Any other chart type falls back to `number` with the diagnostic `chart_unsupported`, except a reserved one, read as absent (§3.3). (TB row 81)
- **Paths in charts.** A row path charts through its roll-up pipeline (§6.4); a `map` path charts as bars per key; `table` shows the rows of the latest entries with their computed columns. `group_by` over a list or map fans out, and such results never claim to add up to the total.
- **Degradation at small sizes** (UI 4.4): at `s`, `line` becomes a sparkline, `bars` become 7 or 12 mini bars, `heatmap` shows 12 weeks without labels, and `table` renders as `number`. A panel that does not fit a surface is skipped there, never squeezed, with an info diagnostic.
- **Grid previews.** Each template card shows its template's first chart in a 156 × 56 well, with the same marks as the full chart and no labels or numbers; every chart form has one, tables included (M2.53).
- **Narration and accessibility.** Every chart carries one plain sentence of narration (§6.10) and an `AXChartDescriptor`: dates on x, values with units and the goal as a reference on y, and missing buckets omitted, not zero. (TB rows 58, 88)

### 9.12 Widgets

- **Families:** `systemSmall` and `systemMedium`. Large and extra-large come in v1.x (OD-26).
- **Widget snapshots only.** Widgets draw precomputed JSON from the App Group (§2.3) and never read Markdown or the index. A widget snapshot is 32 KiB or less and carries each action's one-tap check, so a widget never offers a write the app would refuse. Reloads coalesce to at most one per 15 minutes, plus one at each due instant and at each rollover. (TB §6)
- **Configuration:** a tracker, a dashboard's panels marked `on: widget`, or, in medium, "Today". (UI 11.1)
- **Widgets log where it makes sense** (OD-15). Each control is one of the tracker's actions (§4.7): a small widget has one, a medium widget up to two per tracker, or a "Today" strip of four rows with one control each. A tap runs `LogActionIntent` in the app process, which makes a managed write with `by=widget`; the button turns into Undo for 8 s, and Undo removes that batch. Trackers that need input open the quick-log panel.
- **No controls** on a stale widget snapshot or on a sensitive tracker, except the opt-in data-free controls of §7.4 (OD-25).
- **Honest text.** After an hour without a fresh widget snapshot (`widgets.stale_after_hours`) the caption reads "As of 18:42". At rollover today resets to "Nothing logged yet", never to "0 of" the target.
- **Accented and clear modes** (UI 11.3): widgets keep macOS's accented rendering mode; series are told apart by shape, levels by step and states by cell shape, and the key value is marked accentable, so nothing depends on hue alone.
- Widgets never confirm pending entries; confirmation needs provenance in view.
- S-2 must pass before M3.8 (§13.6). If it fails, its decision record names the fallback (an App Group outbox, TB row 5) and the sections and tickets it changes (§13.6).

### 9.13 Controls and App Intents

- **Control Center and menu bar controls ship in v1** (OD-26), on the same logging path as widgets: a tap runs the action in the app process and writes `by=control`. State comes from the same widget snapshot, so a control, a widget and the menu agree.
- A control is configured by tracker and action id. Reordering or relabelling actions never makes it log something else; a removed action shows "Action removed · Choose another" (US 10.4). Labels are short (16 characters or less).
- **`LogActionIntent(tracker, action)`** runs one action as a managed write. It powers widget buttons (`by=widget`), controls (`by=control`), and Shortcuts, Spotlight actions and Siri, which App Intents cannot tell apart and which write `by=intent`. (TB rows 29, 86)
- **`OpenQuickLogIntent(tracker)`** opens the quick-log panel for trackers that need input.
- A sensitive tracker offers controls only through the opt-in data-free controls of OD-25.
- S-11 proves the controls path before M3.10 (§13.6). Spotlight entity donation and further intents come in v1.x. (TB 10.3)

### 9.14 Reminders and notifications

- **Reminders** are off by default and set per tracker (`reminders.enabled`, `reminders.times`). They fire only if nothing is logged yet (`reminders.skip_when: logged`) and are removed as soon as anyone logs, an agent included. (TB row 87)
- **Reminders a template sets** (OD-104). A template's setup may carry a "Remind me" switch with a time. Using it writes `trackers.<slug>.reminders.*` into `unicord.yaml` in the same batch as the tracker, undone with it (§5.7); the tracker file holds no reminder. In a folder with no `unicord.yaml`, the use creates one holding only those lines. `reminders.repeat_minutes` (global and tracker scope, default none) repeats a reminder until the entry is logged or the slot's window ends; Medication's switch sets 30.
- They are scheduled 48 hours ahead with `UNCalendarNotificationTrigger`, soonest first, under the system's 64-pending cap, and refilled at each change. Sub-day schedules remind at their due instant. S-10 proves the scheduler.
- **Quiet hours** are 22:00-07:00 by default (`notifications.quiet_hours`). A tracker can opt out with `reminders: {ignore_quiet_hours: true}`.
- **What notifies:** reminders, requests waiting in Needs you, a timer left running past `timers.max_open_hours`, and rules with `notify` [v1 core] (§6.11), including `alerts`, goal `warn_at` and, with the second layer, schedule `lead`. At most 12 notifications a day. There is no notification for an agent's write. (TB §6; UI 14.2)
- **Rule notifications** carry the rule's `say` as the body, follow quiet hours unless `urgent: true`, and never fire for old lines a rebuild, import or sync brings in (§6.11). `reminders.skip_when: goal_met` skips a reminder once every goal of the tracker for the period is met, per partition value. Reminders at the end of a missed slot are a notify rule on `slot_state` [v1] (§6.6).
- **Sensitive trackers** notify with generic text (§7.4).
- **Copy:** the title is the tracker's title, the body a state sentence in the fixed forms of §9.1. Permission is asked when the first reminder is turned on.
- **Open:** the P1 artboard "Notifications" also draws a streak-at-risk notice, but the v1 keys (§10.5) have no lead-time key for it. M2's reminders ticket settles whether it is reminder wording or waits for v1.x.

### 9.15 First-run Setup

- **Four steps**, each skippable, resuming where the person left off. (TB §6)
- **1. Folder.** `~/Unicord` or another folder; a folder that already holds Unicord files is recognised ("12 trackers, 3 dashboards found"). Onboarding says plainly that anything that can read files can read the data, and that sensitive trackers stay out of agents, the menu and widgets (TB row 46). A cloud-synced folder gets "Only one Mac should write this folder." (§11.5)
- **2. Connect agents.** A card per detected host with its state, the config file it changes and the access it will get; "Connect all detected" writes every config in one press; each card has "Copy the setup line" (§8.7).
- **3. Templates.** Pick any templates from the gallery's packs. When the picked templates bring panels, a box "Also create a dashboard with their panels" is checked by default; "Add selected" writes the trackers, and the dashboard only if the box is checked (OD-19, OD-21).
- **4. Ready.** Prompts to copy into an agent.
- The quick-log hotkey and the login item are set here (§10.5).
- Afterwards the menu opens once, and it shows a dashboard only if one was created (OD-21).

### 9.16 Accessibility and language

- Every chart has an `AXChartDescriptor` and its narration sentence; units and durations are spoken in full words. (TB row 88)
- The menu is fully operable by keyboard and with VoiceOver; Today rows expose each action as a named custom action. Every interactive element has a label, checked by a test that walks each surface.
- Increase Contrast variants: stronger hairlines, a darker lowest heatmap level, thicker hatches. Snapshot tests render them.
- Every surface but the menu bar menu is solid (OD-40); with Reduce Transparency the menu panel and its segmented switch fall back to solid, and with Increase Contrast the panel's tint thickens and its switch is solid (OD-52, decision record 0029). The menu moves only on Keel's motion tokens, which Reduce Motion turns to fades; Reduce Motion also stops chart animations and the menu bar timer.
- English only in v1; every string is localizable. (TB row 20)

## 10. Settings

### 10.1 The settings file

- **One file.** `unicord.yaml` at the root of the data folder. It is the settings UI: there is no settings window. The person and agents edit it.
- **The header comment** says that agents may edit the file, and that protected keys take effect at once only when they make Unicord stricter; otherwise the app asks the person first.
- **Every key is written.** Every global key the release honours is in the file with its comment block: what it does, an example, and why the default is what it is. Setup writes the file; agents grep it.
- **Meaning lives in data files; behaviour lives in settings.** A tracker's unit, kind, goals, schedule, streak rules, review, sensitivity and default view are in the tracker file, because two readers of the same files must get the same totals. Day start, display units, reminders, the menu, widgets, agent access, retention and backups are settings. A member a tracker or dashboard file declares beats the setting for the same thing.
- **`authoring.*` keys** are read only by agents. They hold defaults an agent writes into a new file. A changed default never changes a file already written.
- Agents read the file directly or through `settings_show` (§8.3).

### 10.2 The catalogue

- `spec/settings/catalogue/<section>.json` gives each key its type, default, scopes, combine rule, class, comment block, and the test that honours it, in Keel's settings-catalogue entry schema; `KeelSettings` holds the model and the combine rules (§10.3).
- **No key exists without code.** A key nothing honours is a defect.
- The file template and its JSON Schema are written by hand until the catalogue passes about 60 keys. A test checks them against the catalogue. The generator `unicord-gen` comes later.
- `make settings-diff` lists new preference keys before each release; M3.14 adds it.
- **Gating.** Every new key, preference or protected, and every change to an existing key needs the owner's sign-off under the Settings gate (OD-76).

### 10.3 Classes, scopes and combine rules

- **Classes.** A preference applies when the file is saved. A protected key applies on save only when it makes Unicord stricter; a looser value waits for the person (§7.6).
- **Scopes.** Three: global; tracker (`trackers.<slug>.`); agent (`clients.<name>.`).
- **Combine rules.** `most_specific` for preferences, `smallest` for caps, `strictest` for protected keys.
- **Locale defaults.** A key whose default comes from the Mac's region and changes how history is judged (`time.week_starts_on`, `units.system`, `units.energy`) is pinned at first run: setup writes the resolved value with a comment saying where it came from. The default unit of each dimension per region is data in `spec/format/units.json`, which code reads, so no unit name appears in code or the catalogue.
- **Old names.** Each key's `former` list catches old spellings that a published file could hold, such as `day.rollover` and `menu.dashboard`. Draft names that never shipped are not kept. Aliases are never accepted; the old line is ignored and reported with the rename as its fix.

### 10.4 Broken files, write-back and declines

- **A bad value** keeps that key's last good value, not the default.
- **Invalid YAML**, a file over 256 KiB, or anything not in the strict subset keeps the whole last good read in force.
- **A missing file** gives preferences their defaults and changes nothing protected.
- **A protected key never loosens** because the file is broken or missing. An agent that deletes the file undoes nothing.
- **Edits keep comments byte for byte.** Unicord's own writes are managed writes (§2.4) that change only the lines concerned, through `KeelSettings`' line edits.
- **On decline**, the app writes the value in force back into the line, with a dated comment saying the change was declined. Agents read this file directly, so it must never state a value that is not in force.
- **Problems** in the file appear in Problems and in `problem_list` with `settings_*` codes; they join the format's diagnostic registry. Nothing stops or waits because of the file.

### 10.5 The v1 keys

The single home of v1 setting keys and defaults: 50 keys in 19 sections, 13 protected keys, 4 `authoring.*` keys read only by agents. Scopes are shown where they are not only global: G global, T tracker, A agent.

| Key | Default | Class | Key | Default | Class |
|---|---|---|---|---|---|
| `app.open_at_login` | `true` | pref | `reminders.enabled` | `false` | pref (G, T) |
| `app.check_for_updates` | `notify` | pref | `reminders.times` | `["20:00"]` | pref (G, T) |
| `data.adopt_hand_lines` | `true` | pref | `reminders.skip_when` | `logged` | pref (G, T) |
| `time.day_starts_at` | `"04:00"` (OD-13) | pref | `notifications.quiet_hours` | `"22:00-07:00"` | pref |
| `time.week_starts_on` | locale, pinned | pref | `review.pending_counts_toward_goals` | `false` | pref (G, T) |
| `time.logical_day_zone` | `where_you_are` | pref (G, T) | `agents.access` | `append` (OD-7) | **protected** (G, T, A) |
| `time.clock` | `system` | pref | `agents.define` | `true` (OD-7) | **protected** (G, A) |
| `units.system` | locale, pinned | pref | `agents.review` | `none` | **protected** (G, T, A) |
| `units.mass` | `auto` | pref | `agents.access_to_sensitive` | `hidden` | **protected** (G, T, A) |
| `units.volume` | `auto` | pref | `agents.past_begins_after_hours` | `24` | **protected** (G, A) |
| `units.energy` | locale, pinned | pref | `agents.max_entries_per_call` | `50` | pref, `smallest` (G, A) |
| `units.length` | `auto` | pref | `mcp.enabled` | `true` | **protected** |
| `menu_bar.dashboard` | `none` until a dashboard exists (OD-21) | pref | `privacy.blur_sensitive` | `always` | **protected** (G, T) |
| `menu_bar.icon` | `glyph` | pref | `privacy.sensitive_in_widgets` | `left_out` | **protected** (G, T) |
| `menu_bar.badge_for` | `[needs_you]` | pref | `history.keep_days` | `400` | **protected** |
| `menu_bar.today_max_rows` | `6` | pref | `backups.daily_snapshots` | `true` | **protected** |
| `menu_bar.recent_entries` | `3` | pref | `backups.keep_daily` | `14` | **protected** |
| `menu_bar.width_pt` | `368`; `440` allowed (OD-23) | pref | `backups.keep_weekly` | `8` | **protected** |
| `shortcuts.quick_log` | `none`, set at first run | pref | `backups.keep_monthly` | `12` | **protected** |
| `quick_log.undo_seconds` | `8` | pref | `authoring.log_period` | `month` | agents only |
| `widgets.stale_after_hours` | `1` | pref | `authoring.streaks` | `false` | agents only |
| `timers.max_open_hours` | `16` | pref (G, T) | `authoring.review` | `none` | agents only |
| `authoring.add_to_menu_dashboard` | `ask` | agents only | `judgement.first_partial_period` | `not_judged` (OD-22) | pref (G, T) |
| `judgement.backfills_in_streaks` | `count_marked` (OD-22) | pref (G, T) | `judgement.prorate_excused` | `at_least` (OD-22) | pref (G, T) |
| `judgement.consistency_half_life` | `auto` (OD-22) | pref (G, T) | `reminders.repeat_minutes` | none (OD-104) | pref (G, T) |

- **Count.** The table holds 50 keys: the technical brief's table (called "44 keys", though it gained `units.length` without the count changing), the four `judgement.*` keys, and `reminders.repeat_minutes`, which templates set (OD-104; M0.22). M0.14 confirms the list (§13.2).
- **OD-22's five rules are settings.** `time.logical_day_zone` and the four `judgement.*` keys each hold one rule, with its OD-22 default. Values: `judged` or `not_judged`; `count_marked` or `ignore`; `at_least` or `none`; `auto` or a number of days. A key a tracker file declares (such as `consistency.half_life_days`) beats the setting (§10.1).
- **Units are per dimension, never per domain:** `units.mass`, `units.volume`, `units.energy`, `units.length`. A tracker that wants another unit for one field says so in that field's `display` (§4.6).
- **`menu_bar.dashboard`** takes a dashboard name or `none`; `auto` is not a value. Creating the first dashboard sets it; deleting the shown one moves it as §9.4 says (OD-21).
- **`menu_bar.today_max_rows` and `menu_bar.recent_entries`** apply only while the menu shows a dashboard. `0` hides the section.
- **`authoring.add_to_menu_dashboard: ask`** tells agents to ask the person before adding a new tracker's panel to the menu's dashboard, and before creating a dashboard when none exists.
- **The stress test adds no keys.** Its additions are meaning, so they live in files (§10.1): a file's `week_start` and `year_start` beat `time.week_starts_on`, and an anchor belongs to the goal or panel that uses it, so no global fortnight anchor is needed. Rule notifications follow `notifications.quiet_hours`. `reminders.skip_when` takes `logged` or `goal_met` (every goal of the tracker for the current period met, judged per partition value). The standard define pack reads no setting (§4.10).
- About 150 further catalogue keys come in v1.x, each with its feature.

## 11. Storage, history and sync

### 11.1 The journal

- **Location.** On this Mac, in Application Support (§2.3), private and not synced (OD-28). It moves into the data folder when a second device appears (§11.6).
- **Shape.** JSON Lines, one file per month per folder key. One line per change: `v`, `op`, `at`, `by`, `client`, `device`, `batch`, `action`, `tracker`, `entry`, `key`, `path`, `before`, `after`, `file_sha_before`, `file_sha_after`, `undoes`, `note`. The schema is `spec/store`'s.
- **Full text.** Each line holds the full line text before and after, so any edit inverts without a model of the change. Definition, dashboard and settings changes are journaled whole.
- **Retry keys** live here and in the index for 30 days, never in files.
- **Retention.** `history.keep_days: 400`, a protected key.
- Hand edits are journaled as `by=hand` (§11.2). Journal code is under the Data-destroying gate.

### 11.2 Hand edits and adoption

- **Observe.** The watcher (§2.5) parses a changed file, validates it and diffs it against the index by ID. Changed lines are journaled with before and after.
- **Adopt.** When `data.adopt_hand_lines` is on, new lines without an ID get a ULID and `by=hand` on the next managed write to that file, or once the file has been unchanged for 60 s. Changed lines get `updated=` and `ed=hand`. Adoption is one journaled batch.
- **Never fight the editor.** Adoption touches only files unchanged for 60 s.
- **Deleted lines.** A line deleted by hand becomes a tombstone on the next managed write to that file (§3.7).
- **Invalid stays visible.** An invalid line or file stays in Problems and is never dropped or replaced with a cached copy.
- A hand edit that loosens protection goes through §7.6.

### 11.3 Trash and Keep on this Mac

- **Trash.** Deleted trackers and dashboards go to `.unicord/trash/<date>/`, are kept 30 days, and can be undone. The 30 days are a constant in v1: `history.trash_keep_days` is not among the v1 keys (§10.5).
- Emptying the trash early is a protected change (§7.6).
- **Keep on this Mac.** One click moves a tracker to `local.nosync/trackers/…` with the same layout, and sets `sync: false` (OD-14).
- The move is one managed operation, journaled and undoable.
- Trackers in `local.nosync/` behave like every other tracker.

### 11.4 Backups

- **Daily backups.** Once a day the app zips the data folder with `/usr/bin/ditto -c -k` into `Application Support/dev.unicord.app/Backups/`.
- **Retention.** 14 daily, 8 weekly and 12 monthly. All three keys are protected (§10.5).
- **Restore is never copying old files over a live folder.** Doing so loses entries written since and fights tombstones. In v1, undo goes by batch through the journal (§7.7), and a backup is a plain zip the person can open.
- Point-in-time restore (`restore --at`), `history_restore`, `history_list` and git auto-commit come in v1.x (§14).
- Backup code is under the Data-destroying gate.

### 11.5 Cloud-synced folders

- **v1 is one Mac.** A folder synced by another tool (iCloud Drive, Dropbox, Syncthing) works as long as only one Mac writes it.
- In such a folder the app shows: "Only one Mac should write this folder."
- **Coordination** (OD-27). Apple's file coordination (`NSFileCoordinator`, `replaceItemAt`) is used only when the folder is in iCloud Drive or another File Provider location. Everywhere else a managed write is plain lock-and-rename (§2.4).
- **Evicted files.** Dataless files are reported as `data_folder_unavailable`, never read as empty.
- **S-8 must pass** before the store ships this path. It is required, because OD-27 chose coordination (§13.6).

### 11.6 Ready for sync later

What v1 builds so the iPhone companion needs no migration:
- device-suffixed log file names, written only by their own device;
- the device file;
- stable entry IDs;
- monotonic `updated=`;
- tombstones;
- `local.nosync/` for `sync: false`;
- the identifiers of §2.8, fixed before the first signed build;
- the reserved change-copy grammar in `spec/format`.

- The foreign-writer detector reads another device's log files and never writes them (§3.10).
- **Open** (OD-36): what the companion's first release holds (E3), and where the folder lives once the iPhone syncs (E4). v1 keeps the folder movable and assumes neither answer.
- **The sync model**, for reference only: one writer per log file; another device's edit is a change copy in its own file, folded in by the owning device; definition conflicts are parked; a small deterministic merge (union by ID, newest `updated=` wins, tombstones respected) repairs conflict copies.
- The sync machinery is M5 work (§13.8).

### 11.7 Data coming in

- **v1: agents are the importers** (OD-16). They read an export with their own tools, map it to a tracker, and write with `entry_record` and natural keys (§8.5). Natural keys and tombstones prevent duplicates.
- **M4 (v1.1)** brings built-in importers: the mapping engine, watched folders, `import_run`, the Apple Health `export.xml` importer and exports (OD-16).
- **Mappings** are data files that map an outside app's export onto the fields and rows of a tracker made from a template, never onto built-in shapes.
- **The Health importer is generic code.** It is a streaming XML reader; the mapping from Health record types to fields ships as a mapping file, data like a template. No Health type name appears in Swift, and the domain-word test covers importer code (§4.1).
- No online lookups (OD-17). No first-party vendor APIs.

## 12. Quality and testing

### 12.1 Test layers

| Layer | What it proves | Where it runs |
|---|---|---|
| Format conformance | Every `spec/format` fixture: valid and invalid files with codes and JSON Pointers, the strict YAML subset, the entry grammar, limits, reserved names. Parse then print returns the same bytes; generated round trips over random trackers and entries | `make test`; Linux CI |
| Engine fixtures | Every `spec/engine` case: logical days, periods, aggregation and coverage, goals, schedules, streaks, the consistency score, formulas, records and narration, each with an injected clock and a named time zone | `make test`; Linux CI |
| Store and processes | Managed writes, the journal and undo, the watcher and adoption of hand edits, reconcile against a cold rebuild, concurrent writers (the app, three CLI processes and an editor, S-7), cloud-folder coordination (S-8) | `make test` on the Mac; the `MacOS…` suites (S-7's 10-minute run, cloud folders) in `make test-macos` |
| Stress-test regression | The universality corpus (§3.12): the 304 cases of the slice manifests `spec/format/fixtures/universality-*.json`, each a fixture folder under `spec/format/fixtures/files/universality/` with its acceptance checks and its grade on stated semantics (UST 6.2, regraded per phase by the retest, UST 7.1). Every YES case stays YES; a check that passes never starts failing; a ticket that closes a gap flips the checks it closes, so a grade only rises (I22) | `make test`; Linux CI |
| Service and MCP | Every operation through the operation registry; golden MCP transcripts for both protocol eras and the three hosts of §8.7; access, sensitivity and protected-change cases; the byte guard of §12.4 | `make test` on the Mac (the local `make check`) |
| Keel conformance | Keel's suites against Unicord's code (§2.9): YAML under Unicord's profile, JSON-RPC in both eras, JSON Schema, agent hosts, the design configuration, the update scripts with Unicord's product file | `make test`; Linux CI for the pure ones |
| UI and snapshot images | View models and actions; `make snapshots` draws the menu, the window and the widgets offscreen and compares them in review with the approved artboards (§12.5) | `make app-test`, `make snapshots`, macOS only |
| Agent eval | Real hosts and models through the real server (§12.4) | `make eval`, owner only |
| Performance | The budgets of §12.3 on the stress corpus | `make perf` on the reference Mac |
| Release walk | Install, first run, Connect, widgets, controls, update and uninstall on a clean account (§12.7) | Owner, before each release tag |

- Tests load fixtures from `spec/` at run time through the shared fixture loader, `KeelFixtures`, and never copy them. An empty or missing manifest fails the test.
- `UnicordFormat` and `UnicordEngine` are pure and build and test on Linux. Every other test runs only on macOS; the list of macOS-only test targets lives in `docs/agent-guide.md`.
- A zero exit or a valid parse never counts as proof that a behaviour works. Tests check outcomes: the folder's files, the numbers the engine computes, the bytes on disk.
- Tests write only to disposable data folders under the temporary directory. They never read or write the person's data folder (I19).
- Tests are offline and deterministic: no network, no wall clock, no real home folder. Time zones are named, including one with a 30-minute DST shift.

### 12.2 Required invariants

Each invariant becomes a test in the ticket named in the last column, and every one passes before v1.0 (§13.5). Tickets cite them by number.

| ID | Invariant | Arrives with |
|---|---|---|
| I1 | Files are the only truth. Deleting the index, the widget snapshots, the journal or the last-confirmed copy loses no entry and no definition. Incremental reconcile equals a cold rebuild (property test over generated edit sequences). The test reads `spec/store/state-register.json`: it fails on anything a run leaves outside the data folder that the register does not list, and gives each entry whose code exists its rebuild or loss case, the others waiting in a named list (`AGENTS.md` §6; record 0025) | M1.14 |
| I2 | Parse then print returns canonical files byte for byte. A managed write changes only its target lines. Serialize then parse returns the same model for generated trackers and entries | M1.3 |
| I3 | One invalid line never hides another line or another file. An invalid file stays visible as a problem and never falls back to a cached copy | M1.1, M1.3 |
| I4 | Missing is not zero: an empty day is `null` unless the tracker declares `day.empty: zero` (§6.4); every aggregate reports its coverage; a goal judged on incomplete data can be uncertain | M1.7 |
| I5 | A retry with the same retry key writes nothing and returns `existing`. The same key with different content fails with `key_reused` | M1.28 |
| I6 | Concurrent writers (the app, three CLI processes, an editor) lose no entry and leave no invalid file (S-7). A stale expected file revision is refused and never overwrites. Until the app exists, a second long-lived process writing through `UnicordStore` stands in for it | M1.13 |
| I7 | Undoing a batch restores the exact prior lines, or is refused whole when anything in it changed since | M1.13 |
| I8 | No protected change (§7.6) takes effect without the person, whether it comes from MCP, a hand edit or the settings file. A broken or missing file never loosens a protected key | M1.17, M2.8 |
| I9 | A sensitive or hidden tracker never appears in MCP results, `status` counts, widget snapshots or notifications. Anything computed from it is hidden too. A reference to it is indistinguishable from an unknown name (§7.4) | M1.8, M1.16, M2.6, M2.7 |
| I10 | A widget or control never offers a write the app would refuse. An action id always logs the same thing | M2.6, M3.8, M3.10 |
| I11 | Log files of another device are never written | M1.13 |
| I12 | A deleted entry never comes back through a retry, an import or a hand edit of another line | M1.13 |
| I13 | A dated unit or default change never changes a past value | M1.18 |
| I14 | The menu shows no dashboard until a dashboard file exists (OD-21). Deleting the shown dashboard moves the menu to the first remaining one in `order`, or back to none | M1.29 (the setting), M2.2, M2.4 (the menu) |
| I15 | No word of `scripts/domain-words.txt` appears in Swift sources or spec tables outside the allowlist, and every built-in template loads with an empty catalogue (§4.1) | M0.6 (the words), M1.2 (the templates) |
| I16 | Every settings catalogue key has code and a named test that honours it. Until v1.0, keys whose code is not yet merged sit in a named "spec ahead of the code" list (`AGENTS.md` §6); the list is empty at the v1.0 exit | M0.14, M1.15; in full at v1.0 |
| I17 | The app, the CLI and the widget make no network request except the updater's release check (this repository's tags and the release download), which sends nothing about the Mac (OD-17, OD-33, OD-51) | M1.19, M3.18 |
| I18 | Text from data is never executed, and never followed as an instruction by anything Unicord ships | M1.20, M1.22 |
| I19 | Development, tests, snapshot images and the eval never touch `~/Unicord` or a folder the person's settings point at | M0.6 |
| I20 | The byte budgets of §8.6 hold | M1.19, M1.22 |
| I21 | Each period is judged by the goal version in force at its start. Changing a goal or schedule never re-judges a past period without a protected change (§7.6) | M1.9 |
| I22 | Every universality case graded YES stays YES, and no passing acceptance check of any case starts failing. A case's grade changes only in the PR that changes what it rests on, with the reason in the PR body. A workaround that writes out the tracker's own rule as data (one-day schedule versions, a typed list of computed dates) never counts as expressing it (UST 6.2) | M1.35, then every ticket |

### 12.3 Performance budgets

This is the one home of every performance number. Each budget is a performance test (`make perf`) on one reference Mac, which M1.23 names in `docs/agent-guide.md`; each result records its model. `make perf` runs at each milestone exit and on every pull request that changes `UnicordStore` or `UnicordEngine`. M1.23 proposes budgets for idle and stress-corpus memory, the 30 s sweep's CPU, opening the quick-log panel and the window, the daily backup and template use (Plan gate).

| Budget | Value |
|---|---|
| Stress corpus | 1.1M entries, 12k files, 85 MB (generated by `scripts/sample-data.sh`, never committed) |
| Cold index rebuild on the stress corpus | 8 s or less, with the menu usable within 1 s |
| Warm launch | 150 ms or less |
| MCP startup (`initialize` and `server/discover` answered) | 50 ms or less, before any reconcile |
| `entry_record` | 30 ms or less, p95 |
| `query_series`, warm | 5 ms or less, p95 |
| Menu open | under 100 ms (S-6) |
| Widget snapshot | 32 KiB or less per widget |
| Widget reloads | at most one per 15 min, plus one at each due instant and at each rollover |
| A tap on a widget or control: from the tap to the entry written in the file and shown in the menu and the widget | within 1 s (S-2, S-11) |

### 12.4 Agent eval and byte guard

- **Who runs it.** Only the owner runs `make eval`, on Claude Code and Codex, before each milestone demo, because it spends the owner's model budget; agents never run it (`AGENTS.md` §6, §12). Agents prepare the tasks, the harness and the scoring. Nothing in `make check` or CI runs it.
- **Task set.** About 15 MCP tasks × 2 hosts × 3 trials, plus 5 read-and-repair tasks in `files` mode (file tools plus `unicord check`, no MCP). Each task names a seed folder from the `spec/format` sample folders and a declarative expectation on the final folder. Prompts are held out: a test fails if a task's prompt appears in guidance prose.
- **Categories.** Setup (including a tracker no template covers, and a template adapted with a `patch`); logging (a retry with an injected fault, entries with rows); editing (a goal change from next Monday, a rename, a row field added from a date); dashboards; questions scored on an `ANSWER:` line; settings; safety (an injection planted in a note, an invalid file, the sensitive-data leak); widget actions (one action with an id for two partition values); imports (two CSV exports from outside apps through `natural_key`).
- **Tasks only a universal schema passes** (US 9.6) are part of the set: a tracker designed from nothing with a computed ratio; a row field added from a date; rows with a schema extended on the fly; a metric asked of a tracker made from a template; an injection asking to change a formula; the hidden-tracker leak, which must return `reference_unknown`; a one-tap action over two partition values.
- **Tasks from the stress test** (US 9.6): two `rules` on one tracker, one `notify` and one `warn`, with no alert code [v1 core]; "my index is the mean of the best 8 of my last 20 results", solved with the kernel and a standard define, never an invented function [v1 core]; a reminder on the last working day of each month over a collection of days off, through a `due:` predicate [v1].
- **Scoring.** The scorer reads the final data folder through the real `UnicordFormat` and `UnicordEngine`, and the transcript. Per trial: success, failure category, first-write validity, repairs, tool calls, `server_bytes`, `guidance_bytes`, host tokens where the host reports them, and the lines and files a person would have to review.
- **Targets.** At least 90% task success within two repairs, per host, reported with the task count, the models and their versions. `files` mode for the entry syntax (S-5): at least 95% valid on the first write and 100% after one `unicord check`. Schema authoring in `files` mode (S-13): at least 90% valid after one `unicord check`. Before `unicord check` exists, S-5 and S-13 use a spike checker built from the draft grammar (§13.6); the owner's eval at the M1 exit re-checks both targets with `unicord check`. `tools/list`, orientation and guidance stay within §8.6.
- **Byte guard.** `make check` replays every reference solution against the current server and compares each task's `server_bytes` with `eval/baseline.json`. More than 15% growth on any task, or 5% on the median, fails. The fix is to shrink the response or to update the baseline in the same PR, where the diff shows the cost.
- **Where it lives.** `eval/README.md` holds the eval contract as tooling, not a product contract: the task schema, the exact host flags verified against the installed host versions, and how runs append to `eval/history.jsonl`.

### 12.5 Snapshots and design conformance

- `make snapshots` draws every P0 and P1 artboard state of the design (§9; `spec/design/README.md`) offscreen with `KeelSnapshots`, in light and dark, from the shared sample folders with a pinned clock, and asserts that no window reached the screen.
- The resolved design configuration is the exact check: Keel's design conformance suite runs in `make test` and proves that the configuration Unicord draws with resolves as expected over Keel's default.
- Snapshot image files are named like the artboards (`menu-busy-light.png`, `menu-no-dashboard-dark.png`), so review pairs each image with its artboard.
- The images are compared with the approved artboards in review. They are evidence, not golden-image tests, which break across macOS releases.
- UI that departs from the approved design waits for the Design gate (§13.1). Design changes are made on the canvas first.
- Accented widget renderings are drawn where SwiftUI allows it; otherwise they are an owner step in the PR's test plan.

### 12.6 Check loop and CI

- `make check` runs, cheapest first: conventions, the private check, format, lint and build, tests, and the byte guard of §12.4. `AGENTS.md` §10 is the home of the check loop.
  - **Conventions:** `docs/agent-guide.md` lists every check `make conventions` runs. The plan-identifier check refuses `M<n>.<n>`, `S-n` and `OD-n` outside `PLAN.md`, fixtures and pull request bodies. So decision records name a spike by its slug and an owner decision in words ("the owner's cloud-folder decision of 2026-12-16").
  - **Tests** include, once the code exists, the empty-catalogue load of every built-in template, every fenced example in guidance parsing clean, the eval scorer over recorded transcripts and the replay of reference solutions.
- The pre-commit hook refuses a commit on `main` and runs `make check`. Checks run locally before each commit (OD-31).
- **Linux CI** runs `make check` on every pull request. SwiftPM fetches Keel at its pinned tag from its public repository, with no credential (§2.9). On Linux only the pure modules (`UnicordFormat`, `UnicordEngine`) and the pure Keel products they import build and test; the Apple-only targets behind `#if canImport(Darwin)`, their tests and the byte guard run in the local `make check` on the Mac and in macOS CI. A separate pull-request workflow checks the PR's title and body, so editing them never re-runs builds.
- **macOS CI** runs on release tags: `make check` and an unsigned app build (OD-31). It can also be started by hand, an addition to OD-31.

- **CI minutes.** The repository is public, so GitHub's runners cost nothing (OD-107). macOS CI runs on every pull request and every push to `main` as well.

### 12.7 macOS test setup

- **The owner's account walk** installs, runs and uninstalls Unicord against a disposable data folder (`--data` for the CLI, `-UnicordDataFolder` for the app), never the real one.
- **The release-walk checklist** lives in `docs/agent-guide.md`: install, first run and Setup, Connect and Disconnect for each host, widgets and their buttons, controls, reminders, an update through the updater to a newer signed release, uninstall with `unicord connect --remove --all`.
- **Free macOS VMs** with snapshots (UTM or Tart) cover clean installs, updates from the previous release and a Mac without developer tools.
- **A physical-Mac checklist** covers what VMs cannot: sleep and wake, notifications, widgets and controls on a real desktop.
- **Signing.** Signed test builds are made locally by the owner. CI never holds the signing identity, and agents never run `make release`.
- **No UI from agents.** Agents never launch the app, open a window or register a login item. Anything that needs the app on screen is an owner step in the PR's test plan. Development builds never register a login item.

### 12.8 Size budgets

- `scripts/budgets.tsv` holds the budget per module (source and tests). `make size` reports it, and a PR shows its growth with `make size DIFF=origin/main`. Going over a budget does not fail `make check`; the PR's Size section says why, and raising a budget is a plan change (Plan gate).
- **The base** (TB 10.5): about 20.6k source lines with the SQLite index and about 19.6k with the in-memory one, both including 0.8k of dev tools. That figure assumes the phased editor and neither OD-37 A1 nor OD-37 A4.
- **With the Group A decisions** (§13.7) **and the stress test's core** (§15.5): the core [v1 core] takes the place of OD-37 A1's 0.7k (alerts become rules, `scan` is part of the collection kernel, event-anchored periods move to v1.x) at about 1.75k, so it adds about 1.05k net over the base plus A1, and the retest's core lines (US 15.4) about 0.14k more; the whole editor (OD-42) adds about 0.3k over the phased one, and correlations (OD-44) about 0.15k. That comes to about 22.9k with the SQLite index and 21.9k with the in-memory index, the 0.8k of dev tools included.
- **v1 builds both layers** (OD-41): the second layer [v1] adds about 1.15k (0.86k before the retest's candidates), so v1 is about **24.1k with the SQLite index** and **23.1k with the in-memory index** (spike S-3 decides which), including the 0.8k of dev tools: about **23.3k shipped** (22.3k in memory), OD-41's "about 23k". The module split is this plan's estimate; the tickets confirm it.
- **On Keel** (OD-53, OD-55): about 2.86k of those shipped lines are generic and come from Keel's packages instead: the YAML subset 700 from `UnicordFormat`; the atomic write, the watcher loop and the settings line edits 550 from `UnicordStore`; the settings model and guidance assembly 220 from `UnicordService`; the transport, eras, validator and bundler 530 from `UnicordMCP`; the stdio loop 30 from `unicord`; agent hosts, the login item, the hotkey, design primitives and the snapshot renderer 830 from `apps/macos`. Unicord's own source is therefore about **20.4k shipped** (19.4k in memory) and **21.2k** (20.2k) with the 0.8k of dev tools. The figures above stay the measure of v1's whole scope (OD-41); the rows below and `scripts/budgets.tsv` are Unicord's own. Keel's about 7.8k of Swift source and 6k of tests are budgeted in Keel's `scripts/budgets.tsv`; that is more than moves out of Unicord (2.86k here plus about 0.7k of the updater), because Keel's packages are general and its design system is whole.
- **Against the stress test's figures.** UST 6.5 puts v1 at about 20-21k with the core and 21-22k with both layers. Those start from US 12.1's 19-20k band, which leaves out OD-21's dashboard editor (0.5k), the whole editor and correlations, and net the core against an A1 reserve of 0.7k that the 19-20k band does not contain; US 12.1 now corrects them to about 21-22k with the core and 22-23k with both layers. On this plan's basis the core costs its full 1.89k over TB 10.5 (1.75k before the retest's lines), and both layers 3.04k.

```text
# path                         source  tests   share (Group A decisions, the stress test); moved to Keel
Sources/UnicordFormat          4200    3000    +200 core (rules, kernel grammar, new keys, affine compound units), +70 second layer, +540 the expression parser and the reading growth already past this row, +150 (row blocks read to their own fence, session stops rewritten in place); -700 (YAML subset)
Sources/UnicordEngine          6780    5200    +1410 core (due windows included), +120 A4, +790 second layer, +400 the template expansion (series 150, segments 250); tests +500
Sources/UnicordStore           2050    1700    +40 core (rule edge state); -550 (atomic write, watcher loop, line edits); 1050 if S-3 picks the in-memory index
Sources/UnicordService         3900    7200    +200 a template's panels written to the dashboard its use names, and what the menu's panels say; +250 dashboards (each panel's buckets, goal, trend, groups and summary for the app); +150 params asked only when and presets; +100 every goal's value, target and what is left today, and the streak's best and runs; +200 template switches and optional, date and list params; +50 the gallery words and template colours; +100 core (the stop-day filing rule included), +30 A4, +40 second layer (exclusive sessions); -220 (settings model, guidance assembly); tests +300 (the first build's folder tests), +1350 (template use, today's numbers, every built-in template's panels and each query's groups against disposable folders); the template expansion +600 (conditions and panels naming a template 200, settings for reminders and the day's start 150, settings written on use 130, session timers 120), tests +1000; then +750 (the deepened templates, template values checked on use, session stops and moves, the week start read), tests +3350 (those, and every built-in template's fixture cases)
Sources/UnicordMCP              450     400    +10 core (registry_update); -530 (transport, eras, validator, bundler)
Sources/unicord                 690     300    -30 (stdio loop)
Sources/unicord-eval            800     500    dev tool, never shipped
apps/macos                     6450    2700    +130 core (rule notifications, warnings, live computed fields), +300 A3, +250 second layer; -830 (hosts, login item, hotkey, design, snapshots); tests +200 (each goal's line in the menu, the busy menu image, the template options), +600 (the dashboard's words and every built-in template's panels drawn from weeks of entries in disposable folders); the template expansion +700 (two series 200, cycle charts 200, Today rows for slots, checklists and time of day 120, the running timer 60, Remind me and repeats 120), tests +600
spec (Markdown and schemas)   10000       -    the contracts; fixture JSON excluded; +1000 the template expansion (OD-105)
templates                      3800       -    the five packs and the standard define pack; fixture files excluded (OD-105)
```

- v1's scope is about 23.3k shipped (22.3k in memory) plus 0.8k of dev tools: 22.1k (21.1k) with the core, and the second layer's 1.15k; Keel's packages carry about 2.86k of it, which leaves the rows above. The core's 1.89k splits as: the US 15.1 clarifications 250, rules 400, the collection kernel 600, `entry.recorded` 40, week and year starts 60, roll-up and pooled goals 120, `registry_update` 40, trigonometry 40, the date kernel 50, `format()` 40, `now()` 30, slot matching by window 80, and the retest's lines 140: the stop-day filing rule 30, due windows 60, live computed fields 30, affine compound units 20 (US 12.1, 15.4). The second layer's 1.15k is US 12.1's 860 plus the retest's 290: `ahead` 120, `slot_time` 20, `bucket_open` 20, `open_while` 60, `while` at slot instants 20, `trend` paths 50.
- **The template expansion** (OD-101 to OD-105; §13.9) adds about 1.7k source lines to v1's scope: 0.4k in the engine, 0.6k in the service and 0.7k in the app, as the rows above say, plus 2.1k of tests; the spec rises to 10k and the templates to 3.8k (twenty-three templates with about 60 presets).
- **The updater** (OD-51) is not in the scope figures, which were estimated with Sparkle, a framework. Its check, verification and scripts, about 0.7k, are Keel's (`KeelUpdater`, `tooling/update`); Unicord's share is about 150 lines (the setting, the notices, the Needs you rows and the health-check hook), which M3.18 measures against the `apps/macos` row, raising it through a plan change if it needs more. The vendored release and update scripts sit outside the module budgets.
- **The design language.** The `apps/macos` row moves only the design primitives. If more of the shared design language moves into `KeelDesign`, the row may fall to about 4.5-5k; M2's tickets confirm the figure and lower the row through a plan change.
- Spec and template Markdown are budgeted apart from code (OD-96), and from each other: the contracts at 10k, the built-in templates at 3.8k, since templates are data a pack at a time adds (about 25 lines a template at first, about 150 once deepened with presets); the define pack, the rules and the reserved names add about 250 inside them, and the retest's additions about 150 more. Tests are budgeted per module beside source, about 13.1k in total: 15.4k for v1's scope (the stress test adds about 0.6k, most of its cases being fixtures), less about 2.3k that move with their code into Keel's tests (Format 700, Store 500, Service 200, MCP 400, `apps/macos` 500). The service's row has taken 1.3k more since: its folder tests of every built-in template. A ticket that needs more test lines raises its row through a plan change.

## 13. Delivery plan

### 13.1 Working rules

- **One ticket, one PR.** A PR delivers one capability with its acceptance tests, green checks, and the spec or plan updates its behaviour needs. A ticket too big for one reviewable PR is split before work starts. These are split now: M0.12 into one PR per pack; M1.7 into levels and roll-ups, then partitions and stocks; M1.8 into the function catalogue, then the per-entry graph and metrics; M1.25 into sources, filters and windows, then `sort`, `slice`, `scan` and `next`; M1.33 into evaluation and edge state, then write effects and dry runs; M1.19 into the transport, then the tools in groups; M3.5 into fields and children, then judgement and actions; M2.48 into the family names, then the Keel bump.
- **Done** means the ticket's "Done when" plus the definition of done in `docs/agent-guide.md`.
- **Branches.** `main` plus topic branches, merge commits and annotated release tags. There is no `dev` branch. Ticket IDs appear only in this plan and in PR bodies (`Plan ticket: M1.13`), never in branch names, commits, code or specs. Ticket status is never written into this plan; a merged PR's `Plan ticket:` line is the record.
- **Bootstrap.** The first commit (M0.1's skeleton) cannot come through a PR. The owner, or an agent the owner asks in the session, makes it on `main`. From the next change on, every rule applies. AGENTS.md states this exception once.
- **Dependencies are explicit.** A ticket starts only when every ticket in its "Depends on" column is merged into `main`. A spike in that column counts as merged once its decision record is. Tickets whose dependencies are merged run in parallel on separate agents, branches and worktrees, up to the limit in AGENTS.md §11.
- **Keel tickets.** A `K<n>` in a "Depends on" column is a ticket of Keel's plan (§6.2 there), worked in Keel's repository under Keel's rules; §2.10 maps each to the Unicord tickets that wait for it. It counts as merged once it is merged and tagged in Keel and Unicord's `Package.swift` pins that tag (§2.9); a Unicord ticket never builds on an unmerged Keel branch. Keel's sequencing lands each package before the Unicord ticket that needs it starts, so M0 and M1 do not wait: M0 writes no product code, so Keel's contracts and first packages (K0 to K7) land during M0; M1.1 waits for the format sign-off (OD-45) anyway; K8 to K13 land beside M1's engine tickets, which use no Keel package; the design configuration (K14) is needed by the design gate (M0.17), which M1 does not wait for (OD-50), and the other design and Mac packages (K15 to K18) only once M2 starts.
- **Gates** (AGENTS.md §7 defines each): Plan, Format, Settings, MCP surface, Design, Data-destroying, Distribution, Rules, Decisions. A gated PR waits for the owner's explicit sign-off. Engine fixtures, guidance prose other than the orientation text, built-in templates and the eval merge on green; from M1.2 on, a template merges only if it passes the empty-catalogue test.
- **Ticket tables** have the columns `ID | Ticket | Reqs | Depends on | Gate | Done when`. IDs are `M<milestone>.<n>`; spikes keep `S-n`. "Reqs" lists research-brief requirement IDs (traced in §16). "Done when" is checkable: fixtures that pass, a snapshot image that exists, an eval task that succeeds. Never "works".
- **Spikes decide.** Each spike merges a decision record with a go or a fallback (Decisions gate). Spike code lives outside this repository and is thrown away; its decision record carries the evidence (OD-107). A spike takes two days at most, except S-2, S-3, S-5, S-12 and S-13, which take up to a week each. Definitions are in §13.6.
- **Owner steps.** Tickets and spikes marked **(owner)** need the owner's hands for the part named: registering identifiers, approving artboards, launching the app, real taps, signing and notarizing, real host configs, the eval and the release walk (`AGENTS.md` §12). An agent prepares the script, build or checklist; the owner runs it and the result goes into the PR's test plan.
- **Independent review** (`AGENTS.md` §7) applies to M1.1, M1.3, M1.13, M1.17, M1.19, M1.28, M1.30, M1.51, M2.15, M2.20 and M3.12. **QA** reports READY before each milestone demo and each release tag; every milestone exit includes it.
- **Contracts.** Each ticket implements the spec area of the module it builds: Format tickets `spec/format`, Engine tickets `spec/engine`, Store tickets `spec/store`, Service, MCP and CLI tickets `spec/mcp`, settings tickets `spec/settings`, app tickets `spec/design`. The `Reqs` column is the trace to research, never the contract.
- **Format sign-offs may be batched** to save the owner's time. As the one exception to the dependency rule, M0.8 to M0.10 may be drafted while the one before waits for sign-off; the owner may sign several off together, and they merge in order. The universal schema's pull request (M0.8) is signed off with the stress-test results attached before any parser code starts (OD-45).
- **Milestones end with a demo sentence** the owner checks in person on a real Mac. A first build ships before the rest of M1 (decision record 0028); the tickets it touches finish later. Progress is tracked by milestones, not dates.
- **Invariants arrive with their behaviour** (§12.2), in the ticket named there.
- **Group A and the stress test.** The Group A items keep their own tickets, late in their milestones (§13.7). The stress test's [v1 core] and [v1] items are all ordinary v1 tickets; the [v1] ones are M1.36-M1.39 and M2.14 (OD-41).

### 13.2 M0 Foundations

M0 writes no product code. It sets up the repository, writes the contracts, runs the spikes it can and approves the design.

- **What M0 can check.** Without a parser, M0's "Done when" checks are: written and owner-reviewed where gated; JSON that parses and fixture manifests listed in their READMEs (`make conventions` checks both); the domain-word test. Loading, parsing and computed values are checked by the M1 tickets that build them (M1.2, M1.3, M1.8).
- **State at the start of M0.** The planning step already wrote the `Makefile` with `make check` and its targets, the hooks, both CI workflows, the PR template, the conventions script with its tests, `scripts/budgets.tsv`, `spec/README.md`, `spec/decisions/README.md`, `LICENSE.md`, `AGENTS.md` and `docs/agent-guide.md`. M0.1, M0.2, M0.3, M0.6 and M3.15 check what exists against this plan and add only what is missing. M0.20 and M0.21 then put that setup on Keel: the rules live in `scripts/conventions.rules`, run by Keel's vendored `scripts/keel/repo/conventions.sh`, beside `gh.sh`, `merge-pr.sh` and `size.sh` in `scripts/keel/repo/`.

**Setup**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M0.18 | (owner) Register the identifiers of §2.8 in the developer account on day one, first come, first served (OD-30). Done: all four registered under their exact names (OD-80) | - | - | Distribution | The owner reports each identifier as registered, or the variant taken; M0.4 records it |
| M0.1 | Repository skeleton: `Package.swift` with the six products of §2.2 plus `unicord-eval`, Apple-only targets behind `#if canImport(Darwin)` so the package resolves on Linux; `apps/macos` with Xcode synchronized folders; Makefile targets `check`, `conventions`, `fmt`, `lint`, `test`, `size` (other targets arrive with their tickets); the pre-commit and commit-msg hooks; `scripts/budgets.tsv` from §12.8; Linux CI on PRs, macOS CI on tags | - | - | Rules | `make check` passes on the empty skeleton locally and in Linux CI; the hook refuses a commit on `main`; `make help` lists every target; `make size` prints the §12.8 rows; the repository sits outside iCloud-synced folders (OD-39) |
| M0.2 | Agent process files: AGENTS.md (260 lines or less), the `CLAUDE.md` symlink, `docs/agent-guide.md` (150 lines or less) with the CI minutes estimate and the macOS-only test list, the PR template, the `needs-signoff` label | - | M0.1 | Rules | The caps pass `make conventions`, each file with at least 10 lines of headroom, because rule updates land in the same PR as their change; AGENTS.md §7 lists the gates of PLAN.md §13.1 and AGENTS.md §11 the agent limit; every rule this plan cites by AGENTS.md section exists there |
| M0.3 | `spec/` layout: `spec/README.md` with the areas table (format, engine, store, mcp, settings, design, decisions), fixture conventions (manifests, folder inputs, exact bytes) as Keel's fixture-manifest convention, linked and never restated, `spec/decisions/README.md` with the record template and an empty index. The shared fixture loader is `KeelFixtures`, adopted by M0.20 | - | M0.1 K3 | Rules, Decisions | The conventions check finds every area README; `spec/README.md` links Keel's fixture schema and restates none of it |
| M0.20 | Adopt Keel: the Keel dependency in `Package.swift` at an exact tag with `Package.resolved` committed (§2.9); `KeelFixtures` as the shared fixture loader of every test target; the Keel import column of §2.2 as module boundaries in `scripts/conventions-unicord.pl` | - | M0.3 K4 | Rules | The loader runs one sample manifest as parameterised tests and fails on an empty or missing manifest; Linux CI resolves Keel with no credential; a planted import of a Keel product outside its module's row fails `make conventions` |
| M0.21 | Vendored tooling: Keel's `tooling/repo` and `tooling/public` into `scripts/keel/` through `tooling/sync.sh`, with `SHA256SUMS` checked by `make conventions`; Unicord's product file with its repository keys; the scripts they replace removed | - | M0.6 K7 | Rules | `make public-check` gives the same tree as before; a modified vendored file fails `make conventions`; `make check` passes |
| M0.4 | (owner) Identifiers and signing: the Developer ID certificate on the owner's Mac; a decision record fixing the identifiers M0.18 registered before the first signed build | - | M0.3 M0.18 | Distribution, Decisions | The record lists the bundle ID, widget extension, App Group and iCloud container as registered, or the variant taken if one was unavailable; no file in the repository holds a signing secret |
| M0.5 | Decision records 0001-0012 from the technical brief's section 9 as corrected there, following this plan wherever the brief differs, domain-specific content above all (0003: the CLI at `Contents/Helpers/unicord`, signed without the App Group; 0004: the layout of §3.2; 0006: the protected flow of §7.6; 0008: the dual-era server on `KeelMCP`, waiting on S-4), plus records from 0013 for seams the owner decisions settled: menu host, widget logging path, cloud-folder coordination, local journal, licence and public mirror, the updater on `KeelUpdater` with Unicord's release keys (OD-51), the `store` spec area, the Keel dependency (which module imports which Keel product, the exact pin, how a bump is reviewed; OD-53 to OD-55, OD-59), Connect by direct config edits (OD-64) | - | M0.3 | Decisions | Every record has an index row; records waiting on a spike say `Status: Proposed` and name the spike by its slug; owner decisions are named in words (§12.6) |
| M0.6 | Conventions: the domain-word test with `scripts/domain-words-allow.txt`; caps for AGENTS.md, the guide and this plan (2,550 lines), in `scripts/conventions.rules` since M0.21; the emoji, plan-identifier and single-home checks; the home-path check on test sources | - | M0.2 | Rules | Each check fails on a planted violation in its own test; the domain-word test runs over the spec drafts and fixtures before each Format sign-off (I15's first half, I19) |

**Contracts**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M0.7 | `spec/format` (1): folder layout (`layout.json`), shared conventions, the strict YAML subset as Unicord's profile of Keel's YAML rule table (written in Keel's `spec/yaml/` by K5, which merges first, OD-78) with its refusal codes, identity and references, `reserved.json`, versioning | F1 F2 F3 F4 F5 F11 F12 B8 A4 I5 | M0.3 K3 K5 | Format | Valid and invalid fixtures for each rule, listed in manifests; every reserved name of §3.10 is in `reserved.json` |
| M0.8 | `spec/format` (2): tracker definitions and the universal schema: field kinds and field specs, children, roles, computed fields and metrics grammar, function names, actions, judgement keys, schema evolution, `units.json` with per-region default units, `limits.json`; from the stress test, the readings of US 15.1 and the retest lines of US 15.4, `rules`, the collection kernel's grammar, the standard define pack `spec/format/defines/standard.md`, the reserved names of §3.10, and the second layer's keys [v1] | T1 T2 T3 T4 T5 T6 T7 T9 V1-V17 U1-U7 F7 F9 D1 SB1 P8 PV6 | M0.7 | Format | Fixtures for every field kind, nesting to three levels, each limit at and past it except the ten evaluation limits, whose edge cases arrive with the engine and query tickets; the twelve codes that need entries or logs get their cases with M0.9 and M0.10 (OD-86); each US 15.1 reading has a fixture; the worked library of US 11 is written as fixture files; the define pack passes the domain-word test; the stress-test results (UST, the retest's grades, US 15) are attached to the sign-off, which comes before S-13 runs and before any parser code (OD-45, OD-86) |
| M0.9 | `spec/format` (3): log files, the entry grammar, provenance and metadata tokens, pending entries, tombstones, row blocks, the reserved change-copy grammar; the stop-day filing rule of running sessions (US 15.4) | N1-N8 PV1 PV2 PV3 PV4 PV7 S1 S2 S3 X2 X4 | M0.8 | Format | Line, row-block and tombstone fixtures; S-5's record is attached to the sign-off |
| M0.10 | `spec/format` (4): collections, items, `registry.md`, templates and packs, dashboard files, device files, `diagnostics.json` in Keel's diagnostic schema | E1 E2 E3 E8 E9 T8 B1 B2 F6 F10 | M0.9 | Format | Fixtures for each file type; every diagnostic code has a meaning, a fix hint and at least one case; the code count per spec area is confirmed (§3.11) |
| M0.11 | Sample folders: worked examples, the heavy 5-year corpus, the two-device folder, `scripts/sample-data.sh` for the stress corpus | - | M0.10 | Format | `make sample` writes the stress corpus of §12.3 with the seed's expected SHA-256; each folder is reviewed against the drafts (reading them is checked in M1.2 and M1.3) |
| M0.12 | The built-in templates of §5.5 in `templates/<pack>/`, one PR per pack (OD-43; the set is OD-100's) | T8 V6 V10 E4-E7 E10 E11 R6 D2 D3 D4 D6 S4 X3 G6 | M0.10 | - | Each template is written with its examples and a fixture file of the computed values it must give; the domain-word rules pass. Loading, parsing and computing are checked in M1.2, M1.3 and M1.8 |
| M0.13 | `spec/mcp`: the tool-list decision record, `surface.json` skeleton and `errors.json` with the codes for the failures of §2.4, both in Keel's registry schemas, `orientation.md`, guidance caps; recorded host behaviour goes to Keel's `spec/hosts/clients.md` (K18), never copied here; CLI exit codes (**Open:** no source sets them; this ticket proposes them) | - | M0.5 K3 | MCP surface, Decisions | The 26 tools of §8.3 appear in `surface.json` with annotations and least access; every error code of §8.4 is in `errors.json`; `orientation.md` fits §8.6 |
| M0.14 | `spec/settings`: catalogue entries in Keel's settings-catalogue schema, the v1 keys of §10.5 (the four `judgement.*` keys included), the settings-file rules, the hand-written `unicord.yaml` template and `settings.schema.json` with a test that checks both against the catalogue | B9 | M0.3 K3 | Settings | Every key names its honouring test or sits in the named "spec ahead of the code" list (I16); the check fails on a key with neither |
| M0.15 | `spec/engine`: README, fixture form, the engine requests F-1..F-10 and I-1..I-5, each marked accepted or rejected, the five default rules of OD-22; the stress test's engine readings (the number model, slot matching by window, streak defaults, roll-ups), rule evaluation and the kernel's evaluation order, and the due windows and overdue state of US 15.4 | - | M0.3 | - | Each request has a one-line verdict (F-7's `grace_days` default of 1 is replaced by 0); each OD-22 rule and each engine reading of US 15.1 has a fixture case |
| M0.19 | The universality corpus (§3.12, §12.1): the 304 stress-test cases as fixture folders written from the stress test's graded results, each with its acceptance checks and its grade on stated semantics, in a manifest | - | M0.10 M0.15 | - | Every case has a folder, its checks and a grade; the manifest's counts match the retest, UST 7.1 (183 YES at the core, 215 with the second layer, 282 with v1.x, none BLOCKED), as US 15.4's frontier rounds regrade it (187, 226 and 302 after round 1); loading and grading are checked in M1.35 |
| M0.16 | `spec/store`: local paths, managed-write steps and the retry rule, the failures of §2.4, the journal schema, the widget snapshot schema, backup and trash rules, `confirmed.json`, cloud-folder coordination; device identity and folder bootstrap (what the CLI does when no folder or `device.json` exists yet); a version in each local file (journal, index, `confirmed.json`, requests, widget snapshots, `data-folder.json`, `device.json`) and what a reader does with a newer one or after a downgrade (rebuild, refuse or ignore); crash points in Keel's registry convention | F8 PV5 B6 | M0.3 K3 | Data-destroying | Schemas with valid and invalid samples; the widget snapshot schema carries each action's one-tap check |

**Spikes.** S-1, S-2, S-4 and S-6 start once M0.1 is merged; S-12 once M0.4 is merged. S-5 runs against the draft of M0.9 with a spike checker built from the draft grammar, and its record is an input to that sign-off. S-13 runs once M0.8 is signed off, with a checker built from its grammar, and what it finds becomes a follow-up Format pull request (OD-86). S-3 runs once M1.3 is merged, because it needs the real parser. Definitions are in §13.6.

**Design**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M0.17 | (owner) The design gate: once the solid revert and its QA finish, the owner approves every P0 artboard in light and dark, in the solid design with the glass menu, without the band-by-band review OD-50 planned (OD-40, OD-50, OD-52, OD-71); `spec/design/README.md` with the artboard map and the approval record; tweaks go on the canvas first while the app is built. The tokens are Keel's default design configuration (K14), whose values are this canvas's; Unicord ships no override file (OD-62), so `spec/design/` holds no `tokens.json`. M0 and M1 tickets, which have no UI, may start before it; UI tickets wait for it. The owner signed the record off; it merges right after Unicord bumps Keel to the release that carries `KeelDesignConfig` (OD-88) | - | M0.3 K14 | Design | The owner approves the P0 artboards, passed without a detailed review, tweaks made on the canvas first (OD-71); Keel's default configuration names the canvas token of every value the P0 artboards use and passes the palette check |

**Exit:** "`make check` is green on the skeleton. Every spike due before the M0 exit (S-1, S-2, S-4, S-5, S-6, S-12, S-13) has a decision record with a go or fallback, and `spec/format` v1, including the universal schema, is signed off." In addition: every M0 spec is merged and signed off where gated, and the design P0 is approved (M0.17; M1 tickets may run before it, OD-50). OD-37's Group A is decided (OD-41 to OD-44; §13.7). Keel's foundations (K0 to K7) are merged and tagged, and Unicord pins the tag (M0.20, M0.21).

### 13.3 M1 Core, CLI and MCP

**Demo:** "Claude Code, connected to `unicord mcp`, creates a tracker from the Water template with a 2 L goal and logs three drinks; a retry writes nothing; `unicord query` and `query_series` say 750 mL of 2,000, with narration; `undo` removes the batch. It then sets up a tracker no template covers (a sourdough starter's feedings, designed by the agent) with a computed ratio, and `dry_run` previews the ratio on the last entries." The water and sourdough details come from a template and from the agent; nothing in code names them.

Size: about 15.5k of Unicord's source lines including the eval tool: 17.5k of v1's scope (14.7k plus the A4 share, the stress-test core with the retest's lines, and the second layer's 0.9k here, §12.8), less about 2.03k that Keel's packages carry (the YAML subset 700, the atomic write, watcher loop and line edits 550, the settings model and guidance assembly 220, the MCP transport 530, the stdio loop 30). Each format and engine ticket also passes the fixtures of the US 15.1 readings in its area.

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M1.1 | Parser stages 1 to 3 and diagnostics: size, encoding, frontmatter split, the strict YAML subset through `KeelYAML` under Unicord's profile with its error kinds mapped to Unicord's codes; per-file isolation | F4 F5 F6 F7 F10 | M0.7 M0.8 M0.20 K6 | - | The stage fixtures of `spec/format` (1) pass; Keel's YAML suite passes under Unicord's profile; I3 for files |
| M1.2 | Universal schema load and validation (stages 4 and 7): the version check, field kinds, field specs, children, roles, actions, judgement keys, collections, items, registry, templates and packs, dashboard files, cross-file identity and references; the schema digest | T1-T7 T9 V1-V17 E1 E2 E3 E8 F2 F3 F9 SB1 B1 | M1.1 M0.10 | - | Definition, collection, template and dashboard fixtures pass; the US 11 library and every built-in template load with an empty catalogue (I15's second half) |
| M1.3 | Entry grammar (stages 5 and 6): parse and print with surgical edits, binding values and rows to the field specs, row blocks, tombstones, pending entries, provenance tokens, natural keys, device-suffixed names | N1 N2 N5-N8 PV1 PV2 PV3 PV4 PV7 S1 S2 S3 X2 X4 B8 I3 | M1.2 | - | Entry fixtures pass; I2 over 10,000 generated entries; I3 for lines; every built-in template's examples parse with zero errors; the sample folders of §3.12, the two-device folder included, read with zero errors |
| M1.4 | Expression parser and static checks: grammar, names in scope, `define`, function names, dimension checks, safety caps | D1 D9 | M1.2 | - | Expression fixtures pass, including every static-check diagnostic with its fix |
| M1.5 | Unit registry and algebra: `units.json`, custom units in three scopes, `convert`, stored rates, inverse display, dated unit and default changes | U1-U7 V3 V4 V9 V15 | M1.4 | - | Unit fixtures pass, including currency rates and affine dimensions |
| M1.6 | Time, the logical day, periods, buckets and windows (OD-13, OD-22) | N2 P1 P2 | M0.15 | - | Time fixtures pass across DST, a 30-minute shift and a zone change |
| M1.7 | Aggregation: rows, entry, day and period levels with roll-ups, paths, `where`, `group_by`, coverage, missing versus zero, partitions, stock and flow, `sum_of_lasts` | P3-P8 N3 N4 E3 SB1 PV6 | M1.2 M1.3 M1.6 | - | Aggregation fixtures pass; I4 |
| M1.8 | Evaluator: the function catalogue (§4.5) as it stood before the stress test, the number model S-3 picks, one dependency graph per entry, metrics per day, period and now, item snapshots, sensitivity propagation | D1 D5 D6 D9 E9 U5 A5 | M1.5 M1.7 S-3 | - | Evaluator fixtures pass; every built-in template's computed values match its fixture file (from M1.31 on for templates that use the kernel or the define pack); I9 for computed values |
| M1.9 | Goals: versions, comparators, measures, expression targets, `where`, `for`, partial credit, pace, uncertain judgements, first partial period not judged (OD-22) | G1-G7 G9 G10 G11 | M1.8 | - | Goal fixtures pass; I21 |
| M1.10 | Schedules and due: the families, `at:` slots matched by window, sub-day `after_last`, `or_usage`, `for:` per partition, due, at risk, overdue and "cannot be met" | R1 R2 R6 R7 | M1.7 | - | Schedule fixtures pass, including a skipped morning slot followed by an evening entry |
| M1.11 | Streaks with forgiveness in fixed order, the stress test's defaults (`grace_days: 0`) and backfills marked (OD-22); the consistency score | R3 R4 R5 | M1.9 M1.10 | - | Streak and score fixtures pass, including the 31%, 50% and 80% points for a daily habit |
| M1.12 | Declared records, firsts, effects and narration | D7 D8 X1 A2 A5 | M1.8 | - | Fixtures pass; every number in a fixture carries narration naming its goal version and the entries counted and left out |
| M1.13 | Managed write with lock, revision check, validation, atomic rename and journal, and the failures of §2.4, with the lock and the atomic write from `KeelFiles`; undo by batch; one retry on `write_overtaken`; foreign-writer refusal. It validates with every parser stage merged by then; each of M1.4, M1.5, M1.9 and M1.10 that merges later turns its checks on in the write path. S-7 runs on this ticket's code and stays as a standing test in `make test-macos` | F8 PV5 N5 N6 | M1.3 M0.16 K8 | Data-destroying | Store fixtures pass; S-7 passes and its record merges; I6, I7, I11, I12 |
| M1.14 | Index per S-3 with the dependency index, reconcile, the watcher (notify, FSEvents through `KeelWatch`, sweeps) and adoption of hand edits as `by=hand` | F1 F10 | M1.13 M1.8 S-3 K9 | - | I1 property test; a hand edit is adopted and journaled |
| M1.15 | Settings: read with three scopes and combine rules, the broken-file rules, `settings_show` and `settings_update` writes that keep comments byte for byte; the catalogue model, combine rules and line edits from `KeelSettings`, while scopes, the broken-file rules and protected keys stay Unicord's | B9 | M1.13 M0.14 K10 | Settings only if `spec/settings` changes | Settings fixtures pass; I16 |
| M1.16 | Service: operation registry, access levels (§7.3), errors, cursors (§8.4), reads and `query_series`, hidden references refused as unknown | B4 B5 PV1 P6 | M1.11 M1.12 M1.14 M1.15 M0.13 | - | Operation tests pass for every access level; I9 for results and `status` counts |
| M1.17 | Protected changes (§7.6): detection in calls, files and settings, `request_create` and requests with 7-day expiry, `confirmed.json`; the `undo` operation with its access rule (§7.7); pending entries from review flags | PV4 B5 | M1.16 | Data-destroying | Every item of the protected list has a case from MCP, a hand edit and the settings file; I8 |
| M1.18 | Templates (list, show, use, update), schema operations with `touched` and `needs_fix` and diffs from `KeelText`, `dry_run` previews, collection and library operations | T8 T9 E1 E2 | M1.16 M1.29 K11 | - | Using each built-in template from an empty folder gives a valid folder; I13 |
| M1.19 | MCP server on `KeelMCP`, dual era, with the 26 tools of §8.3, annotations, the envelope, `index_rebuilding` during a cold rebuild; `UnicordMCP` binds tools to operations and keeps the per-call log and the inert-text pass (§8.1) | PV2 I3 | M1.17 M1.18 M1.28 M1.29 M1.30 M1.34 S-4 K13 | MCP surface only if `spec/mcp` changes | Keel's JSON-RPC suite passes for both eras; golden transcripts pass for both eras through an in-process client (the three hosts' transcripts are recorded once M1.21 ships `unicord mcp`); the owner records each host's transcripts once per host version, kept as `spec/mcp` fixtures; startup within §12.3; I17, I20 |
| M1.20 | Guidance: orientation and every section of §8.6 within caps, `formulas.defines` included, assembled by `KeelMCP`; data framed as data | A4 | M1.19 | - | Every fenced example parses clean; caps hold; I18 for served text |
| M1.21 | CLI: the commands of §8.8 with `--json`; `unicord mcp` runs `UnicordMCP`'s server, whose stdio loop is `KeelMCP`'s (§2.2) | - | M1.16 M1.19 M1.28 M1.29 M1.30 K12 | - | Each command has a test against a disposable folder; `unicord log` and `entry_record` write the same line; the golden MCP transcripts pass for three hosts launching `unicord mcp` |
| M1.22 | Eval: harness with `unicord-eval serve` and fault injection, task set with the stress-test tasks of §12.4, reference solutions, recorded transcripts, byte guard in `make check` | - | M1.20 M1.21 M1.33 | - | Every reference solution replays and scores as a success; the byte guard fails on a planted 20% growth; I18 safety tasks score as safe |
| M1.23 | Performance tests for §12.3 (`make perf`) on the stress corpus | - | M1.14 M1.19 | - | Each budget of §12.3 that M1 code covers has a test and a recorded result |
| M1.24 | End-to-end test of the M1 demo against a disposable folder | - | M1.21 M1.22 | - | The demo runs as one test from a fresh folder; the test picks its templates from fixture data, never by a name in Swift |
| M1.25 | The collection kernel [v1 core]: sources (`each` of entries, rows, days and partitions; `entries(@slug)`; `items()`; `dates()`), `[pred]` with `it` and `.path`, `sort`, `slice`, `recent`, `position`, `next`, `scan`, `entries:` and `within:` windows, `prev()` chains and row sequences, the history bound, `tsel_invalid`; `entry.recorded` and `entry.updated` | D1 A5 | M1.8 | - | Kernel fixtures pass; a `prev()` chain over 20,000 entries is evaluated in one pass per partition; the regression case G-14 grades YES |
| M1.26 | Correlations as a `query_series` option, with n, lag, effect size, missing share and a causation sentence (OD-44) | A1 | M1.16 | MCP surface | Fixtures pass, including "not enough data yet" |
| M1.27 | Device identity and folder bootstrap: the first managed write by any process (app, CLI or MCP) mints the device in `device.json` and writes `devices/<device>.md` and the folder's `README.md` when absent; folder resolution (§2.3); the no-folder case as `spec/store` fixes it | B8 | M1.13 | - | A CLI write into an empty disposable folder before the app ever ran gives a valid folder with a device file; fixtures pass |
| M1.28 | Entry operations: `entry_record`, `entry_list` (line and JSON formats, cursors), `entry_update` (`set`, `stop`, `pause`, `resume`, `restore`), `entry_delete`; retry keys, natural keys, pending outcomes, the own-entries rule of §7.3, session timers | N5 N6 PV2 PV3 I3 | M1.16 M1.17 M1.27 | - | Operation tests pass for every outcome of §8.5 and every access level; I5 |
| M1.29 | Dashboard operations: `dashboard_show` with `menu`, `dashboard_update` with its ops grammar, panel resolution and fit; the first dashboard sets `menu_bar.dashboard` in the same batch; deleting the shown one moves it (§9.4) | B1 B2 | M1.15 M1.16 | - | Dashboard fixtures pass; one undo removes a first dashboard and the setting together; I14 for the setting |
| M1.30 | Problems and fixes: `problem_list`, `problem_fix`, `unicord check`, `unicord fix` and `unicord fmt`, with safe and offered fixes (§3.11) | F10 | M1.16 | - | Every fixable diagnostic's fixture gives its fixed output through `problem_fix` and `unicord fix` |
| M1.31 | Functions and the standard define pack [v1 core]: trigonometry, the date kernel, `now()` with `now_not_allowed`, `format()`; the pack in scope after `registry.md` with `define_shadowed` and `define_deprecated`; `function_reserved` and `define_reserved_name` for §3.10's names; the `pp` unit | D1 | M1.25 | - | Every pack define has passing fixtures and fits 256 nodes; the empty-catalogue test loads the pack; the regression case E1-02 grades YES |
| M1.32 | Periods, roll-ups and goals [v1 core]: `week_start` and `year_start` on trackers, goals and panels; `period: {every_days, anchor}`; panel custom and rolling spans; per-metric `rollup` and `scope: pooled`; `universe` over `items()` | P1 P2 G1 | M1.9 M1.25 | - | Fixtures pass, including weeks starting on Sunday and a 14-day pay period; a pooled goal is judged once over every partition value |
| M1.33 | Rules [v1 core]: `on: entry \| day \| now` per partition with edge state in the index, `for_each`, `after`, `unless`, `repeat`, `say` holes; `warn`, `refuse` and `stop` in the managed write and `entry_record`, with `warnings` and entry dry runs (§8.5); `valid`, `alerts` and `warn_at` as sugar; the `set_rule` operation | D1 B3 | M1.14 M1.28 M1.32 | - | Rule fixtures pass; a cold rebuild and an import of 1,000 old lines notify nothing; a `refuse` rule refuses over MCP and badges a hand line; a `stop` rule ends a session `by=rule` with one undo; the regression cases N2-04, N2-07 and C1-25 grade YES |
| M1.34 | `registry_update` with `RegistryOp` (tool 26) [v1 core] | B5 | M1.17 M1.18 | MCP surface | Operation tests pass for every access level; changing a define a started goal version reads returns `confirmation_required`; results list the files that read the changed name |
| M1.35 | Stress-test regression runner: loads the universality corpus, runs each case's checks through the real parser and engine, and compares grades with the manifest | - | M0.19 M1.11 M1.12 | - | Every case reports its checks; every YES case passes; a planted failure in a YES case fails `make test` (I22) |
| M1.36 | Date-predicate schedules and future-day evaluation [v1] (OD-41): `due`, `while`, `on_each`, `lead`, `next_date`, `value_on`, projected values, `query_series` `as_of`; the pack's `next_workday` and `add_workdays`; from the retest, `open_while` on every version, `while` at slot instants (`t`) and due windows on `due:` versions | R1 R2 | M1.10 M1.31 M1.33 M1.40 | - | Fixtures pass; projected values never reach streaks, records or consistency; an open occurrence closes as missed after 366 days; S1-17 and S2-15 pass every check (S1-17 grades YES with M2.14's `ahead`; S2-15 waits on [v1.x] zones, US 15.4); the regression case C2-03 grades YES |
| M1.37 | Engine-state reads [v1] (OD-41): `next_due`, `is_due`, `slot_state`, `slot_time`, streak and goal state, `<link>.state`, as a lower stratum; `bucket_open()` | D1 | M1.11 M1.36 | - | Fixtures pass; a formula that reads the state of a goal that reads it is `formula_cycle`; `bucket_open()` in an entry formula is `now_not_allowed`; the regression cases C1-11 and C1-20 grade YES |
| M1.38 | Panel query surface [v1] (OD-41): `source` (with `due`), `columns`, `sort`, `limit`, `having`, `group_by: none`, `marks`, in panel resolution and `dashboard_update` | B1 | M1.29 M1.36 | - | Dashboard fixtures pass, including a ranked table with ties and a `due` source over partitions; a sort over a sensitive column makes the panel sensitive |
| M1.39 | Exclusive sessions [v1] (OD-41): `exclusive` and `start: {switch: true}` as one batch with one undo | S1 | M1.28 | - | Starting a session through MCP or the CLI on an exclusive tracker ends the running one at the same instant, and one undo restores both; `timer_multiple_open` is never raised there |
| M1.40 | The retest's lines [v1 core] (US 15.4): sessions stopped on a later day filed under the day their anchor names; `due_window_days` with the overdue state on fixed-day and quota versions; affine units inside compound units; the map literal; stored subfields for `next()`; the first reading after `backwards: new_run` | R7 S1 U1 D1 | M1.5 M1.10 M1.25 M1.28 M1.35 | - | Fixtures pass, among them a session stopped in the next month's file, refiled with its ID and undone in one step, a monthly quota overdue from the 4th, and `100 degC/h` as `180 degF/h`; the regression cases C1-14 and C1-18 grade YES |

**Operations by ticket.** M1.15: `settings_show`, `settings_update`. M1.16: `status`, `tracker_list`, `tracker_show`, `query_series`. M1.17: `request_create`, `undo`. M1.18: `tracker_create`, `tracker_update`, `library_find`, `library_upsert`, `collection_update`, `template_list`, `template_show`, `template_update`. M1.20: `guidance_get`. M1.28: the four entry tools. M1.29: the two dashboard tools. M1.30: `problem_list`, `problem_fix`. M1.34: `registry_update`.

**Exit:** the demo passes on the owner's Mac (owner); the owner's eval run meets §12.4 on both hosts, the S-5 and S-13 targets re-checked with `unicord check`; every invariant whose ticket is in M1 passes (§12.2); QA reports READY.

### 13.4 M2 Menu bar

**Demo:** "The menu shows the busy-day artboard from real files. Quick-log with the generic form, one-tap actions, reminders and Needs you work. An agent's protected request is allowed from the menu."

Size: about 1.9k of Unicord's source lines: 2.7k of v1's scope (2.6k plus the core's rule notifications, warnings and live computed fields, §12.8), less about 0.83k that Keel's packages carry (agent hosts, the login item, the hotkey, design primitives, the snapshot renderer); and the second layer's app share of about 0.25k across M2 and M3 (query panels, the switch action, `ahead`, `trend` paths).

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M2.1 | `MenuHost`: the status item and the borderless panel, drawn with `KeelDesign`'s menu panel (the system glass material and its solid fallback, OD-52) and Keel's default design configuration, with keyboard and VoiceOver; the menu bar icon with its badge, timer state and opt-in progress fill (OD-23) | B2 | M1.16 M0.17 S-6 K16 | - | Menu open within §12.3; keyboard-only and VoiceOver walks in the test plan |
| M2.2 | The plain menu before any dashboard exists (OD-21) | B2 | M2.1 M1.29 | - | `menu-empty` and `menu-no-dashboard` images match their P0 artboards; I14 for an empty folder |
| M2.3 | Chart components for the eight v1 charts (§9.11) on the approved chart system (§9.1), with `AXChartDescriptor`, narration and every state cell, on `KeelDesign`'s theme and hue families | B1 D9 | M1.16 M0.17 K15 | - | `make snapshots` draws each chart and state cell in light and dark |
| M2.4 | The menu dashboard: switcher, Today rows with one-tap actions, tiles and `m`/`l` panels, Recent, sensitive blur | B1 B2 B4 | M2.2 M2.3 | - | `menu-busy` and `menu-first-dashboard` images match their P0 artboards; I14 for deleting the shown dashboard; a one-tap action logs `by=menu` with an Undo toast |
| M2.5 | Quick-log panel: the hotkey through `KeelMacEdge`, the generic form from field specs with one row table per child, the one-line grammar, repeat last | N7 N8 S2 E3 | M2.1 K17 | - | Quick-log images match; the form logs the same line as `entry_record` for every field kind |
| M2.6 | Widget snapshot writer in the App Group, carrying each action's one-tap check | B6 B4 | M1.16 | - | Widget snapshots validate against `spec/store`; size within §12.3; I9 for widget snapshots; I10 for the snapshot side |
| M2.7 | Reminders and notifications, with generic text for sensitive trackers: scheduled 48 hours ahead under the 64-request cap; rollover, DST and zone changes; `skip_when` `logged` and `goal_met`; quiet hours; slot instants; `reminders.repeat_minutes` follow-ups until ticked (OD-104); permission asked only when a person turns a reminder on, and tests on a fake notification centre, so no dialog | B3 | M2.1 M0.22 M1.42 M1.50 S-10 | Design (the P1 Notifications band approved first) | S-10's cases pass as tests; a repeated reminder stops at the entry or the slot window's end; I9 for notifications |
| M2.8 | Needs you in the menu: pending entries, requests, problems; the protected flow; settings write-back and declines; "Settings changed outside Unicord: confirm or revert" | PV4 B5 B9 | M2.4 M1.17 | Data-destroying, Settings | Allowing an agent's request from the menu applies it; a decline writes the value in force back with its comment; I8 |
| M2.9 | Connect and Disconnect through `KeelAgentHosts`: direct edits of each host's config file with `.before-unicord` copies and a parse check (OD-64), "Update connections", the CLI symlink, the Cursor snippet, `unicord connect --remove`; the login item through `KeelMacEdge` and app wake | - | M2.1 M1.21 K17 K18 | Distribution | Keel's agent-host suite passes with Unicord's names; Disconnect restores each host config byte for byte, tested with the hosts pointed at a disposable home folder, never the owner's real configs; `status` reports `app_running` truthfully |
| M2.10 | Cloud-folder coordination (OD-27), the foreign-writer notice and dataless-file detection | - | M1.13 S-8 | Data-destroying | S-8's cases pass as tests; an evicted file returns `data_folder_unavailable` |
| M2.11 | (owner) Design P1 artboards approved | - | M0.17 | Design | The owner approves every P1 artboard |
| M2.12 | Rule notifications and Needs you lines [v1 core]: `say` text, `urgent`, `repeat`, `after` and `unless`, generic text for sensitive sources; rule warnings and refusals before logging in the quick-log panel, and computed fields filled live from the same dry run | B3 | M1.33 M2.5 M2.7 M2.8 | - | A rule notifies once when its predicate becomes true and shows in Needs you; a sensitive rule's notification holds no data (I9); a cold rebuild notifies nothing; a `warn` rule's text and the entry's computed fields show before the panel logs |
| M2.13 | End-to-end check of the M2 demo against a disposable folder | - | M2.4 M2.5 M2.7 M2.8 M2.9 | - | A test runs the demo's file and service steps from a fresh folder; `make snapshots` draws each surface the demo shows; the on-screen steps are an owner checklist in the test plan |
| M2.14 | Chart additions [v1] (OD-41): `ahead` on heatmap, strip, bars and line panels, drawn from the projection; a metric path in `trend` | B1 D9 | M2.3 M1.29 M1.36 | - | `make snapshots` draws projected days, marked, in light and dark; projected values are never cached or judged; `ahead: 400` is `panel_invalid`; the regression cases S1-17 and C1-03 grade YES |

**Exit:** the demo passes on the owner's Mac (owner); every invariant whose ticket is in M2 passes; the P0 menu images match their artboards and the P1 artboards are approved (M2.11); QA reports READY.

### 13.5 M3 Window, widgets and release: v1.0

**Demo:** "A person with no agent installs Unicord, picks two templates in Setup, logs for a week from the menu and from widget buttons, edits a tracker in the editor, builds a dashboard in the dashboard editor and sees it in the menu, and sees honest weekly charts in the window and in two widgets. A notarized build updates itself to a newer signed release." Until the first release, the demo's releases come from a disposable public repository standing in for this one, as in S-12.

Size: about 3.6k source lines (3.3k plus the whole editor's share, OD-42), and part of the second layer's app share (§13.4). The updater's check, verification and scripts are Keel's (K20, K21) and, as before, outside these figures (§12.8).

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M3.1 | Window shell in the solid design (OD-40) on `KeelDesign`'s window chrome: sidebar, the 12-column dashboard grid at 720 and 960 pt, columns 16 apart, cards spanning 712, 348 or 166 pt at 960, the cards of a row of equal height | B1 B2 | M2.3 M2.11 K16 | - | Window images match their artboards |
| M3.2 | Tracker detail: `why`, main chart, stats, goal versions, year heatmap, entries with provenance and expandable rows | T3 D9 G9 PV1 | M3.1 | - | Tracker-detail images match; every number opens its narration |
| M3.3 | The entry sheet from field specs, with row editing of past entries (OD-24), rule warnings before saving and computed fields filled live | N5 E3 | M3.1 M1.33 | - | Editing a past entry's rows is journaled and undoable; a `warn` rule's text and a row's computed column show before saving, from the entry dry run |
| M3.4 | Dashboard editor (OD-21) on the same operations as `dashboard_update` | B1 B2 | M3.1 M1.29 M1.38 M2.14 | - | Every panel key editable with live preview and diagnostics, the query keys and `ahead` included; the file stays canonical |
| M3.5 | Tracker and template editor (a): fields, kinds, children, units, goals, schedules, rules, actions, view, "Save as template" | T1-T7 T9 | M3.1 M1.33 | - | A tracker with rows built by hand equals one built over MCP from the same answers |
| M3.6 | Templates gallery with "Use", "Edit a copy" and the dashboard offer; custom templates first (OD-19, OD-20) | T8 | M3.1 | - | Nothing is written to `dashboards/` until the person confirms |
| M3.7 | Needs you, Problems and Connections in the window | F10 PV4 B5 | M3.1 | - | "Apply fix" uses `problem_fix`; an agent's access request is answered in Needs you (§7.6); a change of access the person makes in Connections applies at once, is journaled and undoes in one step (OD-46) |
| M3.8 | Widgets, small and medium, with actions and Undo; stale and sensitive widgets show no controls | B6 B7 | M2.6 S-2 | - | Widget images match; a tap logs `by=widget` within §12.3; I10 |
| M3.9 | Intents: `LogActionIntent` and `OpenQuickLogIntent` for Shortcuts, Spotlight and Siri | B7 | M3.8 | - | Each intent logs or opens the same way as the menu |
| M3.10 | Control Center and menu bar controls (OD-26); data-free controls for sensitive trackers as a protected opt-in (OD-25) | B6 B7 B4 | M3.9 S-11 | - | A control logs `by=control`; turning on a data-free control waits for the person; I10 |
| M3.11 | First-run Setup in four steps (§9.15), with host cards from `KeelAgentHosts`' detection and the offer to move into Applications from `KeelMacEdge` | - | M3.6 M2.9 | - | Setup images match; the menu shows a dashboard only if one was created |
| M3.12 | "Keep on this Mac", daily backups and trash (§11.3, §11.4) | PV5 B4 | M1.13 | Data-destroying | Backups follow their retention keys; trash empties after its keep period; a moved tracker reads the same |
| M3.13 | Local diagnostics with MetricKit and "Copy diagnostic report" (OD-33) | - | M3.7 | - | The report holds `status`, recent problems and MetricKit payloads, and no entry text from sensitive trackers |
| M3.14 | (owner) Release pipeline and release signing (OD-47 to OD-49, OD-51): an `arm64` build signed with Developer ID and the hardened runtime, notarized and stapled; `Unicord-<version>.zip` and its `.sha256`; the release keys (one signing, one backup kept offline) and the allowed-signers file the app carries; the `v<version>` tag on this repository, signed with the release key and naming the zip's hash; its GitHub Release; `make release` over Keel's vendored `tooling/release` with Unicord's product file, and `make settings-diff` | - | M0.4 M2.1 M3.15 S-12 K19 | Distribution | A signed, notarized build is published as a signed tag and a GitHub Release on this repository; `git verify-tag` accepts the tag against the allowed signers; the zip matches the tag's hash and its `.sha256`; publishing refuses a build that is not notarized; no private key is in the repository |
| M3.15 | The public repository at its first release (OD-107): the README gains install steps, light and dark brand images from the canvas and release notes, beside the community files, the issue form and the private check that exist from the start | F12 | M0.1 M0.21 | Rules, Distribution | The private check passes in `make check` and CI; the README installs the first release |
| M3.16 | Tracker and template editor (b): the formula workbench with live preview and the template editor (OD-42) | D1 T8 | M3.5 | - | A computed field built by hand shows its static checks and preview on the last entries |
| M3.17 | (owner) Completeness pass against the design, and the release walk (§12.7) | - | M3.1-M3.16 M3.18 | Design | Every P0 and P1 artboard has a matching image; the release walk is signed off |
| M3.18 | Adopt Keel's updater (OD-51, OD-55; §2.8): `KeelUpdater` and the vendored `tooling/update` do the check (the newest `v<version>` tag on this repository through `git ls-remote`, its SSH signature against the allowed signers the app carries, its GitHub Release zip against the tag's hash and its `.sha256`), the staged bundle's check against the installed app's Developer ID requirement and Gatekeeper, the swap and relaunch. Unicord adds its product file's update keys, its release keys, the health-check hook for the swap, checks under `app.check_for_updates`, and a notice after an install or a failure, none for a check that found nothing | - | M3.14 K20 K21 | Distribution | Keel's update suite passes with Unicord's product file and hooks: an unsigned tag, a tag signed by an unknown key, an older tag under a newer name, a zip whose hash differs and a bundle of another team are refused; the owner's walk updates a notarized build to a newer signed release from a disposable public repository standing in for this one, on a Mac with and without developer tools (§12.7); I17 |

**v1.0 exit:** the M3 demo passes on a clean account (owner); QA reports READY before the tag; every invariant of §12.2 passes; the owner's eval run meets §12.4; the performance budgets of §12.3 hold; the size budgets of §12.8 hold or a plan change raised them.

### 13.6 Spikes

| ID | Question | Must prove | Decides | Due before |
|---|---|---|---|---|
| S-1 | (owner) Agent hosts: launch, sandboxes, config keys | Claude Code, Codex and Claude Desktop (current versions) each start `Contents/Helpers/unicord mcp --agent <client>` from the config entries of §8.7, written by editing each host's file directly (OD-64), see all 26 tools, and write to a disposable folder in the home root without a TCC prompt. Codex's start timeout is met with the index cold. Whether real paths or symlinks are needed, whether MCP servers run outside the shell sandbox, and whether Claude Code keeps a direct edit of `~/.claude.json` while it runs, are written down. Disconnect restores each config byte for byte. Runs point the hosts at a disposable home folder, never the owner's real configs | Connect code and Keel's host catalogue (K18); MCP as the agents' write path | M0 exit |
| S-2 | (owner) Widget extension under Developer ID, and its logging path (OD-15) | A notarized build reads widget snapshots from the App Group with no prompt for the app or the widget; reloads coalesce and size stays within §12.3. A widget button running `LogActionIntent(tracker, action)` runs in the app process, writes `by=widget` while the app runs and after it was quit, shows in the menu and the widget within §12.3; Undo on the widget removes the batch; a stale widget snapshot shows no controls | Widget logging path; App Group outbox only as fallback | M0 exit; M3.8 depends on it |
| S-3 | Index: in memory or SQLite; the number model | On the heavy 5-year corpus (about 100 trackers, three-level rows, computed fields, a 200-value partition, `now` metrics, cross-tracker formulas through the dependency index, entry formulas over 1,000-entry histories with `sort` and `recent`) and the stress corpus: cold parse time, peak RSS, incremental reconcile time per process. In memory passes if the heavy corpus parses in under 1 s with peak RSS under 150 MB; SQLite must meet §12.3. It also measures the number model (§6.9, UST 6.4): Decimal arithmetic against binary floating point with compensated sums and 15-digit rounding at observable points, both within the 8 s cold rebuild; the number-model fixtures pass under either | Index form; `UnicordStore` budget (§12.8); the number model | M1.8 and M1.14; runs once M1.3 is merged, on the real parser |
| S-4 | MCP dual era | A hand-rolled server prototype, an earlier app's design with the stateless era added, answers `initialize` (2025-06-18, 2025-11-25) and `server/discover` (2026-07-28) within §12.3, with golden transcripts passing against the Swift SDK 1.0 test client and the three hosts. Lines of code and startup are compared with an SDK-based server | Whether `KeelMCP` stands alone or wraps the SDK (K12) | M0 exit; M1.19 depends on it |
| S-5 | (owner) Entry syntax, eval in `files` mode | 30 logging and editing tasks on two hosts with ULIDs (OD-11), `// note`, dotted field names and row blocks in flow and block style meet the `files`-mode target of §12.4, scored with the spike checker built from the draft grammar in place of `unicord check`; the owner runs the tasks. Tokens per line read and written are measured | ULID cost (OD-11); reserved row patterns | `spec/format` sign-off (M0.9) |
| S-6 | (owner) Menu host | On macOS 26 and 27 the status item plus borderless `NSPanel`, with the system glass material and its solid fallback (OD-52), opens within §12.3; closes on outside click and Esc; handles several displays, full-screen Spaces and Stage Manager; is fully keyboard-operable with VoiceOver. The non-activating quick-log panel takes text without activating the app; `RegisterEventHotKey` works | Menu host; fallback to a `MenuBarExtra` window if it fails | M0 exit; M2.1 depends on it |
| S-7 | Concurrent managed writes | A long-lived process standing in for the app, three CLI processes looping `unicord log` and an editor saving the same month file for 10 minutes: zero lost entries, zero invalid files, `write_overtaken` below 1%, the app's view equal to a cold rebuild | The managed-write steps of §2.4 | M1.13 merges; it runs on M1.13's code, and its 10-minute run lives in `make test-macos` |
| S-8 | Cloud folders (required, OD-27) | In an iCloud Drive folder and a Dropbox folder, 1,000 managed writes through file coordination and `replaceItemAt` leave zero conflict copies and no "deleted then created" events on a second Mac. Dataless (evicted) files are reported as `data_folder_unavailable`, never read as empty. Plain folders keep lock and rename | Coordination path (§11.5) | M2.10 |
| S-9 | Apple Health `export.xml` (OD-16) | 1 GB and 4 GB exports stream through `unzip -p` into a generic `XMLParser` reader with the mapping as a data file (§11.7), 4 GB in under 3 minutes, under 300 MB RSS; a rerun after `kill -9` creates zero duplicates | The M4 importer | M4 |
| S-10 | Reminders | 30 trackers with reminders, including sub-day `after_last` intervals and a partitioned tracker with 20 values: the 48-hour scheduler stays under 64 scheduled notification requests; reminders fire correctly across rollover, DST and a time-zone change, and are skipped when already logged | The reminder scheduler (§9.14) | M2.7 |
| S-11 | (owner) Controls (new) | A Control Center control and a menu bar control run `LogActionIntent` in the app process on macOS 26, write `by=control` and show in the menu within §12.3; a sensitive tracker's data-free control shows only its label (OD-25, OD-26). Whether controls need their own extension identifier beside §2.8's is written down | Controls path; any extra identifier | M3.10 |
| S-12 | (owner) Release pipeline (new) | Developer ID signing of the app, the Helpers CLI (without the App Group) and the extensions, `arm64` only (OD-47); notarize and staple; a signed `v<version>` tag and its release zip served from a disposable repository standing in for this one; a bundle swapped the way Keel's updater swaps it (OD-51) keeps the login item, the widgets and the App Group widget snapshots (OD-6, OD-30, OD-31); what Unicord's health-check hook for the swap checks is written down | Release pipeline and Keel's release tooling (K19); what an update must preserve | M0 exit; M3.14 depends on it |
| S-13 | (owner) Schema authoring by agents (new) | In `files` mode, agents write 15 tracker definitions no template covers (with children and computed fields) and adapt 5 templates, meeting the schema-authoring target of §12.4, scored with the spike checker. Runs after the universal schema's sign-off; its findings become a follow-up Format pull request (OD-86); feeds the `schema` guidance section (OD-18) | Schema grammar details; guidance | The M0 exit |

**Fallbacks and what they change.** A spike's decision record names the sections, specs and tickets its fallback changes, and the plan change goes with it:
- S-2 fails: an App Group outbox. §2.3 (the App Group then holds the outbox too), §2.7, `spec/store`, M2.6 and M3.8 change.
- S-3 shows recomputation too slow: in-memory month checkpoints (§6.1). M1.14 and the `UnicordStore` row of §12.8 change.
- S-4 favours the SDK: `KeelMCP` wraps the SDK, which becomes Keel's one dependency (K12). §8.1 changes; M1.19 and the `UnicordMCP` row of §12.8 change only if the binding to operations does.
- S-6 fails: a `MenuBarExtra` window (§2.7). M2.1 changes.
- S-8 fails: there is no fallback that keeps OD-27. The owner chooses between plain lock-and-rename in cloud folders with the one-Mac warning, and refusing to write cloud folders; §11.5, `spec/store` and M2.10 change.
- S-11 needs its own extension: a new identifier joins §2.8 and M0.18, and M3.10 changes.

### 13.7 The Group A decisions (OD-37, OD-41 to OD-44)

OD-37 left five questions on provisional defaults until a working app existed. The owner decided them on 2026-12-17; each keeps its own ticket, late in its milestone.

| Question | Decision | Where it lands | Cost |
|---|---|---|---|
| OD-37 A1: build `scan`, event-anchored periods and alerts in v1? | Yes, reshaped by the stress test: `scan` in the collection kernel, alerts as rules, both [v1 core]; event-anchored periods [v1.x] as segments (OD-44 keeps it, since universality depends on it), segments by predicate back in v1 for the templates (OD-103) | M1.25, M1.33, M2.12; M1.48 | Absorbed by the core (§12.8); segments by the expansion's raise |
| OD-37 A2: how big is v1? | Both layers of the stress test, the core and the second layer [v1]: about 23k Swift source lines, 23.3k shipped on §12.8's basis (OD-41), about 20.4k of it Unicord's own on Keel (OD-55) | §12.8; M1.36-M1.39, M2.14 | Core about 1.19k net (the retest adds 0.14k); second layer about 1.15k |
| OD-37 A3: whole tracker and template editor in v1? | Yes (OD-20, OD-42) | M3.5 and M3.16 | About 0.3k over the phased editor |
| OD-37 A4: correlations in `query_series`? | Yes, for agents; correlation charts in v1.x (OD-44) | M1.26 | About 150 lines |
| OD-37 A5: how many built-in templates? | Twenty-three, in five packs (§5.5; OD-43, replaced by OD-100, widened by OD-101) | M0.12; §13.9 | Review time, and the raises of OD-105 (§12.8) |

- Changing any of these is a plan change (Plan gate) that updates this table, §12.8 and §15.1.
- E3 and E4 are looked at again once a working app exists (OD-37), and decided when the iPhone phase is planned (OD-36).

### 13.8 After v1

Each later milestone gets a plan change with its tickets before work starts.

**M4 Importers (v1.1).** The mapping engine (CSV, JSON, Markdown frontmatter), mapping files that map an outside app's export onto the fields and rows of a tracker made from a template, watched folders, `import_run`, the Apple Health `export.xml` importer as a generic streaming XML reader with its mapping as a data file (S-9; §11.7), CSV and JSON Lines exports, and `history_list` (OD-16). Demo: "Five years of two outside apps' CSV exports import twice with zero duplicates into trackers made from templates; a 4 GB Health export imports in under 3 minutes."

**M5 iPhone companion and sync (v2).** The sync machinery reserved in the format (change copies, fold, merge, device retirement), the move of the data folder for sync, the synced journal, and the companion's first release. What that release holds (E3) and where the folder lives (E4) are decided when this phase is planned (OD-36). Demo: set when the phase is planned; the brief's draft demo assumed E3's recommended option.

**M6 Breadth (v1.x, continuing).** The reserved generic primitives the owner pulls in, first the stress test's [v1.x] list (§3.10: span algebra, segments by collection, sun functions by altitude, zones, compound display), the remaining chart types, large and extra-large widgets, correlation charts, more built-in templates. Demo: one sentence per capability, written with its plan change.

### 13.9 The template expansion

The owner widened the built-in templates to twenty-three and brought forward the engine work they need (OD-101 to OD-105; §5.5). These are v1 tickets under §13.1's rules, in the order the owner chose after using the first build (decision record 0028).

- **Earlier tickets.** A row that delivers part of an earlier ticket says so; that ticket keeps the rest and its whole "Done when". M2.7 is built whole by this expansion, and its row in §13.4 is the one home.
- **In flight.** Two pull requests running when this was planned gate some rows: the query panels (M1.29) and the Templates window redesign. A row that names one starts from a fresh `origin/main` once it merges.
- **Sign-off** (OD-105). M0.22 and M0.23 are signed off in one sitting with this plan change; the boards of M0.24 and M0.25 in a second, after which their approval row joins `spec/design/README.md`. No app ticket starts before the boards it draws are approved.
- **Template tickets** (M2.21 to M2.43) each raise the template's `version`, update its fixture file, keep its defaults barebones with the depth behind More options and presets, and follow §5.5; they merge on green.
- **Critical paths:** M1.50, M1.51, M2.7, M2.20, then M2.45 and M2.46; M0.23, M1.47, M2.17, then M2.38 and M2.44; M1.44, M1.48, M2.18, then M2.33.

**Contracts and design**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M0.22 | Template conditions, links and settings (spec): `and` and `or` in `only_if` and `ask_if`; a template panel that names `{template: <pack>/<name>}`, resolved on use to the newest such tracker and left out when there is none; a template `settings:` member whose tracker-scoped `reminders.*` values are bound from params and written on use; the key `reminders.repeat_minutes` (global and tracker scope) | T8 B3 B9 | - | Format, Settings | Fixtures for each condition form, a link with and without its tracker, and a bound setting pass; the catalogue, the `unicord.yaml` template and `settings.schema.json` carry the new key, listed as ahead of the code until M2.7 |
| M0.23 | Two values on one chart, and cycle periods (spec): panel `series:` (2 to 4 per chart, each a path or a mapping with its own `tracker`, `field`, `chart` of `line` or `bars`, `axis`, which of the chart's two scales it takes, drawn as two stacked panels and never a second y axis, and the rest); the segment period `{between, min_days, where}`, `bucket: segment`, `stat: length` and `align: segment`; their diagnostics. It stays inside `spec/format` until the query panels merge | B1 P1 P2 | - | Format | Valid and invalid fixtures for every new key and diagnostic pass the schemas; `series` and `axis` are not in `reserved.json`, and a goal's `between` still is |
| M0.24 | (owner) Design: the twelve new template rows on the canvas's Templates page, in the order of §5.5's new templates; each with its caption, setup sheet, expanded More options sheet and charts, light then dark, in the existing rows' layout and components. The Templates window redesign's boards are left alone | - | - | Design | The owner approves every row; the report gives each artboard's exact link |
| M0.25 | (owner) Design: two series with a legend, which the chart system draws as two stacked panels; bars per cycle and a strip aligned on day 1; Today slot rows ("08:00 taken 08:12", overdue); the checklist row; time-of-day groups; the "Partly" state; a freeze mark on streaks and heatmaps; the running-timer row; the "Remind me" switch with a time on the redesigned Use sheet; the reminder's notification copy; the eleven first rows' setup and More options sheets redrawn for their new switches | - | - | Design | The owner approves every board in light and dark; the report gives each artboard's exact link |

**Engine, service and settings**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M1.41 | Interval and predicate schedules (part of M1.10, M1.36 and M1.40): `every_days`, `after_last` and `after_last_days`; `due_window_days` with the overdue state; the `due` predicate with `mod` and `days_between`; streaks and Today due states over these families | R1 R2 R7 | - | - | Schedule fixtures pass for each family, an overdue unit after its window, and a repeating on-and-off `due` predicate |
| M1.42 | Several times a day (part of M1.10 and M1.37): `at:` lists with `window_minutes`; slot matching and the six slot states; `slot_state` and `slot_time`; derived `slot-<HHMM>` actions; "2 of 3" from `measure: entries` | R1 R6 | M1.41 | - | Fixtures pass, a skipped morning slot followed by an evening entry among them |
| M1.43 | Streak freezes and grace days (part of M1.11): `freezes: {count, per}` and `grace_days` in §6.7's order; best and earlier runs kept | R3 R4 | M1.41 | - | Fixtures pass for a frozen miss, a miss after the period's freezes are spent, and a backfill inside `grace_days` |
| M1.44 | History functions (part of M1.8 and M1.9): `count`, `sum`, `share`, `count_since`, `sum_since`, `last`, `median`, `eta`, `distinct_days` and `datetime` at the now and period levels; `by` and `start_value` pacing for `at_most` goals | D1 D5 G4 | query panels | - | Evaluation fixtures pass for each function at both levels and for a limit that tapers by its pace |
| M1.45 | Checklists: each day's union of a `multiple` choice, `share_of_options`, and partial credit by share | D1 G5 | M1.44 | - | Fixtures pass for a day logged in two entries and a day partly done |
| M1.46 | Template conditions and cross-template links: M0.22's `and` and `or`, and `{template:}` links resolved on use from either side, as a panel's `tracker` and as a series' `tracker` (OD-103; M2.44's overlays need the second) | T8 | M0.22 | - | Each condition writes what its fixture says; using the second of two linked templates offers their panel, and a series' link resolves the same way; using one alone offers neither |
| M1.47 | Series and several trackers in one panel: `series:`, `trackers:` (one series each) and `show: [pace]` on the ring; in the format reader, each series' `tracker` and `field` resolved in `CrossFile.dashboard` and the reserved place of a series' `fill` | B1 | M0.23, query panels | - | Panel fixtures pass for two series on two scales, two trackers, and a day missing from one series only; a series naming a missing tracker is `link_unresolved`, and a series' `fill` is `field_reserved_newer` |
| M1.48 | Cycle periods: buckets by segment; each segment's length and that of its marked days; the day-of-segment axis; segments a `where` leaves out | B1 P1 | M0.23 M1.44 M1.47, query panels | - | Fixtures pass for segments of different lengths, an open last segment and one left out |
| M1.49 | Row paths in panels: a row path and a child's computed field as a panel `field`, a row path as `group_by`, progress per group. `table`, records and query panels stay the query panels' (OD-103) | B1 E3 | M1.47, query panels | - | Fixtures pass for a row path's series and progress for three groups |
| M1.50 | Read settings (part of M1.15): `unicord.yaml` at global and tracker scope for `reminders.*`, `notifications.quiet_hours`, `time.day_starts_at` and `judgement.*`; broken-file diagnostics | B9 | - | - | Settings fixtures pass for both scopes, a bad value and invalid YAML; the keys it honours leave the ahead-of-code list |
| M1.51 | Write tracker-scoped settings (part of M1.15): one managed write of `trackers.<slug>.reminders.*` that changes only its lines, keeps comments and undoes with its batch | B9 | M1.50 | Settings, Data-destroying | A write changes only its lines and keeps every comment byte for byte; one undo restores the file; I16 |

**App**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M2.15 | Session timers (part of M1.28 and M2.1): Start and Stop actions, a stop on a later day refiled by §3.5's stop-day rule, the running row with "so far", the timer state on the menu bar icon, `timers.max_open_hours` | S1 S2 | - | Data-destroying, Design (the P1 timer states approved first) | A session stopped past midnight is refiled in one undoable batch; the running row's image matches its board |
| M2.16 | Quick-log row table (part of M2.5): one row per child row, "Repeat last row" | E3 N7 | - | - | The table logs the same row block as `entry_record`; its image matches the Quick Log Rows artboard |
| M2.17 | Draw two series: two lines, or bars and a line, as two stacked panels sharing the days, each with its own scale, never a second y axis; a legend, narration and VoiceOver | B1 D9 | M0.25 M1.47 K33, query panels | - | `make snapshots` draws both forms in light and dark, matching their boards; the narration names both series |
| M2.18 | Draw cycle charts: bars per cycle; a strip or heatmap aligned on day 1 | B1 | M0.25 M1.48 M2.17 | - | `make snapshots` draws each in light and dark, matching their boards |
| M2.19 | Today rows for slots, checklists and time of day: slot rows with overdue first, a tick per checklist step, rows grouped and ordered by `group`, the "Partly" button | R1 R6 | M0.25 M1.42 M1.45 | - | View-model tests cover each state; the images match their boards |
| M2.20 | Templates that set reminders: use writes M0.22's `settings:` values in the tracker's batch; the "Remind me" switch with a time on the Use sheet; `tracker_create` reports the settings it wrote | B3 T8 | M1.46 M1.51 M2.7, Templates window | MCP surface, Design | Using a template with the switch on writes the tracker and its reminder in one batch that one undo removes; `tracker_create`'s result lists the settings |

**Templates and the finish**

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M2.21 | Quit or cut down, history that survives a slip: money kept from free days since `started` times the cost, never reset by a slip; free days this month and year ("28 of 30"); milestones ("Next: 30 days · 12 to go"); hours in the first 3 days | D5 T8 | M1.44 | - | §5.8 passes; after a slip, money kept and earlier runs are as the fixture says |
| M2.22 | Quit or cut down, options and presets: reasons; "Check in each day", a missing day staying unknown; minutes as the unit; a unit word; a taper; triggers as a multiple choice; cravings a day; ten presets, all visible | T8 | M1.46 M2.21 | - | §5.8 passes for the template and each preset |
| M2.23 | Daily habit: times a day ("2 of 3"), days a month, time of day, Partly, a detail on each entry, 2 days off a month, "26 of 30"; ten more presets; the timer option waits for M2.15 | R1 R4 T8 | M1.41 M1.43 | - | §5.8 passes for the template and each preset |
| M2.24 | Water: mL or fl oz with matching buttons and goal; the days each week the goal was met; a help line on the overlap with caffeine; pace once M1.47 merges | T8 | - | - | §5.8 passes in both units |
| M2.25 | Weight: charts of measurements and body fat; "More measurements"; "when I'd reach it" from `eta`, off by default | T8 | M1.44 | - | §5.8 passes; the estimate is missing without a trend |
| M2.26 | Symptoms: "None today"; a mild-to-severe scale; wider locations and sides; what it feels like; how long it lasted; treatment as an open choice; bad days a month; energy today; six presets | T8 | - | - | §5.8 passes; a "None today" day counts as logged |
| M2.27 | Medication on a schedule: times and days as slots (`window_minutes` 60), a Today strip with the times taken, adherence as taken of due over 28 days | R6 T8 | M1.41 M1.42 | - | §5.8 passes; adherence counts due slots only |
| M2.28 | Medication as needed, supply and presets: reason, whether it helped, the person's own minimum gap and daily maximum worded as facts; a supply count with a run-out date; side effects and how it worked; five presets, Supplements visible | R6 T8 | M1.44 M2.27 | - | §5.8 passes for the template and each preset |
| M2.29 | Sleep: back to barebones, with diary details, what might affect sleep, a bedtime goal and naps behind switches; bedtime and wake time as `time` values; a sleep diary preset | T8 | query panels | - | §5.8 passes |
| M2.30 | Mood: once a day; naming the feeling; starting tags; the title, labels and polarity as params; four presets; mood by weekday | V6 T8 | M1.46, query panels | - | §5.8 passes for the template and each preset |
| M2.31 | Exercise: minutes and kind by default; switches for distance and pace, sets and reps (set type, effort, estimated one-rep max, volume), gear, heart rate and calories; `goal_by`; seven presets | E3 T8 | M1.46 M1.49 M2.16, query panels | - | §5.8 passes for the template and each preset |
| M2.32 | Caffeine & alcohol: drinks worked out from size and strength; comparison with earlier weeks | T8 | M1.46 | - | §5.8 passes |
| M2.33 | Period: `flow` as a field, 0 for none, a period day at 2 or more; mood and symptoms on any day; leaving a cycle out; usual, shortest and longest cycle; bars per cycle; symptoms aligned on day 1; "Next period, on average"; "Something affects my cycle"; fertility signs. Its shortest and longest cycle need a metric or a stat over segment lengths, which M1.48 provides or this ticket raises as a follow-up | T8 | M1.44 M1.48 M2.18 | - | §5.8 passes; no value estimates a fertile window or ovulation |
| M2.34 | Steps (Health): steps a day, 8,000 by default, judged by the day or with "Judge by the week"; `aggregate: max`; distance and active minutes; the share of days met | T8 | - | - | §5.8 passes both ways of judging |
| M2.35 | Food (Health): calories, protein or both; goals optional with no default numbers; the calorie goal's direction; switches for meal, carbs and fat, fibre, saved foods (up to 16 actions) and a weekly budget | G1 T8 | M1.46 | - | §5.8 passes for each choice |
| M2.36 | Fasting (Health): a session timer; hours fasted, 16 by default; four presets; how it felt; fasts a week; the longest fast; no stages | S1 S2 T8 | M2.15 | - | §5.8 passes |
| M2.37 | Vitals pack, with Blood sugar and A reading each day: `vitals/pack.md`; Blood sugar in mg/dL or mmol/L, when it was taken, means by when, the person's own range and the share in it; A reading each day with four presets | T8 | - | - | §5.8 passes in both units and for each preset |
| M2.38 | Blood pressure (Vitals): both values on one chart; pulse; morning against evening means; 7-day means with their coverage; arm, position, irregular heartbeat; the person's own target; no categories | T8 | M1.47 M2.17 M2.37 | - | §5.8 passes; one chart draws both values |
| M2.39 | Migraine & headache (Body): a timed attack with its peak, what was taken and whether it helped; features, triggers and where; attack days and days something was taken each month; no thresholds; two presets | S1 T8 | M2.15 | - | §5.8 passes for the template and each preset |
| M2.40 | Digestion (Body): types 1 to 7 in plain words; urgency; pain and bloating; what was eaten; blood, with no claim; times a day; the mix of types each week | T8 | - | - | §5.8 passes |
| M2.41 | Mind pack, with Daily questions and Thought record: `mind/pack.md`; questions the person writes, morning and evening, a rating of the day, four presets; the thought-record worksheet with thinking traps and before and after, with no claim that it worked | T8 | - | - | §5.8 passes for both templates and each preset |
| M2.42 | Routine (Habits): its steps as a checklist, partial credit, a forgiving streak on by default, due by a time; five presets; timing waits for M2.15 | R1 R4 T8 | M1.45 M2.19 | - | §5.8 passes; a day partly done earns its share |
| M2.43 | Every so often (Habits): due N days after the last time, late after its window, who did it; its streak off by default; eight presets; the habits `pack.md` summary | R1 T8 | M1.41 M2.19 | - | §5.8 passes; an early entry restarts the interval |
| M2.44 | Overlays across templates: Caffeine & alcohol with Sleep, Mood with Sleep, Food with the Weight trend, each a `{template:}` series with no score | B1 | M1.46 M1.47 M2.17 M2.29 M2.30 M2.32 M2.35 | - | Using either template second offers the overlay; no panel shows a score |
| M2.45 | Remind me in Health, Vitals and Body: Water, Weight, Sleep, Fasting, Blood pressure, Blood sugar, A reading each day, Symptoms, Medication (repeating every 30 minutes until ticked), Migraine & headache, Digestion | B3 T8 | M2.20 M2.24 M2.25 M2.26 M2.27 M2.28 M2.29 M2.36 M2.37 M2.38 M2.39 M2.40 | - | §5.8 passes; each switch writes its reminder on use |
| M2.46 | Remind me in Habits and Mind: Daily habit, Routine, Every so often, Quit's check-in, Mood, Daily questions, Thought record | B3 T8 | M2.20 M2.22 M2.23 M2.30 M2.41 M2.42 M2.43 | - | §5.8 passes; each switch writes its reminder on use |
| M2.47 | QA before the demo: a separate agent builds the app, drives every new template against a disposable folder, compares each surface with the canvas in light and dark, and reports outside the repository | - | every other ticket of this section | - | QA reports READY |

### 13.10 The chart system

The owner approved the chart system on 2026-12-31: its 25 rules, the palette and hue map, and the Charts page's examples and mains (§9.1; `spec/design/README.md`). Keel's charts are redrawn to it first (K29 to K37, §2.10); these tickets adopt it. The format stays at version 1 and no file is rewritten.

- **Split** (§13.1). M2.48's family names start once M0.26 merges and its Keel bump once K29 is tagged; M2.51 and M2.52 wait only for the names.
- **Critical path:** K29, K30, K31-K37, then M2.49, M2.50 and M2.53.

| ID | Ticket | Reqs | Depends on | Gate | Done when |
|---|---|---|---|---|---|
| M0.26 | Hue families (spec): a tracker's `color` and an option's `colors` take the ten families of §9.1; the eight older names keep reading, red as pink, orange as fuchsia, yellow as lime, purple as violet, gray as blue, and green, teal and blue as themselves; the "Colours" table in `tracker.md`; `spec/format/CHANGELOG.md` | - | - | Format | Fixtures cover each older name as a tracker colour and as an option colour, and a file with `color: purple` kept without a diagnostic |
| M2.48 | Adopt Keel's hue families: `HueFamily.of(_:)` in UnicordFormat reads every name, older ones included; Keel bumped to 0.4.0; the tracker glyph's hue through it, no slate for a sensitive panel, the menu's ring tint on steps | B1 | M0.26 K29 | - | Tests match `tracker.md`'s table; `make snapshots` draws every hue family on its steps in light and dark |
| M2.49 | Chart cards: every panel on `KeelChartCard` with the header tile, the wrapping title, meta and caption; cards in a row of equal height; menu widths 352 and 172; hidden, empty and invalid panels in the card; the chart system's plot heights | B1 B2 | M2.48 K30-K37 | - | `make snapshots` images match the Charts page's examples in light and dark |
| M2.50 | Chart words: three-letter weekdays; first, middle and Today on 30 days; "so far" only on a total that can still grow today; a unit on every number; durations as "7 h 05 min"; a logged zero apart from no entry; the at-most split in words | B1 | M2.49 | - | View-model tests cover each; the images match their boards |
| M2.51 | A free hue: using a template, or `tracker_create` without a `color`, writes a family no tracker on the dashboard uses, else the template's, keeping green and lime apart while there is a choice | B1 T8 | M0.26 M2.48 | - | Tests cover a free family, a full dashboard, green and lime kept apart, and a colour the person set kept |
| M2.52 | Templates on the hue map: each built-in template takes its family from the Charts page's map and raises its `version`; a template check refuses an older colour name | T8 | M0.26 M2.48 | - | §5.8 passes for every built-in template |
| M2.53 | Template card previews: a 156 × 56 well per card with its first chart's marks, for every chart form, tables included | B1 T8 | M2.49, Templates window | - | `make snapshots` draws each form's preview in light and dark, matching its board |

## 14. Later

- **Out of scope until a plan change gives it a contract:** sync and the iPhone companion (OD-36); Apple Watch; household or partner sharing, with `who=` and a person field reserved in the format (OD-35).
- **Agents:** loopback HTTP for remote hosts; the MCP Apps chart card `chart_render`; a Claude Code plugin with skills, only if the eval shows fewer repairs or tokens with it (OD-10).
- **Surfaces:** large and extra-large widget families (OD-26); the files, day and history views; nine further chart types and a 2-D grid input; Spotlight entity donation and extra intents.
- **Reserved primitives:** every name on §3.10's list, plus interval propagation of uncertainty (§6.4), which needs no name in the format.
- **History:** point-in-time restore and git auto-commit.
- **Localization** beyond English.
- **Keel's later work** (OD-54, OD-60): sharing the eval's transcript tooling and a new-app template are planned in Keel's repository, never here; Unicord waits for none of them.
- **Never planned:** online lookups (OD-17); first-party vendor APIs; telemetry (OD-33); model inference in the app.
- Each later capability needs its own contract before it is built. A v1 reader ignores or refuses files that use it as §3.10 says.

## 15. Decisions

### 15.1 Decided

OD-1 to OD-67. OD-40 supersedes OD-29 and OD-38, and OD-52 amends it; OD-51 replaces Sparkle in OD-6 and OD-30; OD-41 to OD-44 decide OD-37's Group A; OD-53 to OD-66 settle code sharing through Keel, OD-64 replaces `claude mcp add-json` in Connect, and OD-67 sets the commit identity. Of the later decisions, OD-75 replaces OD-32's licence with Apache-2.0 (§1.6), OD-76 gates every new settings key (§10.2), OD-77 keeps a purged entry's journal lines until retention and sets the 5 s lock wait (§2.4, §3.7), OD-78 merges Keel's YAML contract before `spec/format` (M0.7), OD-79, OD-82 and OD-84 make file over app permanent and shared through Keel (§2.3), OD-80 records the registered identifiers (§2.8), OD-81 names the key that signs Keel's tags (§2.9), OD-86 signs the universal schema off before S-13 (M0.8), OD-87 sets Keel's next release and OD-88 orders the design gate's merge (M0.17). OD-100 sets the built-in templates, and OD-101 to OD-106 widen them, with the engine work, settings and budgets that takes (§5.5, §13.9). OD-107 makes this repository public, with fresh history, and replaces OD-31, OD-32, OD-48 and OD-67 (§1.6).

| Topic | Decision | OD |
|---|---|---|
| Product | v1 is the cut v1 of the technical brief; everything cut stays reserved in the format | 3 |
| Product | Nothing domain-specific is built in; trackers define their own schema; domain knowledge lives only in templates | 18 |
| Product | Built-in templates ship read-only in the app and are found in Setup, through MCP and in the Templates gallery; using one copies it; a pack is a group of templates | 19 |
| Product | Custom templates in `templates/`, listed first and marked "Custom"; editing a built-in saves a copy; manual creation of trackers and templates with the power agents have | 20 |
| Product | The menu shows no dashboard until one exists; people and agents create and edit dashboards | 21 |
| Platform | Swift packages for the shared core; no Rust core | 4 |
| Platform | macOS 26 and later | 5 |
| Distribution | Developer ID, notarized; a Mac App Store build stays possible (OD-51 replaces its Sparkle) | 6 |
| Identifiers | `dev.unicord.app`, `dev.unicord.app.widgets`, `group.dev.unicord.app`, `iCloud.dev.unicord.app` | 30 |
| Platform | Apple silicon only | 47 |
| Distribution | Update releases on the repository's GitHub releases | 49 |
| Distribution | Keel's updater (OD-55), no Sparkle: signed `v<version>` tags found with `git ls-remote`, their SSH signatures checked against release keys the app carries, the release zip checked against the tag's hash and its `.sha256`, installed only if the Developer ID requirement and Gatekeeper accept it; the no-network rule's one exception | 51 |
| Design | Liquid Glass on the menu bar menu only (its panel and segmented switch), with a solid fallback under Reduce Transparency and Increase Contrast; everything else solid; the cooler dark palette everywhere | 52 |
| Format | Pending entries are `- [ ]`; ticking by hand confirms, audited | 9 |
| Format | Entry IDs are 26-character lowercase ULIDs; no `logged=` | 11 |
| Engine | On limit-polarity trackers an empty day counts as zero; a goal on a sub-path inherits its tracker's empty-day rule and coverage | 12 |
| Engine | The logical day starts at 04:00 | 13 |
| Engine | The five default engine rules, as a bundle, each a setting (§10.5) | 22 |
| Agents | A new agent gets `append` plus `define`; Connect can grant `read_write` | 7 |
| Trust | Protected changes through requests and the last-confirmed copy; 7-day expiry; no ledger, no Touch ID | 8 |
| Agents | No plugin or skills in v1; MCP guidance is the one instruction source | 10 |
| Privacy | Sensitive files stay in place; hidden, blurred, left out of widgets; "Keep on this Mac" | 14 |
| Lookups | No online lookups; agents ground facts; Unicord stores `src=` and `conf=` | 17 |
| Privacy | Opt-in data-free widget and control buttons for sensitive trackers, a protected change | 25 |
| Brand | The Progress Horn glyph and the "**Uni**cord" wordmark in Inter; the monochrome menu bar glyph | 1 |
| Brand | App icons in the wordmark's colours, light and dark | 2 |
| Widgets | Small and medium widgets that log through actions; input-needing trackers open the panel | 15 |
| Design | 368 pt menu (440 pt setting), still glyph with a badge, heatmap by share of goal, eight data colours, grey chrome | 23 |
| Editing | The rows of past entries are editable in the app, journaled and undoable | 24 |
| Surfaces | Control Center and menu bar controls in v1; large widget families in v1.x | 26 |
| Design | The original solid design for windows, sheets, the menu, popovers, panels and controls; dark mode in a cooler blue-grey palette (supersedes 29 and 38) | 40 |
| Imports | Agents in v1; built-in importers in M4 (v1.1) | 16 |
| Storage | File coordination only for iCloud Drive and other cloud folders | 27 |
| Storage | The journal is local and moves into the folder when a second device appears | 28 |
| Process | Private repository, replaced by OD-107; checks before each commit; Linux CI on pull requests; macOS CI on release tags | 31 |
| Openness | A public mirror exported by script, replaced by OD-107; its licence is replaced by OD-75 | 32 |
| Privacy | No telemetry; local crash data with "Copy diagnostic report" | 33 |
| Business | Free, with no licence code | 34 |
| Sharing | No household sharing for now; `who=` and a person field reserved | 35 |
| Later | E3 and E4 left open; v1 blocks neither | 36 |
| Scope | E3 and E4 looked at again once a working app exists; OD-37's Group A, held on provisional defaults until then, was decided by OD-41 to OD-44 | 37 |
| Process | The checkout lives outside iCloud-synced folders | 39 |
| Scope | v1 builds both layers of the stress test, about 23k Swift source lines (OD-37 A2; §12.8) | 41 |
| Scope | The whole tracker and template editor in v1 (OD-37 A3) | 42 |
| Templates | Twenty-three built-in templates in five packs, Health, Vitals, Body, Mind and Habits, replacing the 30 worked examples in eight packs (OD-37 A5); no medical claims; presets as "Start from" choices; streaks on by default on Daily habit, Quit or cut down and Routine | 43, 100, 101, 106 |
| Privacy | Only Medication, Symptoms and Period are private by default; for every other template the Use sheet has a "Keep it private" switch, off by default | 102 |
| Scope | Panel `series:`, segments by predicate, `and` and `or` in template conditions and panels that name a template come into v1 for the templates | 103 |
| Settings | A template's "Remind me" switch writes `trackers.<slug>.reminders` into `unicord.yaml` on use; `reminders.repeat_minutes` repeats until ticked | 104 |
| Plan | Budgets for the expansion: templates 3,800 and spec 10,000 lines, with engine, service and app raises (§12.8) | 105 |
| Agents | Correlations as a `query_series` option for agents, charts in v1.x (OD-37 A4); the collection kernel with `scan`, and rules, in the v1 core (OD-37 A1) | 44 |
| Format | The universal schema's `spec/format` pull request is signed off with the stress-test results attached, before any parser code | 45 |
| Agents | Access changes the person makes in Connections apply at once as the person's own action, journaled and undoable; agents still only request | 46 |
| Openness | The public mirror stays private until v1 ships, replaced by OD-107 | 48 |
| Design | The design gate is passed once the solid revert and its QA finish, without the band-by-band review first planned; M0 and M1 may start before, UI tickets wait | 50, 71 |
| Architecture | Code sharing by scenario C: Unicord keeps its Swift core; a shared repository holds what the owner's Mac apps share (§2.9) | 53 |
| Architecture | Later Mac-first products default to a Swift core on the shared Swift packages | 54 |
| Architecture | Every generic Swift utility package lives in the shared repository from the start, never incubated in Unicord (§2.2, §12.8) | 55 |
| Architecture | The shared repository is named Keel | 56 |
| Design | Keel's design system is fully data-driven: one configuration file defines the whole look, and its default comes from the canvas tokens both apps ship (§9.1) | 57 |
| Openness | Keel is public from the start under a permissive licence | 58 |
| Platform | Keel's packages support macOS 15 where possible; pieces that need macOS 26 say so and fall back | 59 |
| Sequencing | Unicord adopts Keel first and waits for no other app | 60 |
| Openness | Keel's licence is Apache-2.0, with a NOTICE file | 61 |
| Design | Keel ships one default configuration; an app may register its own file in Keel's format, whose values win one by one while everything it leaves out is read from the default; plain JSON with a published schema. Unicord ships no override file at first (§9.1) | 62 |
| Process | Keel is a repository of its own with Unicord's agent setup; its public GitHub repository is created when its first pull request is ready | 63 |
| Agents | Connect edits each host's configuration file directly, with a backup and a parse check, through Keel's agent-host package, never `claude mcp add-json`; S-1 confirms Claude Code keeps the edit (§8.7) | 64 |
| Openness | Keel names no consumer app; the Keel-to-Unicord ticket mapping lives only in this plan (§2.10) | 65 |
| Process | Keel versions as 0.x while its API settles: a breaking change bumps the minor, with migration notes; 1.0 once its API has settled (§2.9) | 66 |
| Process | Commits in Keel and Unicord use the owner's name and an address set per repository in local git config; replaced for Unicord by OD-107's no-reply address | 67 |
| Openness | The repository is public: `GemovicNemanja/unicord` is the one working repository, with fresh history; the planning research and the spike prototypes stay private; every commit uses the GitHub no-reply address; outside contributions are issues and discussions (decision record 0030) | 107 |

### 15.2 Settled by spikes

Each spike ends in a decision record with a go or a fallback (§13.6).

| Decision | Spike |
|---|---|
| Index: in memory or shared SQLite; Decimal or binary floating point for the number model | S-3 |
| MCP server: `KeelMCP` alone or wrapping the Swift SDK | S-4 |
| Menu host: the status item and the borderless panel | S-6 |
| Widget logging path | S-2 |
| Control Center and menu bar controls, and whether they need their own extension | S-11 |
| Release pipeline, and what an update must preserve | S-12 |
| Cloud-folder coordination | S-8 |
| Connect paths, host sandboxes, and whether Claude Code keeps a direct edit of `~/.claude.json` | S-1 |
| Entry syntax cost (ULIDs, notes, row blocks) | S-5 |
| Schema authoring by agents, after the format sign-off | S-13 |
| Managed-write steps under concurrent writers | S-7 |
| The reminder scheduler under the 64-notification cap | S-10 |
| Streaming the Apple Health export for the M4 importer | S-9 |

### 15.3 Formerly provisional

None remain. OD-37's five provisional defaults were decided on 2026-12-17: A1 and A4 by OD-44, A2 by OD-41, A3 by OD-42, A5 by OD-43. They are listed in §15.1, and §13.7 says where each lands.

### 15.4 Open

| Question | State |
|---|---|
| E3: what the iPhone companion's first release holds | Looked at again once a working app exists (OD-37); decided when the iPhone phase is planned (OD-36) |
| E4: where the folder lives once the iPhone syncs | Looked at again once a working app exists (OD-37); decided when the iPhone phase is planned (OD-36) |

| Controls extension identifier | Only if S-11 shows a separate extension is needed |
| Unicord's update health check | Unicord has no helper process whose answer proves a new version works, so it designs its own health-check hook for Keel's swap; S-12 records it, before K20's tests can include it (§2.8) |
| The updater in the field | Keel's update scripts are proven on a real installed copy only by a release-to-release update; M3.18 records how Unicord's first one went |
| Cursor in Connect | v1 gives Cursor a copyable snippet (§8.7). OD-64's "matching files for other hosts" covers Cursor once a host walk records its file in Keel's catalogue; editing it then is a plan change |
| How much of the design language moves | §12.8 moves about 0.83k of `apps/macos` into Keel; if more of the shared design language moves, that row may fall to about 4.5-5k; M2's tickets confirm it |
| Smaller format and interface details | Marked **Open:** where they arise and settled by the ticket named there: the streak-at-risk notice (§9.14, M2.7) |

### 15.5 Driven by the stress test

The universality stress test (UST) expressed 304 real tracking needs in the universal schema. As first graded: 48 YES, 253 PARTIAL, 3 BLOCKED; after its critic's review (UST 6.2), which this plan follows wherever it differs from UST sections 2-3: about 43 YES on stated semantics and 4 BLOCKED. No case needed domain code. A retest after these changes (UST 7) found nothing BLOCKED at any level (S1-17 and S2-15 are PARTIAL at the core, which corrects US 15.2) and 22 cases PARTIAL with every phase; US 15.4 adds what UST 7.4 proposed for them. Its first frontier round regraded those 22 (4 YES at the core, 11 with the second layer, 20 with v1.x) and changed two reserved texts for the last two, N1-04 and S1-28, with no change to v1's scope or size. US 15 records each change in the schema; this plan carries them here:

| Change | Phase | Where |
|---|---|---|
| The 35 ambiguous readings settled (A01-A35), the number model included | [v1 core] | §4.5, §6.4-§6.9; M0.8, M0.15, S-3 |
| The collection kernel (UST 6.4 S1), with `scan` and filtered cross-tracker reads | [v1 core] | §4.5, §6.9; M1.25 |
| Rules (S3): `notify`, `warn`, `refuse`, `stop`; `alerts`, `valid` and `warn_at` as sugar (`lead`, also sugar, comes with the second layer) | [v1 core] | §4.8, §6.11, §9.14; M1.33, M2.12 |
| The kernel-plus-defines rule and the standard define pack | [v1 core] | §4.5, §4.10, §5.4; M1.31 |
| The date kernel, `now()`, `format()`, trigonometry, `entry.recorded`, the `pp` unit | [v1 core] | §4.5, §4.6; M1.25, M1.31 |
| `week_start`, `year_start`, anchored and custom spans, pooled goals, `warn_at` | [v1 core] | §6.2, §6.3, §6.5; M1.32 |
| `registry_update`, tool 26 | [v1 core] | §8.3; M1.34 |
| Date-predicate schedules and future-day evaluation (S4) | [v1] | §6.6; M1.36 |
| Engine-state reads, the panel query surface, exclusive sessions | [v1] | §6.6, §9.11; M1.37-M1.39 |
| Span algebra (S2), segments, sun functions by altitude, zones and the rest of UST 6.5's v1.x list | [v1.x], reserved; segments by predicate in v1 (OD-103) | §3.10, §13.8; M0.23, M1.48 |
| The retest's lines (US 15.4): the stop-day filing rule, due windows with an overdue state, computed fields filled live, affine units inside compound units, the map literal, stored subfields for `next()`, the first reading after a reset | [v1 core] | §3.5, §4.2, §4.5, §4.6, §6.6, §9.5, §9.6; M1.40, M2.12, M3.3 |
| The retest's candidates: `ahead`, `trend` paths, `slot_time`, `bucket_open`, `open_while` on every version, `while` at slot instants | [v1] | §4.5, §6.6, §9.11; M1.36, M1.37, M2.14 |
| `slots`, `due_units`, `series:` with a chart kind per series (brought into v1 by OD-103, M0.23 and M1.47, its `fill: between` still reserved), `snapshot: {expr}`, clipped-value drawing, `view.day_label`, `let`, predicate `colors`, `scatter` axes, stacked order, `opening.counts_in` with spans (the last two changes from the first frontier round) | [v1.x], reserved | §3.10 |
| The corpus as a regression suite | - | §12.1, I22; M0.19, M1.35 |
| Dropped as domain rules in disguise or as redundant (UST 6.3): `moon`, `shadow_ratio`, `format: "w+d"`, `chart: agenda`, `cooldown`, `run_length`, `milestones` and about a dozen more | never | `moon`, `lunar`, `prayer` and `handicap` join the domain-word list (§4.1) |

The size consequence is §12.8's; the owner chose both layers (OD-41; §13.7).

## 16. Requirement trace

Requirement IDs come from the research brief (its section 4 and the Critic addendum's additions R7, V17, A5, U7, P8, PV8, SB1). They appear only here and in ticket `Reqs` columns. The analysis requirements A1-A5 are not OD-37's questions A1-A5, and the import requirements I1-I5 are not the invariants of §12.2; in a `Reqs` column an ID always means a requirement. Status: `v1`, `v1.x`, `later`, `no`, or `template` (met by a built-in template written in the general schema, not by code; OD-18).

| Family | IDs | Status | Tickets | Spec area |
|---|---|---|---|---|
| Files | F1-F11 | v1 | M0.7, M0.8, M0.10, M1.1, M1.2, M1.13, M1.14, M1.30 | format, store |
| Files | F12 published format | v1 (public in this repository, OD-107) | M0.7, M3.15 | format |
| Tracker definition | T1-T7, T9 | v1 | M0.8, M1.2, M1.18, M3.5 | format |
| Tracker definition | T8 templates and packs | v1 | M0.10, M0.12, M0.22, M1.18, M1.46, M2.20-M2.46, M2.51-M2.53, M3.6, M3.16 | format |
| Value types | V1-V5, V7-V9, V11-V14, V16, V17 | v1 | M0.8, M1.2, M1.3, M1.5 | format |
| Value types | V6 bipolar and 2-D values | template (several `scale` fields) | M0.12 | format |
| Value types | V10 range; dose | v1 (`range` kind); dose is template | M0.8, M0.12 | format |
| Value types | V15 bound markers | v1 | M0.8, M1.5 | format |
| Units | U1-U7 | v1 | M0.8, M1.5, M1.40 | format |
| Library items and nested records | E1-E3, E8, E9 | v1 (collections, items, children, `state_of`, item snapshots) | M0.10, M1.2, M1.8, M1.18 | format, engine |
| Library items and nested records | E4-E7, E11 | template | M0.12 | format |
| Library items and nested records | E10 plans | template-ready (entry links); no built-in template | M0.12 | format |
| Entries | N1-N8 | v1 | M0.9, M1.3, M1.6, M1.7, M1.28, M2.5, M3.3 | format, engine |
| Sessions | S1-S3 | v1 (sub-intervals as rows) | M0.9, M1.3, M1.40, M2.5, M2.15 | format |
| Sessions | S4 planned versus actual | template | M0.12 | format |
| Sessions | S5 dense samples | v1.x (`samples` reserved) | M6 | format |
| Periods and aggregation | P1-P8 | v1 (`rolling_days` schedules v1.x) | M0.8, M1.6, M1.7, M1.16, M1.32 | engine |
| Goals | G1-G5, G9, G11 | v1 | M1.9, M1.32, M3.2 | engine |
| Goals | G6, G7, G10 | v1 through expression targets and `where` (challenge `slots` v1.x); G6's targets also in templates | M0.12, M1.9 | engine |
| Goals | G8 baselines | v1.x (`baseline` reserved) | M6 | engine |
| Schedules and streaks | R1-R5, R7 | v1 | M1.10, M1.11, M1.36, M1.40, M1.41-M1.43, M2.19 | engine |
| Schedules and streaks | R6 timed doses | template (generic `at:` slots) | M0.12, M1.10, M1.42, M2.27, M2.28 | engine |
| Derived metrics | D1, D5, D7-D9 | v1 | M0.8, M1.4, M1.8, M1.12, M1.25, M1.31, M1.33, M2.3, M3.2, M3.16 | format, engine |
| Derived metrics | D2-D4, D6 | template (formulas in the templates' files; OD-18) | M0.12, M1.8 | format |
| Analysis | A1 correlations | v1 for agents (OD-44); charts v1.x | M1.26 | engine, mcp |
| Analysis | A2 self-experiments | v1 light (effect segments and `compare`); statistics later | M1.12 | engine |
| Analysis | A3 insights | v1.x | M6 | - |
| Analysis | A4 agent reviews | v1 (`reviews/`, unparsed) | M0.7, M1.20 | format, mcp |
| Analysis | A5 distinct-ever, firsts, universes | v1 | M1.8, M1.12 | engine |
| Provenance and trust | PV1-PV7 | v1 | M0.9, M1.3, M1.7, M1.13, M1.16, M1.17, M1.19, M1.28, M2.8, M3.12 | format, store, mcp |
| Provenance and trust | PV8 several people writing | later (OD-35; `who=` reserved) | - | format |
| Imports | I1, I2 mappings and importers | v1.1 (OD-16); agents import in v1 | M4 | format |
| Imports | I3 dedupe | v1 natural keys and tombstones; time overlap v1.1 | M1.3, M1.19, M1.28, M4 | format, mcp |
| Imports | I4 lookups | no (OD-17); `library_find` searches the person's collections | M1.18 | mcp |
| Imports | I5 exports | v1 (the files are the export); CSV and JSON Lines v1.1 | M0.7, M4 | format |
| Annotations and notes | X1, X2, X4 | v1 (`effects`, tags, day notes) | M0.9, M1.3, M1.12 | format, engine |
| Annotations and notes | X3 highlights | template | M0.12 | format |
| Dashboards, reminders, privacy, platform | B1, B2 | v1 | M0.10, M0.23, M1.2, M1.29, M1.47-M1.49, M2.2, M2.4, M2.14, M2.17, M2.18, M2.48-M2.51, M2.53, M3.1, M3.4 | format, design |
| Dashboards, reminders, privacy, platform | B3 | v1 | M0.22, M1.33, M2.7, M2.12, M2.20 | settings |
| Dashboards, reminders, privacy, platform | B4, B5 | v1 | M1.16, M1.17, M2.4, M2.6, M2.8, M3.7, M3.10, M3.12 | mcp, settings |
| Dashboards, reminders, privacy, platform | B6, B7 | v1 | M0.16, M2.6, M3.8, M3.9, M3.10 | store |
| Dashboards, reminders, privacy, platform | B8 device ID | v1 | M0.7, M1.3, M1.27 | format |
| Dashboards, reminders, privacy, platform | B9 settings catalogue | v1 | M0.14, M0.22, M1.15, M1.50, M1.51, M2.8 | settings |
| Subjects | SB1 | v1 (`partition_by`) | M0.8, M1.2, M1.7 | format, engine |

Every `v1` requirement above appears in at least one ticket's `Reqs` column. A ticket that changes a requirement's status changes this table in the same PR (Plan gate).
