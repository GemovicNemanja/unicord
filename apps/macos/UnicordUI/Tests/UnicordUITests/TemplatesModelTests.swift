import Foundation
import KeelDesign
import KeelDesignConfig
import Synchronization
import Testing
import UnicordFormat
import UnicordService

@testable import UnicordUI

@MainActor @Suite struct TemplatesModelTests {
  func loaded(_ library: MemoryLibrary = MemoryLibrary(templates: Snapshots.templates)) async
    -> TemplatesModel
  {
    let model = TemplatesModel(library: library)
    await model.refresh()
    return model
  }

  @Test func theGalleryListsEachPackInTheLibrarysOrder() async {
    let model = await loaded()
    #expect(model.packs.map(\.title) == ["Health", "Body", "Habits"])
    #expect(model.packs.map(\.templates.count) == [7, 2, 2])
    #expect(model.shown.count == 11 && model.countLine == "11 templates" && !model.filtered)
    #expect(model.sheet == nil)
    let water = model.templates[0]
    #expect(water.presetChips == ["Glass · 250 mL", "Bottle · 500 mL"])
    #expect(model.packLine(water) == "Health · 7 templates")
    #expect(water.params.first?.unit == "mL")
    #expect(water.place == 0 && model.templates.last?.place == 10)
  }

  @Test func packChipsCombineAndClearShowsEveryTemplate() async {
    let model = await loaded()
    model.togglePack("habits")
    #expect(model.shown.map(\.pack) == ["habits", "habits"])
    #expect(model.countLine == "2 of 11 templates" && model.filtered)
    model.togglePack("body")
    #expect(model.shown.map(\.title) == ["Symptoms", "Period", "Daily habit", "Quit or cut down"])
    #expect(model.countLine == "4 of 11 templates")
    model.togglePack("habits")
    #expect(model.chosenPacks == ["body"] && model.shown.count == 2)
    model.query = "period"
    #expect(model.shown.map(\.title) == ["Period"] && model.countLine == "1 of 11 templates")
    model.clear()
    #expect(model.chosenPacks.isEmpty && model.query.isEmpty && !model.filtered)
    #expect(model.shown.count == 11 && model.countLine == "11 templates")
  }

  @Test func aPackWithNoPackFileIsTitledFromItsFolder() async {
    let model = await loaded(
      MemoryLibrary(templates: [
        TemplateSummary(
          id: "learning-and-work/reading@1", pack: "learning-and-work", name: "Reading", summary: ""
        )
      ]))
    #expect(model.packs.first?.title == "Learning and work")
    #expect(model.templates.first?.packTitle == "Learning and work")
  }

  @Test func theSearchKeepsWhatMatchesAndDropsEmptyPacks() async {
    let model = await loaded()
    model.query = "PÉRIOD"
    #expect(model.shown.map(\.title) == ["Period"] && model.countLine == "1 of 11 templates")
    model.query = "goal"
    #expect(model.shown.map(\.title) == ["Water", "Walk"])
    model.query = "habits"
    #expect(model.shown.map(\.pack) == ["habits", "habits"])
    model.query = "nothing like it"
    #expect(model.shown.isEmpty && model.countLine == "0 of 11 templates")
  }

  @Test func aCardOpensInPlaceOfTheGridAndAChipOrTheSearchReturns() async {
    let model = await loaded()
    model.open("health/sleep@1")
    #expect(model.sheet?.template.title == "Sleep")
    model.back()
    #expect(model.sheet == nil)
    model.open("health/sleep@1")
    model.togglePack("health")
    #expect(model.sheet == nil && model.shown.count == 7)
    model.open("health/water@1")
    model.query = "water"
    #expect(model.sheet == nil && model.shown.map(\.title) == ["Water"])
    model.open("health/water@1")
    model.clear()
    #expect(model.sheet == nil)
  }

  @Test func theSheetOpensWithEachDefault() async throws {
    let model = await loaded()
    model.open("habits/daily-habit@1")
    let sheet = try #require(model.sheet)
    #expect(sheet.template.title == "Daily habit")
    #expect(sheet.values == ["name": "", "days_per_week": "7"])
    #expect(sheet.template.params.map(\.required) == [true, false])
    model.open("missing@1")
    #expect(model.sheet?.template.title == "Daily habit")
  }

