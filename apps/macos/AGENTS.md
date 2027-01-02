# Agent rules — apps/macos

`apps/macos` holds the Mac app and everything that needs Apple's UI and system frameworks: the menu bar menu, the quick-log panel, the window with its editors and the Templates window, the widget extension, controls, App Intents, reminders, the login item, the updater, and `Config/Version.xcconfig`. It implements `PLAN.md` §9 and the platform parts of §2.
`Unicord.xcodeproj` holds one target, the `Unicord` app, whose sources are the synchronized folder `Unicord/` and whose version comes from `Config/Version.xcconfig`; it links the local package `UnicordUI/` (views, view models, the data-folder choice and the library factory) and is a status item with no Dock icon (`LSUIElement`).
Its status item is the Progress Horn drawn as an 18 point template image (`ProgressHorn.menuBarImage()`); its icon is `Unicord/Assets.xcassets/AppIcon`, the "App Icon B Progress Horn" artboards exported light and dark at every Mac size.
`make app` builds it unsigned and `scripts/bundle-app.sh` adds the `unicord` CLI in `Contents/Helpers` and the built-in packs in `Contents/Resources/Templates/<pack>/`, without their fixtures.
`make app-signed` builds it in Release and signs the CLI, then the app, with `UC_SIGN_IDENTITY` (`scripts/sign-app.sh`).

## Purpose

- Draw the approved design with Keel's `KeelDesign` and Keel's default design configuration; Unicord ships no override file of its own (owner decision 62). Windows, sheets, popovers, panels and controls are solid; only the menu bar panel and its segmented switch are glass, with a solid fallback (owner decisions 40 and 52). The menu shows no dashboard until one exists (I14).
- Give the person by hand everything agents can do: tracker and template editing, the dashboard editor, the gallery, past-entry row editing, all through `UnicordService` operations.
- Widgets and controls that log through `LogActionIntent` in the app process, with no controls on stale or sensitive widgets (I10).

## Boundaries

