# Engine cases

An engine case states a small world, one engine call and what the call returns. Its shape is [`case.schema.json`](case.schema.json); this page states what the schema cannot: how the harness builds the world, what each call and result member means, and how results compare. The manifest around the cases follows Keel's fixture-manifest convention (`spec/README.md`, Fixtures).

## The case

| Member | Holds |
|---|---|
| `name`, `covers` | As Keel's convention says. `covers` names the document and the rule the case proves |
| `input` | Keel's `json` form, whose value is the scenario below |
| `query` | The engine call |
| `expected` | The members of the result the case checks |
| `precision` | The significant digits numbers compare at; default 15, the number model's observable precision ([`evaluation.md`](evaluation.md)). A case whose result goes through iterated inexact steps states fewer |
| `variants` | Reruns of the case with changes, each with its own `expected` |

A test reports a failing variant as `<case>/<variant>`.

## The scenario

The scenario stands for a data folder. The harness writes it as the files `spec/format` defines and parses them, so a case never depends on file layout and always runs the real parser.

- **`clock`** is the injected clock: `now`, an instant with its offset, and `zone`, the zone the device is in. The zone decides each tracker's today ([`defaults.md`](defaults.md)).
- **`settings`** maps setting keys to values; every other key has its catalogue default.
- **`trackers`** maps each tracker slug to its definition: the frontmatter YAML without the identity keys. The harness adds `unicord`, `type`, `id` (derived from the slug), `name` (the slug), `created` (the earliest heading in its log, else the clock's logical date) and `revision: 1`. A definition that writes one of these keeps its own value.
- **`collections`** maps each collection slug to its `definition` and its `items`, each item slug mapped to its frontmatter YAML, identity keys added the same way.
- **`logs`** maps a tracker slug to its headings. A heading key is a logical date, or `<from>..<to>`, which stands for every date from `from` to `to` inclusive. A date given twice makes the case wrong, and the test fails naming it. Each heading holds its lines in written order: a string is an entry line without the leading `- ` and without its ID; an object gives the line as `line` and the instant the entry was recorded as `recorded`.
- **`log_files`** maps a tracker slug to the `tz` and `rollover` its log files carry. By default they carry the clock's zone and `time.day_starts_at`.

**Entry IDs.** The harness gives each line an ID whose time is its `recorded` instant when the case gives one; otherwise the instant the line's clock names on its heading's logical day (a session's start); otherwise, for an untimed line, the start of its heading's logical day. Lines under one heading get increasing IDs in written order. An entry is a backfill exactly when its `recorded` instant falls after its heading's logical day ends.

**Entry references.** `<date>#<n>` names the `n`th line (from 1) written under that heading in the log of the query's tracker.

## The query

`call` names one engine call of `PLAN.md` §6.1. `tracker` names the tracker it reads, and on a partitioned tracker `partition` names one value or `all` (the default).

| Call | Further members | What the case expects from it |
|---|---|---|
| `evaluate` | `level` (`entry`, `day`, `period` or `now`); `date`, the day, or a day inside the period's bucket; `period`, the bucket's period, or for `now` the declared period of a `now` metric (none: the lifetime); `entry`, one reference (none: every entry, in evaluation order); `formulas`, names mapped to formulas | `values`: each name mapped to its result. Without `entry`, a result is the list of each entry's result in evaluation order. A query without `tracker` evaluates in an empty `now` scope |
| `series` | `path`, `stat` (default: the path's reducer), `period` (`day`, `week`, `month`, `quarter`, `year` or `lifetime`), `range` (two dates, inclusive) | `buckets`, in time order, each with `start`, `end`, `state` (`closed`, `open` or `future`), `value` and `coverage` (`days`: days with data and days in the span; `partitions`: values with data and values); `days`: each logical day's value |
| `goal` | `goal`, `range` | `periods`, in time order, each with `start`, `end`, `state` (the judgement states of `PLAN.md` §6.5), `value`, `target`, `credit`, `remaining` ([`goals.md`](goals.md)) and, for a goal with a universe, `of`, its size |
| `streak` | | `current`, `longest`; `units`, each unit's first day mapped to its state; `added_later`, the units a backfill satisfied |
| `consistency` | | `score`, from 0 to 1; `half_life_days` |
| `today` | `tracker` restricts the list to one tracker | `today`: the Today rows in their order, each with `tracker`, `partition`, `slot` (its clock), `unit` (the unit's first day, when it is not today), `entry` (the entry that satisfied it), `state` and `goals_met` |
| `panel` | `panel`, one panel as a dashboard's `panels` list writes it, in YAML flow style. It reads every tracker of the scenario; the tracker it names, else its first series' or the first of its `trackers`, gives its days | `problems`, the codes the engine raises for it (`spec/format/dashboard.md`, Checks); `drawn`; `series`, each series of a chart of several in order, each with `tracker`, `axis`, `chart`, `label` and its `buckets` as a `series` call gives them, with the `goal` state of each one the panel's goal judges; `pace`, with `expected`, `days` (the period's days elapsed, today counted, and all its days), `share` (the share of the period passed, from 0 to 1) and `difference`, or `null` |
| `rules` | `points`, the evaluation points in order: `{on: entry, entry}`, `{on: day, date}` or `{on: now, at}`; `edge`, the edge state before the first point, one item per rule instance | `points`, one per evaluation point, each with `fired` (the instances that notify), `warnings` and `refused` (each with `rule` and `say`) |

Each point of a `rules` query is evaluated at its own instant: an entry point at its entry's recorded instant, a day point at the rollover that closes the day, a `now` point at `at`. Without `edge`, the first point starts from a cold rebuild, which records edge state without notifying ([`rules.md`](rules.md)).

State words are the engine's own, in lower camel case: `notJudged`, `atRisk`, `onTime`.

## Comparing

- **Only what is named.** An object in `expected` checks only the members it names, and `{}` checks nothing. A map keyed by dates checks only the dates it names. A list checks its length and each item in order.
- **Values.** A JSON number is a plain number, a string is text, and `true`, `false` and `null` are themselves. `{"q": 750, "unit": "mL"}` is a quantity or a duration, compared after conversion to the expected unit. `{"date": "2026-12-15"}` is a date and `{"datetime": "2026-12-15T22:30:00Z"}` an instant, compared as instants; `{"clock": "15:40"}` is a time of day. A list of values is a list.
- **Numbers** are the decimals they spell: a test reads them from the manifest without binary floating point, and compares both sides rounded half away from zero to the case's `precision` significant digits.

## Variants

A variant has a `name`, unique in its case, an `expected`, and any of `clock`, `settings`, `trackers`, `collections`, `logs`, `log_files`, `query` and `precision`. `clock`, `query` and `precision` replace the case's, and a variant without `precision` compares at the case's. The other members replace the case's entries key by key: a tracker slug given in a variant replaces that tracker's whole definition, a slug in `logs` replaces that tracker's whole log, and a key mapped to `null` removes it. The variant's `expected` stands alone.

## Template cases

Each built-in template that wraps a tracker keeps its computed values in a fixture manifest beside it, `templates/<pack>/fixtures/<name>.json`, whose cases are template cases: the template used on a day, its examples written under day headings, one engine call and what it returns. Their shape is [`template-case.schema.json`](template-case.schema.json); `query`, `expected`, `precision`, comparing and variants are as above.

- **The use.** The harness uses the template, with the templates it `requires`, on the date of the earliest heading in `examples`, so `{{created}}` and `{{today}}` are that date. `params` gives values by name; every other param takes its `default`, or is empty when it says `required: false`; a case that leaves out any other param without one is wrong, and the test fails naming it. The tracker made is named by the template's `name`, which the query names.
- **The world.** `clock` and `settings` are a scenario's. `examples` maps a heading key, a date or `<from>..<to>` as in a scenario's `logs`, to the examples written under it in that order, each named by its position in the template's `examples`, from 1, and written with its row block. Entry IDs and references are a scenario's.
- **Variants** may also give `params` and `examples`. `examples` replaces the case's, and `params`, like `settings`, replaces the case's entries key by key.
