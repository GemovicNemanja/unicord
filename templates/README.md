# Built-in templates

The templates Unicord ships, grouped in packs (`PLAN.md` §5.5). Each is a plain file in the general schema ([template.md](../spec/format/template.md)), and these files are the only home of domain knowledge: nothing in Swift names a template, a field or an option they hold (`PLAN.md` §5.8).

```text
templates/<pack>/
  pack.md               type: pack, with title, summary, icon and order, the pack's position in the gallery
  <name>.md             one template, its file named by its name
  fixtures/<name>.json  for a tracker template, the values its examples give
```

Only `pack.md` and the templates ship inside the app; `fixtures/` stays in the repository.

## Writing a template

- **Keys** in this order: `unicord`, `type`, `name`, `title`, `summary`, `icon`, `version`, `pack`, `of`, `requires`, `params`, the definition, `examples`, `items`, `panels`, `registry`, `settings`. The frontmatter validates against [template.schema.json](../spec/format/template.schema.json), and the definition, once its params are bound, against its type's schema. The body says what counts and how to log, for the person and agents, since it is copied into the new definition.
- **Dated from the use.** Every goal and schedule version starts `from: "{{created}}"`, or from a `date` param whose default is `"{{today}}"` when the person may say when it started. A formula never holds `{{created}}` or `{{today}}`, because a formula has no date literal.
- **Params for what people change.** A target, a limit or a length is a param with a `default`, written as one whole-string reference (`at_most: "{{daily_limit}}"`), so a use that gives no params still works.
- **Examples** are two or more lines in the canonical form of [entries.md](../spec/format/entries.md#the-canonical-line), without IDs, since an ID is never reused; the test harness mints them. Each reads under one day heading, and together they show every field and status the tracker is meant for.
- **Plain words.** The title is what a person looks for in the gallery, and the summary says in everyday words what is logged and what is shown. A template asks only what a person expects to be asked: a goal, a unit, or a name only they know.
- **A param without a default** is asked on every use, for a value no neutral default fits, such as the habit's name. One the person may leave empty, such as a goal weight, says `required: false`, and what it fills sits under `only_if: "{{<name>}}"`, so leaving it empty leaves the goal out.
- **More options are switches.** Every extra a person may want is a `check` param, off by default, whose `label` is the sentence the Templates window shows beside its switch and whose `help` is the hint under it. The fields, goals, actions and panels it turns on carry `only_if: "{{<name>}}"`; a choice between forms, such as what to track, is a `choice` param compared with `==` or `!=` ([template.md](../spec/format/template.md#switches)). The basic entry still logs in one tap with every switch off.
- **Values a switch reveals.** A value a switch or an answer needs, such as a schedule's weekdays or a limit's period, is a param named in `ask_if` with its condition, so it is asked only while that holds and is empty otherwise; what it fills needs no `only_if` of its own beyond the version or item it makes. A choice gives its options words with `labels`; an option whose written text an option word cannot spell, such as a unit `mg/dL`, maps to it in `writes`, which the window also shows when there is no label.
- **Presets.** A common use of a template, such as Meditation over Daily habit, is a preset in its `presets`, with a title, a summary, an icon and the values it starts from, never a copy of the template.
- **Show a streak.** Every template ends its params with `show_streak`, a `check` param bound into `streak.enabled`: on by default only on Daily habit and Quit or cut down, with its forgiveness already written.
- **Icons** are names of Keel's glyphs, `KeelGlyph` in `KeelDesign`, as their raw values (`circleCheck`), on the template, the tracker and the pack.
- **Panels** are the plots the template offers a dashboard, each one the engine computes from the tracker. A panel that also draws another template's tracker names it as `{template: <pack>/<name>}` ([template.md](../spec/format/template.md#links-to-other-templates)), and is offered only when that tracker exists.
- **Reminders** a template offers are its `settings` ([template.md](../spec/format/template.md#settings)), switched on by a `check` param, off by default, with the values they need asked only while it is on.
- **Sensitive** only where `PLAN.md` §5.5 says so, with `sensitivity: sensitive` on the tracker. No template asks whether to keep its tracker private: a use makes any tracker private with the patch `sensitivity: sensitive`.
- **Fixtures.** Each tracker template's manifest holds template cases ([fixtures.md](../spec/engine/fixtures.md#template-cases)): its examples placed on days, then what the engine must return. A value the merged engine contracts do not settle is left out, never guessed. `TemplateCaseTests` runs every case against the template used in a disposable folder; one the code does not compute yet waits in its `templateCasesAheadOfCode` list.
- **Versions.** Any change to a template raises its `version`; trackers made from an earlier one are not affected.