- **Owns:** the app target, the `UnicordUI` package (views, chart components, view models, snapshot tests), the widget extension `dev.unicord.app.widgets`, intents, notifications, the login item and update settings, the release keys the updater trusts and the update health-check hook.
- **Depends on:** `UnicordService`, and the core modules through it; Keel's `KeelDesign` and `KeelDesignConfig` (the design system), `KeelCharts` (the panels' charts), `KeelMacEdge` (the window follower and the menu bar panel's close, hotkey, login item over `SMAppService`, move to Applications), `KeelAgentHosts` (Connect) and `KeelUpdater` (the updater, no Sparkle); `KeelSnapshots` in tests.
- **Must not depend on:** anything the core modules would have to import back. Decisions and numbers come from the service and the engine; views only draw them.
- **Platform code:** all of it lives here. Unsafe code needs a `// SAFETY:` comment on the line above.
- **Sign-off gates:** Design for anything that departs from the approved artboards; Distribution for signing, entitlements, identifiers, the App Group `group.dev.unicord.app`, the updater and its release keys, and the login item.

## Public API

- None. The app exposes no API to the core modules.

## Internal patterns

- Xcode synchronized folders, so adding a file never edits `project.pbxproj`.
- Every sentence a person reads lives in the String Catalog with the typographic apostrophe.
- Every colour, measure and glass value comes from the resolved design configuration, never a literal; a value changes on the canvas first, then in Keel's default (or, once Unicord has one, its override file).
- The widget extension reads widget snapshots from the App Group only, never Markdown and never the index.
- No setting or definition lives in the defaults domain, a window's saved state or any other store of the app's; what the app keeps there (window and menu bar placement only) and every system registration are entries of `spec/store/state-register.json`, and each call that creates one carries its `// state:` tag.
- Every number shown comes from the engine with its coverage, or is shown as missing. A control with nothing behind it is hidden.
- Check every macOS 26 API (WidgetKit, App Intents, AppKit panels) against the installed SDK before using it.
- The app builds for Apple silicon only (`arm64`), with no universal binary (owner decision 47).
- The updater's release check is the one network request the app makes (`AGENTS.md` §4.8): it reads this repository's signed `v<version>` tags and downloads that release, and installs only a build that the installed app's Developer ID requirement and Gatekeeper accept.

## Test expectations

- View-model and action tests run with `make app-test` (`swift test` on `UnicordUI`, output in `build/UnicordUI`), with no app host and nothing on screen, over `MemoryLibrary`.
- `make snapshots` runs the `Snapshots` suite with `UC_SNAPSHOTS` set and writes `build/snapshots/<surface>-<light|dark>.png`; it draws every surface offscreen with `KeelSnapshots` in light and dark from sample folders with a pinned clock, the menu as glass over Keel's `Backdrop` through `keelGlassBackdrop(_:size:)`.
  It names each image like its artboard and asserts no window reached the screen. The images are compared with the canvas in review.
  `menu-busy-today` draws Water, Caffeine & alcohol, a daily habit with its streak, a sensitive medicine and Weight, each made from its built-in template in a disposable folder with entries logged on earlier days, at the "Menu Busy" artboard's day; `-revealed` shows the medicine.
  `menu-timer-running` draws Deep work's timer at 1 h 05 min with its Stop ("Timer States"), and `menu-stale-timer` the same timer past sixteen hours asked about in Needs you ("Menu Stale Timer Question"); `menu-bar-glyph` and `menu-bar-timer` draw the menu bar icon whole and in the timer state's still frame.
  `DashboardSnapshots` draws the menu with a dashboard whole, as the tall artboards do (`MenuPanel`'s `tallest`):
  `menu-first-dashboard` (Water and a daily habit) and `menu-dashboard-<template>` for each built-in template, each used in its own disposable folder with its panels added to "My trackers" and six weeks of entries with gaps, today open, a limit passed and a streak; `-revealed` shows a sensitive one.
  `menu-dashboard-water-fl-oz` draws Water with its file edited by hand to US fluid ounces, so every number reads "fl oz".
  The Templates window draws solid inside `KeelWindowFrame` with its window controls and the Health chip on, as the "Templates V2" artboards do
  (`templates-grid`, `templates-water`, `templates-caffeine-alcohol`, `templates-medication`, `templates-meditation`, `templates-refused`), over the packs in this repository's `templates` folder, each preview read at the "Menu Busy" artboard's day, with numbers in English.
  With no `keelTallest` bound its panes draw whole rather than in their scroll views (`Pane`), as the artboards do, so the images show what each pane holds.
  Its text fields draw themselves over their places (`Snapshots.withFields`), since the renderer's layers leave their text out.

## Gotchas

- Agents never launch the app, open a window, show a dialog or register a login item. The owner installs a build, or asks their own session to: it builds `make app-signed` from a fresh `main`, puts it in place of the installed copy and says what to check. Development builds take a disposable data folder (`-UnicordDataFolder`) and never register a login item.
- Every build registers with Launch Services, so `open -b dev.unicord.app` can start a stray build, and a stray widget extension shows duplicate widgets in the gallery: unregister each build after it is made (`lsregister -u <path>`, the tool in `LaunchServices.framework/Support`).
- SVG path data, such as the Progress Horn glyph's, keeps a space after each command letter (`M 6.5 5.5`), or the plan-identifier check refuses it.
- Build agents read the design canvas and never edit it.
- `UnicordUI` names the root package by its folder's name, read from its manifest's path, since a path dependency's identity differs between clones and worktrees.
- Offscreen drawing leaves out what AppKit draws: a `ScrollView`'s content, a text field's text and placeholder, selectable text and blur. The panel's body becomes a `ScrollView` only when it is taller than the panel allows (`MenuStack`, `ViewThatFits`), so the images draw the rows; check blur and placeholders on screen.
  A hidden sensitive line draws a stand-in under its blur (`TodayRowView.veiled`), so no image or screen ever holds the value.
  A hidden sensitive panel draws no chart at all, only its name, "Hidden · sensitive" and the eye (`PanelCardView`).
- Panels draw with `KeelCharts`, which computes nothing a person reads: every number, word and sentence comes from `PanelWords` over the service's `PanelToday`.
  Charts take the tracker's hue and never a judgement colour; a limit's bar fills as an at-least bar, so passing it is said in words, not in a warning tint.
  A number the engine does not compute is left out of the menu, not shown as missing (`MenuModel.uncomputed`), and so is a chart of several series (`PanelToday.series`), which no card draws.
- The menu bar extra's window draws the panel's material, corner, edge and shadow, and Keel's `keelGlass(.menuPanel)` lays only its tint over it. Never clear that window or hide or mask its visual effect views: the panel then shows its tint over nothing, flat and opaque. Offscreen images draw Keel's backdrop in its place, so check the glass on screen.
- Every animation, transition and content transition names one of Keel's motion tokens through its `keel…` modifiers (`keelAnimates`, `keelTransition`, `keelNumber`, `keelPage`, `keelCrossfade`, `keelShown`, `keelStill`).
  `MotionSourceTests` refuses a spring, a curve, a duration or `withAnimation` in `UnicordUI`'s sources, and `MenuModel` publishes no state in an animation. Hover, keyboard focus, the appearance flipping and the panel opening never animate.
- A running session timer keeps its row open with one Stop button that says how long it has run, retold every 20 seconds by a task that runs only while a timer runs (`MenuModel.tick`), and lights the menu bar icon (`HornTimer`): one band at a time up the spiral, over Keel's status icon loop, and its still frame under Reduce Motion.
  A sensitive tracker's timer never lights the icon or changes its VoiceOver label, revealed or not (`MenuModel.hornLit`).
  Past `timers.max_open_hours` Needs you asks whether it still runs; Keep asks no more until the app quits, a disposable answer kept only in memory (`MenuModel.kept`).
- The Templates window opens through `TemplatesWindowHost`, Keel's `WindowFollower` with one surface and a 900 point bound; it saves no frame. The menu reaches it through `MenuEffects.openTemplates` (⌘T, Browse templates, New tracker) and never shows templates itself.
  Its filters live only in the top row: the search and a chip for each pack the library lists, any number on, none on showing every pack; nothing runs down its side. A chip or the search returns from an open template to the grid.
- An open template replaces the grid at full width: the back chip and its header stay fixed, Setup and On your dashboard each scroll in their own system `ScrollView`, and the footer stays fixed.
  Use template calls `useTemplate`, as `template_use` does, and Setup asks what a template asks as `template_list` gives it: its other params first, an optional one (`required: false`) marked Optional with an empty field, then its `check` params as switches under More options, each its `label` over its `help`. A list param is one field whose members are sent as option words.
  A param asked only under a condition (`ask_if`) shows while it holds: under the switch its chain of conditions reaches first, else among the questions; only asked values are sent. A choice shows its `labels`, else the text its `writes` gives an option.
  A preset is no card of its own: its template's Setup offers it under the first question (Or start from), and choosing one opens it.
  Customize with your agent only copies a prompt naming the template and its file, never a tracker or an entry, and opens no agent itself.
- Every preview, the cards' seven days and On your dashboard, comes from `TemplatePreviewer`: the template used in a disposable folder under the temporary directory, its own example lines logged on earlier days with gaps, read through `FolderLibrary` and removed before it returns; never the person's folder.
  On your dashboard draws the result with the menu's own views over a `MenuModel` on a `MemoryLibrary`, so its buttons write nothing anywhere.
  A value only the person can give, such as a medicine's name, is previewed as the template's title until typed. A sensitive template's card says Private and blurs its chart, and its preview hides as the menu does until its eye is pressed.
- A Today row's lines come from `TodayLines`, over the numbers `GoalToday` carries: a target says what is left, a limit counts down "so far" and says how far over it is,
  a count of days says the week so far, and a level says where it stands against its goal and draws a tile, not a ring; a second goal gets a named line, and the streak, when it is on, comes last.
  Missing reads "No entry yet", numbers read as the locale writes them, and a unit is joined to its number by a non-breaking space, so a line that wraps beside the buttons never splits them.
  A row shows its one-tap actions as buttons while it has at most two, as the artboard's rows do, and otherwise one Log menu listing them all. The ring takes the tracker's hue whatever the goal's state, so a limit is never coloured as a judgement.
- A tracker's mark takes the hue its file's `color` names (`TrackerGlyph.hue`), else its hue by place; a sensitive one stays slate.
- A tracker's icon names one of Keel's glyphs (`TrackerGlyph`), in Keel's case or with hyphens; any other name draws the fallback glyph, never a letter or an SF Symbol.
- A template's tile takes the hue its tracker's `color` names, read as its hue family (`HueFamily.of`), a retired name included, and each family mapped to the design's nearest data hue (`TrackerGlyph.hue`); with none, its hue by place. A number's field shows the default the person's way ("2,000") and ends with its unit and its goal's period ("mL a day").
- Offscreen drawing flips a `.shadow` applied over content; draw a shadow from a background shape, as the menu preview does, and expect it mirrored in the images.
- A unit reads as people write it wherever a value is shown (`UnitWords`): each ID of `spec/format/units.json` has its words in the `Units` String Catalog, keyed by the ID ("fl oz" for `fl_oz_us`, "°C" for `degC`),
  each term of an expression read alone, and a unit the registry does not list reads as written. `UnitWordsTests` keeps the catalog's keys and the registry's IDs the same. The files, the CLI and MCP keep the IDs.
  A space inside a unit's words is non-breaking. The catalog's entries are not `manual`, since a key such as `%` gives no Swift symbol.
  A value no label names, a query's group, a stacked bar's or a record's, reads as a name (`OptionWords`): "first_thing" reads "First thing". A template's choice param shows its `labels`, else its `writes`, else the option as written (`spec/format/template.md`), so `kg` stays `kg`.
- Strings in `UnicordUI` come from its own String Catalog through `tr(_:)`; `StringCatalogTests` keeps the catalog and the sources in step, and an integer interpolated into a sentence is named `count`.
- `swift format` takes the nearest `.swift-format` above a file, so test folders here do not see `Tests/.swift-format`. Each needs its own copy of it, or the root rules refuse force unwraps in tests.

## When to update this file

- When a target, a framework, the snapshot set, an identifier or a gotcha changes.
