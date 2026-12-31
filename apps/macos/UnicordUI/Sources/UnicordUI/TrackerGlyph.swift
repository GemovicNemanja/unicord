import KeelDesign
import KeelDesignConfig
import UnicordFormat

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

  /// The design's data hue for a colour the format names (`tracker.schema.json`, `color`): the name
  /// reads as its hue family, a retired name included, and the family takes the design's nearest
  /// data hue. Nil for no colour or another word, so the mark takes its hue by place.
  static func hue(_ color: String?) -> DataHue? {
    guard let color, let family = HueFamily.of(color) else { return nil }
    return nearest(family)
  }

  /// The design's eight data hues are fewer than the format's ten families, so neighbouring
  /// families share a hue, two to each, and a design that draws every family replaces this. Amber,
  /// orange and slate take none: the design retires them, keeping orange for the part over a limit
  /// and slate for the interface's grey.
  static func nearest(_ family: HueFamily) -> DataHue {
    switch family {
    case .sky, .blue: .sky
    case .indigo, .violet: .violet
    case .pink, .fuchsia: .pink
    case .teal, .cyan: .teal
    case .green, .lime: .lime
    }
  }
}
