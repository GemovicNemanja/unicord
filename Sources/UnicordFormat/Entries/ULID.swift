/// Entry ids (`spec/format/entries.md`, IDs): 26 lowercase characters of Crockford's base 32, the
/// first 10 the milliseconds since 1970, the last 16 random.
public enum ULID {
  static let alphabet = Array("0123456789abcdefghjkmnpqrstvwxyz")

  /// An id for the millisecond `milliseconds`, its random part drawn from `random`.
  public static func make(milliseconds: Int, random: inout some RandomNumberGenerator) -> String {
    var time = UInt64(max(0, milliseconds))
    var head: [Character] = []
    for _ in 0..<10 {
      head.append(alphabet[Int(time & 31)])
      time >>= 5
    }
    let tail = (0..<16).map { _ in alphabet[Int(random.next(upperBound: UInt8(32)))] }
    return String(head.reversed() + tail)
  }

  /// Whether `text` has an id's form.
  public static func isValid(_ text: String) -> Bool {
    let characters = Array(text)
    guard characters.count == 26, let first = characters.first, first <= "7" else { return false }
    return characters.allSatisfy { alphabet.contains($0) }
  }

  /// The milliseconds an id's first 10 characters hold; nil for a text that is no id.
  public static func milliseconds(of text: String) -> Int? {
    guard isValid(text) else { return nil }
    var value = 0
    for character in text.prefix(10) {
      guard let digit = alphabet.firstIndex(of: character) else { return nil }
      value = value * 32 + digit
    }
    return value
  }
}
