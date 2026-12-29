import Foundation
import KeelMacEdge
import Testing
import UnicordMCP
import UnicordService

@testable import UnicordUI

/// A random source that gives the same numbers in the same order, so two folders written the same
/// way get the same device and the same entry ids.
struct Seeded: RandomNumberGenerator, Sendable {
  var state: UInt64 = 7
  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var z = state
    z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
    return z ^ (z >> 31)
  }
}

/// A disposable data and local folder under the temporary directory, read as of `day`.
@MainActor struct QuickLogFolder {
  let root = FileManager.default.temporaryDirectory.appending(
    path: "unicord-ui-quick-log-\(UUID())", directoryHint: .isDirectory)
  /// Wednesday 16 December 2026 at 14:20 in the test zone, the "Menu Busy" artboard's day.
  nonisolated static let day = Snapshots.busyDay
  nonisolated static let zone = TimeZone(identifier: "Europe/Belgrade") ?? .gmt

  init() throws {
    for folder in ["data/trackers", "local"] {
      try FileManager.default.createDirectory(
        at: root.appending(path: folder), withIntermediateDirectories: true)
    }
  }

  /// The library as of `date`; `seeded`, its random numbers come in a fixed order, so two folders
  /// written alike are alike byte for byte.
  func library(_ date: Date = Self.day, seeded: Bool = false) throws -> FolderLibrary {
    let clock = { @Sendable in Int(date.timeIntervalSince1970 * 1000) }
    let data = root.appending(path: "data")
    let local = root.appending(path: "local")
    return seeded
      ? try FolderLibrary(
        data: data, local: local, templates: Snapshots.builtIn, zone: "Europe/Belgrade",
        clock: clock, random: Seeded())
      : try FolderLibrary(
        data: data, local: local, templates: Snapshots.builtIn, zone: "Europe/Belgrade",
        clock: clock, random: SystemRandomNumberGenerator())
  }

  func model(seeded: Bool = false) throws -> QuickLogModel {
    QuickLogModel(
      library: try library(seeded: seeded), now: { Self.day }, timeZone: Self.zone,
      locale: Locale(identifier: "en_GB"))
  }

  /// Uses each built-in template, then logs its lines on the days back they name.
  func use(_ templates: [(String, [String: String])], lines: [(String, Int, String)] = [])
    async throws
  {
    for (template, params) in templates {
      _ = try await library(Self.day.addingTimeInterval(-10 * 86_400)).useTemplate(
        template, params: params)
    }
    for (tracker, back, line) in lines {
      let logged = try await library(Self.day.addingTimeInterval(-Double(back) * 86_400))
        .record(tracker: tracker, line: line)
      if case .refused(let error, _) = logged { Issue.record("\(tracker): \(line): \(error)") }
    }
  }

  /// Every log file of `tracker`'s, by path, with its bytes.
  func logs(_ tracker: String) throws -> [String: String] {
    let folder = root.appending(path: "data/trackers/\(tracker)")
    let names = try FileManager.default.contentsOfDirectory(atPath: folder.path)
    return try Dictionary(
      uniqueKeysWithValues: names.map {
        ($0, try String(contentsOf: folder.appending(path: $0), encoding: .utf8))
      })
  }

  func remove() { try? FileManager.default.removeItem(at: root) }
}

