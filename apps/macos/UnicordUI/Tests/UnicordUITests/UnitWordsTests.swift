import Foundation
import Testing
import UnicordService

@testable import UnicordUI

/// Units read the way people write them on every surface that shows a value, "fl oz" and "°C"
/// for the registry's `fl_oz_us` and `degC`, and an option nothing labels reads as a name; the
/// files keep the IDs.
@MainActor struct UnitWordsTests {
  static let repository = URL(filePath: #filePath).deletingLastPathComponent()
    .appending(path: "../../../../..", directoryHint: .isDirectory).standardized
  static let sources = repository.appending(path: "apps/macos/UnicordUI/Sources/UnicordUI")

  let words = PanelWords(
    locale: Locale(identifier: "en_US"),
    calendar: {
      var calendar = Calendar(identifier: .gregorian)
      calendar.timeZone = TimeZone(identifier: "Europe/Belgrade") ?? .gmt
      return calendar
    }())

  /// `text` with its non-breaking spaces read as spaces.
  static func plain(_ text: String?) -> String? { text?.replacing("\u{00A0}", with: " ") }

  static func json(_ url: URL) throws -> [String: Any] {
    try #require(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
  }

  // MARK: - The catalog

  @Test func everyRegistryUnitHasWordsAndNothingElseDoes() throws {
    let registry = try Self.json(Self.repository.appending(path: "spec/format/units.json"))
    let units = try #require(registry["units"] as? [[String: Any]]).compactMap {
      $0["id"] as? String
    }
    let catalog = try Self.json(Self.sources.appending(path: "Resources/Units.xcstrings"))
    let strings = try #require(catalog["strings"] as? [String: [String: Any]])
    #expect(Set(strings.keys) == Set(units))
    for (id, entry) in strings {
      let english = (entry["localizations"] as? [String: Any])?["en"] as? [String: Any]
      let value = (english?["stringUnit"] as? [String: Any])?["value"] as? String
      #expect(value?.isEmpty == false, "\(id) has no words")
      #expect(value?.contains("'") == false, "\(id) uses a straight apostrophe")
    }
  }

  @Test func aUnitReadsAsPeopleWriteIt() {
    #expect(Self.plain(UnitWords.word("fl_oz_us")) == "fl oz")
    #expect(Self.plain(UnitWords.word("fl_oz_uk")) == "fl oz (UK)")
    #expect(UnitWords.word("fl_oz_us") == "fl\u{00A0}oz")
    #expect(UnitWords.word("degC") == "°C" && UnitWords.word("degF") == "°F")
    #expect(UnitWords.word("Wh") == "Wh" && UnitWords.word("inch") == "in")
    // An ID that reads well, a prefixed unit and one no registry lists read as written.
    #expect(UnitWords.word("kg") == "kg" && UnitWords.word("mL") == "mL")
    #expect(UnitWords.word("glass") == "glass" && UnitWords.word("steps") == "steps")
    // Each unit of an expression reads in words.
    #expect(Self.plain(UnitWords.word("fl_oz_us/d")) == "fl oz/d")
    #expect(UnitWords.word("degC/h") == "°C/h" && UnitWords.word("min/km") == "min/km")
    #expect(UnitWords.word("kg/m^2") == "kg/m^2")
  }

  @Test func writtenAmountsReadTheirUnitsInWords() {
    #expect(Self.plain(UnitWords.amounts(in: "Glass · 8 fl_oz_us")) == "Glass · 8 fl oz")
    #expect(Self.plain(UnitWords.amounts(in: "≥ 64 fl_oz_us / day")) == "≥ 64 fl oz / day")
    #expect(UnitWords.amounts(in: "≥ 8 entries / day") == "≥ 8 entries / day")
    #expect(UnitWords.amounts(in: "36.6 degC") == "36.6 °C")
    #expect(UnitWords.amounts(in: "+250") == "+250" && UnitWords.amounts(in: "Slip") == "Slip")
  }

  @Test func anOptionNothingLabelsReadsAsAName() {
    #expect(OptionWords.name("first_thing") == "First thing")
    #expect(OptionWords.name("v60") == "V60" && OptionWords.name("in range") == "In range")
  }

  // MARK: - The menu's Today line

  static func water(_ unit: String, value: Double, target: Double) -> TrackerToday {
    func amount(_ number: Double) -> TodayValue {
      TodayValue(text: "\(number) \(unit)", number: number, unit: unit)
    }
    return TrackerToday(
      slug: "water", name: "Water",
      today: amount(value),
      goal: GoalToday(
        name: "daily", label: "≥ \(Int(target)) \(unit) / day", fraction: value / target,
        state: .open, value: amount(value), target: amount(target),
        remaining: amount(target - value), comparator: "at_least", period: "day"),
      actions: [ActionSummary(id: "glass", label: "Glass · 8 \(unit)", oneTap: true)])
  }

