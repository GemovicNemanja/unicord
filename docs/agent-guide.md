# Agent guide

The playbook for working in Unicord. [`AGENTS.md`](../AGENTS.md) is the rules: what's allowed, what's forbidden and what needs the owner's sign-off. This page is the how-to. Nothing here overrides the rules; where the two disagree, the rules win and this page gets fixed.

## Orientation ladder

| # | Read | The question it answers |
|---|---|---|
| 1 | `README.md` | What is Unicord? |
| 2 | `AGENTS.md` | What am I allowed to do, and what needs sign-off? |
| 3 | `PLAN.md` §0 to §2 | How does the plan work, what does the product do, and how is it shaped? |
| 4 | Your ticket's row in `PLAN.md` §13, and every section it cites | What exactly is in scope, and what must be merged first? |
| 5 | `spec/<area>/` for the behavior you touch | What contract must the code implement? |
| 6 | The records in `spec/decisions/` that govern the area | Why was the obvious alternative rejected? |
| 7 | The module's `AGENTS.md`, then its tests | What local rules, gotchas and test patterns apply, and what does "working" mean here? |

Steps 1 to 3 are a one-time cost; steps 4 to 7 are paid again for each ticket. Don't re-read all of `PLAN.md` for each ticket; open only the sections it cites. Don't read a module's source top to bottom first: the spec and the tests give an accurate model, and tests are the part that can't lie.

## Working a ticket

1. **Confirm it's ready.** `git fetch origin`, then check that every ticket in its "Depends on" column is merged into `origin/main`, and every Keel ticket (`K<n>`) is tagged in Keel and pinned in `Package.resolved`. If one isn't, stop and report.
2. **Get a worktree and a branch** from the fresh base, even when a harness made the worktree: `git worktree add --no-track -b <type>/<short-title> <worktrees>/<short-title> origin/main`, where `<worktrees>` is a folder outside the checkout.
   Check that `git config user.email` there is your GitHub no-reply address. Once per clone, and whenever `.githooks/` changes, run `make setup`, which copies the hooks into the clone's git folder (`scripts/hooks.sh`); worktrees share them.
3. **Scope it.** List the plan sections and specs it implements and the gates it touches (`AGENTS.md` §7). Anything else is a follow-up.
4. **Contracts first.** When a spec doesn't answer a question, don't invent the behavior: propose the spec change as a gated pull request.
5. **Build it test first,** from the spec's fixtures or the invariant being protected.
6. **Verify it** with the loop below, then **update what went stale** (`AGENTS.md` §8).
7. **Commit** in cohesive Conventional Commits; the hooks check each subject. Check that every new commit's author is your no-reply address and read your own diff for anything private, then push the branch.
8. **Write the pull request body** from `.github/PULL_REQUEST_TEMPLATE.md` to a file, and run `scripts/check-private.sh --text <file>` on it and on the title. The orchestrating session opens the pull request (`scripts/keel/repo/gh.sh pr create --base main --body-file <file>`), adds `needs-signoff` when a gate applies, and watches the checks (`scripts/keel/repo/gh.sh pr checks <n> --watch`).
9. **Fix every failure at its cause,** pushing to the same branch until the merge starts, never after.
10. **Merge, or hand off.** `scripts/keel/repo/merge-pr.sh <n>` merges and deletes the branch; a gated pull request is reported and left open until the owner signs it off, then merged with `--signed-off`. Remove the worktree (`git worktree remove <worktrees>/<short-title>`), delete the local branch, `git fetch --prune`, and report (`AGENTS.md` §11).

**Worker brief.** An orchestrating session starts a ticket agent with: the ticket ID and its `PLAN.md` row, the base (`origin/main` at a named commit), the gates the ticket touches, "read `AGENTS.md` and this guide first", the checks to run, and the report it expects back.
**Read-only agents** (research, review, QA) read committed state with `git show origin/main:<path>` and `git grep <pattern> origin/main`, never the main checkout's working tree, which may hold the owner's uncommitted edits.

