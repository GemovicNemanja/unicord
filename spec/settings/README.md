# Settings

The settings catalogue and the settings file, `unicord.yaml`: every key Unicord reads, its type, default, scopes, combine rule, class and comment, and how the file is laid out, read, combined and written back. It formalizes `PLAN.md` §10. Changes here pass the Settings gate (`AGENTS.md` §7).

| File | What it is | Format version |
|---|---|---|
| `catalogue/<section>.json` | One settings catalogue per section of the file, in Keel's [settings-catalogue schema](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/settings-catalogue.schema.json), with [its rules](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#settings-catalogue-entries) | 1, Keel's |
| [`unicord.yaml`](unicord.yaml) | The template setup copies into a new data folder: every key with its comment block and default | None; see Versioning |
| [`settings.schema.json`](settings.schema.json) | The file's JSON Schema (2020-12), for editors and agents | None; see Versioning |
| `fixtures/settings-file.json` | Schema samples for `settings.schema.json`, valid and invalid, in Keel's schema-sample form | 1, Keel's |
| `fixtures/settings-read.json` | Settings files as Unicord reads them: values by scope, problems, and what a refused line keeps | 1, Keel's |

The template and the schema are written by hand. [`SettingsSpecTests`](../../Tests/UnicordServiceTests/SettingsSpecTests.swift) checks both against the catalogue: every key, its order, default and comment in the template; every key's type, default and scopes in the schema; and that every key names a test that exists or waits in the test's `settingsKeysAheadOfCode` list. A key leaves that list in the pull request that adds the code and the test that honour it.

## The catalogue

- **One file per section.** `catalogue/<section>.json` holds the keys of one top-level section of the file, in the order the template writes them. A key is `<section>.<name>`: two lowercase words, the section first. Keys are unique across files.
- **Scopes** are `global`, `tracker` and `agent`. Every key takes `global`; the others are listed where a key takes them. In the file, `tracker` is the `trackers` section and `agent` the `clients` section (below).
- **`test`** names a Swift Testing function, anywhere under `Tests/` or `apps/`, that fails when code ignores the key.
- **`former`** lists spellings a file may hold from before a rename. A line under one is ignored and reported, with the current name as its fix; it is never read as the key.
- **The `authoring` section** is read only by agents: values an agent writes into a new file. A changed value never changes a file already written.
- **No unit name appears in the catalogue.** A `units.*` key takes `auto` or the ID of a unit of its dimension in `spec/format`'s unit table, which also gives each region's defaults.

## The file

- **Place.** `unicord.yaml` at the root of the data folder. It is the settings UI: the person and agents edit it, and agents also read it through `settings_show`.
- **Limits.** A regular file, UTF-8, in the format's strict YAML subset (`spec/format`), at most 256 KiB.
- **Layout.** Each section is a top-level mapping, and each key a line under it: `time:` then `  day_starts_at: "04:00"`. A value for one tracker goes under `trackers.<tracker>.<section>.<name>`, and for one agent under `clients.<agent>.<section>.<name>`, so an override keeps its global spelling. A tracker is named by its slug and an agent by the name Connect gave it, in the same form.
- **Values.** Booleans are `true` and `false`, integers are written in digits, and an enum value is written bare. Text is written bare when it is one lowercase word (`none`, `auto`) and in double quotes otherwise (`"04:00"`). Lists are flow sequences: `[needs_you]`, `["20:00"]`. Unicord reads each value by its key's type, so quoting alone never makes a value wrong, though an editor checking against the schema, which follows the template's forms, may flag it. A clock time or a span of clock times written without quotes, as a value, a list item or a flow list's item (`day_starts_at: 05:00`, `[09:00, 20:00]`, `quiet_hours: 23:00-06:30`), reads as if quoted, so only its own line is checked, by its key's type; the format's YAML subset would refuse it and with it the whole file.
- **Every global key is written.** Setup writes the template: the header, then every key the release honours with its comment block, section by section and each section's keys in catalogue order, then the commented scope examples. The header says that agents may edit the file and that a protected key takes effect at once only when it makes Unicord stricter.
- **The comment block** above each key is, line by line: the catalogue's `what`; for a key with more scopes, the sentence naming them; `Example: ` and `example`; `Default <value>: ` and `why`; and for a protected key the protected sentence. Each part wraps at 80 columns. Comments decide nothing: a file whose comments were deleted means what it meant.
- **Lines a template writes.** Using a template may write the new tracker's `reminders` lines in the same managed batch as the tracker (`spec/format`, template.md, Settings). Afterwards they are ordinary lines, the person's to change.
- **Meaning lives in data files.** A member a tracker or dashboard file declares beats the setting for the same thing: a tracker's `day.rollover` beats `time.day_starts_at`, a `week_start` beats `time.week_starts_on`, `consistency.half_life_days` beats `judgement.consistency_half_life`, and a field's `display` or a tracker's `view.display_unit` beats `units.*`. A tracker's `review` combines with `agents.review`, and the stricter wins.

