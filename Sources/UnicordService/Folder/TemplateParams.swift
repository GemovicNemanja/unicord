import Foundation
import UnicordEngine
import UnicordFormat

/// A value given on use, checked against its param's field spec before it is bound
/// (`spec/format/template.md`, Params; `fields.md`, Kinds). A value that does not fit is refused
/// with `invalidArguments` naming the param, so nothing is written.
enum TemplateParam {
  /// The bidirectional controls: the marks, the embeddings and overrides, and the isolates.
  static let bidiControls: Set<UInt32> = [
    0x061C, 0x200E, 0x200F, 0x202A, 0x202B, 0x202C, 0x202D, 0x202E, 0x2066, 0x2067, 0x2068, 0x2069,
  ]

  /// The value to bind: the given text, or for a quantity in the param's own unit its number.
  /// A quantity converts through `units`: the template's own units, then the built-in ones.
  static func checked(
    _ given: String, name: String, spec: Value, units: UnitRegistry = .builtIn,
    valueUnit: String? = nil
  ) throws(LibraryError) -> String {
    let kind = spec["kind"]?.string ?? "text"
    // A line break, a control character other than a tab, or a bidirectional control could
    // change what the written file says, or how it reads, from what was given.
    guard
      !given.contains(where: \.isNewline),
      !given.unicodeScalars.contains(where: { scalar in
        (scalar.properties.generalCategory == .control && scalar != "\t")
          || Self.bidiControls.contains(scalar.value)
      })
    else { throw .invalidArguments(name) }
    switch kind {
    case "count":
      guard whole(given), let number = Double(given) else { throw .invalidArguments(name) }
      try bounded(number, name: name, spec: spec)
      return given
    case "scale":
      guard let number = Reading.decimal(given) else { throw .invalidArguments(name) }
      try bounded(number, name: name, spec: spec)
      return given
    case "quantity":
      return try quantity(given, name: name, spec: spec, units: units, valueUnit: valueUnit)
    case "duration":
      guard Reading.seconds(given) != nil else { throw .invalidArguments(name) }
      return given
    case "time":
      guard clock(given) else { throw .invalidArguments(name) }
      return given
    case "date":
      guard Day(given) != nil else { throw .invalidArguments(name) }
      return given
    case "check", "boolean":
      guard given == "true" || given == "false" else { throw .invalidArguments(name) }
      return given
    case "list":
      return try list(given, name: name, spec: spec)
    case "choice":
      let options = spec["options"]?.items?.compactMap {
        $0.string ?? $0.number.map(Display.number)
      }
      if let options, !options.contains(given) { throw .invalidArguments(name) }
      guard optionWord(given) else { throw .invalidArguments(name) }
      return given
    default:
      if let most = spec["max_length"]?.integer, given.unicodeScalars.count > most {
        throw .invalidArguments(name)
      }
      return given
    }
  }

  /// The dimensions `spec/format/units.md` names (Dimensions).
  static let dimensions: Set = [
    "amount", "angle", "count", "currency", "current", "dimensionless", "information", "length",
    "level", "luminous", "mass", "temperature", "time",
  ]

  /// Whether `unit` is of one of the dimensions `declared` names: a base dimension,
  /// `dimensionless`, or `count`, whose named counts are each their own. A declaration naming
  /// none, or a name the format does not define, such as `volume`, is not judged here.
  static func fits(_ unit: UnitRegistry.Unit, _ declared: Value?) -> Bool {
    let names = declared.flatMap { $0.items?.compactMap(\.string) ?? $0.string.map { [$0] } }
    guard let names, !names.isEmpty, names.allSatisfy(dimensions.contains) else { return true }
    return names.contains { name in
      switch name {
      case "dimensionless": unit.dimension.isEmpty
      case "count":
        unit.dimension.count == 1 && unit.dimension.keys.first?.hasPrefix("count") == true
      default: unit.dimension == [name: 1]
      }
    }
  }

  /// A list's members, each checked against its `of` and written back separated by commas, a
  /// member with a space or a comma quoted (`spec/format/fields.md`, list).
  static func list(_ given: String, name: String, spec: Value) throws(LibraryError) -> String {
    guard let members = members(given), let of = spec["of"], !members.isEmpty else {
      throw .invalidArguments(name)
    }
    if let least = spec["min_items"]?.integer, members.count < least {
      throw .invalidArguments(name)
    }
    if let most = spec["max_items"]?.integer, members.count > most {
      throw .invalidArguments(name)
    }
    var written: [String] = []
    for member in members {
      let value = try checked(member, name: name, spec: of)
      written.append(value.contains { $0 == " " || $0 == "," } ? "\"\(value)\"" : value)
    }
    return written.joined(separator: ",")
  }

