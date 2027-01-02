# Format changelog

The compatible revisions of the data file format, as [versioning.md](versioning.md#compatible-changes) records them. A revision keeps the version: every file that was valid stays valid, and no file is rewritten. Revisions are numbered from 1 within their version, the newest first.

## Version 1, revision 4

- **A pipeline's `weight: entry` and `weight: day` read.** The tracker schema took `entry` and `day` for both a keyword and an expression, so a pipeline that wrote either was `field_type`. They are keywords only, weighing each entry or each day once, and any other text is an expression as before ([rows.md](rows.md#aggregation)). Every file that was valid reads as before.

## Version 1, revision 3

- **A template's choice param can name the text it writes.** `writes` maps a choice param's options to the text a use writes for them, such as `mg/dL` for the option `mg_dl`, while the value given, defaults, presets and conditions keep the option ([template.md](template.md#params)). A param without `writes` writes its option as before. A definition's field that holds `writes` is `field_type`, as any parameter its kind does not take.

## Version 1, revision 2

- **A chart's two scales are two stacked plots.** A series' `axis` still names which of a chart's two scales it takes, `left` or `right`, and series without it take one as before. The chart draws `left` above and `right` below it, sharing the days, each with its own scale and never a second y axis ([dashboard.md](dashboard.md#two-scales)). Every series takes the same scale as before, and `panel_axis_mismatch` is reported for the same panels.

## Version 1, revision 1

- **Tracker colours are ten hue families.** A tracker's and a collection's `color`, and a field's `colors`, name one of `sky`, `blue`, `indigo`, `violet`, `pink`, `fuchsia`, `teal`, `cyan`, `green` and `lime`, which templates, the app and agents write ([tracker.md](tracker.md#colours)).
- **The other earlier names are retired and still read.** `red`, `orange`, `yellow`, `purple` and `gray` each read as the family [tracker.md](tracker.md#colours) gives it, with no diagnostic, and the file keeps the name as written. `green`, `teal` and `blue` are families.
