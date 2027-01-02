import Foundation

/// A unit the way people write it. The files, the CLI and MCP keep a unit as the registry spells
/// it (`fl_oz_us`, `degC`), since agents need the ID; a person reads "fl oz" and "°C". The words
/// are the `Units` String Catalog's, keyed by each ID of `spec/format/units.json`; a unit the
/// registry does not list, such as one a file defines, reads as written.
enum UnitWords {
  /// `unit` in words: each registry ID in it, alone or in an expression such as `fl_oz_us/d`, as
  /// the catalog spells it, anything else as written. A space inside a word is a non-breaking
  /// one, so "fl oz" never splits across lines.
  static func word(_ unit: String) -> String {
    unit.replacing(/[^\/*·^\s]+/) { term in
      let id = String(term.output)
      return Bundle.module.localizedString(forKey: id, value: id, table: "Units")
    }
    .replacing(" ", with: "\u{00A0}")
  }

  /// A written amount in words: the unit after each number in `text`, so "Glass · 8 fl_oz_us"
  /// reads "Glass · 8 fl oz" and "≥ 64 fl_oz_us / day" reads "≥ 64 fl oz / day".
  static func amounts(in text: String) -> String {
    text.replacing(/(\d) ([^\s]+)/) { match in
      "\(match.output.1) " + word(String(match.output.2))
    }
  }
}

/// An option word shown as a name, when nothing labels it: its first letter capitalised and its
/// underscores read as spaces, so `first_thing` reads "First thing".
enum OptionWords {
  static func name(_ word: String) -> String {
    let words = word.replacing("_", with: " ")
    return words.prefix(1).uppercased() + words.dropFirst()
  }
}
