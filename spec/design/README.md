# Design

The approved design of Unicord's surfaces: where its artboards are, which of them the owner has approved, and how a design change reaches the code. It formalizes `PLAN.md` §9; `PLAN.md` §12.5 says how the app's images are drawn and compared with it. It defines no versioned format. Changes here pass the Design gate (`AGENTS.md` §7).

**No design values live here.** Every colour, type size, space, radius, shadow and glass value Unicord draws with comes from Keel's default design configuration: Keel's [design configuration contract](https://github.com/GemovicNemanja/keel/blob/main/spec/design/README.md) and its `default.json`, whose values are this canvas's tokens. Unicord registers no override file, so it draws with Keel's defaults (`PLAN.md` §9.1). This folder holds no token file, and no document here restates a value.

## The canvas

- **The design source** is the design canvas. Its artboards are stacked in horizontal bands, each with one caption, and the Review Guide artboard at the top lists the bands in order.
- **Light and dark.** Every screen has a light and a dark artboard side by side, light first. The foundations, brand, components and chart-state sheets are reference sheets and are drawn in one appearance on purpose.
- **Names.** An artboard is named after the `make snapshots` image it becomes (`PLAN.md` §12.5), so review pairs each image with its artboard.
- **Components.** Main components live on the components sheets only; screens use their instances, so a change to a main reaches every screen.

The decisions behind this page are owner decisions 1 and 2 (brand), 40 and 52 (solid design, glass on the menu bar menu only, the cooler dark palette), 50 and 71 (how the gate is passed) and 62 (the layered design configuration).

## Artboard map

One row per band, top to bottom. **P0** artboards are the ones the design gate approves; **P1** artboards are approved before the window and widgets milestone (`PLAN.md` §9.1); **Not approved** marks proposals and later work, which no ticket builds until the owner moves them into P0 or P1 here.

| Band | What its artboards show | Priority | `PLAN.md` |
|---|---|---|---|
| Review guide | The bands in review order and the design note | Reference | §9.1 |
| Foundations | Colour tokens and the type scale | Reference: their values are Keel's default configuration | §9.1 |
| Brand | The glyph, the wordmark, the app icons and the menu bar glyph | Decided by the owner before the gate; agents never restyle it | §9.1 |
| Components | Controls and rows | P0, through the screens that use them | §9.1 |
| Chart components, Chart states | The eight v1 charts at each size with every goal and data state | P0 | §9.1, §9.11 |
| Charts page | The chart system: its rules in light and dark, the colour palette and hue map, each chart form's main in light and dark with its grid preview, and example menus and a window grid built from the mains. Where it and the chart bands differ, it wins | P0 | §9.1, §9.11 |
| Menu | The busy menu, the menu before any tracker, the menu before any dashboard | P0 | §9.3, §9.4 |
| Menu moments | Undo toasts, scale chips, keyboard focus, the dashboard switcher, a blurred sensitive tile, the stale-timer question, the index rebuilding | P0 | §9.4 |
| Menu moments: menu bar icon states | Idle, needs you, a running timer, the opt-in progress fill, on light and dark menu bars | P1 | §9.2 |
| Quick log | A quantity with presets, the one-line parse, a value error with its fix, a scale, a tracker with rows | P0 | §9.5 |
| Window · Dashboard | The dashboard window at 960 and at 720 points | P0 | §9.6 |
| Window · Tracker detail; Window · Strength and sheets | Three tracker details (goals and entries; excused and skipped days with a streak; nested rows with computed fields and their narration), the entry edit sheet, the new tracker sheet | P0; P1 for the new tracker sheet | §9.6 |
| Window · Needs you and Connections | Needs you and Connections | P0 | §9.10 |
| Widgets | Small and medium widgets, full colour and accented, sensitive, stale, at rollover | P0 | §9.12 |
| Notifications | A reminder, a streak at risk, an overdue item, a stale timer, a request waiting | P1 | §9.14 |
| Setup | The four steps | P0 | §9.15 |
| Window · Templates | The gallery, the use-template sheet, a pack | P1 | §9.9 |
| Window · Tracker and Template Editor | The tracker editor, the field kind picker, the template editor on a custom and on a built-in template, the save-as-template sheet | P0 | §9.8 |
| Window · Dashboard Editor | The dashboard editor, the add-panel and new-dashboard sheets, and the menu right after the first dashboard | P0 | §9.4, §9.7 |
| Settings · Window (proposal) | A settings window | Not approved: Unicord has no settings window (§10.1) | §10 |
| Settings, system and first-run extras | The menu at 440 points, About, an available update, Setup on a cloud folder, permission prompts | P1 | §9.4, §9.15 |
| Settings, system and first-run extras: settings panes | Notifications, privacy and advanced settings panes | Not approved: part of the settings window proposal | §10 |
| Window · Trackers, library and problems | The trackers list, the due-today page, Problems, the library, the collection editor, a collection item | P1 | §9.6, §9.10 |
| Window · Agents, trust and history | An agent's detail, a request's detail, settings changed outside Unicord, the mark-sensitive sheet | P1 | §7.4, §9.10 |
| Window · Agents, trust and history: history and search | A history view and a search | Not approved: history is later work and search a proposal | §9.6 |
| Logging · Rows, timers and goals | The quick-log row table and tracker picker, the past rows in the entry sheet, the goal change sheet, timer states | P0 for the row table; P1 for the rest | §9.5, §9.6 |
| Controls, widgets and states | Control Center controls, more widget states, data-free sensitive widgets, menu states, empty states, the state cells | P0 for the state cells; P1 for the rest | §9.1, §9.12, §9.13 |

## Approval record

| Date | What was approved | In which design | How |
|---|---|---|---|
| 2026-12-17 | Every P0 artboard, in light and dark, as the canvas stood that day | Solid surfaces everywhere except the menu bar menu, whose panel and segmented switch are glass with a solid fallback; dark mode in the cooler blue-grey palette | The owner passed the design gate on the designs as a whole, without a band-by-band review, and expects tweaks while the app is built; each goes through the flow below |
| 2026-12-31 | Chart system: 25 rules, palette and hue map, Charts page examples and mains | Every chart in one card, drawn in solid steps of ten hue families, in light and dark | The owner approved the chart system's rules and boards; the app adopts them through Keel's charts (`PLAN.md` §13.10) |

An approved artboard is the reference a UI pull request's `make snapshots` images are compared with in review (`PLAN.md` §12.5). A later approval, such as the P1 review, adds its row here.

## Changing the design

1. **The canvas first.** A change to a surface is drawn on the canvas, in light and dark, before any code follows it. The owner makes it, or a design session the owner starts; build agents never edit the canvas (`AGENTS.md` §7).
2. **The owner approves it.** The pull request that adopts the change updates this page when it adds, removes or reprioritises an artboard, and it carries the Design gate.
3. **Then the code.** The UI pull request implements the approved artboard and shows its `make snapshots` images beside it. UI that departs from an approved artboard waits for the Design gate (`PLAN.md` §12.5).
4. **A changed value** (a colour, a size, a glass value) changes on the canvas, then in Keel's `default.json` under Keel's own Design gate, and reaches Unicord through the pull request that bumps Keel (`PLAN.md` §2.9). A value only Unicord should change would need an override file in Keel's format, registered at launch; adding one is a Design-gated change made on the canvas first (`PLAN.md` §9.1).