@MainActor @Suite(.serialized) struct QuickLogModelTests {
  @Test func picksATrackerByItsFirstWord() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use(
      [("health/water", [:]), ("health/mood", [:]), ("health/sleep", [:])],
      lines: [("mood", 2, "21:00 4")])
    let model = try folder.model()
    await model.refresh()
    model.open()
    #expect(model.picking && model.sections.map(\.id) == ["due", "recent"])
    #expect(model.sections.first?.title == "Due today · 2")
    #expect(model.sections.last?.rows.map(\.line) == ["Last Mon 14 Dec"])
    #expect(model.highlighted == "sleep")
    model.move(-1)
    #expect(model.highlighted == "mood")
    model.query = "sl"
    #expect(model.matches.map(\.slug) == ["sleep"] && model.highlighted == "sleep")
    model.choose("sleep")
    #expect(model.query == "sleep " && model.chosen?.slug == "sleep" && model.session)
    model.query = "nothing"
    #expect(model.sections.isEmpty && model.highlighted == nil)
  }

  @Test func oneLineFillsTheFormAndTheFormWritesTheLineBack() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use([("health/water", ["other_drinks": "true"]), ("health/mood", [:])])
    let model = try folder.model()
    await model.refresh()
    model.query = "water 250 green tea"
    #expect(model.chosen?.slug == "water" && model.form?.value == "250")
    #expect(model.form?.note == "green tea")
    #expect(model.line == "14:20 250 mL // green tea" && model.whenLine == "today at 14:20")
    #expect(model.summary == "+250 mL Water")
    #expect(model.controls.map(\.id) == ["value", "drink"])
    #expect(model.controls.first?.label == "Amount")
    model.set("drink", to: "tea")
    model.set("value", to: "500")
    #expect(model.query == "water 500 mL drink=tea // green tea" && model.value("value") == "500")
    model.move(1)
    #expect(model.chosen?.slug == "mood" && model.query.hasPrefix("mood 500"))
    model.query = "mood 4 #calm"
    let points = try #require(model.controls.first?.points)
    #expect(points.map(\.value) == ["1", "2", "3", "4", "5"])
    #expect(points.map(\.label) == ["awful", "bad", "okay", "good", "great"])
    #expect(model.controls.map(\.label) == ["Rating", "Energy"] && model.form?.tags == ["#calm"])
  }

  @Test func aSessionTakesItsSpanAndNoClock() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use([("health/sleep", [:])])
    let model = try folder.model()
    await model.refresh()
    model.open(tracker: "sleep")
    model.setSpan(start: "23:40")
    model.setSpan(end: "07:05")
    #expect(model.query == "sleep 23:40..07:05" && model.line == "23:40..07:05")
    #expect(model.span == ("23:40", "07:05"))
    #expect(model.controls.map(\.id) == ["rested"])
    var written: Bool?
    model.log { written = $0 }
    await model.settle()
    #expect(written == true && model.query == "sleep ")
    #expect(model.outcome?.failed == false && model.outcome?.text.contains("23:40..") == true)
  }

  @Test func aRefusedValueShowsUnderItsFieldWithItsFix() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use([("health/water", [:])])
    let model = try folder.model()
    await model.refresh()
    model.query = "water 500ml"
    var written: Bool?
    model.log { written = $0 }
    await model.settle()
    #expect(written == false && model.outcome?.failed == true)
    let problem = try #require(model.problems("value").first)
    #expect(problem.code == "value_unit_glued" && problem.fix == "500 mL")
    #expect(model.problems(nil).isEmpty)
    model.useFix(problem)
    #expect(model.query == "water 500 mL" && model.outcome == nil)
    model.log()
    await model.settle()
    let logs = try folder.logs("water").values.joined()
    #expect(logs.contains("- 14:20 500 mL ^"))
  }

  @Test func repeatLastCopiesTheLatestEntryWithoutItsTime() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use(
      [("health/exercise", [:])],
      lines: [("exercise", 3, "07:00 30m activity=walk"), ("exercise", 2, "18:30 1h activity=run")]
    )
    let model = try folder.model()
    await model.refresh()
    model.open(tracker: "exercise")
    #expect(model.repeatOffered && model.prefilledLine == nil)
    model.repeatLast()
    #expect(model.query == "exercise 1h activity=run")
    #expect(model.prefilledLine == "Prefilled from Monday 14 Dec")
    #expect(model.repeatOffered)
    model.set("value", to: "45m")
    #expect(model.prefilled == nil && !model.repeatOffered)
    #expect(model.controls.first?.field.presets == ["15m", "30m", "1h"])
  }

  /// The form, given each kind's value through its control, writes the same bytes as
  /// `entry_record` given the line an agent would write.
  @Test func theFormLogsWhatEntryRecordLogsForEveryKind() async throws {
    let definition = """
      ---
      unicord: 1
      type: tracker
      id: "00000000-0000-4000-8000-0000000000aa"
      name: kinds
      value: {kind: quantity, dimension: volume, unit: mL}
      fields:
        reps: {kind: count}
        length: {kind: duration}
        effort: {kind: scale, min: 1, max: 5}
        pick: {kind: choice, options: [a, b]}
        places: {kind: choice, options: [home, work], multiple: true}
        place: {kind: text}
        flag: {kind: check}
        at: {kind: time}
        day_of: {kind: date}
        span: {kind: range, of: {kind: count}}
      ---

      """
    let cases: [(String, String, String)] = [
      ("value", "250 mL", "14:20 250 mL"), ("reps", "3", "14:20 reps=3"),
      ("length", "45m", "14:20 length=45m"), ("effort", "4", "14:20 effort=4"),
      ("pick", "b", "14:20 pick=b"), ("places", "home,work", "14:20 places=home,work"),
      ("place", "the park", "14:20 place=\"the park\""), ("flag", "true", "14:20 flag=true"),
      ("at", "07:30", "14:20 at=07:30"), ("day_of", "2026-12-01", "14:20 day_of=2026-12-01"),
      ("span", "2..5", "14:20 span=2..5"),
    ]
    let form = try QuickLogFolder()
    let agent = try QuickLogFolder()
    defer {
      form.remove()
      agent.remove()
    }
    for folder in [form, agent] {
      try Data(definition.utf8).write(to: folder.root.appending(path: "data/trackers/kinds.md"))
    }
    let model = try form.model(seeded: true)
    await model.refresh()
    let operations = Operations(library: try agent.library(seeded: true))
    for (field, value, line) in cases {
      model.open(tracker: "kinds")
      model.set(field, to: value)
      #expect(model.line == line, "\(field)")
      var written: Bool?
      model.log { written = $0 }
      await model.settle()
      #expect(written == true, "\(field): \(String(describing: model.outcome))")
      let answer = await operations.entryRecord([EntryInput(tracker: "kinds", line: line)])
      #expect(answer.value?.first?.written != nil, "\(field): \(answer.json)")
    }
    let logs = try form.logs("kinds")
    let agents = try agent.logs("kinds")
    #expect(!logs.isEmpty && logs == agents)
  }

  @Test func theShortcutFollowsTheSettingsWrittenForm() throws {
    #expect(
      QuickLogShortcut.hotKey("cmd+shift+l")
        == HotKey(key: .letter("l"), modifiers: [.command, .shift]))
    #expect(
      QuickLogShortcut.hotKey("ctrl+option+space")
        == HotKey(key: .space, modifiers: [.control, .option]))
    #expect(QuickLogShortcut.hotKey("cmd+f5") == HotKey(key: .function(5), modifiers: .command))
    #expect(QuickLogShortcut.hotKey("cmd+7") == HotKey(key: .digit(7), modifiers: .command))
    for refused in ["none", "l", "cmd+", "cmd+cmd+l", "hyper+l", "cmd+f21", "cmd+ll", "cmd+f05"] {
      #expect(QuickLogShortcut.hotKey(refused) == nil, "\(refused)")
    }
    let registrar = StandInHotKeys()
    let host = QuickLogHost(library: MemoryLibrary(), registrar: registrar)
    #expect(host.follow(shortcut: "cmd+shift+l") == .registered)
    #expect(registrar.chords.count == 1 && !host.isOpen)
    #expect(host.follow(shortcut: "cmd+shift+l") == .unchanged)
    #expect(host.follow(shortcut: "cmd+f13") == .unsupported)
    #expect(host.follow(shortcut: "none") == .cleared && registrar.chords.isEmpty)
  }
}

