import AppKit
import Foundation
import ImageIO
import KeelDesign
import KeelSnapshots
import SwiftUI
import Testing
import UnicordService

@testable import UnicordUI

/// Draws every state of the menu panel offscreen, in light and dark, as glass over Keel's fixed
/// backdrop, from in-memory libraries with a pinned clock. `make snapshots` sets UC_SNAPSHOTS to
/// the folder the images go to; without it the images are drawn and checked, and nothing is
/// written. Each image is named like the artboard it is compared with.
@MainActor @Suite(.serialized) struct Snapshots {
  nonisolated static let day = Date(timeIntervalSince1970: 1_766_448_000)
  /// How far the panel sits from the backdrop's top and leading edges, as the artboards place it.
  static let margin: CGFloat = 36

  func model(_ library: MemoryLibrary = Self.busy()) async -> MenuModel {
    let model = MenuModel(
      library: library, now: { Self.day },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    return model
  }

  /// A folder of trackers like the "Menu Busy" artboard's Today section: one with a session, one
  /// with presets and a goal, one weekly, two done today and a sensitive one.
  /// With `running`, Deep work's timer has run that many seconds, with its Stop.
  static func busy(folder: String = "/memory/sample", running: Int? = nil) -> MemoryLibrary {
    let started = running.map { Int(day.timeIntervalSince1970) * 1000 - $0 * 1000 }
    return MemoryLibrary(
      folder: folder,
      trackers: [
        TrackerToday(
          slug: "deep-work", name: "Deep work", icon: "recent", kind: .session,
          today: TodayValue(text: "1h15m", number: 4500, unit: "s"),
          goal: GoalToday(
            label: "≥ 2h / day", fraction: 0.62, state: .open,
            value: TodayValue(text: "1h15m", number: 4500, unit: "s"),
            target: TodayValue(text: "2h", number: 7200, unit: "s"),
            remaining: TodayValue(text: "45m", number: 2700, unit: "s"), comparator: "at_least",
            period: "day"),
          actions: [
            started == nil
              ? ActionSummary(id: "start", label: "Start", oneTap: true, timer: .start)
              : ActionSummary(id: "stop", label: "Stop", oneTap: true, timer: .stop)
          ],
          running: started.map {
            RunningTimer(id: "01m9w80x1gc32nj3vjxvs95yam", started: $0, staleAfter: 16 * 3600)
          }),
        TrackerToday(
          slug: "water", name: "Water", icon: "droplet",
          today: TodayValue(text: "2330 mL", number: 2330, unit: "mL"),
          goal: GoalToday(
            label: "≥ 2500 mL / day", fraction: 0.93, state: .open, streak: 4,
            value: TodayValue(text: "2330 mL", number: 2330, unit: "mL"),
            target: TodayValue(text: "2500 mL", number: 2500, unit: "mL"),
            remaining: TodayValue(text: "170 mL", number: 170, unit: "mL"),
            comparator: "at_least", period: "day"),
          actions: [
            ActionSummary(id: "preset-1", label: "+250", oneTap: true),
            ActionSummary(id: "preset-2", label: "+500", oneTap: true),
          ]),
        TrackerToday(
          slug: "reading", name: "Reading", icon: "file",
          today: TodayValue(text: "2h13m", number: 7980, unit: "s"),
          goal: GoalToday(
            label: "≥ 3h / week", fraction: 0.74, state: .open,
            value: TodayValue(text: "2h13m", number: 7980, unit: "s"),
            target: TodayValue(text: "3h", number: 10800, unit: "s"),
            remaining: TodayValue(text: "47m", number: 2820, unit: "s"), comparator: "at_least",
            period: "week")),
        TrackerToday(
          slug: "stretch", name: "Stretch", icon: "check", today: TodayValue(text: "done"),
          goal: GoalToday(label: "Every day", fraction: 1, state: .met, streak: 12)),
        TrackerToday(
          slug: "walk", name: "Walk", icon: "play", today: TodayValue(text: "done"),
          goal: GoalToday(label: "Every day", fraction: 1, state: .met)),
        TrackerToday(
          slug: "journal", name: "Journal", icon: "pencil", sensitive: true,
          today: TodayValue(text: "1 entry", number: 1)),
      ],
      templates: Self.templates,
      actionLines: ["water": ["preset-1": "250 mL", "preset-2": "500 mL"]])
  }

  /// Sample templates shaped like the built-in packs, for the model tests and the menu's empty
  /// states; the window's images draw the shipped packs themselves (`builtIn`).
  static let templates: [TemplateSummary] = {
    func template(
      _ pack: String, _ name: String, _ title: String, _ summary: String, icon: String,
      params: [TemplateSummary.Param] = [], presets: [String] = [], examples: [String] = []
    ) -> TemplateSummary {
      var template = TemplateSummary(
        id: "\(pack)/\(name)@1", pack: pack, name: title, summary: summary, params: params)
      template.icon = icon
      template.presets = presets
      template.examples = examples
      template.packTitle = ["health": "Health", "body": "Body", "habits": "Habits"][pack]
      template.packIcon = ["health": "heart", "body": "bandage", "habits": "checkSquare"][pack]
      return template
    }
    func choice(_ name: String, _ label: String, _ options: [String]) -> TemplateSummary.Param {
      var param = TemplateSummary.Param(
        name: name, label: label, defaultValue: options.last, kind: "choice")
      param.options = options
      return param
    }
    func option(_ name: String, _ label: String, _ help: String) -> TemplateSummary.Param {
      var param = TemplateSummary.Param(
        name: name, label: label, defaultValue: "false", kind: "check")
      param.help = help
      return param
    }
    let streak = option(
      "streak", "Show a streak",
      "Forgiving: skips and pauses don’t break it. Off unless you turn it on.")
    return [
      template(
        "health", "water", "Water",
        "Count what you drink and see how close you are to your daily goal.",
        icon: "droplet",
        params: [
          .init(
            name: "daily_goal", label: "Daily goal", defaultValue: "2000", kind: "quantity",
            unit: "mL"),
          choice("unit", "Unit", ["oz", "mL"]),
          option(
            "other_drinks", "Count other drinks too", "Tea, juice or milk add to your daily total."),
          option(
            "caffeine", "Track caffeine on its own", "Coffee and tea are logged apart from water."),
          option(
            "day_start", "My day starts at 04:00",
            "For late nights: drinks before then count for the day before."),
          streak,
        ], presets: ["Glass · 250 mL", "Bottle · 500 mL"],
        examples: ["07:48 500 mL", "12:30 250 mL drink=tea"]),
      template(
        "health", "caffeine-and-alcohol", "Caffeine & alcohol",
        "Keep an eye on coffee and drinks, against a daily limit you choose.",
        icon: "cup",
        params: [
          choice("track", "Track", ["Caffeine", "Alcohol", "Both"]),
          .init(
            name: "caffeine_limit", label: "Caffeine a day", defaultValue: "400", kind: "quantity",
            unit: "mg"),
          .init(name: "alcohol_limit", label: "Drinks a day", defaultValue: "2", kind: "count"),
          option("cutoff", "Stop caffeine after 14:00", "A late cup shows past your cutoff."),
          streak,
        ],
        presets: ["Espresso · 63 mg", "Coffee · 95 mg", "Tea · 47 mg", "Beer", "Wine"]),
      template(
        "health", "sleep", "Sleep", "Bedtime to wake time, with the hours worked out.",
        icon: "crescent",
        params: [
          .init(name: "nightly_goal", label: "Goal a night", defaultValue: "8h", kind: "duration")
        ], examples: ["23:40-07:05"]),
      template(
        "health", "weight", "Weight", "Your weight over time, with an optional target.",
        icon: "scale",
        params: {
          var unit = TemplateSummary.Param(
            name: "unit", label: "Unit", defaultValue: "kg", kind: "choice")
          unit.options = ["kg", "lb"]
          return [unit]
        }(), examples: ["07:30 72.4 kg"]),
      template(
        "health", "walk", "Walk", "Minutes walked and where, toward a weekly goal.",
        icon: "play",
        params: [
          .init(name: "weekly_goal", label: "Goal a week", defaultValue: "150m", kind: "duration")
        ], presets: ["15m", "30m", "1h"]),
      template(
        "health", "journal", "Journal", "How the day went, from Awful to Great, with a note.",
        icon: "eye", examples: ["21:10 good // long walk"]),
      template(
        "health", "check-in", "Check-in", "Each one, taken or skipped. Kept private.",
        icon: "circleCheck",
        params: [.init(name: "what", label: "What", kind: "text")],
        examples: ["08:00 taken"]),
      template(
        "body", "symptoms", "Symptoms", "Rate what you feel from 0 to 10. Kept private.",
        icon: "bandage", params: [.init(name: "names", label: "Symptoms", kind: "text")],
        examples: ["09:00 6 // after lunch"]),
      template(
        "body", "period", "Period", "Start, end and flow on a plain calendar. Kept private.",
        icon: "calendarDot", examples: ["start flow=medium"]),
      template(
        "habits", "daily-habit", "Daily habit", "One thing you want to do, done or skipped.",
        icon: "checkSquare",
        params: [
          .init(name: "name", label: "Habit", kind: "text"),
          .init(name: "days_per_week", label: "Days a week", defaultValue: "7", kind: "count"),
        ], examples: ["done"]),
      template(
        "habits", "quit-or-cut-down", "Quit or cut down",
        "Days since you stopped, and every slip, kept without judging.",
        icon: "minusCircle",
        params: [
          .init(name: "what", label: "What you’re quitting", kind: "text"),
          .init(name: "since", label: "Since", defaultValue: "2026-12-01", kind: "date"),
        ], presets: ["Slip"]),
    ]
  }()

  /// The panel as glass over Keel's backdrop, the backdrop as large as the panel and its margins.
  func stage(
    _ model: MenuModel, _ appearance: SnapshotAppearance, tallest: CGFloat = MenuModel.maxHeight
  ) throws -> some View {
    let panel = MenuPanel(model: model, effects: MenuEffects(), tallest: tallest).keelDesign()
    let size = NSHostingView(rootView: panel).fittingSize
    let tokens = KeelDesign.resolved.tokens(appearance == .dark ? .dark : .light)
    let backdrop = try #require(
      Backdrop(
        size: CGSize(width: size.width + 2 * Self.margin, height: size.height + 2 * Self.margin),
        blur: tokens.glass.backdropBlur, saturation: tokens.glass.backdropSaturation))
    return BackdropStage(backdrop) { panel.padding(Self.margin) }
      .keelGlassBackdrop(backdrop.blurred, size: backdrop.size)
      .keelDesign()
  }

