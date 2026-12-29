# The command line

A `unicord` command calls the same `UnicordService` operation as the tool it matches, with the same access, errors and journal (`PLAN.md` §8.8). This page fixes what a script can rely on: what a command prints with `--json`, and its exit status.

## Output

- **`--json`.** A command given `--json` writes exactly one JSON document to standard output, followed by one newline: the [envelope](tools.schema.json) of the operation's result, the same value the matching tool returns as `structuredContent` for the same arguments. A command no tool matches writes the same envelope around its own result.
- **Without `--json`,** standard output is text for a person, and its form is not a contract. An error's `message`, and its `next_step.say` when there is one, go to standard error.
- **Standard error** carries logs, progress and usage text, never data a script parses.
- **`unicord mcp`** speaks JSON-RPC on standard input and output (`PLAN.md` §8.1) and takes no `--json`.

## Exit status

A command's exit status follows from its envelope, or from a command line that does not parse, and never from the error code itself, so a new code needs no new status. A script that needs the reason reads `error.code` from `--json`.

| Status | When |
|---|---|
| 0 | `ok` is true, and nothing in the result was refused |
| 1 | `ok` is false, with a code whose `retryable` is false, other than `internal_error` |
| 2 | `ok` is true, and part of the call was refused or needs attention: an entry's outcome is `invalid`, a fix was not applied, or `unicord check` lists a problem of severity `error` |
| 64 | The command line does not parse: an unknown command or option, or an argument missing, malformed or failing the tool's input schema. Nothing ran, and usage goes to standard error |
| 70 | `internal_error` |
| 75 | `ok` is false, with a code whose `retryable` is true: repeating the same command can succeed |

- **What changed.** At 1, 64 and 75 nothing changed. At 0 and 2 the result says what changed; a dry run changes nothing at either. At 70 nothing is promised, because a defect may come after a write landed; repeating the same command is safe, since every write is idempotent (`PLAN.md` §8.4).
- **`unicord mcp`** exits 0 when its standard input ends, 64 when its own command line does not parse and 70 when a defect stops the server. Each call's outcome, `internal_error` included, travels in its response, never in the exit status.
- 64, 70 and 75 are `EX_USAGE`, `EX_SOFTWARE` and `EX_TEMPFAIL` of the system's `sysexits.h`, so tools that read those meanings read them right.
