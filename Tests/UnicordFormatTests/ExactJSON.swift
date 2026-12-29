import KeelYAML

/// JSON read without merging what Foundation's decoder merges: two member names that differ only
/// in Unicode normalization stay two members, as the YAML corpus's expected values need, and
/// strings keep their exact Unicode scalars.
indirect enum ExactJSON {
  case null
  case bool(Bool)
  case number(Double)
  case string(String.UnicodeScalarView)
  case array([ExactJSON])
  case object([(name: String.UnicodeScalarView, value: ExactJSON)])

  /// The member `name`, compared scalar by scalar.
  subscript(name: String) -> ExactJSON? {
    guard case .object(let members) = self else { return nil }
    return members.first { $0.name.elementsEqual(name.unicodeScalars) }?.value
  }

  /// The elements of an array, or nil for any other kind of value.
  var array: [ExactJSON]? {
    if case .array(let items) = self { return items }
    return nil
  }

  /// Whether `name` is this string, compared scalar by scalar.
  func isString(_ name: String) -> Bool {
    if case .string(let value) = self { return value.elementsEqual(name.unicodeScalars) }
    return false
  }

  /// Whether a read node equals this value as JSON: numbers by value, strings and member names
  /// scalar by scalar, members in any order.
  func matches(_ node: YAMLNode) -> Bool {
    switch (node.value, self) {
    case (.null, .null): return true
    case (.bool(let value), .bool(let other)): return value == other
    case (.integer(let value), .number(let other)): return Double(value) == other
    case (.number(let value), .number(let other)): return value == other
    case (.string(let value), .string(let other)): return value.unicodeScalars.elementsEqual(other)
    case (.sequence(let items), .array(let others)):
      return items.count == others.count && zip(others, items).allSatisfy { $0.matches($1) }
    case (.mapping(let entries), .object(let members)):
      var unmatched = entries
      for member in members {
        guard
          let index = unmatched.firstIndex(where: {
            $0.key.unicodeScalars.elementsEqual(member.name) && member.value.matches($0.value)
          })
        else { return false }
        unmatched.remove(at: index)
      }
      return unmatched.isEmpty
    default: return false
    }
  }

  init(parsing bytes: [UInt8]) throws {
    var reader = Reader(bytes: bytes)
    self = try reader.value()
    reader.skipSpace()
    guard reader.at == bytes.count else { throw Unexpected("trailing bytes at \(reader.at)") }
  }

  private struct Reader {
    let bytes: [UInt8]
    var at = 0

    mutating func skipSpace() {
      while at < bytes.count, [0x20, 0x09, 0x0A, 0x0D].contains(bytes[at]) { at += 1 }
    }

    mutating func take(_ literal: String) -> Bool {
      guard bytes[at...].starts(with: literal.utf8) else { return false }
      at += literal.utf8.count
      return true
    }

    mutating func value() throws -> ExactJSON {
      skipSpace()
      guard at < bytes.count else { throw Unexpected("JSON ends early") }
      if take("{") {
        var members: [(name: String.UnicodeScalarView, value: ExactJSON)] = []
        skipSpace()
        if take("}") { return .object(members) }
        repeat {
          skipSpace()
          let name = try string()
          skipSpace()
          guard take(":") else { throw Unexpected("no colon at \(at)") }
          members.append((name, try value()))
          skipSpace()
        } while take(",")
        guard take("}") else { throw Unexpected("unclosed object at \(at)") }
        return .object(members)
      }
      if take("[") {
        var items: [ExactJSON] = []
        skipSpace()
        if take("]") { return .array(items) }
        repeat {
          items.append(try value())
          skipSpace()
        } while take(",")
        guard take("]") else { throw Unexpected("unclosed array at \(at)") }
        return .array(items)
      }
      if bytes[at] == UInt8(ascii: "\"") { return .string(try string()) }
      if take("null") { return .null }
      if take("true") { return .bool(true) }
      if take("false") { return .bool(false) }
      let start = at
      while at < bytes.count, "+-.eE0123456789".utf8.contains(bytes[at]) { at += 1 }
      guard let number = Double(String(decoding: bytes[start..<at], as: UTF8.self)) else {
        throw Unexpected("no JSON value at \(start)")
      }
      return .number(number)
    }

    mutating func string() throws -> String.UnicodeScalarView {
      guard take("\"") else { throw Unexpected("no string at \(at)") }
      var scalars = String.UnicodeScalarView()
      var raw: [UInt8] = []
      func flush() {
        scalars.append(contentsOf: String(decoding: raw, as: UTF8.self).unicodeScalars)
        raw.removeAll()
      }
      while at < bytes.count, bytes[at] != UInt8(ascii: "\"") {
        guard bytes[at] == UInt8(ascii: "\\") else {
          raw.append(bytes[at])
          at += 1
          continue
        }
        flush()
        guard at + 1 < bytes.count else { throw Unexpected("escape at the end") }
        let code = bytes[at + 1]
        at += 2
        let simple: [UInt8: Unicode.Scalar] = [
          UInt8(ascii: "\""): "\"", UInt8(ascii: "\\"): "\\", UInt8(ascii: "/"): "/",
          UInt8(ascii: "b"): "\u{08}", UInt8(ascii: "f"): "\u{0C}", UInt8(ascii: "n"): "\n",
          UInt8(ascii: "r"): "\r", UInt8(ascii: "t"): "\t",
        ]
        if let scalar = simple[code] {
          scalars.append(scalar)
          continue
        }
        guard code == UInt8(ascii: "u") else { throw Unexpected("bad escape at \(at)") }
        var unit = try hex()
        if (0xD800...0xDBFF).contains(unit), take("\\u") {
          unit = 0x10000 + ((unit - 0xD800) << 10) + (try hex() - 0xDC00)
        }
        guard let scalar = Unicode.Scalar(unit) else { throw Unexpected("bad scalar at \(at)") }
        scalars.append(scalar)
      }
      flush()
      guard take("\"") else { throw Unexpected("unclosed string") }
      return scalars
    }

    mutating func hex() throws -> UInt32 {
      guard at + 4 <= bytes.count,
        let unit = UInt32(String(decoding: bytes[at..<(at + 4)], as: UTF8.self), radix: 16)
      else { throw Unexpected("bad \\u escape at \(at)") }
      at += 4
      return unit
    }
  }
}
