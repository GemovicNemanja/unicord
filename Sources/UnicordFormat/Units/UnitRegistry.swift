import Foundation

/// The unit registry (`spec/format/units.md`): the units of `units.json`, compiled in, with the
/// units a file defines in scope before them. It resolves a unit as written to its ID, its
/// dimension and its factor, and converts between units of one dimension. Conversions a file
/// declares across dimensions, item units and rates are not read here.
public struct UnitRegistry: Sendable {
  /// A unit as resolved: its ID as the registry spells it, its dimension as base dimensions with
  /// their powers, and its factor and offset to that dimension's base.
  public struct Unit: Sendable, Equatable {
    public let id: String
    public let dimension: [String: Int]
    public let factor: Double
    public let offset: Double
    /// Whether it was written as an alias, or in another case of its ID, so `unit_alias` applies.
    public let alias: Bool
    /// A currency or another variable dimension, which converts only with a rate.
    public let variable: Bool
  }

  private struct Entry: Sendable {
    let unit: Unit
    let prefixes: Bool
  }

  private let byID: [String: Entry]
  private let byAlias: [String: String]
  private let prefixes: [String: Double]

  /// The registry of `units.json` alone.
  public static let builtIn = UnitRegistry()

  private struct Document: Decodable {
    struct Item: Decodable {
      let id: String
      let dimension: String?
      let expr: String?
      let factor: String?
      let offset: String?
      let prefixes: Bool?
      let aliases: [String]?
    }

    let prefixes: [String: String]
    let units: [Item]
    let currencies: [String: Int]
  }

  private init() {
    var byID: [String: Entry] = [:]
    var byAlias: [String: String] = [:]
    var prefixes: [String: Double] = [:]
    let document = try? JSONDecoder().decode(
      Document.self, from: Data(PackageResources.units_json))
    for (prefix, factor) in document?.prefixes ?? [:] { prefixes[prefix] = Self.rational(factor) }
    prefixes["µ"] = prefixes["u"]
    // A unit given by an expression can name units listed after it, so resolve in passes.
    var pending = document?.units ?? []
    while !pending.isEmpty {
      let partial = UnitRegistry(byID: byID, byAlias: byAlias, prefixes: prefixes)
      var left: [Document.Item] = []
      for item in pending {
        var factor = item.factor.flatMap(Self.rational) ?? 1
        let dimension: [String: Int]
        if let expression = item.expr {
          guard let base = partial.expression(expression) else {
            left.append(item)
            continue
          }
          dimension = base.dimension
          factor *= base.factor
        } else {
          let name = item.dimension ?? ""
          dimension = name == "dimensionless" ? [:] : [name: 1]
        }
        let unit = Unit(
          id: item.id, dimension: dimension, factor: factor,
          offset: item.offset.flatMap(Self.rational) ?? 0, alias: false, variable: false)
        byID[item.id] = Entry(unit: unit, prefixes: item.prefixes == true)
        for alias in item.aliases ?? [] { byAlias[alias] = item.id }
      }
      if left.count == pending.count { break }
      pending = left
    }
    for code in (document?.currencies ?? [:]).keys {
      let unit = Unit(
        id: code, dimension: ["currency": 1], factor: 1, offset: 0, alias: false, variable: true)
      byID[code] = Entry(unit: unit, prefixes: false)
    }
    self.byID = byID
    self.byAlias = byAlias
    self.prefixes = prefixes
  }

  private init(byID: [String: Entry], byAlias: [String: String], prefixes: [String: Double]) {
    self.byID = byID
    self.byAlias = byAlias
    self.prefixes = prefixes
  }

  /// This registry with the units of a file's or `registry.md`'s `units` mapping in scope before
  /// it, the first given the most specific: a scaled unit (`glass: "250 mL"`) or a dimension of its
  /// own (`lap: {dimension: count}`). A definition that does not read is left out.
  public func defining(_ scopes: [Value?]) -> UnitRegistry {
    var byID = self.byID
    var byAlias = self.byAlias
    for scope in scopes.reversed() {
      for member in scope?.members ?? [] {
        let name = member.key
        if let written = member.value.string {
          guard let quantity = Self.quantity(written),
            let base = UnitRegistry(byID: byID, byAlias: byAlias, prefixes: prefixes)
              .resolve(quantity.unit)
          else { continue }
          byID[name] = Entry(
            unit: Unit(
              id: name, dimension: base.dimension, factor: base.factor * quantity.number,
              offset: 0, alias: false, variable: base.variable),
            prefixes: false)
        } else if member.value.members != nil {
          let dimension = member.value["dimension"]?.string ?? "count"
          let variable = member.value["variable"]?.bool == true
          // A named count is a dimension of its own, named after the unit (units.md).
          let key = dimension == "count" ? "count:" + name : dimension
          byID[name] = Entry(
            unit: Unit(
              id: name, dimension: [key: 1], factor: 1, offset: 0, alias: false,
              variable: variable),
            prefixes: false)
          for alias in member.value["aliases"]?.items?.compactMap(\.string) ?? [] {
            byAlias[alias] = name
          }
        }
      }
    }
    return UnitRegistry(byID: byID, byAlias: byAlias, prefixes: prefixes)
  }

  /// The unit `text` names: an ID, an alias, a prefixed unit, or a unit expression of them
  /// (`kg/m^2`); nil when no scope defines it.
  public func resolve(_ text: String) -> Unit? {
    if let unit = single(text) { return unit }
    return expression(text)
  }

