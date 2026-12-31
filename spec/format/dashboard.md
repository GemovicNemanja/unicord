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
| `tracker`, `trackers`, `tag`, `formula` | What the panel draws: a tracker; several, one series each ([Series](#series)); every unarchived tracker with the tag; or a formula over trackers, as a metric's ([expressions.md](expressions.md#where-formulas-live)). A tracker is a reference ([identity.md](identity.md#references)) |
| `series` | Two to four values drawn on one chart ([Series](#series)) |
| `field` | A path of the tracker ([rows.md](rows.md#paths-filters-and-grouping)): a field, computed field or metric. Without it, the primary |
| `chart` | `number`, `progress`, `ring`, `bars`, `line`, `heatmap`, `strip` or `table` |
| `period` | The span drawn: `day`, `week`, `month`, `quarter`, `year` or `lifetime`, the one holding today; `{from, to}`, two dates; `{rolling: <n>d}`, the days ending today; `{every_days, anchor}`, the cycle holding today; or `{between, min_days, where}`, the segment holding today ([Segments](#segments)). `week_start` and `year_start` set its weeks and years as a tracker's do ([tracker.md](tracker.md#day-and-periods)) |
| `bucket` | One bar, point or cell: `day`, `week`, `month`, `quarter`, `year` or `segment` |
| `align` | `segment`: each segment drawn on its own row, its days by their place in it ([Segments](#segments)) |
| `window` | How many spans are drawn, the current one last; 1 when absent |
| `stat` | How each bucket's values combine: a reducer ([rows.md](rows.md#aggregation)), `streak`, `consistency`, `records`, `firsts`, `pace`, or `length`, a bucket's days ([Segments](#segments)) |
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

- **Its keys agree.** A panel names exactly one of `tracker`, `trackers`, `tag` and `formula`, except that an `items()` panel names none, a `due` panel may name none, a panel with another `source` names `tracker`, and a panel with `series` names `tracker` or, when every series names its own, none. The query keys come only with `source`. `field` and `goal` name what the tracker holds, and with `trackers` or `tag` what each holds; a `bucket` is no longer than its `period`; `ahead` comes only on its charts and within its limit; `series` and segments come with the keys their sections allow. A panel that breaks one of these is `panel_invalid`.
- **References.** A tracker that does not resolve, the panel's or a series', is `link_unresolved`, and a path under a former name, the panel's `field` or a series', is `path_via_former_name` ([evolution.md](evolution.md#changes)).
- **Charts.** A `chart` this version does not draw is `chart_unsupported`, and the panel is drawn as `number`; the panel keys and charts [reserved.json](reserved.json) reserves are `field_reserved_newer`, read as absent. A chart that cannot draw its field's result, or a series', is `chart_kind_mismatch` ([expressions.md](expressions.md#result-kinds)).

**Resolution.** A panel without `period` takes the dashboard's, which is never a segment period. Any key the panel does not set takes the tracker's `view`, then the default for its field's kind and role, then what fits the surface. Which panels are sensitive is the sensitivity rule's (`PLAN.md` §7.4), the single home of that rule.

## Series

`series` draws two to four values on one chart. Each is a path of the panel's tracker, or a mapping of these keys, every one optional:

| Key | Meaning |
|---|---|
| `tracker` | The tracker it reads, a reference; the panel's when absent |
| `field`, `stat` | Its path and how its buckets combine, as the panel's keys; the panel's when absent |
| `where` | A predicate over its entries, which holds together with the panel's |
| `chart` | `line` or `bars`; the panel's when absent |
| `axis` | `left` or `right`, which of the chart's two scales it takes (below) |
| `trend` | Its trend line, in the forms of the panel's `trend`; the panel's when absent |
| `label` | Its name in the legend, in place of the one the engine writes |

- **The chart.** The panel's `chart` is `line` or `bars`, `line` when absent. On each scale, bars are drawn first, side by side in the order written, and lines over them.
- **Two scales.** A chart has two scales, `left` and `right`, and draws them as two plots stacked in the panel, sharing its days: `left` above, `right` below it, each with its own scale and never a second y axis. A chart whose series all take one scale is one plot. A series with `axis` takes that scale. Each other series, in the order written, takes the scale already holding its dimension ([units.md](units.md#the-registry)), else `left` while it holds none, else `right`; values without a unit, such as counts and `scale` fields, count as one dimension. A scale holding two dimensions, or series holding more than two, is `panel_axis_mismatch`, and the panel is left out. A mark is drawn on the scale of its value's dimension, a bare number on `left`.
- **`trackers`** on `line` and `bars` draws one series per tracker, of the panel's `field`, on these scales.
- **With `series`,** the panel names no `trackers`, `tag` or `formula`, and no `group_by` other than `none`: a series of a partitioned tracker draws its partitions together, and its `where` chooses one. The panel's `compare` applies to every series. A `goal` judges the path of one series of the panel's tracker, and its line is drawn on that series' scale.

## Segments

A segment period, `period: {between: <predicate>}`, splits the days of the panel's tracker into segments, each from a start day through the day before the next start. The period is the segment holding today, and `window: n` takes the `n` segments ending with it.

- **Starts.** A day starts a segment when one of its kept entries meets `between`, a predicate over entries as `where` is, and no entry of the day before does: a run of days that meet it starts one segment, on its first day. A start fewer than `min_days` days (default 1) after the start of the segment it falls in starts none, so a day missed inside a run does not split it. `between` reads every kept entry of the tracker, whatever the panel's `where` keeps. Days before the first start are in no segment.
- **Leaving segments out.** The period's `where` is a predicate over each segment, evaluated as a period metric is over its bucket ([expressions.md](expressions.md#names-in-scope)). A segment it does not hold for is drawn as left out, with no value, and counts in no statistic, summary, trend or comparison; `window` counts only the segments it keeps.
- **Buckets.** `bucket` is `day` or `segment`, and `segment` when absent on `bars` and `line`: one bucket per segment. `stat: length` gives a bucket's days, from its first day through its last or, while it is open, through today. `compare: previous_period` compares a segment with the one before it.
- **Aligned on the first day.** `align: segment` on `heatmap` and `strip`, with `bucket: day`, draws each segment on its own row, its days by their place in it from 1, so the first days line up.
- **Keys that agree.** A panel with a segment period names `tracker` and no `compare: same_period_last_year`. `bucket: segment` and `align` come only with a segment period, and `stat: length` only with `bucket: segment`. Anything else is `panel_invalid`.
