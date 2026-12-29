# Versioning and reserved names

A person's files outlive every release of Unicord. This page says how the format changes without breaking them, and how names that a later version will use are kept free today. The rules of `spec/README.md`, Versioning, apply; this page adds what is the format's own.

## The format version

- **Every data file carries `unicord`**, the version of the format it is written in ([conventions.md](conventions.md#the-header)). The current version is 1.
- **A reader that does not support a file's version** reports `version_unsupported` and shows the file read-only: never written, never interpreted, never guessed at. Nothing else in the file is checked.
- **Earlier versions.** Version 1 is the first, so no earlier version exists. Each later version states here how it treats every earlier one: accepted as is, migrated, or refused with a diagnostic.

## Compatible changes

A new optional key, a new field kind, a new chart type or a new unit keeps the version: every file that was valid stays valid with the same meaning, and an older reader reports the new key as `field_unknown_newer` and keeps working ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)). Two rules keep that true:

- **No new key within edit distance 2 of a key allowed at the same place**, unless the key has been reserved at that place since the format version began. An older reader would take any other such key for a typo of the existing key and refuse it as `field_unknown`; a reserved one it reports as `field_reserved_newer` before measuring any distance ([conventions.md](conventions.md#the-closed-schema-in-two-tiers)), as with `schedules` beside `schedule`.
- **A new meaning takes a new name.** A key, value or token never changes what it means; the old name keeps its meaning or is retired.

Each compatible change is recorded as a numbered revision of the version in a `CHANGELOG.md` beside this page, created by the first such change.

## Incompatible changes

Every other change raises the version (`unicord: 2`) and comes with a decision record. Its pull request brings the migration: one journaled, undoable batch per file, made after a backup (`spec/store`), under the Data-destroying gate; and a fixture proving that version 1 files still read.

## Reserved names

[reserved.json](reserved.json) lists every name a later version will use, so no person, template or agent can give one a meaning first. Each entry says where the name sits and whether it is reserved for `later` or is `never` valid. Its `constructs` list what is reserved before it has a spelling: the contract that specifies one adds its names to `names` before anything reads them.

| Kind | Where a reader meets it | What it does |
|---|---|---|
| `key` | A key at the place the entry names | Reports `field_reserved_newer` and ignores the key |
| `value` | A member's value | Reports `field_reserved_newer` and reads the member as absent |
| `token` | A `name=value` token on an entry line | Reports `field_reserved_newer` and ignores the token |
| `formula` | A function or member name in a formula | Reports `function_reserved`, an error on the formula; no `define` takes the name (`define_reserved_name`) |
| `operation` | An operation's name | Nothing in a file; the operation surfaces never offer it |
| `path` | A path in the folder | Ignores it, as the layout's `reserved` role says ([layout.md](layout.md#roles)) |
| `type` | A file's `type` | The layout reserves every path where such a file would sit, so none is read |
| `slug` | A `name` or `former_names` entry | Reports `name_invalid`; the slug is never a name |

A reserved name never makes a reader fail: a file written by a later version still reads, and only what the later version added is left aside.
