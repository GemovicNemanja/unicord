# Agent rules — UnicordService

`UnicordService` holds every operation Unicord offers: the operation registry, errors, access checks, protected detection and requests, guidance content and the settings operations. The app, the CLI and MCP all call it, which makes it the parity point. It implements `PLAN.md` §7, §8.2 to §8.6 and §10, with the `spec/mcp` and `spec/settings` areas.

## Purpose

- One registry of operations; MCP tool names and CLI commands derive from operation names (`PLAN.md` §8.2).
- Access levels, sensitive and hidden trackers (a reference to a hidden tracker is indistinguishable from an unknown name, I9), and protected changes that wait for the person (I8).
- Errors from `spec/mcp/errors.json`, guidance within its byte caps, and results framed as data.

## Boundaries

- **Owns:** operations, their inputs and outputs, errors, access, protected detection and requests, the guidance sections and their caps, settings operations: combining scopes and protected keys. Reading the file, with the broken-file rules, is `UnicordStore`'s.
- **Depends on:** `UnicordFormat`, `UnicordEngine`, `UnicordStore`; Keel's `KeelSettings` (the catalogue model and combine rules), `KeelText` (diffs) and `KeelMCP` for guidance assembly only.
- **Must not depend on:** `UnicordMCP`, UI or system UI frameworks.
- **Platform code:** none beyond what `UnicordStore` hides.
- **Sign-off gates:** the operation list, schemas, annotations and error codes (MCP surface); settings keys (Settings); protected detection and requests (Data-destroying, and an independent review).

## Public API

Each public type and operation is listed here, with the spec section it implements, in the pull request that adds it.

- **The library facade** (decision record 0028, the first build): `Library`, the protocol the app and the CLI build on (`snapshot`, `log`, `record`, `perform`, `templates`, `useTemplate`, `changes`, `dashboards`).
  `record` gives a `LogOutcome`: the entry written, or the error with its `EntryDiagnostic`s; its default refuses with none.
