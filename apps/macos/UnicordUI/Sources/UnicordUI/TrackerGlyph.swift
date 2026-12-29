import KeelDesign
import KeelDesignConfig

/// The glyph a tracker, a template or a pack draws for the icon its file names: one of Keel's
/// glyphs, named as Keel names it (`minusCircle`) or with its words joined by hyphens
/// (`minus-circle`), and `fallback` for a name Keel has no glyph for, or none. Never a letter.
enum TrackerGlyph {
  /// What a mark draws when its icon names no glyph of Keel's: a list, as every tracker keeps one.
  static let fallback: KeelGlyph = .list

  /// The glyph `name` names, or `fallback`.
  static func glyph(_ name: String?) -> KeelGlyph {
    guard let name = name?.trimmingCharacters(in: .whitespaces), !name.isEmpty else {
      return fallback
    }
    if let glyph = KeelGlyph(rawValue: name) { return glyph }
    let words = name.split(separator: "-")
    let joined =
      (words.first.map(String.init) ?? "") + words.dropFirst().map { $0.capitalized }.joined()
    return KeelGlyph(rawValue: joined) ?? fallback
  }

  /// The design's data hue for a colour the format names (`tracker.schema.json`, `color`): each of
  /// its eight takes the design's nearest of eight. Nil for no colour or another word, so the mark
  /// takes its hue by place.
  static func hue(_ color: String?) -> DataHue? {
    switch color {
    case "red": .pink
    case "orange": .orange
    case "yellow": .amber
    case "green": .lime
    case "teal": .teal
    case "blue": .sky
    case "purple": .violet
    case "gray": .slate
    default: nil
    }
  }
}