## Navigation: I want to X

**Read first** is the minimum context that makes the change safe. **Changes together** must be consistent within one pull request.

| Goal | Read first | Changes together |
|---|---|---|
| Write or change a spec | `spec/README.md`, the `PLAN.md` sections it formalizes, the area, related records | The contract and its fixtures; `PLAN.md` if the plan changes; `needs-signoff`; for `spec/format`, the domain-word report in the Sign-off (`spec/README.md`) |
| Run a spike | Its `PLAN.md` §13.6 row, `spec/decisions/README.md` | A prototype outside this repository; a decision record that carries the evidence; `PLAN.md` if a fallback is chosen; `needs-signoff` |
| Add a module | `PLAN.md` §2.2, `AGENTS.md` §3 to §5 | `Package.swift` with the module's `exclude` of its rule files; its `AGENTS.md` and `CLAUDE.md` symlink (template below); its first tests; `AGENTS.md` §3; the boundaries in `scripts/conventions-unicord.pl`; `scripts/budgets.tsv` (Plan gate); a decision record |
| Implement specified behavior | The spec and fixtures, the module's `AGENTS.md` and tests | Source; tests that load the fixtures; the invariants it introduces; the module's `AGENTS.md` if its API or gotchas changed |
| Add a field kind | `PLAN.md` §4, `spec/format` | The format spec and fixtures (Format gate); `UnicordFormat` parse, print and validate; the editor's form in `apps/macos`; MCP guidance; an invented example, never a domain |
| Add an MCP tool or error code | `PLAN.md` §8, `spec/mcp` | First the spec change on its own (MCP surface gate); then the operation in `UnicordService`, the tool, the CLI command, the app's way to do the same, golden transcripts, guidance |
| Add a settings key | `PLAN.md` §10, `spec/settings` | The catalogue entry naming its honouring test (Settings gate); the code that honours it and that test, which take the key out of `settingsKeysAheadOfCode`; the file template and schema |
| Add a widget family or control | `PLAN.md` §9.12, §9.13, the artboards | The widget view, snapshot schema in `spec/store` if it changes, the intent path, images from `make snapshots`; `needs-signoff` if it departs from the design |
| Add a built-in template | `PLAN.md` §5, `spec/format`, `templates/README.md` | `templates/<pack>/<name>.md` with its examples and `templates/<pack>/fixtures/<name>.json`, as `templates/README.md` says; nothing in Swift names it; the template test passes |
| Touch a data-destroying path | `AGENTS.md` §4 and §7, `spec/store` | Code plus negative tests on disposable folders; an independent review; `needs-signoff` |
| Build or change UI | The artboards in `spec/design`, `apps/macos/AGENTS.md` | App code and view-model tests; `make app-test`; `make snapshots`, with the images compared to the canvas; `needs-signoff` if it departs from the design |
| Change CI, hooks or `make` targets | `AGENTS.md` §10, `.github/workflows/`, `Makefile` | The change; `AGENTS.md` §10; this guide's loop and CI minutes; the pull request template |
| Change a rule | `AGENTS.md` §8 | `AGENTS.md`; this guide if a procedure changed; `needs-signoff` for the non-negotiables, §4, §7 or a cap |
| Record a decision | `spec/decisions/README.md` | The record and its index row; any plan or spec change it requires; `needs-signoff` |

## The verification loop: before every push, cheapest first

