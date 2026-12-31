/// A colour a tracker, a collection or an option is drawn in: one of the ten hue families
/// (`spec/format/tracker.md`, Colours). Writers write only these names.
public enum HueFamily: String, Sendable, Hashable, CaseIterable {
  case sky, blue, indigo, violet, pink, fuchsia, teal, cyan, green, lime

  /// The family a written colour name reads as: a family as itself, a retired name as the Colours
  /// table maps it, and nil for any other word, which the schema bind reports.
  public static func of(_ name: String) -> HueFamily? {
    HueFamily(rawValue: name) ?? retired[name]
  }

  /// The retired names a reader still accepts without a diagnostic, each read as one family. The
  /// tests read the Colours table back and prove it equals this.
  static let retired: [String: HueFamily] = [
    "red": .pink, "orange": .fuchsia, "yellow": .lime, "purple": .violet, "gray": .blue,
  ]
}
