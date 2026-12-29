# Dashboards

A dashboard, `dashboards/<name>.md` with `type: dashboard`, is a titled list of panels and nothing else. Which dashboard the menu shows is the setting `menu_bar.dashboard` (`spec/settings`), and no dashboard exists until someone creates one. The shape is [dashboard.schema.json](dashboard.schema.json), whose `$defs/panel` is a panel's. The body is free Markdown and is never parsed.

## Keys

- **Identity** is [identity.md](identity.md)'s. **`title`**, **`icon`** and **`description`** are shown in the switcher and the window.
- **`period`** is the span of every panel that sets none, in a panel's forms.
- **`order`** is the dashboard's position in the switcher and the sidebar; it also decides which dashboard the menu moves to when the one it shows is deleted.
- **`panels`** are drawn in the order written.
- **`template`** names the template the dashboard was made from, as a tracker's does ([template.md](template.md#keys)).
- **No `scope` or `annotations`.** A panel's `where` and `group_by` filter and split it by any path, partitions and linked items included, and a tracker's effects mark its charts ([judgement.md](judgement.md#effects)). Either key is classified in two tiers like any other unknown key.

A value of the wrong shape is `field_type`. A dashboard key of the wrong shape is left out, and the dashboard is read without it; a panel key of the wrong shape leaves out its panel, and the other panels are drawn.

## Panels

| Key | Meaning |
|---|---|
| `tracker`, `trackers`, `tag`, `formula` | What the panel draws: a tracker; several, one series each; every unarchived tracker with the tag; or a formula over trackers, as a metric's ([expressions.md](expressions.md#where-formulas-live)). A tracker is a reference ([identity.md](identity.md#references)) |
| `field` | A path of the tracker ([rows.md](rows.md#paths-filters-and-grouping)): a field, computed field or metric. Without it, the primary |
| `chart` | `number`, `progress`, `ring`, `bars`, `line`, `heatmap`, `strip` or `table` |
| `period` | The span drawn: `day`, `week`, `month`, `quarter`, `year` or `lifetime`, the one holding today; `{from, to}`, two dates; `{rolling: <n>d}`, the days ending today; or `{every_days, anchor}`, the cycle holding today. `week_start` and `year_start` set its weeks and years as a tracker's do ([tracker.md](tracker.md#day-and-periods)) |
| `bucket` | One bar, point or cell: `day`, `week`, `month`, `quarter` or `year` |
| `window` | How many spans are drawn, the current one last; 1 when absent |
| `stat` | How each bucket's values combine: a reducer ([rows.md](rows.md#aggregation)), `streak`, `consistency`, `records`, `firsts` or `pace` |
| `where`, `group_by` | A predicate over entries and a grouping ([rows.md](rows.md#paths-filters-and-grouping)). A panel of a partitioned tracker is grouped by its partition, unless `group_by: none` |
| `goal` | A goal of the tracker, drawn and judged with the version in force in each bucket |
| `compare` | `none`, `previous_period` or `same_period_last_year` |
| `trend` | A trend line, in the forms of a tracker's `view.trend` |
| `ahead` | Days after today drawn from the projection on `heatmap`, `strip`, `bars` and `line`, marked as projected and never judged; at most `panel_days_ahead` ([limits.json](limits.json)) |
| `size`, `span` | The size class, `s`, `m`, `l` or `xl`, and the columns of the window's grid it takes, 1 to 12 |
| `on` | The surfaces it is drawn on: `menu`, `window` and `widget`; all three when absent. Written quoted, `"on"`, since the strict YAML profile refuses a plain `on` ([yaml.md](yaml.md)) |
| `show` | Marks drawn with it: `streak`, `remaining`, `pace`, `coverage`, `delta`, `n`, `best`, `today` and `plan` |
| `label` | The caption under its title, in place of the one the engine writes |
| `marks` | Reference lines, each a `value`, written as a goal's target is ([judgement.md](judgement.md#goals)), and an optional `label` |

**Query panels.** `source` makes a panel a query, which runs `source`, `where`, `group_by`, `columns`, `having`, `sort` and `limit` in that order and is drawn as `table` unless `chart` says otherwise:

- **`source`** is `entries`, `days` or `partitions` of the panel's tracker; `{rows: <child>}`, the rows of one of its child paths; `due`, the due occurrences of the next 14 days of the panel's trackers, or of every tracker when it names none; or `items(<collection>)`.
- **`columns`** are each `{id, field, stat}`, `{id, expr}` or `{rank: true}`, with an optional `label`; `id` names it for `having` and `sort`, and defaults to its `field`.
- **`having`** is a predicate over column ids, after grouping. **`sort`** is `"<id> asc"` or `"<id> desc"`, or a list of them, stable with missing values last. **`limit`** keeps the first 1 to 1,000.

**Checks.** A panel is checked on its own, and one that fails is left out while the others are drawn:

- **Its keys agree.** A panel names exactly one of `tracker`, `trackers`, `tag` and `formula`, except that an `items()` panel names none, a `due` panel may name none, and a panel with another `source` names `tracker`. The query keys come only with `source`. `field` and `goal` name what the tracker holds, and with `trackers` or `tag` what each holds; a `bucket` is no longer than its `period`; `ahead` comes only on its charts and within its limit. A panel that breaks one of these is `panel_invalid`.
- **References.** A tracker that does not resolve is `link_unresolved`, and a path under a former name is `path_via_former_name` ([evolution.md](evolution.md#changes)).
- **Charts.** A `chart` this version does not draw is `chart_unsupported`, and the panel is drawn as `number`; the panel keys and charts [reserved.json](reserved.json) reserves are `field_reserved_newer`, read as absent. A chart that cannot draw its field's result is `chart_kind_mismatch` ([expressions.md](expressions.md#result-kinds)).

**Resolution.** A panel without `period` takes the dashboard's. Any key the panel does not set takes the tracker's `view`, then the default for its field's kind and role, then what fits the surface. Which panels are sensitive is the sensitivity rule's (`PLAN.md` §7.4), the single home of that rule.