| Step | Command | What it catches |
|---|---|---|
| 1 | `make check` | Everything Linux CI runs: the conventions below, the private check (`scripts/check-private.sh`, over the files and every commit not yet on `main`), the stored sample corpus against its generator, formatting, warnings and failing tests |
| 2 | `scripts/keel/repo/conventions.sh subject "<title>"` and `scripts/keel/repo/conventions.sh branch "$(git branch --show-current)"` | A pull request title or branch name that breaks `AGENTS.md` §9 |
| 3 | Reading your own diff, title and body | Anything private no check can see: the local private words reach only a local run, and no check reads meaning |
| 4 | `make test-macos`, on a Mac, when the change touches macOS-only code | Failing opt-in macOS integration tests |
| 5 | `make app-test`, and `make snapshots` with a look at every image, when the change touches the app or a surface | A view model that broke; a surface that draws blank, clipped or unreadable in light or dark |
| 6 | The ticket's own evidence | The tests you added, a spike's reproduction, or an owner step on a real Mac |

`make conventions` checks: `CLAUDE.md` symlinks beside every `AGENTS.md`; an `AGENTS.md` in every module and app; a `README.md` in every spec area and a row for it in the areas table of `spec/README.md`; caps on `AGENTS.md`, this guide, module rules, `PLAN.md` and decision records, and line lengths;
emoji; plan identifiers, Keel's ticket IDs included; absolute home paths, and the home folder and real containers in test sources; the domain-word test; single-home facts;
relative Markdown links; the decision index; fixture manifests named in their README; case-only path conflicts, conflict markers, files over 512 KB, invalid JSON, carriage returns and trailing whitespace;
module imports, Keel imports against the Keel column of `PLAN.md` §2.2, and impure calls in the pure modules; `fatalError`, `preconditionFailure` and unsafe code without `// SAFETY:` on the line above;
the file-over-app block in `AGENTS.md` §4 against Keel's copy; `spec/store/state-register.json`, its records and a `// state:` tag on every call `scripts/state-apis.txt` names; a vendored file under `scripts/keel/` that differs from its `SHA256SUMS`. The rules are in `scripts/conventions.rules` and Unicord's own checks in `scripts/conventions-unicord.pl`, run by Keel's vendored runner.
Keel's tooling is bumped only by `scripts/keel/sync.sh --from <Keel clone> <version>`, in a pull request of its own; `scripts/domain-word-report.sh` gives a Format sign-off's domain-word report.

Evidence rules: a zero exit code proves nothing; tests assert outcomes (the files in the folder, the numbers the engine computes, the bytes on disk).
macOS-only behavior is proven by `make test-macos` with the macOS version and hardware in the test plan. The app is proven by tests and offscreen images; an agent never launches it. Anything that needs the app on screen is an owner step in the test plan. The test plan lists the commands you ran and what you observed.

## Definition of done

1. The ticket's "Done when" is demonstrably true, and the pull request shows the evidence.
2. The code follows `AGENTS.md` and the module's `AGENTS.md`, read before starting and again before opening the pull request.
3. Every new code path has tests, including the invariants the change introduces.
4. Behavior matches the merged specs; any contract change went through a gated pull request.
5. A decision record accompanies every architectural decision and spike result, and rule files the change made stale are updated in the same pull request.
6. Branch, commits and title follow `AGENTS.md` §9 in time-stable language.
7. `make check` passes locally and every CI check is green.
8. The pull request body is complete: Summary, Why with the plan ticket, Test plan, Parity, and Size, Changed expectations and Sign-off where they apply.
9. It is merged with a merge commit and its branch and worktree removed, or, when gated, reported and left open.

## Anti-patterns

- **Don't touch real data** "just to check": use a disposable folder (`AGENTS.md` §12).
- **Don't add a domain-specific type, field, case, function or setting**, even "only as an example" in code: write a generic building block and put the domain in a template.
- **Don't invent behavior a spec doesn't define.** A guessed error code, default or limit becomes a contract nobody reviewed.
- **Don't store a derived value as truth or treat missing as zero; don't drop or hide an invalid file** or fall back to a cached copy.
- **Don't add a settings key, MCP tool or field kind ahead of the code that honours it,** and don't scaffold anything from `PLAN.md` §14.
- **Don't write a data file outside the managed write.**
- **Don't say the same thing twice.** A copy in prose, a second fixture or a captured file drifts from the original.
- **Don't weaken a check or merge on red or pending** (missing branch protection is not permission); **don't squash, rebase-merge, rewrite pushed history or edit a merged decision record.**
- **Don't let parallel work collide:** one worktree per agent, no commits to another agent's branch, no ticket before its dependencies merge.
- **Don't reach outside the repository** without asking: caches, other repositories, keychain items, system settings, the global `gh` account.

