# 0006 — Apply agent writes at once and route protected changes through requests

**Status:** Accepted
**Date:** 2026-12-17
**Supersedes:** —
**Superseded by:** —

## Context

Agents act for the person, and most of what they do is additive: creating trackers, logging entries. Some changes shape history or trust instead: deleting a tracker, rewriting past entries, changing what a started goal judges, widening an agent's access, loosening privacy. A confused or manipulated agent must not be able to make those, and a careful one must not be slowed down by the rest.

The alternatives were:

- **Confirm every agent write.** Safe, but logging through an agent becomes a chore and people stop using it.
- **Trust agents fully.** One injected instruction in a note could rewrite months of history.
- **A confirmation flag or argument.** Agents learn to set it; it protects nothing.
- **Requests the person decides in the app**, with everything additive applied at once.

The owner's trust decision of 2026-12-16 chose requests the person allows or declines with a click in "Needs you", a local last-confirmed copy that catches hand edits, and a 7-day expiry for agent requests, with no synced ledger and no Touch ID. An earlier draft of this record pointed at the technical brief's list of protected changes; `PLAN.md` §7.6 is now that list's single home.

## Decision

- **Additive writes apply at once.** New entries, trackers, dashboards, collections and templates are written immediately through the managed write, with `by=` provenance, journaled and undoable by batch (`PLAN.md` §7.2, §7.7). Entries land pending (`- [ ]`) where a tracker's `review` or the agent's `agents.review` says so.
- **Protected changes are the person's.** A change on the protected list of `PLAN.md` §7.6 (deleting history, widening access, loosening privacy, lowering retention or backups, changing past judgement, meaning keys, rewriting past lines, effects, partitions, undated unit changes, and entries beyond the caller's access) takes effect only when the person allows it in the app. A change toward stricter is never protected.
- **The flow.** The tool call returns `confirmation_required`, whose `details.request` holds a complete `request_create` argument. The agent calls `request_create` with a `why` in the person's words and tells the person. The person allows or declines in "Needs you", where Decline has focus. On Allow, the app applies the change in the person's name, records the requesting agent in the journal and offers Undo.
- **Nine request actions**: `access_change`, `tracker_delete`, `dashboard_delete`, `entry_purge`, `goal_history_change`, `setting_loosen`, `privacy_loosen`, `edit_past_entries`, `meaning_change`. A request decides nothing by itself and expires after 7 days; an expired request changes nothing.
- **Nothing else confirms.** No tool, flag, argument, environment variable or settings value confirms a protected change or a pending entry.
- **Hand edits.** A hand edit that loosens protection, in `unicord.yaml` or in a tracker or collection file, is caught by comparing it with the last-confirmed copy, `confirmed.json` on this Mac. The app keeps the value in force and asks the person to confirm or revert.
- **The person's own changes** in the app, such as an access change in Connections, apply at once as the person's action, journaled and undoable (the owner's agent-access decision of 2026-12-17).
- **Gate.** Code on these paths is under the Data-destroying gate.

## Consequences

- **Buys:** a well-behaved agent that follows tool results cannot be led into deleting history, unhiding data or widening its own access, because no tool reaches those outcomes; everything a tool does reach is attributed and undoable; logging stays one call.
- **Costs:** protected changes wait until the person opens the app; requests and `confirmed.json` are more local state (record 0019); each operation needs protected-change detection in `UnicordService`, with tests per list item.
- **Limits, stated plainly:** these are guardrails on MCP and the app's surfaces, not on the disk. Any process in the person's account can edit the files or `confirmed.json` (`PLAN.md` §7.1).
- **Forecloses:** a synced approval ledger and biometric confirmation in v1; any "yes, I'm sure" argument on a tool.
- **Plan and spec changes:** none. Adding an item to the protected list is a plan change; the request schema and error codes are specified in `spec/mcp` under the MCP surface gate.