  func draw(_ name: String, _ model: MenuModel, tallest: CGFloat = MenuModel.maxHeight) throws {
    let windows = OffscreenRenderer.windowCount()
    for appearance in SnapshotAppearance.allCases {
      let image = try OffscreenRenderer.render(
        try stage(model, appearance, tallest: tallest), appearance: appearance)
      #expect(image.pixelsWide > 0 && image.distinctColors > 2)
      if let folder = ProcessInfo.processInfo.environment["UC_SNAPSHOTS"] {
        let directory = URL(filePath: folder, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try image.png.write(to: directory.appending(path: "\(name)-\(appearance.rawValue).png"))
      }
    }
    #expect(OffscreenRenderer.windowCount() == windows)
  }

  @Test func menuEmpty() async throws {
    try draw("menu-empty", await model(MemoryLibrary(templates: Self.templates)))
  }

  @Test func menuConnect() async throws {
    let model = await model(MemoryLibrary(templates: Self.templates))
    model.toggleConnect()
    model.markCopied("idea-0")
    try draw("menu-empty-connect", model)
  }

  @Test func menuToday() async throws {
    try draw("menu-no-dashboard", await model())
  }

  @Test func menuTodayDoneOpenAndLogging() async throws {
    let model = await model()
    model.toggleDone()
    model.perform(action: "preset-1", tracker: "water")
    model.toggleLog()
    model.logTracker = "reading"
    await model.settle()
    try draw("menu-no-dashboard-logging", model)
  }

  /// The running row of the "Timer States" artboards: Deep work's timer at 1 h 05 min, its Stop
  /// saying so.
  @Test func menuTimerRunning() async throws {
    let model = await model(Self.busy(running: 3900))
    #expect(model.rows.first?.lines == ["Running · 1 h 05 min"])
    try draw("menu-timer-running", model)
  }

  /// "Menu Stale Timer Question": Deep work's timer past sixteen hours, asked about in Needs you.
  @Test func menuStaleTimer() async throws {
    let model = await model(Self.busy(running: 16 * 3600 + 60))
    #expect(model.staleTimers.count == 1)
    try draw("menu-stale-timer", model)
  }

  @Test func menuSensitiveRevealed() async throws {
    let model = await model()
    model.toggleReveal("journal")
    try draw("menu-sensitive-revealed", model)
  }

  @Test func menuNeedsYouAndSettings() async throws {
    // A unique temporary folder holding a settings file, so the Settings row shows.
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-snapshot-\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try Data("version: 1\n".utf8).write(to: root.appending(path: "unicord.yaml"))
    let library = MemoryLibrary(
      folder: root.path,
      trackers: [
        TrackerToday(
          slug: "water", name: "Water", icon: "droplet",
          goal: GoalToday(label: "≥ 2500 mL / day", fraction: 0, state: .open), problemCount: 1)
      ],
      problems: [
        ProblemSummary(
          path: "trackers/water.md", code: "unknown_key",
          message: "This key is not part of the format.", severity: .warning)
      ])
    try draw("menu-needs-you", await model(library))
  }

  /// The "Menu Busy" artboard's day, Wednesday 16 December 2026 at 14:20 in the test zone.
  nonisolated static let busyDay = Date(timeIntervalSince1970: 1_797_427_200)

  /// Water, Caffeine & alcohol, a daily habit with its streak, a sensitive medicine and Weight,
  /// each made from its built-in template in a disposable folder, with entries logged on the
  /// days a person would log them, read at `busyDay`.
  func busyTemplates(in root: URL) async throws -> MenuModel {
    func library(_ date: Date) throws -> FolderLibrary {
      try FolderLibrary(
        data: root.appending(path: "data"), local: root.appending(path: "local"),
        templates: Self.builtIn, zone: "Europe/Belgrade",
        clock: { Int(date.timeIntervalSince1970 * 1000) }, random: SystemRandomNumberGenerator())
    }
    for folder in ["data", "local"] {
      try FileManager.default.createDirectory(
        at: root.appending(path: folder), withIntermediateDirectories: true)
    }
    let day: TimeInterval = 86_400
    let start = Self.busyDay.addingTimeInterval(-51 * day)
    let uses: [(String, [String: String], [(Int, String)])] = [
      ("health/water", [:], [(0, "08:00 500 mL"), (0, "11:30 250 mL"), (0, "13:45 500 mL")]),
      (
        "health/caffeine-and-alcohol", [:],
        [
          (0, "08:10 drink=coffee caffeine=95"), (0, "11:00 drink=espresso caffeine=63"),
          (0, "13:00 drink=beer alcohol=1"),
        ]
      ),
      (
        "habits/daily-habit", ["name": "Stretch", "schedule": "true", "days_per_week": "5"],
        // Three weeks met, two missed, two met, and two days of this week so far.
        [
          51, 50, 49, 48, 47, 44, 43, 42, 41, 40, 37, 36, 35, 34, 33, 16, 15, 14, 13, 12, 9, 8, 7,
          6, 5, 2, 1,
        ].map {
          ($0, "07:10 done")
        }
      ),
      ("health/medication", ["medicine": "Morning tablet"], [(0, "08:05 done")]),
      ("health/weight", ["goal_weight": "78"], [(2, "07:05 80.6 kg"), (0, "07:10 80.3 kg")]),
    ]
    for (template, params, lines) in uses {
      let slug = try await library(start).useTemplate(template, params: params)
      for (back, line) in lines {
        let logged = try await library(Self.busyDay.addingTimeInterval(-Double(back) * day))
          .record(tracker: slug, line: line)
        if case .refused(let error, _) = logged { Issue.record("\(template): \(line): \(error)") }
      }
    }
    let model = MenuModel(
      library: try library(Self.busyDay), now: { Self.busyDay },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    return model
  }

  @Test func menuBusyTemplates() async throws {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-snapshot-\(UUID())", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: root) }
    let model = try await busyTemplates(in: root)
    #expect(model.rows.count == 5 && model.problems.isEmpty)
    try draw("menu-busy-today", model)
    let sensitive = try #require(model.rows.first { $0.sensitive })
    model.toggleReveal(sensitive.id)
    try draw("menu-busy-today-revealed", model)
  }

  /// The built-in packs Unicord ships, read from this repository's `templates` folder.
  static let builtIn = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../../../../templates", directoryHint: .isDirectory).standardized

  /// Draws the Templates window over the built-in packs as `name`, after `setup`, through a
  /// library over a disposable data folder, each preview read at the "Menu Busy" artboard's day.
  /// Numbers read as in English.
  func drawBuiltIn(
    _ name: String, _ setup: (TemplatesModel) async -> Void = { _ in }
  ) async throws {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-snapshot-\(UUID())", directoryHint: .isDirectory)
    let data = root.appending(path: "data", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let library: any Library = LibraryFactory.library(
      folder: data, templates: Self.builtIn, environment: ["UNICORD_LOCAL": root.path], home: root)
    let zone = TimeZone(identifier: "Europe/Belgrade") ?? .gmt
    let previewer = TemplatePreviewer(templates: Self.builtIn, zone: zone, now: { Self.busyDay })
    let model = TemplatesModel(
      library: library, folder: Self.builtIn, locale: Locale(identifier: "en_GB"), timeZone: zone,
      now: { Self.busyDay }, preview: { await previewer.preview($0) })
    await model.refresh()
    await model.settle()
    #expect(model.templates.count > 1 && model.cards.count == model.templates.count)
    // The artboards draw the Health chip on.
    model.togglePack("health")
    await setup(model)
    await model.settle()
    try drawWindow(name, model)
  }

  func drawWindow(_ name: String, _ model: TemplatesModel) throws {
    let windows = OffscreenRenderer.windowCount()
    for appearance in SnapshotAppearance.allCases {
      let view = KeelWindowFrame {
        TemplatesWindow(model: model, effects: TemplatesEffects())
      }
      .environment(\.keelDrawsWindowControls, true)
      .keelDesign()
      // The renderer draws the views' layers, which leave out a text field's text and
      // placeholder: each field draws itself over its place in the image instead.
      let host = OffscreenRenderer.host(view, appearance: appearance)
      let image = try Self.withFields(try OffscreenRenderer.draw(host), of: host)
      #expect(image.pixelsWide > 0 && image.distinctColors > 2)
      if let folder = ProcessInfo.processInfo.environment["UC_SNAPSHOTS"] {
        let directory = URL(filePath: folder, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try image.png.write(to: directory.appending(path: "\(name)-\(appearance.rawValue).png"))
      }
    }
    #expect(OffscreenRenderer.windowCount() == windows)
  }

  /// `image`, `host` drawn, with every text field under `host` drawn by itself over its place.
  static func withFields(_ image: Snapshot, of host: NSView) throws -> Snapshot {
    let fields = textFields(in: host)
    guard !fields.isEmpty,
      let source = CGImageSourceCreateWithData(image.png as CFData, nil),
      let drawn = CGImageSourceCreateImageAtIndex(source, 0, nil),
      let space = CGColorSpace(name: CGColorSpace.sRGB),
      let context = CGContext(
        data: nil, width: drawn.width, height: drawn.height, bitsPerComponent: 8,
        bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    else { return image }
    let scale = CGFloat(drawn.width) / host.bounds.width
    context.draw(drawn, in: CGRect(x: 0, y: 0, width: drawn.width, height: drawn.height))
    for field in fields where !field.bounds.isEmpty {
      // A field dimmed with the body behind the sheet lies under the sheet: it stays hidden.
      guard opacity(of: field) == 1 else { continue }
      guard let cached = field.bitmapImageRepForCachingDisplay(in: field.bounds) else { continue }
      field.cacheDisplay(in: field.bounds, to: cached)
      guard let picture = cached.cgImage else { continue }
      // The host is flipped, so the field's place counts from the top; the context's from the
      // bottom.
      let place = field.convert(field.bounds, to: host)
      context.draw(
        picture,
        in: CGRect(
          x: place.minX * scale, y: CGFloat(drawn.height) - place.maxY * scale,
          width: place.width * scale, height: place.height * scale))
    }
    guard let composed = context.makeImage() else { return image }
    return try Snapshot(composed)
  }

  /// How opaque `view` draws, with every view above it.
  static func opacity(of view: NSView) -> CGFloat {
    var opacity: CGFloat = 1
    var next: NSView? = view
    while let current = next {
      opacity *= current.alphaValue * CGFloat(current.layer?.opacity ?? 1)
      next = current.superview
    }
    return opacity
  }

  static func textFields(in view: NSView) -> [NSTextField] {
    ((view as? NSTextField).map { [$0] } ?? []) + view.subviews.flatMap { textFields(in: $0) }
  }

  @Test func templatesGrid() async throws {
    try await drawBuiltIn("templates-grid") { model in
      let medication = model.cards.first { $0.key.hasPrefix("health/medication@") }?.value
      #expect(model.shown.count == 9 && medication?.sensitive == true)
    }
  }

  @Test func templatesWater() async throws {
    try await drawBuiltIn("templates-water") { model in
      model.open(named: "health/water")
      await model.settle()
      #expect(model.sheet?.values["daily_goal"] == "2,000" && model.menu?.dashboard != nil)
    }
  }

  @Test func templatesCaffeineAlcohol() async throws {
    try await drawBuiltIn("templates-caffeine-alcohol") { model in
      model.open(named: "health/caffeine-and-alcohol")
      model.toggleMore()
      model.toggle("cutoff")
      #expect(
        model.sheet?.template.asked(model.sheet?.values ?? [:]).contains("cutoff_time") == true)
    }
  }

  @Test func templatesMedication() async throws {
    try await drawBuiltIn("templates-medication") { model in
      model.open(named: "health/medication")
      await model.settle()
      #expect(model.openSensitive && model.menu?.revealed.isEmpty == true)
    }
  }

  @Test func templatesBloodSugar() async throws {
    try await drawBuiltIn("templates-blood-sugar") { model in
      model.togglePack("vitals")
      model.open(named: "vitals/blood-sugar")
      await model.settle()
      #expect(model.sheet?.values["unit"] == "mg_dl" && model.openSensitive)
    }
  }

  @Test func templatesHabitPreset() async throws {
    try await drawBuiltIn("templates-meditation") { model in
      model.togglePack("habits")
      model.open(named: "habits/daily-habit")
      model.open(model.presets.first { $0.title == "Meditation" }?.id ?? "")
      #expect(model.sheet?.template.title == "Meditation")
    }
  }

  @Test func templatesRefused() async throws {
    try await drawBuiltIn("templates-refused") { model in
      model.open(named: "habits/daily-habit")
      model.add()
      await model.settle()
      #expect(model.sheet?.error != nil)
    }
  }

  @Test func menuUnreadableFolder() async throws {
    // A folder that does not exist under a unique temporary one, so nothing outside it is read.
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-snapshot-\(UUID())", directoryHint: .isDirectory)
    let library = LibraryFactory.library(
      folder: root.appending(path: "none", directoryHint: .isDirectory), templates: nil,
      environment: ["UNICORD_LOCAL": root.path], home: root)
    let model = MenuModel(
      library: library, now: { Self.day },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    try draw("menu-unreadable", model)
  }

  @Test(arguments: [("menu-bar-glyph", nil), ("menu-bar-timer", ProgressHorn.stillBand)])
  func menuBarGlyph(name: String, lit: Int?) throws {
    let image = ProgressHorn.menuBarImage(lit: lit)
    #expect(image.isTemplate)
    #expect(image.size == NSSize(width: 18, height: 18))
    let windows = OffscreenRenderer.windowCount()
    for appearance in SnapshotAppearance.allCases {
      let ink: Color = appearance == .dark ? .white : .black
      let icon = try OffscreenRenderer.render(
        Image(nsImage: image).renderingMode(.template).foregroundStyle(ink).padding(3),
        appearance: appearance)
      #expect(icon.distinctColors > 1)
      if let folder = ProcessInfo.processInfo.environment["UC_SNAPSHOTS"] {
        let directory = URL(filePath: folder, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try icon.png.write(
          to: directory.appending(path: "\(name)-\(appearance.rawValue).png"))
      }
    }
    #expect(OffscreenRenderer.windowCount() == windows)
  }
}

extension TemplatesModel {
  /// Opens the built-in template `reference`, `<pack>/<name>`, at whatever version the shipped
  /// file has.
  func open(named reference: String) {
    if let template = templates.first(where: { $0.id.hasPrefix(reference + "@") }) {
      open(template.id)
    }
  }
}