## Conventions that fail quietly

Mistakes no check catches. A review that finds a new one adds it here (`AGENTS.md` §8).

- Reading the clock, the time zone or the locale inside engine code instead of taking them as inputs: tests still pass in one zone.
- A string a person reads written in a SwiftUI view instead of the String Catalog: it can't be localized or reviewed.
- An MCP response that grows a field nobody asked for: the eval's byte guard catches it only for tasks it covers.
- Calling `skipDescendants()` on a directory enumerator after it returns a file: Foundation skips the next folder instead, so a walk over test sources silently misses one. Skip hidden files with `.skipsHiddenFiles`.
- Splitting days at midnight: the logical day starts at `time.day_starts_at` (04:00 by default), so midnight-based code passes most tests and fails near the boundary.


## macOS-only tests, CI minutes and the sign-off label

- **macOS-only test targets:** `UnicordStoreTests`, `UnicordServiceTests`, `UnicordMCPTests`, `unicordTests` and `unicord-evalTests` exist only where Darwin is available: they run in `make check` on a Mac and in the `macos` job, never in `linux`; the app's tests run through `make app-test`. Opt-in `MacOS…` suites: none. Each one added is listed here with what it needs (`AGENTS.md` §6).
- **CI minutes.** The repository is public, so GitHub's hosted runners cost nothing (record 0030); the measurements below say how long a pull request waits.
  Measured on the package skeleton's pull requests: `linux` 20 to 80 seconds per push; `metadata` about 5 seconds per push and per title or body edit.
  `conventions` reads every commit and downloads the pinned gitleaks: an estimated 1 minute. `macos` runs on every pull request and push to `main`: an estimated 10 runner minutes. Replace an estimate once its job has run; remeasure as the package grows.
- **The `needs-signoff` label** exists on GitHub, colour `B60205`, described "Touches a gated area; waits for the owner's explicit sign-off". `scripts/keel/repo/merge-pr.sh` refuses one carrying it unless given `--signed-off`. If it goes missing, the orchestrating session recreates it with `scripts/keel/repo/gh.sh label create needs-signoff --color B60205 --description "<that description>"`.

## Module rules template

Every module under `Sources/` and every app under `apps/` has an `AGENTS.md` with a `CLAUDE.md` symlink beside it (`ln -s AGENTS.md CLAUDE.md`). Keep it specific and within its cap; cross-cutting rules stay in `AGENTS.md`.

```markdown
# Agent rules — <Module>

One paragraph: what this module does in product terms, and the PLAN.md sections and specs it implements.

## Purpose
## Boundaries
- **Owns:** … **Depends on:** … **Must not depend on:** … **Platform code:** … **Sign-off gates:** …
## Public API
## Internal patterns
## Test expectations
- Where tests live, which spec fixture manifests they load, which invariants they protect, which tests are macOS-only.
## Gotchas
## When to update this file
```

## When the rules and the code disagree

`AGENTS.md` §8 decides who wins. Fix the loser in the same pull request, in the right file: cross-cutting conventions in `AGENTS.md`, module rules in the module's `AGENTS.md`, procedures here. A pattern in the code that no rule names is also drift: propose the rule. Silently ignoring a stale rule is the worst outcome available.

If you find a security or privacy problem (real data in a fixture, a leak of a sensitive tracker, an injection), tell the owner in the session before writing it into a commit, issue or pull request.