## Locale defaults

Three keys change how history is judged or shown alike on every device, so their default comes from the Mac's region and setup pins it: it writes the resolved value, and the comment block's default line reads `Default from your Mac's region when this file was made (<value>): `. The catalogue's `default` is the value when the region gives none. A pinned key whose line is missing takes the region's current value.

| Key | Where the value comes from |
|---|---|
| `time.week_starts_on` | The first weekday of the Mac's calendar |
| `units.system` | The Mac's measurement system |
| `units.energy` | The energy unit `spec/format`'s unit table gives the Mac's region |

## Combining scopes

- **Order.** A value used about tracker *t* on behalf of agent *a* is looked up in `trackers.t`, then `clients.a`, then the global line, then the default. A scope counts only for keys that take it.
- **`most_specific`** (preferences) takes the first scope in that order that sets the key.
- **`smallest`** (caps: `agents.max_entries_per_call`) takes the smallest of the global value, or the default, and the agent's value. An agent's value above the global one has no effect.
- **`strictest`** (protected keys) takes the strictest of two candidates, as the key's `stricter` ranks them: the agent's value, or the global value when the agent has none, or the default; and the tracker's value, when set. An agent's own line replaces the global line, so one agent can be given more than the rest, while a tracker's line can only tighten it.

## Classes and protected keys

- **A preference** takes effect when the file is saved.
- **A protected key** takes effect when saved only in its stricter direction: less access, more review, more privacy, longer retention, more backups. A looser value waits for the person, who allows or declines it in Needs you. Which value is in force is the protected flow's (`PLAN.md` §7.6, with the last-confirmed copy in `spec/store`). No flag, argument or settings value confirms a looser value.
- **On decline** the app writes the value in force back into the line, with a dated comment saying the change was declined, so the file never states a value that is not in force.

## Reading a file

| The file holds | What happens | Code |
|---|---|---|
| A key the catalogue does not name, or a `former` spelling | Ignored and reported, with the nearest key or the current name as its fix | `settings_key_unknown`, `settings_key_former` |
| A key in a scope it does not take | Ignored and reported | `settings_scope_invalid` |
| A value its type refuses, a value the rules below refuse, or a section or scope that is not a mapping | That key, or each key below, keeps its last good value, not the default; a protected key keeps its value in force | `settings_value_invalid` |
| Invalid YAML, anything outside the strict subset, a document that is not a mapping, or more than 256 KiB | The whole last good read stays in force | `settings_file_invalid` |
| No file | Preferences take their defaults; nothing protected changes | None |

- **Rules a type can't state.** `menu_bar.dashboard` names a dashboard that exists, or `none`. A `units.*` value is `auto` or a unit of the key's dimension. `notifications.quiet_hours` starts and ends at different times.
- **The last good read** is the last read the same process made. A process that has made none reads a refused line or file as absent, so preferences take their defaults, and the problem is still reported.
- **A protected key never loosens** because the file is broken or missing; an agent that deletes the file undoes nothing.
- **Problems** are reported in Problems and `problem_list` with `settings_*` codes from `spec/format`'s diagnostic registry. Nothing stops or waits because of the file.
- **Unicord's own writes** are managed writes (`PLAN.md` §2.4) that change only the lines concerned and keep every other byte, comments included.

## Versioning

The settings file carries no format version. Every key is optional, an unknown key is ignored, and a key's meaning never changes: a new meaning takes a new name, and the old name joins its `former` list. A changed default applies to missing lines only, so a line that states the old default keeps it. The catalogue files carry Keel's `formatVersion`.

## Fixtures

| Manifest | Each case's `expected` |
|---|---|
| `fixtures/settings-file.json` | Keel's schema-sample outcome: `valid`, and for an invalid sample the `pointer` where the failure is reported |
| `fixtures/settings-read.json` | `values`, by `global`, `trackers.<tracker>` and `clients.<agent>`, then key; and `problems` in file order, each a `code` with the line's dotted `part` and the `fix` to write. A case's `after` is a file read before it, whose values stand for what the case's read refuses |
