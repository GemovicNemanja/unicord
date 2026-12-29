import Foundation
import KeelSettings
import KeelYAML
import UnicordFormat

/// The settings file of a data folder as one read found it (`spec/settings/README.md`, The file
/// and Reading a file): every value it sets, by scope and key, each read by its key's type, and
/// every problem under a `settings_*` code of the format's registry. A line the read refuses keeps
/// the value the last good read gave it, and a file it refuses keeps that whole read.
public struct SettingsRead: Sendable, Equatable {
  /// Where a line sets a value: the top level, `trackers.<tracker>` or `clients.<agent>`.
  public enum Scope: Hashable, Sendable {
    case global
    case tracker(String)
    case agent(String)

    /// The catalogue's name for the scope.
    public var name: String {
      switch self {
      case .global: "global"
      case .tracker: "tracker"
      case .agent: "agent"
      }
    }
  }

  /// The file's name at the root of the data folder.
  public static let file = "unicord.yaml"
  /// The largest file read, in bytes (`spec/settings/README.md`, Limits).
  public static let maxBytes = 256 * 1024

  /// The catalogue `spec/settings/catalogue` holds, compiled in; the tests prove it reads.
  public static let catalogue: SettingsCatalogue? = {
    let files = [
      PackageResources.agents_json, PackageResources.app_json, PackageResources.authoring_json,
      PackageResources.backups_json, PackageResources.data_json, PackageResources.history_json,
      PackageResources.judgement_json, PackageResources.mcp_json, PackageResources.menu_bar_json,
      PackageResources.notifications_json, PackageResources.privacy_json,
      PackageResources.quick_log_json, PackageResources.reminders_json,
      PackageResources.review_json, PackageResources.shortcuts_json, PackageResources.time_json,
      PackageResources.timers_json, PackageResources.units_json, PackageResources.widgets_json,
    ]
    var keys: [SettingsKey] = []
    for file in files {
      guard let section = try? SettingsCatalogue(json: Data(file)) else { return nil }
      keys += section.keys
    }
    return try? SettingsCatalogue(description: "The settings file.", keys: keys)
  }()

  /// Every value the file sets, or keeps from the last good read, by scope and then key.
  public private(set) var values: [Scope: [String: SettingValue]] = [:]
  /// Every problem in file order, each with the line's path in the file as its `part` and, when
  /// one name would do, the name to write as its `fix`.
  public private(set) var problems: [EntryProblem] = []

  /// The read of a folder without the file: every preference takes its default.
  public init() {}

  /// Reads `unicord.yaml` at the root of `folder`. A file that is not a regular file, is larger
  /// than `maxBytes` or cannot be read is refused as a whole; no file reads as `init()`.
  public static func read(folder: URL, after last: SettingsRead?) -> SettingsRead {
    let path = folder.appending(path: file).path
    let manager = FileManager.default
    var isFolder: ObjCBool = false
    guard manager.fileExists(atPath: path, isDirectory: &isFolder) else { return SettingsRead() }
    let size = (try? manager.attributesOfItem(atPath: path))?[.size] as? Int
    guard !isFolder.boolValue, let size, size <= maxBytes, let data = manager.contents(atPath: path)
    else { return refused(after: last) }
    return read(Array(data), after: last)
  }

  /// Reads a settings file's bytes under the format's YAML profile (`spec/format/yaml.md`), after
  /// `last`, the last read made, whose values stand for what this one refuses.
  public static func read(_ written: [UInt8], after last: SettingsRead?) -> SettingsRead {
    let bytes = quotingClocks(written)
    guard written.count <= maxBytes, let catalogue,
      let root = try? FormatYAML.reader.read(bytes, in: 0..<bytes.count),
      let top = entries(root)
    else { return refused(after: last) }
    var read = SettingsRead()
    for entry in top {
      let scope: (String) -> Scope
      switch entry.key {
      case "trackers": scope = Scope.tracker
      case "clients": scope = Scope.agent
      default:
        read.bind(entry, .global, prefix: "", catalogue, last, bytes)
        continue
      }
      guard let named = entries(entry.value) else {
        read.problem("settings_value_invalid", entry.key)
        read.keep(last) { held, _ in held.name == scope("").name }
        continue
      }
      for each in named {
        let prefix = entry.key + "." + each.key + "."
        guard let sections = entries(each.value) else {
          read.problem("settings_value_invalid", String(prefix.dropLast()))
          read.keep(last) { held, _ in held == scope(each.key) }
          continue
        }
        for section in sections {
          read.bind(section, scope(each.key), prefix: prefix, catalogue, last, bytes)
        }
      }
    }
    return read
  }

  /// The bytes with each clock time or span of clock times written as a plain value, after a key,
  /// a sequence's dash or in a key's flow list, quoted (`spec/settings/README.md`, Values). The
  /// format's YAML profile refuses a plain `05:00` and with it the whole file; quoted, it reads as
  /// text and its line is checked by its key's type like any other.
  static func quotingClocks(_ bytes: [UInt8]) -> [UInt8] {
    guard let text = String(validating: bytes, as: UTF8.self), text.contains(":") else {
      return bytes
    }
    let patterns = clockPatterns
    let lines = text.split(separator: "\n", omittingEmptySubsequences: false).map { line in
      var line = String(line)
      for (pattern, scope) in patterns {
        guard scope.firstMatch(in: line, range: NSRange(line.startIndex..., in: line)) != nil
        else { continue }
        line = pattern.stringByReplacingMatches(
          in: line, range: NSRange(line.startIndex..., in: line), withTemplate: "$1\"$2\"")
      }
      return line
    }
    return Array(lines.joined(separator: "\n").utf8)
  }

