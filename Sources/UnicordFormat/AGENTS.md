# Agent rules — UnicordFormat

`UnicordFormat` reads and writes every file in a person's data folder. It parses bytes into a model with coded diagnostics and spans, validates them against the universal schema, prints canonical files, and edits existing files surgically. It implements `PLAN.md` §3, §4 and §5 and the `spec/format` area.

## Purpose

- Parse and validate every file the data folder holds (`PLAN.md` §3.2): tracker definitions, log files and the entry grammar, collections and items, `registry.md`, templates and packs, dashboards, device files, through the strict YAML subset.
- Diagnostics with codes, spans and fix hints from `spec/format/diagnostics.json`; one invalid line never hides another line or file (invariant I3).
- Canonical printing and surgical edits: parse then print returns canonical files byte for byte, and a managed write changes only its target lines (I2).
- The universal schema: field kinds and field specs, nested rows, roles, actions, judgement keys, schema changes; the expression grammar and its static checks; the unit registry and its algebra.

## Boundaries

- **Owns:** the file model, parsing, validation, diagnostics, printing, edits, the expression grammar, units.
- **Depends on:** the Swift standard library, Foundation's value types, `JSONDecoder` (for the compiled-in spec files) and `NSRegularExpression` (for their patterns), and Keel's pure `KeelYAML` only (`PLAN.md` §2.2).
- **Must not depend on:** any other Unicord module, any other Keel product, UI or system frameworks, `FileManager`, the clock, the time zone, the locale or the network. It takes bytes and values. `make conventions` refuses the imports and calls.
- **Platform code:** none. It builds and tests on Linux.
- **Sign-off gates:** everything it implements is a `spec/format` contract (Format gate). A change that makes a valid file invalid or changes its meaning needs a new format version (non-negotiable 6).

## Public API

Each public type and function is listed here, with the spec section it implements, in the pull request that adds it.

- **Reading a file, stages 1 to 3** (`PLAN.md` §3.11; `conventions.md`, Bytes and Frontmatter; `yaml.md`): `FileReader.read(_:file:)` gives a `FileRead`: `diagnostics`, `frontmatter` (a `KeelYAML` `YAMLNode` with spans into the whole file), `frontmatterSpan` and `body`.
- **Loading a file through stage 4, the schema bind** (`PLAN.md` §3.11; `conventions.md`, The header and The closed schema in two tiers; `layout.md`; `identity.md`; `tracker.md`; `fields.md`; `rows.md`): `FileLoader.load(_:file:registrySets:)` gives a `LoadedFile`: `path`, `read`, `diagnostics` (the read's, then the bind's), `status` (`kept`, `leftOut` or `readOnly`) and `type`.
- **Loading a folder through stage 7, cross-file** (`identity.md`, `collection.md`, `dashboard.md`, `device.md`; `fields.md`, link): `FolderLoader.load(_:)` takes every path relative to the data folder with its bytes and gives a `LoadedFolder`, whose `files` are the files the layout parses, each a `LoadedFile` with stage 7's diagnostics after stage 4's.
- **A loaded file's frontmatter:** `LoadedFile.frontmatter`, a `Value` (`kind`, `span`, `members`, `items`, `string`, `integer`, `number`, `bool`, `at(_:)`) without the units its problems leave out; `Value(_:)` reads a `YAMLNode`.
- **Entry lines** (`entries.md`, The line, IDs and The canonical line): `EntryLine.parse(_:)` splits a line's content into `check`, `when` (`Stamp`, `When`), `words`, `fields`, `tags`, `note` and `id`, or throws an `EntryLineError` with its `code`; `text` prints it in canonical order.
  `EntryLine.tokens(_:)` splits a line's content into its parts as written, at spaces outside quotes and links, a note running to the end, for a writer that changes one part and keeps the rest. `ULID` mints, checks and dates ids.