extension QuickLogModelTests {
  @Test func theFormOffersUnitsPresetsTagsAndASessionsDays() async throws {
    let folder = try QuickLogFolder()
    defer { folder.remove() }
    try await folder.use([("health/water", [:]), ("health/mood", [:]), ("health/sleep", [:])])
    let model = try folder.model()
    await model.refresh()
    model.open(tracker: "water")
    model.set("value", to: "500")
    #expect(model.query == "water 500 mL" && model.unit("value") == "mL")
    let value = try #require(model.chosen?.schema?.value)
    #expect(value.units.first == "mL" && value.units.contains("L"))
    model.setUnit("value", to: "L")
    #expect(model.query == "water 500 L" && model.value("value") == "500")
    model.setUnit("value", to: "mL")
    #expect(value.presets == ["250 mL", "500 mL"])
    #expect(model.presetLabel("value", "250 mL") == "+250")
    model.usePreset("value", "250 mL")
    #expect(model.query == "water 750 mL")
    #expect(model.noteShown && !model.tagsShown && model.readAs == nil)
    model.query = "water 250 green tea"
    #expect(model.readAs == ["water → Water", "green tea → note"])
    model.query = "mood 4"
    #expect(model.tagsShown && model.tagsOpen && !model.noteShown)
    model.addTag("#calm")
    model.addTag("two words")
    #expect(model.query == "mood 4 #calm")
    model.query = "sleep 23:40..07:05"
    #expect(model.spanLength == "7h 25m" && !model.noteShown)
    #expect(model.spanDays?.start == "Wed 16 Dec" && model.spanDays?.end == "Thu 17 Dec")
    #expect(model.readAs == ["sleep → Sleep", "23:40..07:05 → 7h 25m"])
    #expect(model.summary == "Sleep 7h 25m · Wed 23:40 to Thu 07:05")
    model.query = "mood 4 #calm"
    #expect(model.summary == "Mood 4 of 5 · Good · #calm")
  }

  @Test func aDiagnosticSaysItsPartItsMessageAndItsFix() {
    let diagnostic = EntryDiagnostic(
      code: "value_unit_glued", message: "A space belongs between a number and its unit.",
      severity: .error, part: "500ml", fix: "500 mL")
    #expect(
      QuickLogForm.sentence(diagnostic)
        == "“500ml” A space belongs between a number and its unit. Did you mean 500 mL?")
  }
}

/// Registers nothing with the system: it keeps the chord it is given.
@MainActor final class StandInHotKeys: HotKeyRegistering {
  var chords: [HotKeyChord] = []
  func register(_ chord: HotKeyChord, pressed: @escaping @MainActor () -> Void) -> Bool {
    chords = [chord]
    return true
  }
  func unregister() { chords = [] }
}
