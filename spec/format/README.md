# Format

The data folder and the files in it: where each file lives, the rules every file shares, the strict YAML subset, identity and references, reserved names and versioning; tracker definitions with the universal schema: field kinds, rows, roles, formulas and the function catalogue, judgement keys, actions, schema changes, units and the standard define pack; logs with the entry grammar: entries, provenance, pending entries, tombstones, row blocks and the change copies reserved for several devices; and collections and items, the registry, templates and packs, dashboards and their panels, and device files. This area formalizes `PLAN.md` §3, §4, §5 and the panel grammar of §9.11. Changes here pass the Format gate (`AGENTS.md` §7).

The folder is the whole of a person's data. Everything in it is plain text that any editor opens, and this contract is enough to read it without Unicord: anything Unicord keeps elsewhere is rebuilt from the folder or safe to lose (`spec/store`). The folder is therefore also the export: copying it copies everything.

## Versioned formats

| Format | Current version | Where the data records it |
|---|---|---|
| Data files: every Markdown file the folder layout parses | 1 | `unicord` in the frontmatter ([conventions.md](conventions.md#the-header)) |
| `layout.json`, `reserved.json`, `limits.json`, `diagnostics.json`, `functions.json`, `units.json` | 1 | `formatVersion`, Keel's |
| The standard define pack | 1 | `version` in its frontmatter ([defines/standard.md](defines/standard.md)); a released body never changes |

Version 1 is the first data file version, so a reader accepts it as is and no earlier version exists. [versioning.md](versioning.md) says what a reader does with any other version and how the format changes.

## Contract

| Document | States |
|---|---|
| [layout.md](layout.md) | The folder layout: which paths are read, as what, and which are ignored or reserved |
| [conventions.md](conventions.md) | What every file shares: bytes, line endings, the final newline, frontmatter, the header, the closed schema in two tiers, the keys every file may carry, written forms of numbers, quantities, durations and instants, revisions and bodies |
| [yaml.md](yaml.md) | The strict YAML subset: the Keel profile Unicord reads with, its nesting limit and the code each refusal maps to |
| [identity.md](identity.md) | Identifiers and names, the checks across files, and how a reference resolves |
| [versioning.md](versioning.md) | The format version, compatible and incompatible changes, and reserved names |
| [CHANGELOG.md](CHANGELOG.md) | The compatible revisions of each format version |
| [tracker.md](tracker.md) | A tracker definition's keys, its schema keys, roles, day and period keys, behaviour, colours, and how a line binds to the schema |
| [fields.md](fields.md) | Field names, the field spec, the field kinds with their written forms, and subfields |
| [rows.md](rows.md) | Children and their rows: the child spec, validation, unit keys, row provenance, aggregation up the levels, paths, filters and grouping |
| [expressions.md](expressions.md) | Where formulas live, the expression grammar, names in scope, calls, result kinds, defines, snapshots, and the static checks and bounds |
| [judgement.md](judgement.md) | Goals, schedules, streaks and consistency, records, effects and rules: what a file may write |
| [actions.md](actions.md) | Actions, the one-tap rule, derived actions and the related logging keys |
| [evolution.md](evolution.md) | Changing a schema over time, the revision and digest, and former names |
| [units.md](units.md) | The unit registry, unit expressions, unit scopes, conversions, currencies and rates, and display |
| [defines/standard.md](defines/standard.md) | The standard define pack: generic defines every file may call |
| [log.md](log.md) | A log's frontmatter, its periods, its body of day headings, entries and day notes, its size, and the checks across a tracker's entries |
| [entries.md](entries.md) | The entry line's grammar and how it splits, what its parts hold, time and its resolution, IDs, row blocks and the canonical line |
| [provenance.md](provenance.md) | The metadata tokens, the writers `by=` names, and the rules for stamps, natural keys and sources |
| [edits.md](edits.md) | Edits, deletes and tombstones, pending entries, hand edits, stopping and moving sessions, and the reserved change copies |
| [collection.md](collection.md) | A collection's keys, and how an item's keys and values are checked against it |
| [registry.md](registry.md) | The registry's units, conversions, option sets and defines, its writers, and the standard pack's file |
| [template.md](template.md) | A template's keys, the definition it wraps, typed params, using a template, and packs |
| [dashboard.md](dashboard.md) | A dashboard's keys and its panels: their keys, query panels, checks and resolution, several series on one chart and its two scales, and segment periods |
| [device.md](device.md) | A device file's keys |

Shapes are defined once, in these schemas and data files; the documents link to them and never restate them.

| File | Defines |
|---|---|
| [layout.json](layout.json) | Every path the folder layout knows, in order, with the role and type of the files it matches; its shape is [layout.schema.json](layout.schema.json) |
| [header.schema.json](header.schema.json) | The frontmatter members every file shares, and the identity members of the files that carry one |
| [reserved.json](reserved.json) | Every name and construct reserved for a later version, and the slugs that are never names; its shape is [reserved.schema.json](reserved.schema.json) |
| [limits.json](limits.json) | The limits these documents set; its shape is [limits.schema.json](limits.schema.json) |
| [tracker.schema.json](tracker.schema.json) | A tracker definition's frontmatter; its `$defs` give the field spec, the child spec, formulas, judgement keys, actions and rules their one shape |
| [log.schema.json](log.schema.json) | A log's frontmatter |
| [collection.schema.json](collection.schema.json), [item.schema.json](item.schema.json) | A collection's frontmatter; the keys every item has |
| [registry.schema.json](registry.schema.json) | The registry's frontmatter; its `$defs/pack` is the standard pack's |
| [template.schema.json](template.schema.json), [pack.schema.json](pack.schema.json) | A template's frontmatter; a built-in pack's |
| [dashboard.schema.json](dashboard.schema.json) | A dashboard's frontmatter; its `$defs/panel` is a panel's |
| [device.schema.json](device.schema.json) | A device file's frontmatter |
| [functions.json](functions.json) | The function catalogue: every function a formula may call, with its family, signature and meaning; its shape is [functions.schema.json](functions.schema.json) |
| [units.json](units.json) | Dimensions, prefixes, units with exact factors, currencies with their minor units, and the display tables by unit system and region; its shape is [units.schema.json](units.schema.json) |
| [diagnostics.json](diagnostics.json) | Every code these documents report, in Keel's [diagnostic registry](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/diagnostic.schema.json) shape, with [its rules](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#diagnostics) |

`limits.json` and `diagnostics.json` are the format's single registries: every limit and every diagnostic code of the format lives in them, and the contract that adds a rule adds its entries there.

## Diagnostics

A diagnostic is Keel's [diagnostic object](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/diagnostic.schema.json). Unicord always sets `code`, `severity`, `message`, `file` (relative to the data folder), `span`, `line` and `column`, and sets `pointer` only where a key path is known. A problem about a file as a whole whose document names no span for it, such as one about its path, spans the file's first line without its terminator.

- **Line and column** are where the span starts, computed from the file's bytes alone, exactly as Keel counts them ([Location](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#diagnostics)): `line` from 1, a line ending at each LF, and `column` in Unicode scalar values from 1 at the line's first byte. Unicord makes no exception: a byte-order mark is the first line's first scalar, so a span at the file's start is line 1, column 1, and one that starts just after the mark is line 1, column 2.
- **Pointer** is set when the problem lies in structure that was read: the key or value it is in, or the mapping that lacks a required key (`""` for the top level), in the frontmatter or a row block. The bytes, split and YAML stages set none: they report before the frontmatter's structure is read, and a YAML refusal names no key.

`error` leaves out the unit the documents name for the code, `warning` keeps it and flags it, and `info` keeps it and shows it only when asked (Keel's meanings). Fixes are `safe` or `offered`, as Keel defines them; `unicord fmt` applies safe fixes.

## Fixtures

Every manifest is a Keel fixture manifest (`spec/README.md`, fixtures). Cases compare outcomes as follows.

- **Coverage.** Every code of `diagnostics.json` is expected by at least one case here except `history_truncated`, which only evaluating a formula over a tracker's history reaches: a format case holds no history, so its cases belong to `spec/engine`.
- **Diagnostics** in an `expected` member are compared as a set: the same number, each expected diagnostic matched by a reported one whose members equal the ones the case lists. Severity and message come from the registry and are not listed.
- **Inputs.** Byte-level cases give `text` or a stored `file`. Cases about the checks across files, about paths or about one value give `json`, holding the values those checks take, so a case states the rule it proves and nothing else.
- **Case members of its own:** `form` in `lexical.json`; `folder` in `library.json` and `samples.json` in place of `input` (`spec/README.md`, fixtures), with `now` in `samples.json`; and in `logs.json` and `edits.json`, `path` (the log's path), `tracker` (its tracker's frontmatter as JSON) and, where a case needs them, `now` (the reader's or writer's clock, an instant in UTC) and `attachments` (the paths under `attachments/` that exist), with `operation` and `zone` (the zone the device is in) in `edits.json`.

| Manifest | Input | Each case's `expected` |
|---|---|---|
| `fixtures/bytes.json` | A file's bytes | The outcome of reading bytes and splitting the frontmatter (below) |
| `fixtures/yaml.json` | A file's bytes | The same outcome, through reading the frontmatter as YAML |
| `fixtures/header.json` | `{path, frontmatter}`: a file's path and its frontmatter as JSON | `{diagnostics}`: what the header checks report, each with `code` and `pointer` |
| `fixtures/keys.json` | `{known, reserved, key}` | `{known: true}`, or `{diagnostic}` with `code` and, for `field_unknown`, `suggestion` |
| `fixtures/paths.json` | `{path}` | `{role}` from `layout.json`, with `type` for a parsed file and `code` for a path that is refused |
| `fixtures/identity.json` | `{files}`: the identity members of each file, with its `path` and `type` | `{diagnostics}`, each with `file`, `code` and, where the problem is in a member, `pointer` |
| `fixtures/references.json` | `{files, reference}`, `reference` being `{text, types}` | `{resolved}`, the path it resolves to, with `diagnostic` when the resolution reports one; or `{diagnostic}` alone |
| `fixtures/definitions.json` | `{tracker, trackers, collections}`: a definition's frontmatter as JSON without its identity keys, and the other trackers and the collections (their `fields`, and `items` when a case needs them) it reads, by name; where a case needs them, `pack`, the standard pack's frontmatter in place of the shipped one, and `previous`, the definition as the index last read it | `{diagnostics}`: what reading the definition reports, each with `code` and `pointer`; with `goals`, the names of the goals read, where a case checks them |
| `fixtures/values.json` | `{field, text, positional}` for a value on an entry line, or `{field, yaml}` for one in YAML; with `key` for a map key written `name.key=`, `units` for the file's units and `date` for the entry's logical date | `{value}`, `{diagnostic}` with `code` and, for a fixable code, `fix`, or both when the value is kept with a diagnostic |
| `fixtures/rows.json` | `{tracker, block, collections, date}`: a definition with children, one entry's row block as JSON, and the entry's logical date | `{diagnostics}`, each with `code` and `pointer` into the block |
| `fixtures/expressions.json` | A formula's `text` | `{parsed}`, the formula fully bracketed (below), or `{diagnostic}` with `code` |
| `fixtures/unit-expressions.json` | `{unit}` for a unit expression; or `{value, to}` for a quantity converted, with the file's `units` and `convert` | `{dimension, factor}`: base dimensions with their powers, and the exact factor to the base as a decimal or a fraction; or `{value}`; or `{diagnostic}` with `code`, and `fix` for an alias |
| `fixtures/library.json` | `folder`: a data folder of the worked library, holding tracker definitions and their logs with the collections, items and `registry.md` they read | `{diagnostics}` of every file in the folder, each with `file`, `code` and `pointer` or `line` |
| `fixtures/samples.json` | `folder`: a shared sample folder, a whole data folder (`PLAN.md` §3.12), read at `now` | The same as `library.json`'s |
| `fixtures/collections.json`, `fixtures/registry.json`, `fixtures/templates.json`, `fixtures/dashboards.json`, `fixtures/devices.json` | `{files}`: each file's `path` and its `frontmatter` as JSON, with the other files the checks read; in `templates.json` also `builtins`, the built-in templates and packs, each with its `path` under `Templates/` | `{diagnostics}`: what reading the files reports, each with `file`, a built-in's being its `Templates/` path, `code` and `pointer`; in `dashboards.json`, where a case needs it, `panels`, the indexes of the panels left in |
| `fixtures/lines.json` | `text`: one entry line without its terminator | `{diagnostics, parts}`, `parts` absent when an error leaves out the entry (below) |
| `fixtures/entries.json` | `{tracker, line, date, tz, rollover}`: a definition without its identity keys, one line, its heading's date and its log's zone and rollover; with `collections`, as `rows.json` gives them, and `now` where a case needs them | `{diagnostics, entry}`, `entry` absent when the entry is left out or set aside (below); a diagnostic whose fix a case checks lists `fix` as `{safety, line}`, the line the fix writes in place of the input's |
| `fixtures/logs.json` | A log's bytes, with the case members above | `{diagnostics, entries}`: each diagnostic with `code` and `line` in the body or `pointer` in the frontmatter, and each entry that counts as `{line, date}`, with `pending: true` for a pending one; `notes` maps a date to its day note where a case checks one |
| `fixtures/edits.json` | A log's bytes before the write, absent when the log does not exist yet, with the case members above | `{files}`: each log the write changes or creates, mapped to its bytes after it |
| `fixtures/lexical.json` | `text`, with the case member `form`: `number`, `quantity`, `duration`, `date` or `instant` | `{value}`, or `{diagnostic}` with `code` and, when the code has a fix, `fix` as the text that replaces the input; or `{refused: true}` when the value is not of the form and the code is the binding context's |
| `fixtures/universality-c1.json`, `universality-c2.json`, `universality-e1.json`, `universality-e2.json`, `universality-n1.json`, `universality-n2.json`, `universality-s1.json`, `universality-s2.json`, `universality-g.json` | One stress-test case each, and for a case written out its data `folder`, with the case members below | `{core, second_layer, v1x}`: the case's grade at each phase (below) |

**Line parts** in `lines.json` are `check` (`" "`, or `"x"` for a ticked box), `when`, `words`, `fields` (each `[name, value]` as written, quotes kept), `tags` (without `#`), `links` (as written), `note` and `id`, each present only when the line holds it. A tombstone's are `tombstone`, holding `struck`, `deleted`, `deleted_by`, `reason` and `key` as written, and `id`.

**Bound entries** in `entries.json` list only the members a case checks: `at`, or `start` and `end`, as instants in UTC with milliseconds, and `running: true`; `dur` in seconds; `value` and each of `fields` in the forms of `values.json`, `partial` beside a value adding `status` to it; `tags`, each mapped to its intensity or `true`; `by`, `ed` and `updated`; `meta`, the other metadata tokens, `estimated` as a list; `recorded`, the id's time, and `backfill`; `pending`; and `mark` for a day mark. A member given as `null` checks that the entry has none.

**Operations** in `edits.json` hold `op`: `create`, `edit`, `delete`, `restore`, `purge`, `confirm`, `reject`, `stop`, `start`, `adopt` or `fix`, made at `now`. `by` names the writer, `id` the entry, `line` the entry as the caller writes it without stamps or id, `date` a new entry's logical date, `reason` a delete's and `code` the diagnostic whose fix a `fix` applies. `mint` lists the ids the write mints, in order, since an id ends in random characters; adoption takes `seen` as the instant it first saw a change, and `removed` lists the lines a hand edit removed, each with its `line` and `date`.

**Universality cases** have the shape of [universality-case.schema.json](universality-case.schema.json), one manifest per slice of the stress test so that each stays within the repository's file size cap. `covers` names the stress-test case it is written from. `expected` is its grade on stated semantics with the core, with the second layer and with every reserved name, from the round `round` names; `earlier` lists earlier rounds' grades, oldest first. A case with a `folder` gives `clock`, the engine clock its probes run at unless a probe gives its own, and `checks`, its acceptance checks by number. Each probe is one engine call on the folder, `query` and `expected` as in an engine case ([`spec/engine/fixtures.md`](../engine/fixtures.md)), with entry references counted in the logs of the query's tracker. A check with `passes_from` passes only from that phase, and has probes only where an engine call reaches it. Every file of a folder reads without a diagnostic.

**Parsed formulas** are written as nested lists: `(<head> <arguments>…)`, where the head is an operator, a function's name or one of `neg` (unary minus), `q` (a quantity literal, `(q 2 m)`), `.` (a path step), `[]` (a filter), `@` (a partition choice, `(@ fuel (for car))`), `list`, `map` and `:` (a key or keyword argument with its value). Names, numbers, `@slug` and quoted strings stand as written.

**The read outcome** of `bytes.json` and `yaml.json` is `{diagnostics, frontmatter, body}`. `diagnostics` lists every diagnostic of the bytes, split and YAML stages, each with `code`, `span`, `line`, `column` and, for a fixable one, `fix`. `frontmatter` is the frontmatter's value as JSON when it is read, and is absent when an error stops the read. `body` is the span of the body when the split succeeds.

The schema-sample manifests hold valid and invalid samples of one schema each, in Keel's [schema-sample](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#schema-samples) form:

| Manifest | Schema |
|---|---|
| `fixtures/header-samples.json` | `header.schema.json` |
| `fixtures/identity-samples.json` | `header.schema.json#/$defs/identity` |
| `fixtures/layout-samples.json` | `layout.schema.json` |
| `fixtures/reserved-samples.json` | `reserved.schema.json` |
| `fixtures/limits-samples.json` | `limits.schema.json` |
| `fixtures/tracker-samples.json` | `tracker.schema.json` |
| `fixtures/log-samples.json` | `log.schema.json` |
| `fixtures/collection-samples.json` | `collection.schema.json` |
| `fixtures/item-samples.json` | `item.schema.json` |
| `fixtures/registry-samples.json` | `registry.schema.json` |
| `fixtures/pack-define-samples.json` | `registry.schema.json#/$defs/pack` |
| `fixtures/template-samples.json` | `template.schema.json` |
| `fixtures/pack-samples.json` | `pack.schema.json` |
| `fixtures/dashboard-samples.json` | `dashboard.schema.json` |
| `fixtures/device-samples.json` | `device.schema.json` |
| `fixtures/functions-samples.json` | `functions.schema.json` |
| `fixtures/units-samples.json` | `units.schema.json` |
| `fixtures/universality-case-samples.json` | `universality-case.schema.json` |

Stored inputs are under `fixtures/files/`. The sample folders of `samples.json` are under `fixtures/files/samples/`; `scripts/sample-data.sh` writes the heavy corpus there, and `make check` fails when the stored folder differs from what it writes, so the corpus changes only through the script and `make sample`.

## Tests

`UnicordFormat`'s tests run every case of every manifest here, and Keel's YAML corpus under the profile [yaml.md](yaml.md) names. The checks the `json` cases test are pure functions of their inputs: the path classifier reads `layout.json`, the key classifier takes a type's known keys and `reserved.json`'s, and the identity checks and the resolver take the identity members the index holds. The definition checks take the definition and the other files' schemas the index holds. Reading a log takes the bytes, its tracker's definition and the clock; the edits of `edits.json` are pure functions of a log's bytes, the operation, the clock and the ids to mint, which the store's managed write calls ([edits.md](edits.md)). The standard define pack's bodies are evaluated by `UnicordEngine`'s tests, through `spec/engine`'s `fixtures/defines.json`. The module's `AGENTS.md` lists the manifests its tests load.