- **Log bodies** (`log.md`, The body): `LogBody.parse(_:file:body:)` gives its `days` with their entries and its `diagnostics`; `LogBody.appending(_:date:weekday:to:body:)` adds one entry line under a day's heading, creating the heading, and changes no other byte.
  `LogBody.inserting(_:date:weekday:rollover:to:body:)` files an entry as a writer does, after the last entry of its day not later than it, untimed entries first, and a new heading in date order; both take the row `block` a moved entry carries, written in the file's line ends, and `inserting` its line as `written`.
  `LogBody.editing(entryAt:to:in:body:)` rewrites one entry line and keeps whatever is under it, or with no content takes the line and its block out and gives the block back.
  A row block opens with three backticks and `yaml` at indent 0 to 3 and closes at three backticks at the same indent, trailing spaces allowed; taking a block out is refused for one that never closes.
  `parse` skips each row block; one that never closes runs to the next line starting with `## `, a heading (`log.md`, The body), or the end, and leaves out the entry over it as `entry_invalid`; a block with no entry line directly over it is `block_orphan` (`entries.md`, Rows), and one under a heading that is not read is skipped with its day.
  `appending` and `inserting` never read a heading or an entry inside a block or a comment, and file a new line after an entry's whole block and after any block under no entry, never over one; `editing` refuses a removal that would leave the entry above directly over such a block.
- **Binding an entry line** (`tracker.md`, Binding a line to the schema; `entries.md`, What the parts hold; `fields.md`, Kinds): `EntryBind.bind(_:tracker:registry:day:)` gives an `EntryBinding`: the line in canonical form (units as the registry spells them, fields in definition order),
  its `EntryProblem`s (code, the registry's severity and message, the part and a fix) and its `BoundValue` (number, unit, the number counted in the tracker's unit, status).
  Row blocks, link targets, rules and formulas are not checked. Its codes reach callers as strings through `EntryProblem`, so `DiagnosticCode` and the definition cases' set-aside list stay those of the stages that report diagnostics.
- **Limits** (`limits.json`): `FormatLimits.value(_:)` gives a limit's value by name, 0 for one the file lacks. `EntryLine.split(_:at:)` splits a list value at a separator outside quotes and links.
- **Units** (`units.md`): `UnitRegistry.builtIn`, `units.json` compiled in, and `defining(_:)` with a file's or `registry.md`'s `units` in scope first;
  `resolve(_:)` reads an ID, an alias, a prefixed unit or a unit expression; `convert(_:from:to:)` within one dimension. Declared conversions across dimensions are the entry bind's, from a field's `convert`; item units and rates beyond `@rate` are not read.
- **Expressions** (`expressions.md`, Grammar): `Expression.parse(_:units:)` reads a formula into an `Expression` (with `Partition`, `Member`, `Argument` and `Operator`), a quantity's unit resolving through the registry given, or throws an `ExpressionError` with its `code` (`formula_invalid`, `tsel_invalid`) and `offset`; `bracketed` prints it fully bracketed.
  Names in scope, functions, dimensions and the safety caps are not checked here.
- **The YAML profile and key names** (`yaml.md`; `conventions.md`, The closed schema in two tiers): `FormatYAML.reader`, the reader every YAML document of a data folder is read with, the settings file included; `KeyClass.of(_:allowed:reserved:)`, which classifies a key and finds the allowed key within edit distance 2.
- **Colours** (`tracker.md`, Colours): `HueFamily`, the ten hue families, and `HueFamily.of(_:)`, which reads a written colour name as its family, a retired name as the Colours table maps it, and gives nil for any other word.
- **Diagnostics** (`README.md`, Diagnostics): `Diagnostic` (`code`, `severity`, `message`, `file`, `span`, `line`, `column`, `fix`, `pointer`), `Severity`, `Fix` with `Fix.Safety` and `Fix.Edit`, and `DiagnosticCode`, which holds the codes the module reports.

## Internal patterns