  @Test func addingCallsTheLibraryWithWhatWasTyped() async throws {
    let library = MemoryLibrary(templates: Snapshots.templates)
    let model = await loaded(library)
    model.open("habits/daily-habit@1")
    model.set("name", to: "  Stretch ")
    model.set("days_per_week", to: "")
    model.add()
    #expect(model.sheet?.busy == true)
    model.add()
    await model.settle()
    #expect(model.sheet == nil)
    #expect(model.added == "Added Daily habit. It’s in Today in the menu.")
    let trackers = await library.snapshot().trackers
    #expect(trackers.map(\.slug) == ["daily-habit"])
    model.open("health/water@1")
    #expect(model.added == nil)
  }

  @Test func aRefusedAddKeepsTheSheetWithTheReason() async throws {
    let library = MemoryLibrary(templates: Snapshots.templates)
    let model = await loaded(library)
    model.open("habits/daily-habit@1")
    model.add()
    await model.settle()
    let sheet = try #require(model.sheet)
    #expect(sheet.error == "Give a value for “Habit”.")
    #expect(!sheet.busy)
    #expect(await library.snapshot().trackers.isEmpty)
  }

  @Test func escapeReturnsToTheGridThenEmptiesTheSearchThenClosesTheWindow() async {
    let model = await loaded()
    model.query = "sleep"
    model.open("health/sleep@1")
    #expect(model.escape())
    #expect(model.sheet == nil && model.query == "sleep")
    #expect(model.escape())
    #expect(model.query.isEmpty)
    #expect(!model.escape())
  }