  @Test func theMenuLineShowsMillilitresAndFluidOunces() {
    let locale = Locale(identifier: "en_US")
    let millilitres = MenuModel.row(
      Self.water("mL", value: 750, target: 2000), place: 0, locale: locale)
    #expect(millilitres.lines.map(Self.plain) == ["750 of 2,000 mL · 1,250 mL left"])
    let ounces = MenuModel.row(
      Self.water("fl_oz_us", value: 24.9, target: 64), place: 0, locale: locale)
    #expect(ounces.lines.map(Self.plain) == ["24.9 of 64 fl oz · 39.1 fl oz left"])
    #expect(ounces.actions.map { Self.plain($0.title) } == ["Glass · 8 fl oz"])
    // Without its numbers, the goal's own words read their unit too.
    var unknown = Self.water("fl_oz_us", value: 24.9, target: 64)
    unknown.goal?.state = .uncertain
    unknown.goals = unknown.goal.map { [$0] } ?? []
    #expect(
      MenuModel.row(unknown, place: 0, locale: locale).lines.map(Self.plain)
        == ["24.9 fl oz · No data · ≥ 64 fl oz / day"])
  }

  @Test func theMenuLineShowsDegreesCelsius() {
    func degrees(_ number: Double) -> TodayValue {
      TodayValue(text: "\(number) degC", number: number, unit: "degC")
    }
    let temperature = TrackerToday(
      slug: "temperature", name: "Temperature", today: degrees(37.2),
      goal: GoalToday(
        name: "usual", label: "≤ 37 degC / day", fraction: nil, state: .open,
        value: degrees(37.2), target: degrees(37), comparator: "at_most", period: "day",
        level: true))
    let row = MenuModel.row(temperature, place: 0, locale: Locale(identifier: "en_US"))
    #expect(row.lines.map(Self.plain) == ["37.2 °C today · 0.2 °C above goal"])
  }

  // MARK: - A chart card's number

  static func tile(_ unit: String, value: Double) -> PanelToday {
    var panel = PanelToday(
      tracker: "t", title: "T", chart: "number", period: "rolling", days: 7,
      first: "2026-12-10", last: "2026-12-16")
    (panel.unit, panel.value, panel.daysWithData) = (unit, value, 7)
    return panel
  }

  @Test func aChartCardsNumberShowsItsUnitInWords() {
    #expect(
      words.number(Self.tile("mL", value: 1820))
        == .number(value: "1,820", unit: "mL", caption: nil))
    #expect(
      words.number(Self.tile("fl_oz_us", value: 61.5))
        == .number(value: "61.5", unit: "fl\u{00A0}oz", caption: nil))
    #expect(
      words.number(Self.tile("degC", value: 36.8))
        == .number(value: "36.8", unit: "°C", caption: nil))
    // A goal's words and the average say it the same way.
    var bars = Self.tile("fl_oz_us", value: 61.5)
    (bars.chart, bars.line) = ("bars", true)
    bars.goal = PanelToday.Goal(name: "daily", comparator: "at_least", target: 64)
    (bars.summary.closed, bars.summary.withData, bars.summary.mean) = (6, 5, 58.25)
    #expect(Self.plain(words.detail(bars)) == "goal 64 fl oz")
    #expect(Self.plain(words.summary(bars)) == "Average 58.25 fl oz · 5 of 6 days")
    // A metric's number keeps its own unit, in words.
    var metric = Self.tile("degC", value: 0)
    metric.text = TodayValue(text: "-0.4 degC", number: -0.4, unit: "degC")
    #expect(words.number(metric) == .number(value: "-0.4", unit: "°C", caption: nil))
  }

  @Test func aQuerysGroupsReadAsNamesAndItsCellsInWords() throws {
    typealias Table = PanelToday.Table
    let table = Table(
      source: "entries", group: "When",
      columns: [Table.Column(id: "average", label: "Average", stat: "mean", unit: "degC")],
      rows: [
        Table.Row(key: "first_thing", size: 3, values: [36.9]),
        Table.Row(key: "bedtime", size: 2, values: [36.5]),
      ], elements: 5)
    #expect(
      words.query(table, chart: "table")
        == .table(
          header: ["When", "Average"],
          rows: [["First thing", "36.9\u{00A0}°C"], ["Bedtime", "36.5\u{00A0}°C"]]))
    var stacked = Self.tile("g", value: 0)
    stacked.groups = try JSONDecoder().decode(
      [PanelToday.Group].self,
      from: Data(#"[{"name": "eaten_out", "values": [1]}, {"name": "(none)", "values": [1]}]"#.utf8)
    )
    guard case .stacked(_, let groups) = words.stacked(stacked) else {
      Issue.record("not stacked")
      return
    }
    #expect(groups == ["Eaten out", "Other"])
  }

  // MARK: - The Templates window

  @Test func theTemplatesWindowShowsMillilitresAndFluidOunces() {
    func param(_ unit: String) -> GalleryParam {
      GalleryParam(
        id: "goal", label: "Daily goal", defaultValue: "64", kind: "quantity", unit: unit,
        options: [], period: "day")
    }
    #expect(TemplateSetup.suffix(param("mL")) == "mL a day")
    #expect(Self.plain(TemplateSetup.suffix(param("fl_oz_us"))) == "fl oz a day")
    #expect(TemplateSetup.suffix(param("degC")) == "°C a day")
    let water = GalleryTemplate(
      id: "health/water@5", title: "Water", summary: "", icon: nil, pack: "health",
      packTitle: "Health", params: [param("fl_oz_us")],
      presets: ["Glass · 8 fl_oz_us", "Bottle · 16.9 fl_oz_us", "12 fl_oz_us"], examples: [],
      place: 0)
    #expect(
      water.presetChips.map(Self.plain)
        == ["Glass · 8 fl oz", "Bottle · 16.9 fl oz", "+12 fl oz"])
  }
}
