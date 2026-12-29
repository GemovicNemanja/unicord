# Changing entries

How writers change entries that exist: edits, deletes, pending entries, hand edits, sessions stopped on a later day, and the change copies reserved for several devices. Every change described here is a managed write (`spec/store`), which changes only the bytes of the entries it targets and never reformats another line, so hand formatting and a notes app's edits survive it. Which changes a person must allow is `PLAN.md` §7.6's one list.

## Edits

An edit rewrites the entry's line and block in place in their canonical form ([entries.md](entries.md#the-canonical-line)), keeping its id and its `by=`, and stamps `updated=`, with `ed=` when the editor is not the writer ([provenance.md](provenance.md#rules)). An entry never moves to another day except by the rules below, and every edit is journaled with the text before and after it (`spec/store`). Applying a diagnostic's fix to an entry's line, safe or offered, is an edit by the writer that applies it: the line the fix gives, in its canonical form.

## Deletes

```ebnf
tombstone = "~~" , struck , "~~" , " deleted=" , instant , " deleted_by=" , writer , [ " reason=" , value ] , [ " key=" , key ] , " ^" , ulid ;
```

- **A delete** wraps the line's content, everything between `- ` and the id, in `~~`, and appends `deleted=` (the instant, stamped as `updated=` is so it never goes backwards ([provenance.md](provenance.md#rules)), which also serves as the tombstone's `updated=`), `deleted_by=` (the writer) and optionally `reason=`, quoted when it holds a space. The id stays, and a row block stays under the line, unread, so undoing the delete restores the entry exactly.
- **A reader** counts a tombstone as no entry. It reads the struck content only for its `key=`, which keeps blocking that natural key ([provenance.md](provenance.md#rules)). A struck line without these tokens or its id is `entry_invalid`.
- **Restoring** removes the `~~` and the tombstone's tokens, so the line and its block are read again, and stamps `updated=` and `ed=`.
- **Purging** replaces the struck content with `purged`, removes the block, and keeps only `deleted=`, `deleted_by=`, the struck content's `key=` and the id, so the entry's text is gone and nothing can bring it back: `- ~~purged~~ deleted=… deleted_by=… key=… ^<id>`. Purging is a protected change.
- **Rejecting a pending entry** is a delete with `reason=rejected`.

## Pending entries

- **A pending entry** is an unconfirmed one, written with the check `- [ ] `. Which writers' entries are pending is the tracker's `review` with the setting `agents.review`, and an entry asked to be pending is pending. How pending entries count is the engine's.
- **Confirming** in the app removes `[ ] ` and stamps `updated=` and `ed=`. No agent tool confirms anything.
- **Ticking the box by hand** writes `[x]` or `[X]`, which Unicord reads as confirmed by the person, `pending_confirmed_externally`. The next managed write to the log removes the check and stamps `updated=` and `ed=hand`, and the journal records the confirmation as the person's.

## Hand edits

People edit logs directly; a reader reads what they wrote, and the next managed write makes it whole. When the setting `data.adopt_hand_lines` is on, that write, or one made once the log has been unchanged for 60 seconds, adopts in one batch:

- **A new line** gets an id minted at the instant it was first seen, and `by=hand` when it has no `by=`.
- **A changed line** gets `updated=` that instant and `ed=hand`.
- **A line removed by hand** is written back as a tombstone with `deleted_by=hand`, so its id is never reused or brought back.
- **Nothing else moves.** A hand-written line stays under the heading it was written under, even when its time would file it elsewhere.

## Sessions

- **Stopping** a running session writes its end and stamps `updated=`. When the stop falls on a later logical day than the heading the session sits under, and the tracker files sessions by their `end` (`day.attribute_to: end`), the writer files the session under the stop's day: it moves the line with its id, every token and its block, and writes the start with its date (`2026-12-09T19:00..12:30`) so both ends resolve to the same instants under the new heading. When the two days are in different logs, both change in one batch with one undo. Under `start` and `split` the session stays where it is. Every stop does this, whatever ends the session: the app, an agent, a `stop` rule, a timer's `max`, or another session starting.
- **Exclusive sessions.** Starting a session on a tracker with `exclusive` ends the running session of that tracker, or of every tracker with the same group word, at the same instant, in the same batch.
- **Moving** an entry to another day writes it under the other heading, in the log of that day's period, before removing it from where it was, so a crash between the two leaves a duplicate the id rule resolves, never a loss ([log.md](log.md#checks-across-entries)). A writer creates a heading it needs in date order and never removes one, even when no line is left under it.

## Change copies

Change copies let one device change an entry in a log another device writes. They are specified here and reserved ([reserved.json](reserved.json)): no writer of this version writes one, and a reader of this version reports a line with `owner=` as `field_reserved_newer` and leaves the whole line aside, never counting it and never checking its id.

- **A change copy** is the complete new version of the entry, its line and block, written into the changing device's own log for the same tracker and period, under the entry's heading, with the entry's id, a new `updated=`, `ed=` naming the changing device, and `owner=` naming the device whose log holds the entry. A delete writes the tombstone form with `owner=`.
- **The winner.** Every version of one id in any log is one entry, and the version with the latest stamp counts, as for duplicate ids, so every device reads the same entry from the same files in any order.
- **Folding.** The owning device, seeing a copy that wins, rewrites its own line as the copy without `owner=`, keeping `updated=` and `ed=`. The changing device removes its copy once the owner's log holds a version at least as new.