  @Test func moreOptionsHoldTheSwitchesClosedAndOff() async throws {
    let model = await loaded()
    model.open("health/water@1")
    var sheet = try #require(model.sheet)
    #expect(sheet.template.questions.map(\.label) == ["Daily goal", "Unit"])
    #expect(
      sheet.template.options.map(\.label) == [
        "Count other drinks too", "Track caffeine on its own", "My day starts at 04:00",
        "Show a streak",
      ])
    #expect(sheet.template.options.last?.help?.hasPrefix("Forgiving") == true)
    #expect(!sheet.moreOpen && sheet.values["streak"] == "false" && sheet.values["unit"] == "mL")
    model.toggleMore()
    model.toggle("streak")
    sheet = try #require(model.sheet)
    #expect(sheet.moreOpen && sheet.values["streak"] == "true")
    model.toggle("streak")
    #expect(model.sheet?.values["streak"] == "false")
    model.toggleMore()
    #expect(model.sheet?.moreOpen == false)
    model.open("habits/daily-habit@1")
    #expect(model.sheet?.template.options.isEmpty == true && model.sheet?.moreOpen == false)
  }

  @Test func customizeCopiesAPromptWithTheTemplatesFileAndNoEntries() async throws {
    let folder = URL(filePath: "/Applications/Unicord.app/Contents/Resources/Templates")
    let model = TemplatesModel(
      library: MemoryLibrary(templates: Snapshots.templates), folder: folder)
    await model.refresh()
    #expect(model.customize() == nil)
    model.open("health/water@1")
    #expect(model.sheet?.promptCopied == false)
    let prompt = try #require(model.customize())
    #expect(
      prompt
        == "Make me a Unicord tracker from the built-in template health/water@1, the file "
        + "/Applications/Unicord.app/Contents/Resources/Templates/health/water.md. Ask me what to "
        + "change first, then create it with Unicord’s tools.")
    #expect(model.sheet?.promptCopied == true)
    model.back()
    model.open("health/water@1")
    #expect(model.sheet?.promptCopied == false)
    let bare = await loaded()
    bare.open("habits/quit-or-cut-down@1")
    #expect(bare.customize()?.contains("the file habits/quit-or-cut-down.md.") == true)
  }

  @Test func namedOneTapValuesShowAsTheyAre() {
    func template(_ presets: [String]) -> GalleryTemplate {
      GalleryTemplate(
        id: "a/b@1", title: "B", summary: "", icon: nil, pack: "a", packTitle: "A", params: [],
        presets: presets, examples: [], place: 0)
    }
    #expect(template(["250 mL", "500 mL"]).presetChips == ["+250 mL", "+500 mL"])
    #expect(template(["Slip"]).presetChips == ["Slip"])
    #expect(template([]).file == "a/b.md")
  }

  @Test func numbersShowAndReadThePersonsWay() async throws {
    let library = MemoryLibrary(templates: Snapshots.templates)
    let model = TemplatesModel(library: library, locale: Locale(identifier: "en_US"))
    await model.refresh()
    model.open("health/water@1")
    #expect(model.sheet?.values["daily_goal"] == "2,000")
    #expect(model.typed("2,500", kind: "quantity") == "2500")
    #expect(model.typed("1.5", kind: "quantity") == "1.5")
    #expect(model.typed("2 L", kind: "quantity") == "2 L")
    #expect(model.typed("2,500", kind: "text") == "2,500")
    #expect(model.shown("8h", kind: "duration") == "8h")
    let german = TemplatesModel(library: library, locale: Locale(identifier: "de_DE"))
    #expect(german.shown("2000", kind: "count") == "2.000")
    #expect(german.typed("1,5", kind: "quantity") == "1.5")
    model.open("habits/daily-habit@1")
    #expect(model.sheet?.values["days_per_week"] == "7" && model.sheet?.values["name"] == "")
  }

  @Test func aListIsTypedAsOptionWordsAndAnOptionalValueIsNotRequired() async {
    let model = await loaded()
    #expect(model.typed("Headache, Back pain", kind: "list") == "headache,back_pain")
    var goal = TemplateSummary.Param(name: "goal", label: "Goal weight", kind: "quantity")
    goal.optional = true
    let name = TemplateSummary.Param(name: "name", label: "Habit", kind: "text")
    let params = TemplatesModel.packs([
      TemplateSummary(
        id: "test/one@1", pack: "test", name: "One", summary: "", params: [goal, name])
    ]).first?.templates.first?.params
    #expect(params?.map(\.optional) == [true, false])
    #expect(params?.map(\.required) == [false, true])
  }

  /// A model over the built-in packs and a disposable data folder, and the folder to remove.
  func builtIn() async throws -> (TemplatesModel, URL) {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-templates-\(UUID())", directoryHint: .isDirectory)
    let data = root.appending(path: "data", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
    let library = LibraryFactory.library(
      folder: data, templates: Snapshots.builtIn, environment: ["UNICORD_LOCAL": root.path],
      home: root)
    let model = TemplatesModel(library: library, locale: Locale(identifier: "en_US"))
    await model.refresh()
    return (model, root)
  }

  @Test func presetsStartFromTheirTemplateAndAreNoCardsOfTheirOwn() async throws {
    let (model, root) = try await builtIn()
    defer { try? FileManager.default.removeItem(at: root) }
    #expect(model.templates.count == 17 && model.countLine == "17 templates")
    // Daily habit's 13, Daily questions' 4 and A reading each day's 4, each at its template's
    // place.
    #expect(model.presets.count == 21)
    #expect(
      model.presets.allSatisfy { preset in
        model.templates.contains { $0.id == preset.presetOf && $0.place == preset.place }
      })
    let habit = try #require(model.templates.first { $0.title == "Daily habit" })
    model.open(habit.id)
    let habits = model.presets(of: habit)
    #expect(
      habits.map(\.title) == [
        "Meditation", "Reading", "Journal", "Language practice", "Practise an instrument",
        "Study", "Stretch", "Brush and floss", "Walk the dog", "Tidy up", "Gratitude",
        "Weekly review", "Therapy homework",
      ])
    #expect(habits.allSatisfy { $0.presetOf == habit.id && $0.place == habit.place })
    let meditation = try #require(habits.first)
    model.open(meditation.id)
    #expect(model.sheet?.template.title == "Meditation")
    #expect(
      model.sheet?.values["counts"] == "minutes" && model.sheet?.values["name"] == "Meditation")
    #expect(model.presets(of: meditation).map(\.id) == habits.map(\.id))
    // Its panels go to a new dashboard, the first in the folder.
    #expect(model.sheet?.addsPanels == true && model.panelsTitle == "My trackers")
    model.add()
    await model.settle()
    #expect(model.added == "Added Meditation. It’s in Today in the menu, with its charts.")
    #expect(model.dashboards.map(\.title) == ["My trackers"])
    // The next use adds to it, and one with the switch off writes no panels.
    model.open(habit.id)
    model.set("name", to: "Walk")
    #expect(
      model.sheet?.panelsTo == "my-trackers" && model.panelsTarget == .dashboard("my-trackers"))
    model.togglePanels()
    #expect(model.panelsTarget == .none)
  }

  /// A template with no panels of its own still offers the panel another template links it by,
  /// once that template has a tracker: the setup shows the switch and the use writes the panel.
  @Test func aLinkedPanelFromTheOtherSideIsOffered() async throws {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-links-\(UUID())", directoryHint: .isDirectory)
    defer { try? FileManager.default.removeItem(at: root) }
    let data = root.appending(path: "data", directoryHint: .isDirectory)
    let pack = root.appending(path: "templates/basics", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: pack, withIntermediateDirectories: true)
    func template(_ name: String, _ more: String) -> String {
      "---\nunicord: 1\ntype: template\nname: \(name)\ntitle: \(name.capitalized)\nversion: 1\n"
        + "pack: basics\nof: tracker\ntracker:\n  title: \(name.capitalized)\n"
        + "  value: {kind: count}\nexamples:\n  - \"- 1\"\n  - \"- 2\"\n\(more)---\nCounts.\n"
    }
    try Data(template("daily", "").utf8).write(to: pack.appending(path: "daily.md"))
    let link = "panels:\n  - {chart: line, period: month, trackers: [{template: basics/daily}]}\n"
    try Data(template("hours", link).utf8).write(to: pack.appending(path: "hours.md"))
    let library = LibraryFactory.library(
      folder: data, templates: root.appending(path: "templates"),
      environment: ["UNICORD_LOCAL": root.path], home: root)
    let model = TemplatesModel(library: library, locale: Locale(identifier: "en_US"))
    await model.refresh()
    let daily = try #require(model.templates.first { $0.title == "Daily" })
    #expect(!daily.bringsPanels)
    #expect(try await library.useTemplate("basics/hours", params: [:]) == "hours")
    await model.refresh()
    let offered = try #require(model.templates.first { $0.title == "Daily" })
    #expect(offered.bringsPanels)
    model.open(offered.id)
    #expect(model.sheet?.addsPanels == true && model.panelsTarget == .create(title: "My trackers"))
    model.add()
    await model.settle()
    let written = try String(
      contentsOf: data.appending(path: "dashboards/my-trackers.md"), encoding: .utf8)
    #expect(
      written.contains("\n  - {chart: line, period: month, trackers: [hours, daily]}\n"),
      "\(written)")
  }

  @Test func aSwitchRevealsWhatItNeedsAndOnlyThatIsSent() async throws {
    let (model, root) = try await builtIn()
    defer { try? FileManager.default.removeItem(at: root) }
    let habit = try #require(model.templates.first { $0.title == "Daily habit" })
    #expect(
      habit.questions.map(\.id) == [
        "name", "repeats", "days_per_week", "weekdays", "every_days", "days_per_month", "counts",
        "times_a_day", "minutes", "daily_count",
      ])
    let detail = try #require(habit.options.first { $0.id == "detail" })
    #expect(habit.revealed(by: detail).map(\.id) == ["detail_kind", "detail_words"])
    model.open(habit.id)
    let asked = { model.sheet?.template.asked(model.sheet?.values ?? [:]) ?? [] }
    #expect(asked().contains("repeats") && !asked().contains("days_per_week"))
    #expect(!asked().contains("detail_kind"))
    model.toggle("detail")
    #expect(asked().contains("detail_kind") && !asked().contains("detail_words"))
    model.set("detail_kind", to: "word")
    #expect(asked().contains("detail_words"))
    model.set("repeats", to: "weekdays")
    #expect(asked().contains("weekdays") && !asked().contains("days_per_week"))
    let repeats = try #require(habit.params.first { $0.id == "repeats" })
    #expect(
      repeats.label(of: "every_few_days") == "Every few days" && repeats.label(of: "x") == "x")
    // A value asked under an answer, not a switch, stays among the questions.
    let weight = try #require(model.templates.first { $0.title == "Weight" })
    #expect(weight.questions.map(\.id) == ["unit", "goal_weight", "direction", "band"])
    #expect(
      weight.asked(["goal_weight": "", "direction": "near"]).isDisjoint(with: ["direction", "band"])
    )
    #expect(
      weight.asked(["goal_weight": "70", "direction": "near"]).isSuperset(of: ["direction", "band"])
    )
    // A value whose chain reaches a switch past an answer is asked under that switch.
    let caffeine = try #require(model.templates.first { $0.title == "Caffeine & alcohol" })
    let cutoff = try #require(caffeine.options.first { $0.id == "cutoff" })
    #expect(caffeine.revealed(by: cutoff).map(\.id) == ["cutoff_time"])
    #expect(caffeine.questions.map(\.id) == ["track", "caffeine_limit", "alcohol_limit"])
    #expect(caffeine.questions.first?.label(of: "both") == "Both")
    model.toggle("detail")
    model.set("name", to: "Walk")
    model.add()
    await model.settle()
    #expect(model.sheet == nil)
  }

  @Test func aNumbersFieldEndsWithItsUnitAndItsGoalsPeriod() {
    func param(_ unit: String?, _ period: String?) -> GalleryParam {
      GalleryParam(
        id: "goal", label: "Goal", defaultValue: "1", kind: "quantity", unit: unit, options: [],
        period: period)
    }
    #expect(TemplateSetup.suffix(param("mL", "day")) == "mL a day")
    #expect(TemplateSetup.suffix(param("mg", "week")) == "mg a week")
    #expect(TemplateSetup.suffix(param(nil, "day")) == "a day")
    #expect(TemplateSetup.suffix(param("kg", nil)) == "kg")
    #expect(TemplateSetup.suffix(param(nil, nil)) == nil)
  }

  @Test(arguments: [
    ("sky", DataHue.sky), ("blue", .sky), ("indigo", .violet), ("violet", .violet),
    ("pink", .pink), ("fuchsia", .pink), ("teal", .teal), ("cyan", .teal), ("green", .lime),
    ("lime", .lime),
  ])
  func eachHueFamilyPicksItsNearestHue(name: String, hue: DataHue) {
    #expect(TrackerGlyph.hue(name) == hue)
  }

  @Test(arguments: [
    ("red", DataHue.pink), ("orange", .pink), ("yellow", .lime), ("purple", .violet),
    ("gray", .sky),
  ])
  func aRetiredColourPicksItsFamilysHue(name: String, hue: DataHue) {
    #expect(TrackerGlyph.hue(name) == hue)
  }

  @Test func everyFamilyIsMappedAndNoneTakesARetiredHue() {
    #expect(
      Set(HueFamily.allCases.map(TrackerGlyph.nearest)) == [.sky, .violet, .pink, .teal, .lime])
  }

  @Test(arguments: [nil, "", "magenta", "Sky", " blue", "slate", "amber"])
  func anotherWordTakesItsHueByPlace(name: String?) {
    #expect(TrackerGlyph.hue(name) == nil)
    let tokens = KeelDesign.resolved.tokens(.light)
    let order = tokens.data.hueOrder
    for place in 0..<(order.count + 1) {
      var template = GalleryTemplate(
        id: "a/b@1", title: "B", summary: "", icon: nil, pack: "a", packTitle: "A", params: [],
        presets: [], examples: [], place: place)
      template.color = name
      #expect(template.hue(tokens) == order[place % order.count])
      template.color = "cyan"
      #expect(template.hue(tokens) == .teal)
    }
  }

  @Test func aRefreshKeepsWhatStillExists() async {
    let library = MemoryLibrary(templates: Snapshots.templates)
    let model = TemplatesModel(library: library)
    await model.refresh()
    model.togglePack("habits")
    model.open("habits/quit-or-cut-down@1")
    await model.refresh()
    #expect(model.chosenPacks == ["habits"] && model.sheet?.template.title == "Quit or cut down")
    let empty = TemplatesModel(library: MemoryLibrary())
    await empty.refresh()
    #expect(empty.packs.isEmpty && empty.shown.isEmpty && empty.countLine == "0 templates")
  }

  @Test func moreOptionsSayWhatTheyHold() {
    func option(_ id: String) -> GalleryParam {
      GalleryParam(
        id: id, label: "Show a streak", defaultValue: "false", kind: "check", unit: nil,
        options: [])
    }
    let one = [option("a")]
    #expect(
      TemplateSetup.moreLine(one, values: ["a": "false"], open: false) == "Show a streak, off")
    #expect(TemplateSetup.moreLine(one, values: ["a": "true"], open: false) == "Show a streak, on")
    let four = ["a", "b", "c", "d"].map(option)
    #expect(TemplateSetup.moreLine(four, values: [:], open: false) == "4 switches, all off")
    #expect(TemplateSetup.moreLine(four, values: ["b": "true"], open: false) == "1 of 4 on")
    #expect(TemplateSetup.moreLine(four, values: [:], open: true) == "Turn on only what you need")
  }

  /// The requests a test's previewer was asked.
  final class Requests: Sendable {
    let list = Mutex<[PreviewRequest]>([])
    func withLock<T>(_ body: (inout [PreviewRequest]) -> T) -> T { list.withLock { body(&$0) } }
  }

  /// A model whose previews name the values they were asked with, recording each request.
  func previewed() async -> (TemplatesModel, Requests) {
    let requests = Requests()
    let model = TemplatesModel(
      library: MemoryLibrary(templates: Snapshots.templates),
      preview: { request in
        requests.withLock { $0.append(request) }
        let name = [request.params["name"], request.params["days_per_week"]].compactMap(\.self)
        return TemplatePreview(
          trackers: [
            TrackerToday(
              slug: "one", name: name.joined(separator: " "),
              sensitive: request.template.hasPrefix("health/check-in"),
              today: TodayValue(text: "1", number: 1))
          ],
          dashboards: [], week: [1, nil, 2, 3, nil, 4, 5])
      })
    await model.refresh()
    await model.settle()
    return (model, requests)
  }

  @Test func eachCardIsPreviewedOverAWeekWithAStandInForWhatOnlyThePersonKnows() async throws {
    let (model, requests) = await previewed()
    #expect(model.cards.count == 11 && model.cards["health/water@1"]?.week[1] == nil)
    let habit = try #require(
      requests.withLock { $0 }.first { $0.template.hasPrefix("habits/daily") })
    #expect(
      habit.days == 7 && habit.week
        && habit.params == ["name": "Daily habit", "days_per_week": "7"])
    await model.refresh()
    await model.settle()
    #expect(requests.withLock { $0.count } == 11)
  }

  @Test func thePreviewIsRecomputedAsAnAnswerChanges() async throws {
    let (model, requests) = await previewed()
    model.open("habits/daily-habit@1")
    await model.settle()
    #expect(model.menu?.rows.map(\.title) == ["Daily habit 7"])
    model.set("name", to: "Stretch")
    model.set("days_per_week", to: "5")
    await model.settle()
    #expect(model.menu?.rows.map(\.title) == ["Stretch 5"])
    let last = try #require(requests.withLock { $0.last })
    #expect(last.days == TemplatesModel.previewDays && !last.week && last.dashboard == nil)
    #expect(last.lines == model.sheet?.template.examples)
    model.back()
    #expect(model.menu == nil)
  }

  @Test func aPrivateTemplateIsHiddenUntilItsEyeIsPressed() async throws {
    let (model, _) = await previewed()
    #expect(model.cards["health/check-in@1"]?.sensitive == true)
    #expect(model.cards["health/water@1"]?.sensitive == false)
    model.open("health/check-in@1")
    await model.settle()
    let menu = try #require(model.menu)
    #expect(model.openSensitive && menu.rows.first?.sensitive == true && menu.revealed.isEmpty)
    menu.toggleReveal("one")
    model.set("name", to: "Morning")
    await model.settle()
    #expect(model.menu !== menu && model.menu?.revealed == ["one"])
    model.open("health/water@1")
    await model.settle()
    #expect(!model.openSensitive)
  }

  @Test func thePreviewerComputesATemplateInAFolderItRemoves() async throws {
    let day = Snapshots.busyDay
    let scratch = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: scratch) }
    let previewer = TemplatePreviewer(
      templates: Snapshots.builtIn, zone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      now: { day }, scratch: scratch)
    let request = PreviewRequest(
      template: "health/water", params: [:], lines: ["07:48 500 mL"], days: 7,
      dashboard: "My trackers", week: true)
    let preview = try #require(await previewer.preview(request))
    #expect(preview.trackers.map(\.name) == ["Water"] && !preview.sensitive)
    #expect(preview.week == [1000, 2000, nil, 1500, 2000, nil, 1500])
    #expect(preview.dashboards.map(\.title) == ["My trackers"])
    #expect(preview.dashboards.first?.panels.isEmpty == false)
    #expect(try FileManager.default.contentsOfDirectory(atPath: scratch.path).isEmpty)
    let refused = PreviewRequest(template: "missing/none", params: [:], lines: [], days: 1)
    #expect(await previewer.preview(refused) == nil)
  }

  @Test func trackerIconsAreKeelGlyphsAndNeverLetters() {
    #expect(TrackerGlyph.glyph("circleCheck") == .circleCheck)
    #expect(TrackerGlyph.glyph("circle-check") == .circleCheck)
    #expect(TrackerGlyph.glyph(" contrast ") == .contrast)
    #expect(TrackerGlyph.glyph("droplet") == .droplet)
    #expect(TrackerGlyph.glyph("calendar-dot") == .calendarDot)
    #expect(TrackerGlyph.glyph("sparkles") == TrackerGlyph.fallback)
    #expect(TrackerGlyph.glyph(nil) == TrackerGlyph.fallback)
    #expect(TrackerGlyph.glyph("") == TrackerGlyph.fallback)
  }
}
