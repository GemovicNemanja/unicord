# 0007 — Describe every setting once, in a catalogue

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Unicord's settings are one file, `unicord.yaml` at the root of the data folder, and it is the settings interface: there is no settings window, and the person and agents edit it directly. The same facts about each key (its type, default, scopes, class and meaning) are needed by the parser, the file's comments, its JSON Schema, the MCP `settings` guidance section, `settings_show`, and the tests that prove the key does something.

An earlier app's settings showed both sides of this: a catalogue kept those facts in one place, but some keys reached the file before any code honoured them. Unicord executes nothing from the data folder (`PLAN.md` §7.1), so it needs no signed policy for its settings.

The technical brief proposed generating the file, its schema and its guidance from the catalogue from the start. `PLAN.md` §10.2 chose a smaller start: the catalogue is the single source, the file template and schema are written by hand and checked against it by a test, and a generator comes once the catalogue passes about 60 keys.

## Decision

- **The catalogue** is `spec/settings/catalogue/<section>.json`. Each entry gives a key's type, default, scopes, combine rule, class, comment block and the test that honours it, in Keel's settings-catalogue entry schema. `KeelSettings` holds the catalogue model, the combine rules and the comment-keeping line edits.
- **Classes.** A preference applies when the file is saved. A protected key applies on save only when it makes Unicord stricter; a looser value waits for the person (record 0006).
- **Scopes and combine rules.** Global, tracker (`trackers.<slug>.`) and agent (`clients.<name>.`) scopes, combined by `most_specific` for preferences, `smallest` for caps and `strictest` for protected keys.
- **No key without code.** Every key names its honouring test, or sits in the named "spec ahead of the code" list until its code merges; that list is empty when v1 ships.
- **One source, checked copies.** The hand-written file template and `settings.schema.json` are tested against the catalogue, and the `settings` guidance section is generated from it.
- **Meaning stays in data files.** A tracker's unit, kind, goals, schedule, review, sensitivity and default view live in its own file, because two readers of the same files must get the same totals. Settings hold how the app behaves around the data. `authoring.*` keys hold defaults agents write into new files, and changing one never changes a file already written.
- **Write-back keeps the file.** Unicord's own changes are managed writes that edit only the lines concerned, keeping every comment byte for byte. A broken file keeps the last good values in force, and a protected key never loosens because the file is broken or missing (`PLAN.md` §10.4).
- **Gate.** Catalogue changes go through the Settings gate, whose scope `AGENTS.md` §7 states (record 0011).

## Consequences

- **Buys:** an agent can grep one commented file for every key and its reason; a key that does nothing fails a test; docs, schema and guidance cannot drift from the catalogue unnoticed.
- **Costs:** until the generator exists, the template and schema are maintained by hand, and the check test is the only guard; every key carries a test from the day it is added.
- **Forecloses:** a settings window as the only way to change a setting; settings that change what existing data means; a signed settings policy.
- **Plan and spec changes:** none. `spec/settings` holds the catalogue, the settings-file rules, the template and the schema.
