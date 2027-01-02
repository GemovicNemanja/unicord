# Templates and packs

A template, `type: template`, wraps one definition, a tracker, a collection or a dashboard, written as it will be used. Using one writes ordinary files the person owns, and afterwards nothing ties them to the template. Built-in templates ship inside Unicord, read-only, as `Templates/<pack>/<name>.md` in its resources, each pack with a `pack.md`; custom templates are the person's own, as `templates/<name>.md` in the data folder. The shapes are [template.schema.json](template.schema.json) and [pack.schema.json](pack.schema.json). A template's body is copied as the new definition's body.

## Keys

| Key | Meaning |
|---|---|
| `name`, `title`, `summary`, `icon` | What the gallery shows. A custom template also carries `id` and may carry `former_names`, from a set of names of its own ([identity.md](identity.md)); a built-in has neither |
| `version` | Raised whenever the template changes. A definition made from an earlier version is not affected |
| `pack` | The gallery's group. A built-in template's is its folder's name; a custom template joins the pack of that name, or makes a group of its own |
| `of` | `tracker`, `collection` or `dashboard`: the key that holds the definition |
| `requires` | Templates used with this one, usually collection templates: `<pack>/<name>` for a built-in, `<name>` for a custom one. One that does not resolve leaves out the template |
| `params` | Values asked for on use, each a field spec under its name ([fields.md](fields.md#the-field-spec)) |
| `ask_if` | A param's name mapped to the condition on which it is asked ([Asked only when](#asked-only-when)) |
| `presets` | On a tracker template, named starting points the gallery lists as entries of their own ([Presets](#presets)) |
| `examples` | On a tracker template, two or more log lines the tracker takes, each with its row block when the tracker has children |
| `items` | On a collection template, the items copied on use, each an item's frontmatter without `unicord`, `type`, `collection` and `id` |
| `panels` | On a tracker template, panels for the new tracker: panel specs without `tracker`, `tag` or `formula`, and with `trackers` only to name other templates' trackers ([Links to other templates](#links-to-other-templates)), which the use writes only to a dashboard someone chose |
| `settings` | On a tracker template, the new tracker's own lines of the settings file, written on use ([Settings](#settings)) |
| `registry` | `units`, `convert`, `option_sets` and `define` merged into the registry on use ([registry.md](registry.md#writers)) |

A built-in template is named `<pack>/<name>@<version>` and a custom one `<name>@<version>`: what a definition made from it records as `template`.

## The definition

- **As it will be used**, minus `unicord`, `type`, `id`, `name`, `former_names` and a tracker's `created`, which the use writes. Its keys are its type's ([tracker.md](tracker.md), [collection.md](collection.md), [dashboard.md](dashboard.md)), checked the same way; one its type does not take here, those six included, is classified in two tiers.
- **One definition.** `of`'s key alone of the three holds it. A template whose `of` key is missing, that holds another of the three, or that writes `examples`, `panels` or `settings` outside a tracker template or `items` outside a collection template, is `template_of_mismatch` and is left out.
- **Collections by name.** A collection template's collection takes the template's `name`. A collection a template names, in `to:`, `universe`, `items()` or any other reference, resolves first among the collections of the templates it `requires`, and an item it names, in an example or a value, among their `items`. A custom template's names then resolve among the data folder's collections and items; a built-in's resolve nowhere else, and one that does not resolve is reported as a reference is.
- **Examples, items and panels** are checked against the definition: each example as a line of its log under one day heading ([entries.md](entries.md)), each item as [collection.md](collection.md#items) says, each panel as [dashboard.md](dashboard.md#panels) says for the new tracker. What they report is reported on the template, at the member.

## Params

- **References.** `{{<name>}}` in a string value refers to a param. `{{created}}` and `{{today}}`, the logical date of the use, are always there. A reference to anything else is `template_param_unknown`, and the template is left out.
- **Typed substitution.** A value given on use is checked against its param's spec, then inserted as a literal of its kind, never as text. A string that is one reference and nothing else takes the value itself, so `"{{days}}"` becomes the number and `"{{show_streak}}"` of a `check` param becomes `true` or `false`; a reference inside a longer string writes the value's written form into the text.
- **Lists.** A `list` param is given in a list's written form on a line, its members separated by commas ([fields.md](fields.md#list)), and each member is checked against its `of`. A string that is one reference takes the list as a sequence of literals of the members' kind, so `options: "{{symptoms}}"` becomes `options: [headache, fatigue]`; inside a longer string the members are written separated by `, `.
- **Written text.** A `choice` param may map options to the text a use writes for them, `writes`, as in `unit: {kind: choice, options: [mg_dl, mmol_l], writes: {mg_dl: mg/dL, mmol_l: mmol/L}}`. The param's value is still the option: the value given on use, a default, a preset's value and what a condition compares ([Switches](#switches)) are options, and only binding writes the text. A string that is one reference takes the text as a string, so `unit: "{{unit}}"` becomes `unit: "mg/dL"`; a longer string, or a formula's quoted string, holds the text. An option missing from `writes` writes itself. The Templates window shows an option by its entry in the param's `labels`, else by the text it writes, else by the option. Each key of `writes` is one of the param's listed `options`, and each text one line without a quote mark ([tracker.schema.json](tracker.schema.json), `$defs/writtenText`). `writes` on a param that is not a choice with listed options, on a list's `of`, or naming a word its options do not list is `field_type`, and the template is left out.
- **Optional params.** A param without a `default` must be given on use, unless it says `required: false`: then it may be left empty. An empty param leaves out what it would fill: each member, or list item, whose value is a string referring to it. A template therefore writes a goal, a rule or a schedule that needs the value under `only_if` ([Switches](#switches)).
- **Defaults.** A default is checked as a value given on use. A `date` param's default may be `"{{today}}"` or `"{{created}}"`, the logical date of the use, so a start date asked on use starts as the day of use.
- **Formulas.** Inside a formula a reference stands only where a literal may, or as the whole of a quoted string, `'{{<name>}}'`, of a `date`, `time` or `choice` param, whose written forms never hold a quote; it never names a `text` param. Otherwise it is `template_param_in_formula`, and the template is left out. A value given on use can therefore never add expression text. This rule, not the one above, holds for a formula that is one reference: `computed: {n: "{{n}}"}` becomes the formula of that one literal.
- **Before use**, a string that is one reference is checked where it stands as a value of its param's kind, so a param cannot stand where its kind is not taken; and the template is checked as its defaults bind it, every optional param empty, and as each preset binds it.
- **On use**, beyond each value's check against its param, the use is refused with `invalid_arguments` naming the param, and nothing is written, when a value would change what the file says:
  - a value holds a line break, a control character other than a tab, or a bidirectional control;
  - a `text` param's value would stand in an expression, anywhere [expressions.md](expressions.md) places one, or whole as a target, a panel mark's `value` or a schedule's parameter starting with `=`. This holds the rule of Formulas above at use, for as long as a reader sets `template_param_in_formula` aside at load. In a rule's `say`, a schedule label or a `format`, whose `{…}` holes are expressions, each brace the text holds is written `{{`, which reads as a brace;
  - a `text` value would stand in a plain scalar it would change, with `: `, `#`, `,`, a trailing `:` or another indicator. In a double-quoted scalar it is escaped, and in a single-quoted one its quotes are doubled;
  - the two ends of a `between`, as the values bind them, are reversed, each a number or quantities that convert;
  - a quantity's unit is not of a dimension its param declares. A `dimensionless` param stands for a number in the tracker value's unit: a quantity in that unit, or one that converts to it by a factor alone, with no offset, is written as that number, and any other unit is refused.

## Switches

A mapping anywhere in the definition, in a `panels` item, in an `items` item or in `settings` may hold `only_if`, a condition on the params. On use it is settled before the params are bound: when it holds, the mapping is written without `only_if`; when it does not, the mapping is left out, as the member whose value it is or the list item it is. A list or mapping left with nothing, such as a goal whose every version is switched off, is left out the same way. This is how a `check` param turns a field, a goal, an action, a panel or a whole member on.

| `only_if` | Holds when |
|---|---|
| `"{{<name>}}"` | the param is given and is not `false` |
| `"!{{<name>}}"` | the param is empty or `false` |
| `"{{<name>}} == <word>"` | the param's written form is the word; an empty param's is empty |
| `"{{<name>}} != <word>"` | the param's written form is not the word |

These terms may be joined with the words `and` and `or`, one space on each side, `and` binding more tightly than `or` as in a formula, and no parentheses: `"{{notes}} and {{measure}} != count or {{all}}"` holds when the first two hold, or the third does. A word ends at the next space, so it may itself be `and` or `or`. A condition of another form is `template_condition_invalid`, one with a term that names no param is `template_param_unknown`, and the template is left out. `only_if` is a template's word: a definition outside a template never holds it.

## Asked only when

`ask_if` maps a param's name to a condition of the forms [Switches](#switches) lists, every param of which is declared before it. A use settles the params in their order: a param whose condition does not hold is not asked and is empty, whatever was given or defaulted, so what it would fill is left out and a later condition naming it sees it empty. The Templates window shows such a param under the param its condition names, only while the condition holds; that is how a switch reveals the value it needs, such as the weekdays of a schedule. A condition of another form, or one naming a param declared after it, is `template_condition_invalid`; a key or a condition naming no param is `template_param_unknown`; either leaves out the template.

## Presets

`presets` maps a preset's name, a slug, to a starting point over the template: its `title`, which it must have, and its `summary` and `icon`, which the gallery shows in place of the template's, and `params`, values by param name. The gallery lists each preset after its template, in the order written, named `<template>#<preset>`, such as `habits/daily-habit@5#meditation`, or `<pack>/<name>#<preset>` for the newest version. A preset's values take the place of the defaults: the person may still change any of them, and a use of the preset is a use of the template with those values, recording the template as `template`. A value names a declared param, or it is `template_param_unknown`; one that its param would refuse on use is `field_type`, and the preset is left out.

## Using a template

A use is one managed batch, undoable as one unit. It reuses a collection `requires` brings when one of its name exists in which every field the template declares has the same kind, a unit of the same dimension and, for a choice, at least its options; otherwise the new collection takes a new name (`name_unavailable`, `spec/mcp`), and every reference to it in the use's templates is rewritten to that name before anything is written. It then settles which params are asked, and writes the definition with the switches settled, the values given, minted identity and any patch applied, the items of collection templates, the `registry` entries and the `settings` lines. When the new tracker's title is already a tracker's title, ` 2`, ` 3` and so on is added, the first number that makes it new; a title no tracker has is written as the template binds it. The new definition records `template`, and nothing else ties it to the template. Which dashboard receives `panels`, and how the use reports a registry entry it kept, are the operation's (`spec/mcp`, `tracker_create`).

## Links to other templates

- **The form.** A template panel never names the new tracker: the use writes it as the panel's `tracker`, or as the first of its `trackers`. Another tracker the panel draws is named by the template it was made from, `{template: <pack>/<name>}` for a built-in and `{template: <name>}` for a custom one, as `requires` names them, wherever a panel names a tracker by reference ([dashboard.md](dashboard.md#panels)). The form is a template's: a dashboard never holds it.
- **Resolved on use** to the newest tracker made from that template, at any version: of the unarchived trackers whose `template` names it, the one with the latest `created`, then the first by name. The panel is written naming that tracker, and nothing ties it to the template or follows trackers made later. A panel with a reference that finds no tracker is left out of the use.
- **From either side.** A use also offers the panels of every other tracker template that name the template used, when a tracker made from that template exists: each at the template's newest version, bound by its defaults with every optional param empty, drawing the newest such tracker with the new one. Using either of two templates after the other therefore offers the same panel.
- **Checks.** A reference that names no template is `link_unresolved`, and one that names a template that is not a tracker template, or its own template, is `panel_invalid`; either leaves out the panel. What a panel draws from another tracker is checked on use, against the trackers it then names, and a panel that fails is left out of the use.

## Settings

`settings` holds the new tracker's own lines of `unicord.yaml` (`spec/settings`), in the file's layout: `reminders`, mapping keys of that section that take the tracker scope to their values. Params are bound and switches settled in it as in the definition, and each value is written in the file's forms, a `time` param's as `"HH:MM"`. The use writes what is left under `trackers.<name>.reminders`, `<name>` being the new tracker's, in its batch, so undoing the use removes them; it changes no other line, replaces a line already there, and makes a file of only those lines when the data folder has none. `settings` left with nothing writes nothing.

A section other than `reminders` is classified in two tiers, as any unknown key is. A key the catalogue does not hold there, or one without the tracker scope, or a value its key's type refuses as the defaults, every optional param empty or a preset binds it, is `template_setting_invalid`, and the template is left out; a value given on use that its key refuses refuses the use with that code.

## Packs

A built-in pack is a folder of templates with a `pack.md`, `type: pack`: its `title`, `summary` and `icon`, and `order`, its position among packs in the gallery. Its templates are listed by title. A pack is only a group, never installed, and exists only inside Unicord.
