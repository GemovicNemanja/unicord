# The strict YAML subset

Unicord reads every YAML document in a data folder with Keel's strict YAML reader: a file's frontmatter, a row block under an entry, and the settings file. The subset, its error kinds, its spans and which problem is reported are Keel's contract, [Strict YAML](https://github.com/GemovicNemanja/keel/blob/main/spec/yaml/README.md); this page states only what Unicord chooses.

## The profile

Unicord reads under Keel's [`one-line-with-dates`](https://github.com/GemovicNemanja/keel/blob/main/spec/yaml/profiles/one-line-with-dates.json) profile, whose file names the option of every switch. In Unicord's terms:

- Every construct sits on one line and every value is explicit. Missing is not zero, so there is no null and no empty value: a key that has no value is left out.
- Plain dates and date-times are read as strings. The schema that expects a date checks that it is one ([conventions.md](conventions.md#written-forms)).
- A plain scalar that starts like a number and is no number, such as a clock time or `20m`, is quoted. A clock written `04:00` unquoted is refused instead of read as anything, except in the settings file, which reads it as if quoted ([`spec/settings`](../settings/README.md)).
- A byte-order mark is skipped by the reader. The bytes stage has already reported it once, for the whole file ([conventions.md](conventions.md#bytes)).

A change to the subset is a change to Keel's contract first. Reading under another profile changes which files are valid, so it is a change to the format under [versioning.md](versioning.md)'s rules.

## What Unicord passes the reader

- **The document's bounds.** Unicord passes the whole file with the bounds of the document: the frontmatter as [conventions.md](conventions.md#frontmatter) delimits it, or a row block as [entries.md](entries.md#rows) does. Spans are offsets into the whole file.
- **The nesting limit** is `yaml_depth` ([limits.json](limits.json)) for every document. It bounds the reader's work; how deep each file's structure may go is its schema's to say.

## Codes

Each of Keel's error kinds maps to one Unicord code, reported with Keel's span. A refused frontmatter leaves out its file; a refused row block leaves out its entry.

| Keel's kind | Unicord's code |
|---|---|
| `encoding` | `encoding_invalid`; the bytes stage meets every such problem first, so the reader never reports one |
| `syntax` | `yaml_syntax` |
| `forbidden_feature` | `yaml_forbidden_feature` |
| `duplicate_key` | `yaml_duplicate_key` |
| `depth_exceeded` | `yaml_depth_exceeded` |
| `ambiguous_scalar` | `yaml_ambiguous_scalar` |
| `number_out_of_range` | `yaml_number_out_of_range` |
| `null` | `yaml_null` |
| `multiline` | `yaml_multiline_flow`, for flow collections, scalars across lines and folded scalars alike |
| `tab_indent` | `yaml_tab_indent` |
| `number_form` | `yaml_number_form` |
| `must_quote` | `yaml_scalar_must_quote` |

The registry gives each code's fix hint ([diagnostics.json](diagnostics.json)). Every case of Keel's corpus holds for Unicord under this profile; Unicord's own cases ([`fixtures/yaml.json`](fixtures/yaml.json)) prove the mapping, the spans into a whole file and the nesting limit.