  /// The ID `text` most likely means when it is no unit: the unit whose ID or alias matches it
  /// without regard to case, as `ml` for `mL`.
  public func suggestion(_ text: String) -> String? {
    let lower = text.lowercased()
    if let id = byID.keys.sorted().first(where: { $0.lowercased() == lower }) { return id }
    for (prefix, _) in prefixes.sorted(by: { $0.key < $1.key }) where lower.hasPrefix(prefix) {
      let rest = String(lower.dropFirst(prefix.count))
      if let id = byID.keys.sorted().first(where: {
        $0.lowercased() == rest && byID[$0]?.prefixes == true
      }) {
        return prefix + id
      }
    }
    return nil
  }

  /// `unit` and then every ID of its dimension, smallest first: the units a value of it may be
  /// written in. Empty when `unit` names no unit or a variable one.
  public func units(like unit: String) -> [String] {
    guard let given = resolve(unit), !given.variable else { return [] }
    let others = byID.values.map(\.unit).filter {
      $0.dimension == given.dimension && !$0.variable && $0.id != given.id
    }
    return [unit] + others.sorted { ($0.factor, $0.id) < ($1.factor, $1.id) }.map(\.id)
  }

  /// `value` in `from` converted to `to`; nil when either is unknown or they are of different
  /// dimensions, or variable ones that need a rate.
  public func convert(_ value: Double, from: String, to: String) -> Double? {
    guard let source = resolve(from), let target = resolve(to) else { return nil }
    return convert(value, from: source, to: target)
  }

  public func convert(_ value: Double, from source: Unit, to target: Unit) -> Double? {
    if source.id == target.id { return value }
    guard source.dimension == target.dimension, !source.variable, !target.variable else {
      return nil
    }
    let base = value * source.factor + source.offset
    let result = (base - target.offset) / target.factor
    guard result.isFinite else { return nil }
    // Factors are exact rationals that doubles hold only nearly: keep twelve significant digits,
    // so 0.5 L reads as 500 mL and not one ulp below it.
    guard result != 0 else { return 0 }
    let scale = pow(10, 11 - floor(log10(abs(result))))
    return (result * scale).rounded() / scale
  }

  private func single(_ text: String) -> Unit? {
    if let entry = byID[text] { return entry.unit }
    if let id = byAlias[text], let entry = byID[id] { return entry.unit.aliased(id) }
    // A listed ID or alias wins over a prefixed reading; a prefix applies to units marked so.
    for (prefix, factor) in prefixes where text.hasPrefix(prefix) && text.count > prefix.count {
      let rest = String(text.dropFirst(prefix.count))
      let aliased = byID[rest] == nil
      guard let id = byID[rest] != nil ? rest : byAlias[rest], let entry = byID[id],
        entry.prefixes
      else { continue }
      let canonical = (prefix == "µ" ? "u" : prefix) + id
      let unit = entry.unit
      return Unit(
        id: canonical, dimension: unit.dimension, factor: unit.factor * factor, offset: 0,
        alias: aliased || prefix == "µ", variable: unit.variable)
    }
    return nil
  }

  /// A unit expression: terms joined by `*`, `·` and `/`, left to right, each an optional number,
  /// a unit and an optional integer power (units.md, Unit expressions).
  private func expression(_ text: String) -> Unit? {
    var dimension: [String: Int] = [:]
    var factor = 1.0
    var dividing = false
    var term = ""
    var alias = false
    func apply() -> Bool {
      guard let read = self.term(term) else { return false }
      alias = alias || read.unit.alias
      let power = dividing ? -read.power : read.power
      for (name, exponent) in read.unit.dimension {
        dimension[name, default: 0] += exponent * power
        if dimension[name] == 0 { dimension[name] = nil }
      }
      factor *= pow(read.unit.factor, Double(power)) * pow(read.scale, Double(dividing ? -1 : 1))
      return true
    }
    for character in text {
      if character == "*" || character == "·" || character == "/" {
        guard apply() else { return nil }
        dividing = character == "/"
        term = ""
      } else {
        term.append(character)
      }
    }
    guard apply(), factor.isFinite, factor != 0 else { return nil }
    return Unit(
      id: text, dimension: dimension, factor: factor, offset: 0, alias: alias, variable: false)
  }

  private func term(_ text: String) -> (scale: Double, unit: Unit, power: Int)? {
    var rest = Substring(text)
    let digits = rest.prefix { $0.isNumber || $0 == "." }
    let scale = digits.isEmpty ? 1 : Double(digits) ?? 0
    rest = rest.dropFirst(digits.count)
    var power = 1
    if let caret = rest.firstIndex(of: "^") {
      guard let exponent = Int(rest[rest.index(after: caret)...]) else { return nil }
      power = exponent
      rest = rest[..<caret]
    }
    guard !rest.isEmpty, scale != 0, let unit = single(String(rest)) else { return nil }
    return (scale, unit, power)
  }

  /// A written quantity, `250 mL`: a number, one space and a unit.
  static func quantity(_ text: String) -> (number: Double, unit: String)? {
    let parts = text.split(separator: " ", omittingEmptySubsequences: false)
    guard parts.count == 2, let number = Double(parts[0]), !parts[1].isEmpty else { return nil }
    return (number, String(parts[1]))
  }

  /// An exact rational of the registry, `5/9` or a decimal, as a double.
  static func rational(_ text: String) -> Double? {
    let parts = text.split(separator: "/")
    guard let numerator = parts.first.flatMap({ Double($0) }) else { return nil }
    guard parts.count == 2 else { return parts.count == 1 ? numerator : nil }
    guard let denominator = Double(parts[1]), denominator != 0 else { return nil }
    return numerator / denominator
  }
}

extension UnitRegistry.Unit {
  fileprivate func aliased(_ id: String) -> Self {
    Self(
      id: id, dimension: dimension, factor: factor, offset: offset, alias: true,
      variable: variable)
  }
}
