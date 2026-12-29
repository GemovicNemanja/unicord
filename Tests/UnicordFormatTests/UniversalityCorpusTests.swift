import Foundation
import KeelFixtures
import Testing

@testable import UnicordFormat

// The universality corpus (spec/format/README.md, Universality cases): every stress-test case is in
// its slice's manifest with a grade, every round of grading gives the counts the retest and the
// frontier rounds reported, and every case written out has a data folder whose files load through
// the schema bind without a diagnostic, and numbered checks whose probes name the folder's trackers
// and entries. Whether the engine computes what the probes expect is the engine's test, not this
// one.
@Suite struct UniversalityCorpusTests {
  /// Each slice's manifest and how many cases it holds.
  static let slices = [
    ("c1", 32), ("c2", 32), ("e1", 32), ("e2", 32), ("n1", 34), ("n2", 34), ("s1", 34),
    ("s2", 34), ("g", 40),
  ]

  /// The rounds of grading, oldest first, each with how many cases are YES with the core, with the
  /// second layer and with every reserved name, and how many are BLOCKED at any phase.
  static let rounds = [
    ("retest", [183, 215, 282, 0]), ("frontier-1", [187, 226, 302, 0]),
    ("frontier-2", [187, 226, 304, 0]),
  ]

  /// Cases whose folder and checks are still to be written. The change that writes a case's
  /// folder takes its name out and lowers `ceiling` to the new count, so the list only shrinks;
  /// it goes once it is empty.
  static let casesToCome = """
    c1-13 c2-01 c2-02 c2-03 c2-04 c2-05 c2-06 c2-07 c2-08 c2-09 c2-10 c2-11 c2-12 c2-13 c2-14
    c2-15 c2-16 c2-17 c2-18 c2-19 c2-20 c2-21 c2-22 c2-23 c2-24 c2-25 c2-26 c2-27 c2-28 c2-29
    c2-30 c2-31 c2-32 e1-01 e1-02 e1-03 e1-04 e1-05 e1-06 e1-07 e1-08 e1-09 e1-10 e1-11 e1-12
    e1-13 e1-14 e1-15 e1-16 e1-17 e1-18 e1-19 e1-20 e1-21 e1-22 e1-23 e1-24 e1-25 e1-26 e1-27
    e1-28 e1-29 e1-30 e1-31 e1-32 e2-01 e2-02 e2-03 e2-04 e2-05 e2-06 e2-07 e2-08 e2-09 e2-10
    e2-11 e2-12 e2-13 e2-14 e2-15 e2-16 e2-17 e2-18 e2-19 e2-20 e2-21 e2-22 e2-23 e2-24 e2-25
    e2-26 e2-27 e2-28 e2-29 e2-30 e2-31 e2-32 n1-01 n1-02 n1-03 n1-04 n1-05 n1-06 n1-07 n1-08
    n1-09 n1-10 n1-11 n1-12 n1-13 n1-14 n1-15 n1-16 n1-17 n1-18 n1-19 n1-20 n1-21 n1-22 n1-23
    n1-24 n1-25 n1-26 n1-27 n1-28 n1-29 n1-30 n1-31 n1-32 n1-33 n1-34 n2-01 n2-02 n2-03 n2-04
    n2-05 n2-06 n2-07 n2-08 n2-09 n2-10 n2-11 n2-12 n2-13 n2-14 n2-15 n2-16 n2-17 n2-18 n2-19
    n2-20 n2-21 n2-22 n2-23 n2-24 n2-25 n2-26 n2-27 n2-28 n2-29 n2-30 n2-31 n2-32 n2-33 n2-34
    s1-01 s1-02 s1-03 s1-04 s1-05 s1-06 s1-07 s1-08 s1-09 s1-10 s1-11 s1-12 s1-13 s1-14 s1-15
    s1-16 s1-17 s1-18 s1-19 s1-20 s1-21 s1-22 s1-23 s1-24 s1-25 s1-26 s1-27 s1-28 s1-29 s1-30
    s1-31 s1-32 s1-33 s1-34 s2-01 s2-02 s2-03 s2-04 s2-05 s2-06 s2-07 s2-08 s2-09 s2-10 s2-11
    s2-12 s2-13 s2-14 s2-15 s2-16 s2-17 s2-18 s2-19 s2-20 s2-21 s2-22 s2-23 s2-24 s2-25 s2-26
    s2-27 s2-28 s2-29 s2-30 s2-31 s2-32 s2-33 s2-34 g-01 g-02 g-03 g-04 g-05 g-06 g-07 g-08 g-09
    g-10 g-11 g-12 g-13 g-14 g-15 g-16 g-17 g-18 g-19 g-20 g-21 g-22 g-23 g-24 g-25 g-26 g-27 g-28
    g-29 g-30 g-31 g-32 g-33 g-34 g-35 g-36 g-37 g-38 g-39 g-40
    """.split(whereSeparator: \.isWhitespace).map(String.init)
  static let ceiling = 273

