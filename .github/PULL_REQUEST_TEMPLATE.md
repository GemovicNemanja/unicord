<!-- Everything here is public for good. No secrets, email addresses, home folder paths, output from
     your own Unicord, or names of other projects, employers or unannounced plans (AGENTS.md §9). -->

## Summary

<!-- The end state, in a few sentences. Describe what exists now, not the journey. -->

## Why

Plan ticket: <!-- the PLAN.md ticket ID, or none -->

<!-- The problem this solves. Name the PLAN.md section, spec or decision record behind it. -->

## Test plan

<!-- The commands you ran and what you observed, including the failing case for a fix. Name every
     surface a UI change touches and say the `make snapshots` images were compared with the canvas.
     "CI is green" is not a test plan. -->

## Parity

<!-- Which of the app, MCP and the CLI this change reaches, and how the other side does the same:
     agents reach every operation through MCP and the CLI, and the person can do by hand everything
     agents can (AGENTS.md §4). Write "none" when the change adds no capability. -->

## Size

<!-- Paste `make size DIFF=origin/main`. Say why if a module passes its budget. -->

## Changed expectations

<!-- Delete when none: existing fixture cases whose expected outcome changed, and why. -->

## Sign-off

<!-- Delete when no gate applies (AGENTS.md §7). Otherwise list each gate this pull request touches,
     the specific decisions the owner must check and every "spec ahead of the code" list
     (AGENTS.md §6); the pull request carries the needs-signoff label. -->

---

### Checklist

Only what no check proves; `make check` and CI prove the rest.

- [ ] Every new code path has tests in this pull request, and no test, fixture expectation, lint, budget or threshold was weakened.
- [ ] Behavior matches the merged specs; a contract change is in `spec/` and marked for sign-off.
- [ ] Nothing domain-specific entered code, settings or spec tables; domain knowledge stays in templates.
- [ ] A decision record accompanies any architectural decision or spike result.
- [ ] Rule files this change made stale are updated: `AGENTS.md`, module `AGENTS.md` files, `docs/agent-guide.md`.
- [ ] Nothing in the diff restates a shape or fact another file already holds.
- [ ] State this change adds, moves or reclassifies outside the data folder (a file, preference, cache, container or system registration) has its entry in `spec/store/state-register.json`, its `// state:` tags and its decision record.
- [ ] No real data, sensitive tracker data or credentials in the diff, fixtures, images or output.
- [ ] I read the whole diff, every commit message and this description as a stranger would, nothing private is in them, and `scripts/check-private.sh --text` passes on the title and description. The commits carry a GitHub no-reply address.
- [ ] `make test-macos`, `make app-test` and `make snapshots` ran on a Mac when the change touches macOS-only code or a surface.

The rules are in [AGENTS.md](https://github.com/GemovicNemanja/unicord/blob/main/AGENTS.md); the playbook is [docs/agent-guide.md](https://github.com/GemovicNemanja/unicord/blob/main/docs/agent-guide.md).
