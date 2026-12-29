# MCP surface

This area specifies what agents and scripts meet: the tools `unicord mcp` offers, the result envelope they share, the error codes they return, the orientation text and the caps on guidance, and the command line's `--json` output and exit status. It formalizes `PLAN.md` §8.3, §8.4, §8.6 and §8.8, and gives the failures of §2.4, which `spec/store` specifies, their codes. Changes here pass the MCP surface gate (`AGENTS.md` §7), except the prose of a guidance section other than the orientation, which merges on green. [Decision record 0024](../decisions/0024-fixed-tool-list.md) records why the surface looks as it does.

Transport, protocol eras and the methods served are `PLAN.md` §8.1's and record 0008's. Which hosts Connect supports is `PLAN.md` §8.7's. What each host version was observed to do is recorded once, in Keel's host record, which Keel's plan places in its `spec/hosts/clients.md`, and is never copied here.

## Versioned formats

| Format | Current version | Where the data records it |
|---|---|---|
| Tool surface, `surface.json` | 1, Keel's | `formatVersion` |
| Error registry, `errors.json` | 1, Keel's | `formatVersion` |
| Guidance registry, `guidance.json` | 1 | `format_version` |

The tool schemas and the envelope carry no version of their own. A host reads them fresh from `tools/list` at every session, and every change to them passes the MCP surface gate.

## Contract

| File | Defines |
|---|---|
| [surface.json](surface.json) | Every tool, in the order `tools/list` returns them, with its operation, title, description, schemas, annotations and least access; and the operations no tool reaches, with the reason. Its shape is Keel's [tool-surface schema](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/surface.schema.json), with [its rules](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#tool-surface) |
| [tools.schema.json](tools.schema.json) | Each tool's input and output schema, and the result envelope every output follows |
| [errors.json](errors.json) | Every error code, its meaning, message, `retryable` and details schema, in Keel's [error-registry schema](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/error-registry.schema.json), with [its rules](https://github.com/GemovicNemanja/keel/blob/main/spec/conventions/README.md#error-registry) |
| [guidance.json](guidance.json) | The guidance sections in serving order, each with its owning area and cap, and the caps on the orientation, on any section and on all guidance |
| [guidance.schema.json](guidance.schema.json) | The shape of `guidance.json` |
| [orientation.md](orientation.md) | The orientation: the server's `instructions`, also returned by every `guidance_get` |
| [cli.md](cli.md) | The command line's `--json` output and exit status |

## The tool surface

- **One list for every agent.** Every agent sees the same tools; access is checked on each call, never by hiding a tool.
- **Names.** A tool's name is its operation's name with each `.` replaced by `_`. A `UnicordService` operation reached by no tool is in `withheld`, with the reason.
- **Annotations.** All four are set on every tool. `readOnlyHint` is true when a call cannot change a file, the index aside; `destructiveHint` when a call may replace or remove something that exists, even though the journal keeps it; `idempotentHint` when repeating the same arguments has no further effect, which retry keys and expected revisions make true of every write. `openWorldHint` is false on every tool: none reaches beyond the data folder and the local folder. Hints are for hosts; access is what Unicord enforces.
- **Least access.** `access` is one of `any` (every agent, whatever its level), `read`, `append` and `read_write` (the levels of `PLAN.md` §7.3), or `define` (the `agents.define` flag). It is the least access with which a call can succeed. A call that needs more on what it names, such as an edit of another writer's entry at `append`, is refused as `PLAN.md` §7.3 and §7.6 say.

## Tool schemas

- Each tool's `input` and `output` in `surface.json` name a definition in `tools.schema.json`: `<tool>_input` and `<tool>_output`. Every input is a JSON object, as MCP requires.
- **The envelope.** Every output is `envelope`, the shape of `PLAN.md` §8.4, with the tool's own `result`. A failure validates against the tool's output schema like a success. `result` members, list rows and cursors follow §8.4's rules.
- **Skeletons.** An input that holds only `type: object`, or an output that is only `envelope`, is a skeleton. The pull request that builds the tool's operation replaces it with the full schema, under the MCP surface gate, and its golden transcripts show the tool's calls validating against it.

## Errors

- **One registry.** Every error a tool returns carries a code of `errors.json`, with that code's `message` and `retryable`. Server prose in an error comes only from the registry's `message` and the occurrence's `next_step.say` (`PLAN.md` §8.4).
- **Store failures.** `folder_busy` and `storage_failed` are the codes `spec/store` gives the failures of the managed write that `PLAN.md` §8.4 does not name ([write.md](../store/write.md#failures)); every other failure there uses a code §8.4 lists.
- **Hidden is unknown.** A tracker or collection hidden from the agent is refused with `reference_unknown`, exactly as one that does not exist; no code, message, detail or timing tells them apart (`PLAN.md` §7.4).
- **Details** hold data about the occurrence and validate against the code's `details` schema; a code without one carries none. Diagnostics travel in the envelope's `diagnostics`, never in details.
- **Faults are not codes.** An unknown tool, arguments that fail the input schema, an unknown method, a request before initialization and an unsupported protocol version are JSON-RPC errors (`PLAN.md` §8.4), never envelopes.

## Guidance

- **The orientation** is the text of `orientation.md` after its title line and the blank line that follows. It is sent as `instructions` and returned by every `guidance_get`, and is never listed among the sections.
- **Sections.** `guidance_get` lists the sections of `guidance.json` in its order, `limits` last, with each one's id, title and size in bytes. A section's prose is `spec/<owner>/guidance/<id>.md` (`spec/README.md`): its first line is `# ` and the title, and the rest is the text. The `settings` section is generated from the settings catalogue when Unicord is built.
- **Measuring.** The orientation's size is the UTF-8 bytes of its text. A section's size is the bytes of the section as `guidance_get` serves it, serialized as JSON. Each section stays within its `cap` and within `section_cap`; the orientation within `orientation_cap`; and the orientation and every section together within `total_cap`. The caps add up to more than the total: each is a maximum, and the total binds.
- **What guidance never does.** It never restates a tool's parameters, an error code's meaning or a full format table, and every example in it is tested (`PLAN.md` §8.6).

## Fixtures

Every manifest is a Keel schema-sample manifest (`spec/README.md`, fixtures), each case's `expected` Keel's sample outcome: `valid`, and for an invalid sample the `pointer` where the failure is reported.

| Manifest | Schema |
|---|---|
| `fixtures/envelope.json` | `tools.schema.json#/$defs/envelope` |
| `fixtures/guidance.json` | `guidance.schema.json` |

No case here uses a stored folder input.