- Nothing domain-specific: field kinds, functions and units are generic, and no code names a template or a tracker. The domain-word test covers every source file.
- The strict YAML subset is parsed by `KeelYAML` under Keel's `one-line-with-dates` profile, kept in Keel's `spec/yaml/` (which merges before `spec/format`), with the nesting limit `spec/format/yaml.md` names. This module maps each of Keel's error kinds to the Unicord code that page lists, because spans and refusals are part of the contract. A YAML rule that changes is a Keel change first.
- Reserved names (`spec/format/reserved.json`) are treated as `spec/format/versioning.md` says for each kind, never half-implemented.
- Every message a person reads comes from the diagnostics registry, never a literal. `diagnostics.json` and `limits.json` in this folder are links to `spec/format`'s files, compiled in with SwiftPM's `embedInCode` (`PackageResources`), so each has one home and no file is read at run time. Change the spec file, never the link.
- Keel's profiles are data files with no Swift constant, so `FormatYAML.profile` sets each switch, and a test proves it equals Keel's `one-line-with-dates.json`.
- The schema bind reads the type schemas, `layout.json` and `reserved.json`, compiled in like the registry. `SchemaWalk` reads JSON Schema the format's way: a key a closed mapping does not allow is classified in two tiers at its place, a wrong shape is `field_type` where it stands (at the mapping for a missing key), and a `oneOf` reports inside the one branch the value's type can take.
- Only the rules the schemas cannot state are Swift (`Definition`), and each of their tables is read back from the page that states it in the tests. `ReservedNames.places` maps `reserved.json`'s places, in words, to schema places; a test requires every key and value entry's place there.
- Each problem leaves out the smallest unit holding it (`SchemaBind.smallestUnit`); a key a newer version wrote, a typo and an item past a limit leave out only what their pointer names. A log's own keys are bound with its body.
- Every pass of the bind reads the frontmatter as written, never what an earlier pass left: limits count in written order and a pointer is the path in the file. A finding inside a unit already left out is dropped, and the units are removed once, at the end.
- Stage 7 reads the same way: each `FolderEntry` holds the frontmatter as written and the units stages 4 and 7 left out, so its pointers are the file's. `Identity` runs the identity checks in `identity.md`'s order; `References` resolves a slug by name, former name and alias; `CrossFile` resolves every reference a file holds.
- `CrossFile.check`'s result never depends on the order of the files: it sorts them by path, checks every definition's link targets before any item or panel reads their fields, and restores the order given. Keep every check linear in the folder: `References` looks names up by their bytes, and the parent walk visits each item once.
- A code of the whole file (`CrossFile.wholeFile`) stands at the first line with no pointer, and a fix rewriting a quoted scalar keeps its quotes.
- Every diagnostic is made through `SourceFile.diagnostic`, which locates its span's start as a line and a column from the file's bytes (`README.md`, Diagnostics), so no stage counts lines itself.
- Each stage reports and stops as `conventions.md` orders it: a file that is not text reports `encoding_invalid` alone; a refused or too-large frontmatter still gives the body's span.

## Test expectations

