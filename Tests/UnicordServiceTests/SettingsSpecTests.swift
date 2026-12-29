import Foundation
import KeelFixtures
import Testing

/// The catalogue keys whose honouring code has not merged: the spec is ahead of the code
/// (AGENTS.md §6). Each key leaves this list in the pull request that adds the test its catalogue
/// entry names, and the check below fails until it does.
let settingsKeysAheadOfCode: Set<String> = [
  "agents.access",
  "agents.access_to_sensitive",
  "agents.define",
  "agents.max_entries_per_call",
  "agents.past_begins_after_hours",
  "agents.review",
  "app.check_for_updates",
  "app.open_at_login",
  "authoring.add_to_menu_dashboard",
  "authoring.log_period",
  "authoring.review",
  "authoring.streaks",
  "backups.daily_snapshots",
  "backups.keep_daily",
  "backups.keep_monthly",
  "backups.keep_weekly",
  "data.adopt_hand_lines",
  "history.keep_days",
  "judgement.consistency_half_life",
  "mcp.enabled",
  "menu_bar.badge_for",
  "menu_bar.dashboard",
  "menu_bar.icon",
  "menu_bar.recent_entries",
  "menu_bar.today_max_rows",
  "menu_bar.width_pt",
  "notifications.quiet_hours",
  "privacy.blur_sensitive",
  "privacy.sensitive_in_widgets",
  "quick_log.undo_seconds",
  "reminders.enabled",
  "reminders.repeat_minutes",
  "reminders.skip_when",
  "reminders.times",
  "review.pending_counts_toward_goals",
  "shortcuts.quick_log",
  "time.clock",
  "timers.max_open_hours",
  "units.energy",
  "units.length",
  "units.mass",
  "units.system",
  "units.volume",
  "widgets.stale_after_hours",
]

@Suite struct SettingsSpecTests {
  @Test func catalogueTemplateSchemaAndTestsAgree() throws {
    let spec = try Self.repositorySpec()
    #expect(!spec.catalogue.isEmpty)
    let problems = spec.problems()
    #expect(problems.isEmpty, "\(problems.joined(separator: "\n"))")
  }

  @Test func plantedSpecAgrees() throws {
    #expect(try Planted.spec().problems() == [])
  }