  /// The members of a list written on a line, `a,b,"c d"`, each without the spaces around it;
  /// nil when a quote is left open or a member is empty.
  static func members(_ text: String) -> [String]? {
    var members: [String] = []
    var current = ""
    var quoted = false
    for character in text {
      if character == "\"" {
        quoted.toggle()
      } else if character == ",", !quoted {
        members.append(current.trimmingCharacters(in: .whitespaces))
        current = ""
      } else {
        current.append(character)
      }
    }
    members.append(current.trimmingCharacters(in: .whitespaces))
    guard !quoted, !members.contains(where: \.isEmpty) else { return nil }
    return members
  }

  /// A bare number is in the param's unit; a number with a unit is converted to the param's unit
  /// (`2 L` is 2000 on a param in mL), and on a param that declares only a dimension it is kept
  /// whole once its unit is known. A unit that does not convert is refused.
  static func quantity(
    _ given: String, name: String, spec: Value, units: UnitRegistry = .builtIn,
    valueUnit: String? = nil
  ) throws(LibraryError) -> String {
    let parts = given.split(separator: " ", omittingEmptySubsequences: true).map(String.init)
    guard (1...2).contains(parts.count), let number = Reading.decimal(parts[0]) else {
      throw .invalidArguments(name)
    }
    let unit = spec["unit"]?.string
    if parts.count == 1 {
      // A plain decimal is a dimensionless quantity's whole value (`spec/format/fields.md`).
      guard unit != nil || spec["dimension"]?.string == "dimensionless" else {
        throw .invalidArguments(name)
      }
      try bounded(number, name: name, spec: spec)
      return parts[0]
    }
    if let unit {
      guard let converted = units.convert(number, from: parts[1], to: unit) else {
        throw .invalidArguments(name)
      }
      try bounded(converted, name: name, spec: spec)
      return Display.number(converted)
    }
    if spec["dimension"]?.string == "dimensionless" {
      // A dimensionless param stands for a number in the tracker value's unit, such as a range
      // of its readings: a quantity in that unit, or one that converts to it, is written as that
      // number, and any other unit, known or not, is refused. Such a number may be a width as
      // well as a reading, so a unit whose scale has an offset converts to no other.
      guard let valueUnit else { throw .invalidArguments(name) }
      let converted: Double
      if parts[1] == valueUnit {
        converted = number
      } else {
        guard let source = units.resolve(parts[1]), let target = units.resolve(valueUnit),
          source.offset == 0, target.offset == 0,
          let value = units.convert(number, from: source, to: target)
        else { throw .invalidArguments(name) }
        converted = value
      }
      try bounded(converted, name: name, spec: spec)
      return Display.number(converted)
    }
    try bounded(number, name: name, spec: spec)
    // A unit the registry knows takes its spelling, and must be of a dimension the param
    // declares; another may be a file's own unit.
    if let known = units.resolve(parts[1]) {
      guard fits(known, spec["dimension"]) else { throw .invalidArguments(name) }
      return parts[0] + " " + known.id
    }
    let word = parts[1].unicodeScalars
    guard
      word.allSatisfy({
        $0.properties.isAlphabetic || "/%^·*0123456789_".unicodeScalars.contains($0)
      })
    else { throw .invalidArguments(name) }
    return parts[0] + " " + parts[1]
  }

  static func bounded(_ number: Double, name: String, spec: Value) throws(LibraryError) {
    if let low = spec["min"]?.number, number < low { throw .invalidArguments(name) }
    if let high = spec["max"]?.number, number > high { throw .invalidArguments(name) }
  }

  static func whole(_ text: String) -> Bool {
    let digits = text.hasPrefix("-") ? text.dropFirst() : text[...]
    return !digits.isEmpty && digits.allSatisfy { ("0"..."9").contains($0) }
  }

  /// An option word: a lowercase letter or a digit, then up to 31 lowercase letters, digits and
  /// `_ + . / -`, without `..` (`spec/format/fields.md`, choice).
  static func optionWord(_ text: String) -> Bool {
    let scalars = Array(text.unicodeScalars)
    let rest = "abcdefghijklmnopqrstuvwxyz0123456789_+./-".unicodeScalars
    guard let first = scalars.first, scalars.count <= 32, !text.contains(".."),
      ("a"..."z").contains(first) || ("0"..."9").contains(first)
    else { return false }
    return scalars.allSatisfy { rest.contains($0) }
  }

  /// A clock `HH:MM` or `HH:MM:SS` of a real time of day.
  static func clock(_ text: String) -> Bool {
    let parts = text.split(separator: ":", omittingEmptySubsequences: false)
    guard (2...3).contains(parts.count), parts.allSatisfy({ $0.count == 2 && whole(String($0)) })
    else { return false }
    let numbers = parts.compactMap { Int($0) }
    return numbers[0] < 24 && numbers[1] < 60 && (numbers.count == 2 || numbers[2] < 60)
  }
}