  static let members: Set = [
    "name", "covers", "folder", "clock", "checks", "earlier", "round", "expected",
  ]
  static let words: Set = ["yes", "partial", "blocked"]
  static let phases = ["core", "second_layer", "v1x"]

  static func manifests() throws -> [Manifest] {
    let spec = try SpecFolder.enclosing()
    return try slices.map { try spec.manifest(area: "format", group: "universality-\($0.0)") }
  }

  /// Every case of every slice, as the manifests write it.
  static func documents() throws -> [JSONValue] {
    try manifests().flatMap { $0.document["cases"]?.array ?? [] }
  }

  static func written() throws -> [Case] {
    try manifests().flatMap(\.cases).filter { $0["folder"] != nil }
  }

  @Test func everySliceHoldsItsCases() throws {
    var names: Set<String> = []
    for ((slice, count), manifest) in zip(Self.slices, try Self.manifests()) {
      let cases = manifest.document["cases"]?.array ?? []
      #expect(cases.count == count, "universality-\(slice)")
      for item in cases {
        let name = try need(item["name"]?.string, "a name")
        #expect(name.hasPrefix("\(slice)-"), "\(name) is in universality-\(slice)")
        #expect(names.insert(name).inserted, "\(name) is in two slices")
        let own = Set((item.object ?? [:]).keys)
        #expect(own.isSubset(of: Self.members), "\(name): \(own.subtracting(Self.members))")
      }
    }
    #expect(names.count == 304)
  }

  @Test func eachRoundGivesItsCounts() throws {
    let cases = try Self.documents()
    let order = Self.rounds.map(\.0)
    var grades: [String: [String: [String]]] = [:]
    for item in cases {
      let name = try need(item["name"]?.string, "a name")
      let graded = (item["earlier"]?.array ?? []) + [item]
      var last = -1
      for (index, entry) in graded.enumerated() {
        let round = try need(entry["round"]?.string, "\(name): a round")
        let position = try need(order.firstIndex(of: round), "\(name): round \(round)")
        #expect(position > last, "\(name): rounds out of order")
        last = position
        let grade = index == graded.count - 1 ? entry["expected"] : entry
        let words = try Self.phases.map { try need(grade?[$0]?.string, "\(name): \($0)") }
        #expect(words.allSatisfy(Self.words.contains), "\(name): \(words)")
        grades[name, default: [:]][round] = words
      }
      #expect(grades[name]?["retest"] != nil, "\(name) has no retest grade")
    }
    for (index, (round, counts)) in Self.rounds.enumerated() {
      var yes = [0, 0, 0]
      var blocked = 0
      for name in grades.keys {
        let byRound = grades[name] ?? [:]
        let words = order[...index].reversed().lazy.compactMap { byRound[$0] }.first ?? []
        for (phase, word) in words.enumerated() where word == "yes" { yes[phase] += 1 }
        if words.contains("blocked") { blocked += 1 }
      }
      #expect(yes + [blocked] == counts, "after \(round)")
    }
  }

  @Test func casesToComeAreTheCasesWithoutAFolder() throws {
    let pending = try Self.documents().filter { $0["folder"] == nil }.compactMap(\.["name"]?.string)
    #expect(Self.casesToCome == Self.casesToCome.sorted { Self.order($0) < Self.order($1) })
    #expect(Set(Self.casesToCome).count == Self.casesToCome.count)
    #expect(Set(Self.casesToCome) == Set(pending))
    #expect(Self.casesToCome.count <= Self.ceiling)
    let spec = try SpecFolder.enclosing()
    for name in Self.casesToCome {
      let folder = spec.path("format/fixtures/files/universality/\(name)").path
      #expect(!FileManager.default.fileExists(atPath: folder), "\(name) has a folder")
    }
  }