  @Test func keyWithNeitherTestNorListIsRefused() throws {
    var spec = try Planted.spec()
    spec.aheadOfCode = []
    #expect(
      spec.problems().contains {
        $0.hasPrefix("sample.level: no test named sampleLevelIsHonoured exists")
      })
  }

  @Test func listedKeyWhoseTestExistsIsRefused() throws {
    var spec = try Planted.spec()
    spec.testNames.insert("sampleLevelIsHonoured")
    #expect(
      spec.problems().contains {
        $0.hasPrefix("sample.level: its test sampleLevelIsHonoured exists; remove the key")
      })
  }

  @Test func listedKeyOutsideTheCatalogueIsRefused() throws {
    var spec = try Planted.spec()
    spec.aheadOfCode.insert("sample.gone")
    #expect(
      spec.problems().contains {
        $0.contains("names sample.gone, which the catalogue does not hold")
      })
  }

  @Test func templateDefaultOtherThanTheCatalogueIsRefused() throws {
    var spec = try Planted.spec()
    spec.template = spec.template.replacingOccurrences(
      of: "  enabled: true", with: "  enabled: false")
    #expect(spec.problems().contains { $0.hasPrefix("unicord.yaml: sample.enabled is false") })
  }

  @Test func templateCommentOtherThanTheCatalogueIsRefused() throws {
    var spec = try Planted.spec()
    spec.template = spec.template.replacingOccurrences(
      of: "  # You can also set it for one tracker, under trackers.\n", with: "")
    #expect(
      spec.problems().contains { $0.hasPrefix("unicord.yaml: the comment above sample.enabled") })
  }

  @Test func templateMissingOrReorderedKeysAreRefused() throws {
    var missing = try Planted.spec()
    missing.template = missing.template.replacingOccurrences(of: "  level: low\n", with: "")
    #expect(
      missing.problems().contains { $0.hasPrefix("unicord.yaml: sample writes [\"enabled\"]") })

    var reordered = try Planted.spec()
    let blocks = reordered.template.components(separatedBy: "\n\n")
    let enabled = blocks[1].replacingOccurrences(of: "sample:\n", with: "")
    reordered.template = [blocks[0], "sample:\n" + blocks[2], enabled, blocks[3]]
      .joined(separator: "\n\n")
    #expect(
      reordered.problems().contains {
        $0.hasPrefix("unicord.yaml: sample writes [\"level\", \"enabled\"]")
      })
  }

  @Test func templateLineOverEightyColumnsIsRefused() throws {
    var spec = try Planted.spec()
    spec.template += "# " + String(repeating: "x", count: 80) + "\n"
    #expect(spec.problems().contains { $0.hasSuffix("over 80 columns") })
  }

  @Test func localeKeyNeedsTheRegionDefaultLine() throws {
    var spec = try Planted.spec()
    spec.localeKeys = ["sample.enabled"]
    #expect(
      spec.problems().contains { $0.hasPrefix("unicord.yaml: the comment above sample.enabled") })
    spec.template = spec.template.replacingOccurrences(
      of: "  # Default true: it helps.",
      with: "  # Default from your Mac's region when this file was made (true): it helps.")
    #expect(spec.problems() == [])
  }

  @Test func schemaDefinitionOtherThanTheCatalogueIsRefused() throws {
    var spec = try Planted.spec()
    spec.schema = spec.schema.setting(.bool(false), at: ["$defs", "sample.enabled", "default"])
    #expect(
      spec.problems().contains {
        $0 == "settings.schema.json: $defs/sample.enabled differs from what the catalogue gives"
      })
  }

  @Test func schemaScopeWithAKeyItDoesNotTakeIsRefused() throws {
    var spec = try Planted.spec()
    spec.schema = spec.schema.setting(
      .object(["$ref": .string("#/$defs/sample.level")]),
      at: ["$defs", "tracker-scope", "properties", "sample", "properties", "level"])
    #expect(
      spec.problems().contains {
        $0 == "settings.schema.json: $defs/tracker-scope differs from what the catalogue gives"
      })
  }

  @Test func schemaWithoutAScopeSectionIsRefused() throws {
    var spec = try Planted.spec()
    spec.schema = spec.schema.setting(.object([:]), at: ["properties", "clients"])
    #expect(
      spec.problems().contains {
        $0.hasPrefix("settings.schema.json: properties/clients is not a map of")
      })
  }

  @Test func catalogueDefaultItsTypeRefusesIsRefused() throws {
    var spec = try Planted.spec()
    let catalogue = Planted.catalogue.replacingOccurrences(
      of: "\"default\": \"low\"", with: "\"default\": \"middle\"")
    spec.catalogue = [("sample", try JSONValue.parse(catalogue))]
    #expect(
      spec.problems().contains {
        $0 == "catalogue/sample.json: sample.level has a default its type refuses"
      })
  }

  @Test func catalogueScopeOutsideTheThreeIsRefused() throws {
    var spec = try Planted.spec()
    let catalogue = Planted.catalogue.replacingOccurrences(
      of: "[\"global\", \"agent\"]", with: "[\"global\", \"device\"]")
    spec.catalogue = [("sample", try JSONValue.parse(catalogue))]
    #expect(
      spec.problems().contains { $0.hasPrefix("catalogue/sample.json: sample.level has scopes") })
  }

  @Test func valuesFitTheirTypes() throws {
    let time = try JSONValue.parse(
      #"{ "kind": "text", "maxLength": 5, "pattern": "^([01][0-9]|2[0-3]):[0-5][0-9]$" }"#)
    #expect(SettingsSpec.value(.string("04:00"), fits: time))
    #expect(!SettingsSpec.value(.string("24:00"), fits: time))
    let count = try JSONValue.parse(#"{ "kind": "integer", "minimum": 0, "maximum": 20 }"#)
    #expect(SettingsSpec.value(.integer(6), fits: count))
    #expect(!SettingsSpec.value(.integer(21), fits: count))
    #expect(!SettingsSpec.value(.number(1.5), fits: count))
    #expect(!SettingsSpec.value(.bool(true), fits: count))
    let list = try JSONValue.parse(
      #"{ "kind": "list", "items": { "kind": "enum", "values": ["a", "b"] }, "maxItems": 2 }"#)
    #expect(SettingsSpec.value(.array([.string("a")]), fits: list))
    #expect(!SettingsSpec.value(.array([.string("c")]), fits: list))
    #expect(!SettingsSpec.value(.array([.string("a"), .string("b"), .string("a")]), fits: list))
  }

  @Test func valuesWriteAsTheTemplateWritesThem() throws {
    let text = try JSONValue.parse(#"{ "kind": "text" }"#)
    let width = try JSONValue.parse(#"{ "kind": "enum", "values": ["368", "440"] }"#)
    let times = try JSONValue.parse(#"{ "kind": "list", "items": { "kind": "text" } }"#)
    #expect(SettingsSpec.yamlText(.string("none"), text) == "none")
    #expect(SettingsSpec.yamlText(.string("04:00"), text) == "\"04:00\"")
    #expect(SettingsSpec.yamlText(.string("368"), width) == "368")
    #expect(SettingsSpec.yamlText(.array([.string("20:00")]), times) == "[\"20:00\"]")
    #expect(
      SettingsSpec.yamlText(.integer(400), try JSONValue.parse(#"{ "kind": "integer" }"#)) == "400")
    #expect(SettingsSpec.schemaValue(.string("368"), width) == .integer(368))
    #expect(SettingsSpec.schemaValue(.string("04:00"), text) == .string("04:00"))
  }

  @Test func jsonKeepsBooleansApartFromNumbers() throws {
    #expect(
      try JSONValue.parse("[true, 1, \"1\", null]")
        == .array([.bool(true), .integer(1), .string("1"), .null]))
  }

  @Test func numbersReadTheSameWhetherIntegralOrNot() throws {
    #expect(try JSONValue.parse("[2, 2.5]").array?.compactMap(\.number) == [2, 2.5])
    #expect(JSONValue.string("2").number == nil)
    #expect(JSONValue.bool(true).number == nil)
  }

  // MARK: Reading the repository

  static func repositorySpec() throws -> SettingsSpec {
    let spec = try SpecFolder.enclosing()
    let files = try FileManager.default.contentsOfDirectory(
      atPath: spec.path("settings/catalogue").path
    ).filter { $0.hasSuffix(".json") }.sorted()
    var catalogue: [(section: String, document: JSONValue)] = []
    for file in files {
      catalogue.append(
        (String(file.dropLast(".json".count)), try spec.json("settings/catalogue/\(file)")))
    }
    let repository = spec.url.deletingLastPathComponent()
    return SettingsSpec(
      catalogue: catalogue,
      template: try spec.text("settings/unicord.yaml"),
      schema: try spec.json("settings/settings.schema.json"),
      localeKeys: localeKeys(try spec.text("settings/README.md")),
      testNames: try functionNames(
        under: ["Tests", "apps"].map { repository.appendingPathComponent($0) }),
      aheadOfCode: settingsKeysAheadOfCode)
  }

  /// The keys in the README's locale defaults table.
  static func localeKeys(_ readme: String) -> Set<String> {
    var keys: Set<String> = []
    var inSection = false
    for line in readme.split(separator: "\n").map(String.init) {
      if line.hasPrefix("## ") { inSection = line == "## Locale defaults" }
      if inSection, let key = SettingsSpec.captures(line, "^\\| `([a-z_.]+)` \\|")?.first {
        keys.insert(key)
      }
    }
    return keys
  }

  /// Every function declared in the Swift sources under the given folders, skipping hidden and
  /// build folders.
  static func functionNames(under folders: [URL]) throws -> Set<String> {
    var names: Set<String> = []
    for folder in folders where FileManager.default.fileExists(atPath: folder.path) {
      // Hidden items are skipped by the enumerator: skipDescendants() after a hidden file such as
      // Tests/.swift-format would skip the folder enumerated next.
      guard
        let walk = FileManager.default.enumerator(
          at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
      else { continue }
      for case let url as URL in walk {
        if url.lastPathComponent == "build" {
          walk.skipDescendants()
          continue
        }
        guard url.pathExtension == "swift" else { continue }
        let source = try String(contentsOf: url, encoding: .utf8)
        let regex = try NSRegularExpression(pattern: "\\bfunc\\s+([A-Za-z_][A-Za-z0-9_]*)")
        for match in regex.matches(in: source, range: NSRange(source.startIndex..., in: source)) {
          if let range = Range(match.range(at: 1), in: source) {
            names.insert(String(source[range]))
          }
        }
      }
    }
    return names
  }
}

/// A small spec that agrees with itself: one preference a tracker may set, and one protected key
/// an agent may set, whose code has not merged.
private enum Planted {
  static let catalogue = """
    {
      "formatVersion": 1,
      "description": "A planted section.",
      "keys": [
        {
          "key": "sample.enabled", "class": "preference", "combine": "most_specific",
          "type": { "kind": "boolean" }, "default": true, "scopes": ["global", "tracker"],
          "comment": { "what": "Whether it is on.", "example": "false, to turn it off.", "why": "it helps." },
          "test": "sampleEnabledIsHonoured"
        },
        {
          "key": "sample.level", "class": "protected", "combine": "strictest",
          "type": { "kind": "enum", "values": ["low", "high"] }, "default": "low", "stricter": ["low", "high"],
          "scopes": ["global", "agent"],
          "comment": { "what": "How far it goes.", "example": "high, to go further.", "why": "less is safer." },
          "test": "sampleLevelIsHonoured"
        }
      ]
    }
    """

  static let template = """
    # A planted settings file.

    sample:
      # Whether it is on.
      # You can also set it for one tracker, under trackers.
      # Example: false, to turn it off.
      # Default true: it helps.
      enabled: true

      # How far it goes.
      # You can also set it for one agent, under clients.
      # Example: high, to go further.
      # Default low: less is safer.
      # Protected: a stricter value takes effect when you save; a looser one waits
      # until you allow it in Unicord.
      level: low

    # Overrides go under trackers and clients.

    """

  static let schema = """
    {
      "type": "object",
      "additionalProperties": false,
      "properties": {
        "sample": { "type": "object", "additionalProperties": false, "properties": {
          "enabled": { "$ref": "#/$defs/sample.enabled" }, "level": { "$ref": "#/$defs/sample.level" } } },
        "trackers": { "type": "object", "additionalProperties": { "$ref": "#/$defs/tracker-scope" } },
        "clients": { "type": "object", "additionalProperties": { "$ref": "#/$defs/agent-scope" } }
      },
      "$defs": {
        "sample.enabled": { "description": "Whether it is on.", "type": "boolean", "default": true },
        "sample.level": { "description": "How far it goes.", "enum": ["low", "high"], "default": "low" },
        "tracker-scope": { "type": "object", "additionalProperties": false, "properties": {
          "sample": { "type": "object", "additionalProperties": false, "properties": {
            "enabled": { "$ref": "#/$defs/sample.enabled" } } } } },
        "agent-scope": { "type": "object", "additionalProperties": false, "properties": {
          "sample": { "type": "object", "additionalProperties": false, "properties": {
            "level": { "$ref": "#/$defs/sample.level" } } } } }
      }
    }
    """

  static func spec() throws -> SettingsSpec {
    SettingsSpec(
      catalogue: [("sample", try JSONValue.parse(catalogue))],
      template: template,
      schema: try JSONValue.parse(schema),
      localeKeys: [],
      testNames: ["sampleEnabledIsHonoured"],
      aheadOfCode: ["sample.level"])
  }
}

extension JSONValue {
  /// This value with the member at the path replaced, creating objects along the way.
  func setting(_ value: JSONValue, at path: [String]) -> JSONValue {
    guard let member = path.first else { return value }
    var members = object ?? [:]
    members[member] = (members[member] ?? .object([:])).setting(value, at: Array(path.dropFirst()))
    return .object(members)
  }
}
