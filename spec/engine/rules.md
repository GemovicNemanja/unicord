# Rules

A rule says "when this predicate becomes true, do something". Notifications, soft and hard validation, auto-stop and milestones are all rules, with one evaluation model. The vocabulary is `PLAN.md` §4.8's; this page states how the engine evaluates it. Every case is in `fixtures/rules.json`.

## Evaluation points

| `on` | Evaluated | Scope |
|---|---|---|
| `entry` | For each entry a managed write creates or changes, and each hand line the index adopts; each entry is judged on its own | The entry |
| `day` | At the rollover that closes each logical day, over the closed day; a backfill re-evaluates the days it changes | The closed day |
| `now` | Whenever an input changes, and each minute while the predicate reads `now()`, `since()` or `today()` | Now, as a `now` metric |

`on` defaults to `now` for `notify` and to `entry` for `warn`, `refuse` and `stop`. A predicate that is `null` is not true, so a rule over a missing value never fires.

**Per partition.** On a partitioned tracker a rule runs once per partition value, with the partition's name bound ([`aggregation.md`](aggregation.md)), unless it says `per: all`. `for_each` makes one instance per value. Each instance (rule, partition, `for_each` value) keeps its own edge state. Case: `rules-per-partition`.

## Edge state

- A `day` or `now` instance fires when its predicate goes from false or `null` to true, and re-arms once it is false. `repeat` alone notifies again while it stays true.
- An `entry` rule fires for each entry whose predicate is true; an edit fires it again only when it turns the predicate from false to true.
- Edge state lives in the index, never in files. A cold rebuild records the current state without notifying.
- Only transitions at the current time and entries recorded in the last 24 hours notify, and a backfill notifies only for yesterday and today, so an import, a sync of old lines or a rebuild sends no burst.

Case: `day-rule-edge-triggered`.

## Effects

The engine decides; the store and the app act on the decision.

| `then` | The engine's verdict |
|---|---|
| `notify` | The instance fires |
| `warn` | The write succeeds with a warning: the rule and its `say` with every `{…}` hole evaluated |
| `refuse` | A managed write is refused as `invalid` with the rule's `say`; a hand line is kept, counted and badged |
| `stop` | The running session ends at the instant the predicate became true |

`valid: "<p>"` is a `refuse` rule on `not (<p>)` whose `null` passes, so a missing optional field never refuses a write. `alerts` are `notify` rules, a goal's `warn_at` and a schedule's `lead` are `notify` rules on the goal's value and the next due date. Case: `entry-rules-warn-refuse-and-valid`.
