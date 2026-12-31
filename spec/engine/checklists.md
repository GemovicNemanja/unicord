# Checklists

A checklist is a `choice` with `multiple` (`PLAN.md` §4.2): each entry holds some of its options, a day holds what its entries hold together, and `share_of_options` says how much of the list that is. Every case is in `fixtures/checklists.json`.

## A day's options

- **The union.** A `multiple` choice read as a path is, on one entry, the options that entry holds; at the day level, the union of the options its entries hold; in a bucket, the union over the bucket's entries. Each option appears once: the declared options in the order the definition lists them, then words outside them, an `open` choice's, in the order first written. A former word reads as the option that replaced it (`former_options`). An entry that holds only a status or `?` adds nothing, and `partial` may stand before the options. A union of nothing is `null`. At the `now` level outside a reducer it is uncertain, as every path is ([`evaluation.md`](evaluation.md), What is computed). Case: `a-day-logged-in-two-entries`.
- **`share_of_options(x)`** is the share of the choice's declared options that the union of `x` over the entries the scope sees holds ([`evaluation.md`](evaluation.md), Scopes). The declared options are those the definition lists, less those retired on or before the scope's first day (`retired_options`); a word outside them counts for nothing. With no option in the scope it is `null`, or 0 where `day.empty: zero` fills a closed day, as `sum` is ([`aggregation.md`](aggregation.md), Days). The options of an option set (`options: $<set>`) are the file's own `option_sets` entry; on one entry, and for a set only `registry.md` holds, it is uncertain. Case: `a-day-logged-in-two-entries`.

## A day partly done

- **A goal on a day metric.** A goal whose `field` names a day metric judges a day period by the metric's value on that day. So `at_least: 1` on a day metric of `share_of_options(value)` gives each day the share of the list it holds as its credit ([`goals.md`](goals.md), Credit). A period longer than a day, a `measure` other than `value`, a `where`, a `for`, a partitioned tracker or a value that is not a number leaves the goal uncertain.
- **Partial credit.** With `partial_credit: true`, a closed period whose credit is above 0 and below 1 is `partial` and earns its credit; without it, the period is `missed`. A period without a value earns none and is missed either way, and an open period stays `open`.
- **What a partial period counts as.** It is judged but not met: a streak whose threshold is the goal counts its unit as missed ([`schedules.md`](schedules.md), Satisfied), and the days met in a week and a panel's summary count it among the periods judged, never among those met.

Case: `a-day-partly-done`.
