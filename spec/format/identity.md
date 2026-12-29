# Identity and references

How a file is identified, how its name is kept unique, and how a slug a person or an agent writes finds the file it means. A tracker, a collection, an item, a dashboard and a custom template carry an identity; their members' shapes are `$defs/identity` in [header.schema.json](header.schema.json). Logs, the registry and device files carry none: a log is identified by its tracker, period and device, the registry is one file, and a device file by its device.

## Identifiers

- **`id`** is a lowercase UUID version 4, written when the file is created and never changed. Unicord binds everything to it: a log to its tracker, the index to a definition, history across a rename. A file without one, or with one of another form, uppercase included, is `id_invalid` and is left out. The identity members are checked together, so a file reports every one that is wrong.
- **Two files with one `id`** are both `identity_conflict` and neither is used, because Unicord cannot tell which one is the original. Copying a file by hand produces this; giving the copy a new `id` resolves it.
- **Changing an `id`** makes a different file: whatever was bound to the old one, such as the tracker's logs, no longer finds it. No writer does it.
- **Built-in templates** have no `id`; [template.md](template.md#keys) names them.

## Names

- **`name`** is a slug: a lowercase letter, then lowercase letters, digits and hyphens, 63 characters at most. The slugs [reserved.json](reserved.json) marks `never` are not names, because the grammars that take a name use them as words. A file without a name, or with one that breaks either rule, is `name_invalid` and is left out.
- **The file name is the name.** A definition is written as `<name>.md`, so a wiki link to its name opens it in a notes app. A file whose name differs from its file name is `name_path_mismatch`: it is read under its `name`, and renaming the file or the name resolves it.
- **`former_names`** lists the names the file had before, so that references written under an old name still resolve after a rename. A value that is not a list is `field_type`, and an entry that is not a slug is `name_invalid`; either is left out and the file is kept.
- **Names are never reused.** Trackers, collections, items and dashboards share one set of names and file names, because a wiki link finds a file by its file name alone; custom templates have a set of their own. Within a set:
  - Two files with one file name, ignoring the folder, are `basename_collision`. The file the index already holds keeps the name; with no earlier index, the file whose path sorts first by bytes does. Every other one is left out.
  - When two files hold one `name`, a file whose file name does not match it is `name_conflict` and is left out, so the file named after it keeps it. When neither file name matches, both are left out.
  - A file whose `name` is in another file's `former_names` is `name_conflict` and is left out: an old reference to that name means the other file, and reusing the name would silently change what it means.
  - A `former_names` entry that is the file's own `name`, or that another file also lists, is `name_conflict` on that entry, in every file that lists it. The entry is left out; the files are kept.
- **Writers keep these rules**: a managed write that would break one is refused, so a broken rule always comes from a hand edit or a copied file.

The checks run in the order above, and a file left out by one takes no part in the next: it holds no name, and no reference resolves to it.

## Logs and their folder

A log names its tracker by the tracker's `id`, never by its folder, so a log still reads when its folder name is stale, as after a rename that stopped halfway. A log whose folder name is not its tracker's `name` is `log_folder_stale`; renaming the folder resolves it.

## References

People and agents refer to a file by its slug, never by its `id`: as a wiki link in a line (`[[slug]]`), as a bare slug in YAML. Each place that takes a reference names the types it accepts. A reference resolves among the files of those types that the checks above kept. Each step below that matches exactly one file resolves the reference; a step that matches more than one is `link_ambiguous`; a step that matches none passes to the next.

1. **The current name**: a file whose `name` is the slug.
2. **A former name**: a file that lists the slug in `former_names`. The reference resolves with `link_via_former_name`, whose safe fix rewrites it to the current name.
3. **An alias**: a file that lists the slug, character for character, in `aliases`. The reference resolves with `link_via_alias`, whose safe fix rewrites it to the file's name.

A reference no step matches is `link_unresolved`. Both errors leave out the unit holding the reference, such as an entry or a panel.

The index binds each resolved slug to the file's `id`, so a later rename never breaks what was written before it.