- **Its values:** `LibrarySnapshot`, `TrackerToday` (with its `color`, `leftOut` for a definition listed only with its problems, its `TrackerSchema`,
  every goal in force in `goals` and its `StreakToday`: current, best, unit and runs; the menu and panels have no words for a streak of intervals, so both leave it out; its goals, streak and panels take the settings file's `judgement.*` and `time.week_starts_on` where its own file writes none),
  `TodayValue`, `GoalToday` (with the period's value so far, target, `remaining`, last day, a day goal's days met this week, its `comparator`, `period` and `measure` as the format writes them, and `level` for a goal on a stock's reading),
  `MetricToday` (each `day` and `now` metric as it stands today, a day metric from the latest of the last 30 days with a value),
  `ActionSummary` (with `timer`: whether it starts a session timer or stops the one running), `RunningTimer` (`TrackerToday.running`: this device's running timer, its start and `timers.max_open_hours`),
  `TemplateSummary`, `ProblemSummary`, `LoggedEntry` (with its `LoggedValue`, warnings of format codes only, and `stayed`, the `LibraryError` that kept a stop from moving), `EntryDiagnostic`; `LibraryError`, whose cases carry their codes from `spec/mcp/errors.json`.
- **Dashboards** (`spec/format/dashboard.md`, `spec/engine/panels.md`): `dashboards()` gives each kept dashboard as a `DashboardToday`, in `order` then by name, with every panel the loader kept as a `PanelToday`.
  A `PanelToday` holds its tracker's title, icon, colour and sensitivity, the resolved chart and span, each `Bucket`, the first day of its weeks (`weekStart`, an ISO weekday), the `Goal`, trend, comparison, `Group`s, streak, the `Summary` its sentence states,
  whether its values count days (`countsDays`) or are marks (`marks`), whether its tracker logs sessions (`session`), the range of a scale it draws (`scale`), a query's `Table` (a row a group with its size and label), a records panel's `Record`s, and its problem codes; a panel whose tracker is left out is not drawn. Its default gives none.
  A chart of several holds each `Series` (its tracker's title and colour, label, chart, scale, unit, buckets, trend, comparison and summary), read by its own tracker over the panel's days, and is sensitive when any of its trackers is; `show: [pace]` gives a `Pace`.
- **A template's panels** (`spec/format/template.md`, `panels`; `PLAN.md` §5.7): `useTemplate(_:params:panels:)` takes a `PanelsTarget` (`none`, `dashboard(name)` or `create(title:)`) and, in the same batch as the tracker, appends the template's `panels`, settled and then bound with the use's values as its definition is, to that dashboard or writes a new one;
  a dashboard whose `panels` is a flow list is left unchanged.
  The two-argument `useTemplate`, which MCP's `template_use` calls, writes none. `TemplateSummary.panels` counts the panels a use brings: the template's own, and the linked panels other templates offer it in the folder now.
- **Links to other templates** (`spec/format/template.md`, Links to other templates): a use with a `PanelsTarget` writes each `{template: <pack>/<name>}` in a panel's `trackers`, and each one a series writes as its `tracker`, as the newest tracker the folder keeps made from that template (latest `created`, then first by name), the new tracker first of `trackers` or the panel's `tracker`.
  It passes over an archived tracker (`true` or a date) and, as the safer reading, one in `local.nosync/`, with `sync: false` or sensitive, since the dashboard syncs.
  It also writes the panels of every other built-in tracker template, bound by its defaults, that link the one used, when a tracker made from it exists; one that refers to a param it asks with neither a value nor a default is left out, and a param it does not ask cuts only what it fills.
  A panel is left out when a link holds `@`, names no tracker template or its own, or finds no tracker, or when the engine's `Panel`, under the target dashboard's `period`, finds a `field`, `goal` or `bucket` that does not agree with a tracker of its `trackers`, a series whose path its own tracker does not hold, or scales the series cannot share (`panel_axis_mismatch`).
- **`TemplateCondition`** (`spec/format/template.md`, Switches): terms joined by `and` and `or`, `and` binding more tightly; `name` is its first term's param, under which the Templates window nests the param it asks, and `names` every param it names.
- **`FolderLibrary`:** the library over a data folder and a local folder, with the built-in templates folder, the device's zone, a clock and a random source injected.
  It writes through `UnicordStore`'s managed write, only a line that binds to its tracker with no error (`EntryBind`), and lists every tracker file, a left-out one with its problems.
  `FolderLibrary.open(data:templates:environment:home:)` opens it for a process, with `localFolder(environment:home:)` (`spec/store/local.md`, The local folder).
- **Session timers** (`spec/format/actions.md`, Derived actions; `spec/format/edits.md`, Sessions): a session tracker's actions are Start, or Stop while a timer of this device's own logs runs, which takes the id `stop` and every declared start gives way to; `start: true` starts with its parts.
  `start: {max}` and `{switch}`, and every start of an `exclusive` tracker other than `exclusive: false`, are not one-tap. Start writes `HH:MM..` in the log's clock, with this Mac's offset when it is not the log zone's, the zone's offset for a clock it shows twice, and a date when the clock alone would name another instant under the heading (`entries.md`, Time).
  Every line with an open span, a start or one logged as `a..`, is refused under the lock while a timer of the tracker runs on this device, read again under the lock as the menu reads it (writable logs, each id counted once), told by the tracker's path. `a.. dur=` is a finished session and runs nowhere.
  Stop, in one batch, changes only the end, an open last `pause=` span (ended at the stop's clock, or at its own start when it began inside the minute the end was rounded down from), `updated=` and `ed=` (when the menu is not the writer: a line without an id or `by=` is the hand's) of the line as written, its start kept as written while it stays under its heading.
  It binds only to check, refused for an error the running line did not have. The end is to the minute, or to the second within the start's minute.
  Under `day.attribute_to: end` a session stopped on a later logical day, of the log it sits in, moves with its whole row block under the stop day's heading in that period's log, the new place first; the heading it left stays.
  A line without an id moves only within its own log, in one replace. A move can be refused before anything is removed: a line without an id across logs, a target log the lookup or its write refuses, storage that fails (`storage_failed`), or a new line that would not read back where it was filed.
  Such a move stops the session on its start day, with the refusal as the result's `stayed` error (`validation_failed` or `storage_failed`, from `spec/mcp/errors.json`) and the format codes among its reasons as warnings, so no timer is stranded; a log naming another tracker is told by `log_tracker_unknown`, the nearest format code.
  The old line is removed only while its line and block are as moved and taking it out leaves no entry over a block under no entry; otherwise it stays and the stop reports `entry_duplicate_id`, with the code of the reason (`block_orphan`, or a log that refused the write); nothing when the line is gone. A fence of another kind under the line is not its row block and stays where it is.
- **`MemoryLibrary`:** an in-memory library for previews and tests that writes nothing to disk.

## Internal patterns

- Every operation reachable from MCP and the CLI is reachable from the app, and the reverse, except protected changes, which only the person allows (`AGENTS.md` §4).
- No operation lands ahead of the code and the test that honour it. A settings key whose code has not merged waits in `settingsKeysAheadOfCode` until that code and its test do (I16).
- Nothing in an operation names a domain; templates are data that operations copy.
- A managed write refuses a line whose bind raises an error, and one holding a part only a newer version would write (`field_unknown_newer`, `field_reserved_newer`): this version is the writer. A warning still writes and comes back with the entry. A line without a time is written without one.
- An entry is filed in this device's log of its period found by the tracker's `id` wherever it is; a log whose header, zone or identity is in question is never written, and a tracker is found by a former name too.
- A write opens only this device's logs (`read(now:logsOf:)`); every other file is still read, so names, ids and left-out files resolve as in a full read.
- A quantity template param given with a unit is converted to the param's unit through `UnitRegistry`, with the units the template's tracker and registry define in scope (`8 glass`).
- A use settles which params are asked first (`BuiltIn.values`): a param whose `ask_if` does not hold is empty, and a preset (`<template>#<preset>`) gives its values in place of the defaults; `templates()` lists each preset after its template, and words what one tap logs as the defaults or the preset's values settle the switches.
- A use settles a template's switches before binding its params (`TemplateSwitches.swift`): it cuts every mapping whose `only_if` does not hold, every member or list item that refers to an empty optional param, and every list or mapping left empty, from the template's bytes, so what it keeps is written as the template writes it.
- A choice param's value stays its option through the switches and conditions; only binding (`BuiltIn.literal`, `BuiltIn.written`) writes the text its `writes` gives the option, and `summary` shows an option by its label, else that text.
- A use makes every file it writes, and every panel, before its first write, so a failure leaves the folder unchanged.
  A panel of the template's own that does not bind refuses the use, and so does a value the written file would misread, as `spec/format/template.md` (Params, On use) lists (`TemplateParams.swift`, `TemplateChecks.swift`, `invalidArguments`).
  The check (`checked(_:writingPanels:params:)`) covers what the use writes: the tracker, registry, collection and items, and the panels only with a `PanelsTarget`, by each key's path, with the kinds the used template's params declare.
  It marks each reference in a `say`, a schedule label or a `format`, so binding doubles its braces. The gallery binds text already read from YAML with `bind(_:values:raw:)`, which neither escapes nor refuses.
- A use writes its tracker's `color` as a hue family (`FreeHue.swift`, `PLAN.md` §9.1): the template's own when no tracker beside it uses it, else the first free one in `HueFamily`'s order, passing over green beside lime and lime beside green while another is free; with none free, the template's own.
  Beside it are the trackers the target dashboard's panels name with the panels the use writes, or with no dashboard every tracker not archived. A retired name is read and written as its family; a colour the person gave through a param is kept.
- A linked panel is checked on use against a probe folder: the data folder's definitions with the files the use adds, and a dashboard holding the panel alone under a name and id no file takes, loaded through `FolderLoader` (`TemplateLinks.swift`). The probe is never written.
- Today's numbers read the folder's `registry.md` units with each tracker's own, and judge with the `judgement.*` settings in force for each tracker; a tracker without `day.rollover` starts its days, and its new logs, at `time.day_starts_at`.
- Each folder read reads `unicord.yaml` again after the library's last read (`settings()`), which stands for what the new read refuses, and lists its problems under the path `unicord.yaml` with the folder's. `SettingsRead.value(_:tracker:agent:)` combines the scopes (`spec/settings/README.md`, Combining scopes) and gives nothing for a protected key, whose value in force is the protected flow's.

## Test expectations

- Tests in `Tests/UnicordServiceTests/` run every operation at every access level against disposable folders.
- `SettingsSpecTests` reads `spec/settings` in place through `KeelFixtures`, whose `JSONValue` it compares: the template and the schema must agree with the catalogue, and every key must name a test that exists or wait in its `settingsKeysAheadOfCode` list. The pull request that honours a key takes it out of the list.
- Every item of the protected list has a case from MCP, a hand edit and the settings file.
- `TemplateCaseTests` runs every case and variant of each built-in template's manifest, `templates/<pack>/fixtures/<name>.json`, read in place through `KeelFixtures` (`spec/engine/fixtures.md`, Template cases).
  Each uses the template in a disposable folder, its examples written into a log under their headings, and the folder read as the app reads it.
  Every tracker template has a manifest, and a case the code does not compute yet waits in `templateCasesAheadOfCode`, each of which must exist and still fail.

## Gotchas

- Text from data never becomes an instruction: notes, imported text and item metadata are returned as data (I18).

## When to update this file

- When the operation list, the public API, a fixture manifest the tests load or a gotcha changes.