  @Test(arguments: try written())
  func eachWrittenCaseReadsAndNamesWhatItChecks(_ item: Case) throws {
    let folder = try need(item["folder"]?.string, "folder")
    #expect(folder == "files/universality/\(item.name)")
    let root = try SpecFolder.enclosing().path("format/fixtures/\(folder)")
    let files = try FileManager.default.subpathsOfDirectory(atPath: root.path).filter {
      $0.hasSuffix(".md")
    }
    #expect(!files.isEmpty)
    var logs: [String: [String: Int]] = [:]
    for file in files.sorted() {
      let bytes = [UInt8](try Data(contentsOf: root.appendingPathComponent(file)))
      let loaded = FileLoader.load(bytes, file: file)
      let read = loaded.read
      #expect(
        loaded.diagnostics.isEmpty,
        "\(item.name)/\(file): \(loaded.diagnostics.map { "\($0.code.rawValue)@\($0.pointer ?? "")" })"
      )
      #expect(loaded.status == .kept, "\(item.name)/\(file) is \(loaded.status)")
      #expect(read.frontmatter != nil, "\(item.name)/\(file) has no frontmatter")
      let parts = file.split(separator: "/")
      if parts.count == 3, parts[0] == "trackers", let body = read.body {
        let text = String(decoding: bytes[body], as: UTF8.self)
        logs[String(parts[1]), default: [:]].merge(Self.lines(in: text)) { $0 + $1 }
      }
    }
    #expect(item["clock"]?["now"]?.string != nil && item["clock"]?["zone"]?.string != nil)
    let checks = try need(item["checks"]?.array, "checks")
    #expect(checks.compactMap { $0["check"]?.integer } == Array(1...checks.count))
    for check in checks {
      let probes = check["probes"]?.array ?? []
      #expect(!probes.isEmpty || check["passes_from"] != nil, "\(item.name): a check, no probe")
      for probe in probes {
        let query = try need(probe["query"], "\(item.name): a query")
        #expect(probe["expected"] != nil, "\(item.name): a probe without expected")
        guard let tracker = query["tracker"]?.string else { continue }
        let path = root.appendingPathComponent("trackers/\(tracker).md").path
        #expect(FileManager.default.fileExists(atPath: path), "\(item.name): no \(tracker)")
        let points = query["points"]?.array ?? []
        for reference in ([query["entry"]] + points.map { $0["entry"] }).compactMap(\.?.string) {
          let parts = reference.split(separator: "#")
          let count = logs[tracker]?[String(parts[0])] ?? 0
          #expect(Int(parts[1]) ?? 0 <= count, "\(item.name): \(tracker) \(reference)")
        }
      }
    }
  }

  @Test func linesAreCountedUnderTheirHeadings() {
    let body = """
      ## 2026-12-07 Mon

      - 9812 ^a
        ```yaml
        - x
        ```
      - 1 ^b

      ## 2026-12-08 Tue

      """
    #expect(Self.lines(in: body) == ["2026-12-07": 2, "2026-12-08": 0])
  }

  /// How many entry lines each heading of a log body holds, by the heading's date.
  static func lines(in body: String) -> [String: Int] {
    var counts: [String: Int] = [:]
    var date: String?
    for line in body.split(separator: "\n", omittingEmptySubsequences: false) {
      if line.hasPrefix("## ") {
        let heading = String(line.dropFirst(3).prefix(10))
        date = heading
        counts[heading, default: 0] += 0
      } else if line.hasPrefix("- "), let date {
        counts[date, default: 0] += 1
      }
    }
    return counts
  }

  /// A case name's place in the stress test's order: its slice, then its number.
  static func order(_ name: String) -> (Int, Int) {
    let parts = name.split(separator: "-")
    let slice = slices.firstIndex { $0.0 == parts.first.map(String.init) } ?? slices.count
    return (slice, Int(parts.last ?? "") ?? 0)
  }
}