- Tests in `Tests/UnicordFormatTests/` load every `spec/format` fixture manifest at run time through `KeelFixtures`, the shared fixture loader; list each manifest here as it is used.
  Loaded: `bytes.json` and `yaml.json`, every case read and compared with its read outcome, each diagnostic listed or reported carrying a line and a column (`ReadCaseTests`); `bytes.json` also checks each input holds its expected spans (`FixtureLoaderTests`, which proves a missing or empty manifest is refused).
  `paths.json`, `keys.json`, `header.json` and `definitions.json`, each case run, a definition case's codes of later stages set aside only in `SchemaCaseTests.codesOfLaterStages`, which must equal what the module does not report (`SchemaCaseTests`).
  Every schema-sample manifest of a compiled-in schema, each sample valid exactly when the walk finds nothing, an invalid one found only at or inside its pointer (`SchemaWalkTests`).
  `identity.json` and `references.json`, each case's files given by their identity members (`SchemaCaseTests`); a definition case's other trackers and collections become files beside it, and the cases a formula must find are set aside only in `SchemaCaseTests.definitionCasesOfLaterWork`.
  `collections.json`, `dashboards.json`, `devices.json`, `registry.json` and `templates.json`, each case's files read as one folder, and the folders of `library.json` and `samples.json` loaded from their bytes, each file reporting exactly its case's diagnostics of codes the module reports (`SchemaFileCaseTests`).
  Cases set aside are only in `SchemaFileCaseTests.casesOfLaterWork` and `SchemaFileCaseTests.inQuestion` (expectations that contradict the contract, for the owner), each of which must still fail.
  `lines.json`, `entries.json`, `logs.json` and `edits.json`, each case building its input; `collections.json`, `registry.json`, `templates.json`, `dashboards.json` and `devices.json`, each case naming its files; and every manifest's expected codes, each in `diagnostics.json`, and every registered code expected by some case but those `casesElsewhere` names (`FormatManifestTests`).
  `library.json` and `samples.json`, each case naming a stored folder that holds files (`FormatManifestTests`).
  `library.json` and `samples.json`'s `worked` case: every library file is in the worked folder at its path below the case folder, and equals the worked file byte for byte or once exactly one `template: <value>` line, of any value, is taken out of the worked file's frontmatter (`WorkedSampleTests`).
  A path several library cases hold with different bytes is compared only from the case `WorkedSampleTests.sharedPathSources` names, and the worked folder's other files are exactly `WorkedSampleTests.extras`.
  Every `spec/engine` manifest: each scenario's definitions read under the strict profile without a diagnostic, and each goal a query names is a goal name (`EngineScenarioTests`).
  `expressions.json`, each formula parsed to its bracketed form or refused with its code (`ExpressionCaseTests`).
  The nine `universality-*.json` slices: every case graded, each round's counts, the cases without a folder exactly `casesToCome`, and each written case's files read without a diagnostic, its checks numbered and its probes naming the folder's trackers and entries (`UniversalityCorpusTests`).
- `HueFamilyTests` reads `tracker.md`'s Colours section back, its families and its table, and the schema's `hue` enum, and proves `HueFamily` equals them; every colour a built-in template writes is a family, the templates still writing a retired name set aside only in `HueFamilyTests.templatesWritingRetiredNames`, each of which must still write one.
- Keel's YAML corpus runs under Unicord's profile (`YAMLCorpusTests`, read through `SpecFolder.keel()`, values compared by `ExactJSON` so names that differ only in normalization stay apart); a case that fails is a bug here, never an edit to Keel's corpus.
- `RegistryTests` proves the compiled-in registry and limits are the spec's and the YAML mapping is `yaml.md`'s table; `ReadTests` covers each stage's edges and I3 for files.
- Round-trip property tests over generated trackers and entries (I2), with a seeded generator.
- Every built-in template loads with an empty catalogue and writes back byte for byte (I15).

## Gotchas

- Duplicate entry IDs are legal in some files; never assume an ID is unique across files.
- Stored fixture files are bytes: line endings, a missing final newline or a byte-order mark can be the case under test.
- `KeelFixtures`' `JSONValue` holds objects as dictionaries, but limits count in written order: a test reads a `json` input through `OrderedManifest`, which reads the manifest again as YAML and proves each input equal to its case's.
- Swift's `Regex` is not `Sendable`, so compiled patterns are `NSRegularExpression`, rewritten to ECMA-262's meaning where ICU's differs and a schema uses it: `$` (to `\z`), `.` and `\s`.
  Other escapes keep ICU's meaning (its `\d` and `\w` are Unicode's, ECMA-262's ASCII); a schema pattern that starts using one adds its rewrite and a test. An `id` written plain in YAML starts like a number and must be quoted.

## When to update this file

- When the public API, a dependency, a fixture manifest the tests load or a gotcha changes.
