# Format changelog

The compatible revisions of the data file format, as [versioning.md](versioning.md#compatible-changes) records them. A revision keeps the version: every file that was valid stays valid, and no file is rewritten. Revisions are numbered from 1 within their version, the newest first.

## Version 1, revision 1

- **Tracker colours are ten hue families.** A tracker's and a collection's `color`, and a field's `colors`, name one of `sky`, `blue`, `indigo`, `violet`, `pink`, `fuchsia`, `teal`, `cyan`, `green` and `lime`, which templates, the app and agents write ([tracker.md](tracker.md#colours)).
- **The other earlier names are retired and still read.** `red`, `orange`, `yellow`, `purple` and `gray` each read as the family [tracker.md](tracker.md#colours) gives it, with no diagnostic, and the file keeps the name as written. `green`, `teal` and `blue` are families.
