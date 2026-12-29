# Specs

`spec/` holds Unicord's contracts: the file format, the engine's rules, the store, the MCP surface, the settings and the design, stated precisely enough to implement and test against, with the fixtures that show conformance. Code implements these contracts. When a contract is missing, ambiguous or wrong, the contract changes before the code (`AGENTS.md` §4).

## Areas

Each area is one directory under `spec/`, created by the pull request that writes its first contract, with a `README.md` that `make conventions` requires.

| Area | What it specifies | `PLAN.md` | Gate (`AGENTS.md` §7) |
|---|---|---|---|
| `format` | The data folder's layout and every file in it: shared conventions, the strict YAML subset, tracker definitions and the universal schema, the entry grammar, provenance, collections, templates, dashboards, units, limits, reserved names, diagnostics and versioning | §3, §4, §5 | Format |
| `engine` | Time and the logical day, periods, aggregation and coverage, goals, schedules, streaks, the consistency score, formulas, records and narration | §6 | None: fixtures merge on green, and a changed expected outcome is listed under the pull request's Changed expectations |
| `store` | Local paths, the managed write and its retry rule, the journal, widget snapshots, backups and trash, the last-confirmed copy, cloud-folder coordination | §2.3, §2.4, §11 | Data-destroying |
| `mcp` | The tool list, tool schemas and annotations, errors, the orientation text, guidance caps, and the command line's `--json` output and exit codes | §8 | MCP surface; guidance prose other than the orientation text merges on green |
| `settings` | The settings catalogue, the settings file's rules, its template and schema | §10 | Settings |
| `design` | The approved artboards and the artboard map; the design values are Keel's default design configuration, never copied here | §9 | Design |
| `decisions` | Decision records, spike results included ([`decisions/README.md`](decisions/README.md)) | §15 | Decisions |

## What an area holds

Contracts are kept compact. A shape is defined once, a rule is stated once, and fixtures prove each rule with the fewest cases that show it.

```text
spec/<area>/
  README.md        the area's entry point
  *.md             further contract documents, when one file would be too long
  *.schema.json    JSON Schemas, the single source for every data shape the area defines
  guidance/
    <id>.md        the prose of an MCP guidance section the area owns
  fixtures/
    <group>.json   one manifest per group of cases
    files/         stored inputs: byte-level cases, base files, whole worked examples and folders
```

- **`README.md`** names the `PLAN.md` sections the area formalizes and the versioned formats it defines, with each one's current version. It links the documents and schemas that state the contract, and lists every fixture manifest (`make conventions` refuses one it does not name).
- **Schemas come first.** When a contract defines structured data, a JSON Schema (draft 2020-12) beside the documents is the single source for its shape. Documents link to the schema and never restate it.
- **Documents state what a schema can't:** byte-level rules, meaning and behavior, rules that relate several members, canonical forms, ordering, and how each failure is reported.
- **Examples are fixtures.** A document may show a short example to explain a rule. Conformance examples are fixture cases, so tests check them.
- **Nothing domain-specific.** Spec tables and schemas name only generic building blocks; the domain-word test covers them (`AGENTS.md`, non-negotiable 3). A worked example may use invented trackers; domain knowledge belongs in templates.
- Contracts use time-stable language, like every file except `PLAN.md` (`AGENTS.md` §5).

## Versioning

Contracts are versioned through the data they govern, because a person's files outlive every release.

- **Each versioned format carries its version** as an integer starting at 1, and the contract says where the data records it.
- **A compatible change keeps the version.** A change is compatible when everything that conformed before still conforms with the same meaning, and every reader of the previous revision still handles everything the new one allows. Clarifying wording and adding fixtures are compatible.
- **Every other change increments the version**: renaming, removing or retyping a field; changing a default, bound, code or meaning; adding anything an existing reader would reject or misread. The contract states how Unicord treats each earlier version: accepted, migrated, or refused with a diagnostic. A valid file a person already has never becomes invalid or changes meaning without a new version and a fixture that proves the old file still reads (`AGENTS.md`, non-negotiable 6).
- **Reserved names** are fixed in the format before anything uses them, and a reader reports a file that uses one as the format says.
- **An incompatible change to a merged contract is a seam change**, so a decision record comes with it.
- **Contract documents cover every version Unicord still accepts.** Git history keeps the rest.

## Fixtures

Fixtures are a contract's conformance evidence: concrete inputs with their expected outcomes, loaded by the tests of every module that implements the contract.

Every manifest is a Keel fixture manifest. Its shape is Keel's [`fixtures.schema.json`](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/fixtures.schema.json), and its rules are Keel's [fixture-manifest convention](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#fixture-manifests), with [schema samples](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#schema-samples) for the valid and invalid samples of a schema. This page states only what Unicord adds to them.

- **Folder inputs.** A case about layout, references across files or several devices gives a stored data folder in its own member `folder`, in place of `input`: a path under the manifest's `files/` folder, written as Keel's stored paths are. The input is every file under that folder, each read as bytes with its path relative to the folder. An area whose cases use `folder` says so in its README, as Keel's convention asks of a case member an area adds.
- **Exact bytes.** The root `.gitattributes` marks every file under a `spec/<area>/fixtures/` folder `-text`, so git stores and checks out the bytes Keel's convention reads as they are.
- **Coverage, not enumeration.** A rule with its own code gets at least one case. A generic rule applied the same way to many members gets two or three representative cases. A limit gets a case at the limit and one just past it. Exhaustive and randomized variation belongs in property tests.
- **Time is explicit.** A case that depends on time names its instant and its time zone.
- **Checked text.** The emoji check covers fixtures; a case that needs such characters writes them as JSON escapes. The plan-identifier and domain-word checks skip `fixtures/`, because a case may need such text as data. Before each Format sign-off, `scripts/domain-word-report.sh` runs the domain-word test over every line under `spec/`, prose and fixtures included, and the pull request's Sign-off carries its output and a reason for each word it names.
- **Not checked here.** `make conventions` checks that a manifest is valid JSON and named in its area's README, and does not validate it against Keel's schema.

## How tests load fixtures

The shared fixture loader is Keel's `KeelFixtures` (`PLAN.md` §2.9), a dependency of every test target in `Package.swift`.

- **Read in place.** A test finds `spec/` from its own `#filePath` and gives the loader the area's folder. Fixtures are never copied (`AGENTS.md` §6).
- **Run every case.** A conformance test runs every case in the manifests it loads, so a new case is a new test without a change to test code, and it names every failing case.
- **Check examples against schemas.** Where an area has schemas, its tests validate every `json` input and expected output against them.
- **Only tests read files.** The pure modules take bytes and values, never paths (`AGENTS.md` §4). The test builds the input and passes it in.
- **Record the dependency.** A module's `AGENTS.md` lists the manifests its tests load, so a contract change shows which modules must follow.
