import AppKit
import Foundation
import KeelDesign
import KeelSnapshots
import SwiftUI
import Testing
import UnicordService

@testable import UnicordUI

/// The quick-log panel as the quick-log artboards draw it, over trackers made from the built-in
/// templates in a disposable folder and read at the "Menu Busy" artboard's day.
@MainActor @Suite(.serialized) struct QuickLogSnapshots {
  typealias Shots = Snapshots

  /// 23:25 on the "Menu Busy" artboard's day, the time the quick-log artboards are drawn at.
  nonisolated static let time = Snapshots.busyDay.addingTimeInterval(9 * 3600 + 5 * 60)

  /// The trackers the quick-log artboards draw, as plain definitions in a disposable folder, with
  /// the entries that give their numbers: Water from its built-in template with a 2,500 mL goal
  /// and 2,330 mL today, Reading at 2h 13m of 3h this week, a Mood due today, Deep work, Strength
  /// last logged on Monday, Meditate done today, Protein at 118 of 131 g and a sensitive Sleep.
  func folder() async throws -> QuickLogFolder {
    let folder = try QuickLogFolder()
    let definitions: [(String, String)] = [
      (
        "reading",
        """
        title: Reading
        icon: file
        color: purple
        value: {kind: duration}
        fields:
          book: {kind: text, label: Book}
        goals:
          weekly: [{from: "2026-11-01", period: week, at_least: "3h"}]
        """
      ),
      (
        "mood",
        """
        title: Mood
        icon: smile
        color: green
        value: {kind: scale, min: 1, max: 5, labels: [awful, low, okay, good, great]}
        fields:
          energy: {kind: scale, min: 1, max: 5, label: Energy}
        entry_tags: {open: true}
        goals:
          daily: [{from: "2026-11-01", period: day, measure: entries, at_least: 1}]
        """
      ),
      ("deep-work", "title: Deep work\nicon: recent\ncolor: red\ntiming: session"),
      ("strength", "title: Strength\nicon: flame\ncolor: orange\nvalue: {kind: count}"),
      ("meditate", "title: Meditate\nicon: checkSquare\ncolor: teal\nvalue: {kind: check}"),
      (
        "protein",
        """
        title: Protein
        icon: cup
        color: orange
        value: {kind: quantity, dimension: mass, unit: g}
        goals:
          daily: [{from: "2026-11-01", period: day, at_least: "131 g"}]
        """
      ),
      (
        "sleep",
        """
        title: Sleep
        icon: crescent
        sensitivity: sensitive
        timing: session
        day: {attribute_to: end}
        """
      ),
    ]
    for (index, (name, keys)) in definitions.enumerated() {
      let text = """
        ---
        unicord: 1
        type: tracker
        id: "00000000-0000-4000-8000-0000000001\(String(format: "%02d", index))"
        name: \(name)
        \(keys)
        ---

        """
      try Data(text.utf8).write(to: folder.root.appending(path: "data/trackers/\(name).md"))
    }
    try await folder.use(
      [("health/water", ["daily_goal": "2500"])],
      lines: [
        ("water", 0, "08:00 500 mL"), ("water", 0, "10:30 330 mL"), ("water", 0, "13:00 500 mL"),
        ("water", 0, "16:00 500 mL"), ("water", 0, "19:30 500 mL"),
        ("reading", 2, "21:00 1h"), ("reading", 1, "21:30 1h13m"),
        ("strength", 2, "18:00 5"), ("meditate", 0, "07:00 done"),
        ("protein", 0, "08:00 40 g"), ("protein", 0, "13:00 78 g"),
      ])
    return folder
  }

  /// Draws the panel as `name` in light and dark over Keel's backdrop, after `setup`.
  func draw(_ name: String, _ setup: (QuickLogModel) async -> Void) async throws {
    let folder = try await folder()
    defer { folder.remove() }
    let model = QuickLogModel(
      library: try folder.library(Self.time), now: { Self.time }, timeZone: QuickLogFolder.zone,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    model.open()
    await setup(model)
    let windows = OffscreenRenderer.windowCount()
    for appearance in SnapshotAppearance.allCases {
      let panel = QuickLogPanel(model: model, effects: QuickLogEffects()).keelDesign()
      let size = NSHostingView(rootView: panel).fittingSize
      let tokens = KeelDesign.resolved.tokens(appearance == .dark ? .dark : .light)
      let backdrop = try #require(
        Backdrop(
          size: CGSize(
            width: size.width + 2 * Shots.margin, height: size.height + 2 * Shots.margin),
          blur: tokens.glass.backdropBlur, saturation: tokens.glass.backdropSaturation))
      let view = BackdropStage(backdrop) { panel.padding(Shots.margin) }.keelDesign()
      // The renderer leaves out a text field's text: each field draws itself over its place.
      let host = OffscreenRenderer.host(view, appearance: appearance)
      let image = try Shots.withFields(try OffscreenRenderer.draw(host), of: host)
      #expect(image.pixelsWide > 0 && image.distinctColors > 2)
      if let directory = ProcessInfo.processInfo.environment["UC_SNAPSHOTS"] {
        let folder = URL(filePath: directory, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try image.png.write(to: folder.appending(path: "\(name)-\(appearance.rawValue).png"))
      }
    }
    #expect(OffscreenRenderer.windowCount() == windows)
  }

  @Test func quickLogPickTracker() async throws {
    try await draw("quick-log-pick-tracker") { _ in }
  }

  @Test func quickLogQuantity() async throws {
    try await draw("quick-log-quantity") { $0.query = "water 500" }
  }

  @Test func quickLogOneLineParse() async throws {
    try await draw("quick-log-one-line-parse") { $0.query = "sleep 23:40..07:05" }
  }

  @Test func quickLogValueError() async throws {
    try await draw("quick-log-value-error") { model in
      model.query = "reading 1h3o"
      model.log()
      await model.settle()
    }
  }

  @Test func quickLogScaleMood() async throws {
    try await draw("quick-log-scale-mood") { $0.query = "mood 4 #calm" }
  }

  @Test func quickLogRepeatLast() async throws {
    try await draw("quick-log-repeat-last") { model in
      model.choose("reading")
      model.repeatLast()
    }
  }
}