  /// Each pattern of a plain clock value, with the lines it applies to: a whole value after a key
  /// or a dash, and an item of a flow list after a key.
  static var clockPatterns: [(NSRegularExpression, NSRegularExpression)] {
    let clock = "[0-9]{1,2}:[0-9]{2}(?:-[0-9]{1,2}:[0-9]{2})?"
    let patterns = [
      ("^([ \\t]*(?:[A-Za-z0-9_]+:|-)[ \\t]+)(\(clock))(?=[ \\t]*(?:#|\\r?$))", "."),
      ("([\\[,][ \\t]*)(\(clock))(?=[ \\t]*[,\\]])", "^[ \\t]*[A-Za-z0-9_]+:[ \\t]*\\["),
    ]
    return patterns.compactMap { pattern, scope in
      guard let pattern = try? NSRegularExpression(pattern: pattern),
        let scope = try? NSRegularExpression(pattern: scope)
      else { return nil }
      return (pattern, scope)
    }
  }

  /// A file refused as a whole: the last good read stays in force.
  static func refused(after last: SettingsRead?) -> SettingsRead {
    var read = SettingsRead()
    read.values = last?.values ?? [:]
    read.problem("settings_file_invalid", nil)
    return read
  }

  /// The entries of a mapping, none for an empty document, nil for anything else.
  static func entries(_ node: YAMLNode) -> [YAMLEntry]? {
    switch node.value {
    case .mapping(let entries): entries
    case .null where node.span.isEmpty: []
    default: nil
    }
  }

  /// Reads one section's lines into `scope`, each under its key's type and rules; `prefix` is the
  /// path of the scope's mapping in the file.
  mutating func bind(
    _ section: YAMLEntry, _ scope: Scope, prefix: String, _ catalogue: SettingsCatalogue,
    _ last: SettingsRead?, _ bytes: [UInt8]
  ) {
    let names = catalogue.keys.map(\.name)
    guard let lines = Self.entries(section.value) else {
      let known = catalogue.keys.contains { $0.path.first == section.key }
      problem(known ? "settings_value_invalid" : "settings_key_unknown", prefix + section.key)
      keep(last) { held, name in held == scope && name.hasPrefix(section.key + ".") }
      return
    }
    for line in lines {
      let name = section.key + "." + line.key
      guard let key = catalogue[name] else {
        if let current = catalogue.keys.first(where: { $0.former.contains(name) }) {
          problem("settings_key_former", prefix + name, fix: prefix + current.name)
        } else if case .typo(let nearest) = KeyClass.of(name, allowed: names, reserved: []) {
          problem("settings_key_unknown", prefix + name, fix: prefix + nearest)
        } else {
          problem("settings_key_unknown", prefix + name)
        }
        continue
      }
      guard key.takes(scope.name) else {
        problem("settings_scope_invalid", prefix + name, fix: name)
        continue
      }
      if let value = Self.value(key.type, line.value, bytes), Self.allows(name, value) {
        values[scope, default: [:]][name] = value
      } else {
        problem("settings_value_invalid", prefix + name)
        if let kept = last?.values[scope]?[name] { values[scope, default: [:]][name] = kept }
      }
    }
  }

  /// A line's value by its key's type. A text, an enum value or a list item written without quotes
  /// reads as written, since quoting alone never makes a value wrong (`spec/settings/README.md`,
  /// Values): `width_pt: 368` is the enum value `368`.
  static func value(_ type: SettingType, _ node: YAMLNode, _ bytes: [UInt8]) -> SettingValue? {
    let text = { (node: YAMLNode) -> String? in
      switch node.value {
      case .string(let text): text
      case .integer, .number, .bool: String(decoding: bytes[node.span], as: UTF8.self)
      default: nil
      }
    }
    let read: SettingValue?
    switch (type, node.value) {
    case (.text, _), (.enumeration, _): read = text(node).map(SettingValue.text)
    case (.list, .sequence(let items)):
      let texts = items.compactMap(text)
      read = texts.count == items.count ? .list(texts) : nil
    default: return type.value(of: node.value)
    }
    return read.flatMap { type.admits($0) ? $0 : nil }
  }

  /// The rules a type can't state (`spec/settings/README.md`, Reading a file) that this read
  /// checks: quiet hours start and end at different times.
  static func allows(_ name: String, _ value: SettingValue) -> Bool {
    guard name == "notifications.quiet_hours", case .text(let hours) = value else { return true }
    let ends = hours.split(separator: "-")
    return ends.count != 2 || ends[0] != ends[1]
  }

  /// Keeps the last good read's values that `held` names, for lines this read refuses together.
  mutating func keep(_ last: SettingsRead?, _ held: (Scope, String) -> Bool) {
    for (scope, keys) in last?.values ?? [:] {
      for (name, value) in keys where held(scope, name) {
        values[scope, default: [:]][name] = value
      }
    }
  }

  mutating func problem(_ code: String, _ path: String?, fix: String? = nil) {
    problems.append(EntryProblem(code, part: path, fix: fix))
  }
}
