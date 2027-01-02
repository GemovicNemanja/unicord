import UnicordFormat

/// A template's switches settled by the values of a use (`spec/format/template.md`, Switches;
/// Params, optional params): each mapping whose `only_if` does not hold is left out, as the member
/// or list item it is, `only_if` itself is taken out of the rest, every member or list item whose
/// string refers to an empty param is left out, and so is a list or mapping left with nothing. The cuts are
/// made in the file's bytes, so everything a use keeps is written as the template writes it.
extension BuiltIn {
  /// The keys whose values a use writes, and so the only ones settled.
  static let settledKeys = ["tracker", "collection", "dashboard", "panels", "items", "registry"]

  /// This template with its switches settled by `values`, which hold every param given or
  /// defaulted; a declared param missing from them is empty, except those in `unbound`, whose
  /// references are kept for binding to refuse.
  func settled(_ values: [String: String], unbound: Set<String> = []) throws(LibraryError)
    -> BuiltIn
  {
    let declared = Set((frontmatter["params"]?.members ?? []).map(\.key) + ["created", "today"])
    let emptied = declared.subtracting(unbound)
    var cuts: [Range<Int>] = []
    func empty(_ text: String) -> Bool {
      emptied.contains { values[$0] == nil && text.contains("{{\($0)}}") }
    }
    // Whether a unit is left out: a string that refers to an empty param, a mapping whose
    // condition does not hold, or a list or mapping every one of whose items is left out.
    func gone(_ value: Value) throws(LibraryError) -> Bool {
      if let text = value.string { return empty(text) }
      if let condition = value["only_if"],
        try !holds(condition, values: values, declared: declared)
      {
        return true
      }
      return try walk(value)
    }
    func walk(_ value: Value) throws(LibraryError) -> Bool {
      if let members = value.members?.filter({ $0.key != "only_if" }) {
        if let condition = value.members?.first(where: { $0.key == "only_if" }) {
          cuts.append(cut(Self.span(condition), item: false))
        }
        var left = members.count
        for member in members where try gone(member.value) {
          cuts.append(cut(Self.span(member), item: false))
          left -= 1
        }
        return !members.isEmpty && left == 0
      } else if let items = value.items {
        var left = items.count
        for item in items where try gone(item) {
          cuts.append(cut(item.span, item: true))
          left -= 1
        }
        return !items.isEmpty && left == 0
      }
      return false
    }
    for member in frontmatter.members ?? [] where Self.settledKeys.contains(member.key) {
      _ = try walk(member.value)
    }
    guard !cuts.isEmpty else { return self }
    var kept: [UInt8] = []
    var position = 0
    for range in cuts.sorted(by: { $0.lowerBound < $1.lowerBound }) {
      if range.lowerBound > position { kept += bytes[position..<range.lowerBound] }
      position = max(position, range.upperBound)
    }
    kept += bytes[position...]
    guard let settled = BuiltIn(pack: pack, file: "\(name).md", bytes: kept) else {
      throw .validationFailed("\(id): its switches leave a file that does not read")
    }
    return settled
  }

  /// The bytes from a member's key to the end of its value.
  static func span(_ member: Value.Member) -> Range<Int> {
    member.keySpan.lowerBound..<max(member.keySpan.upperBound, member.value.span.upperBound)
  }

  /// Whether a condition holds (`TemplateCondition`), refusing one of another form or with a term
  /// naming no param.
  func holds(_ condition: Value, values: [String: String], declared: Set<String>)
    throws(LibraryError) -> Bool
  {
    guard let parsed = condition.string.flatMap(TemplateCondition.init) else {
      throw .validationFailed("template_condition_invalid")
    }
    guard parsed.names.allSatisfy(declared.contains) else {
      throw .validationFailed("template_param_unknown")
    }
    return parsed.holds(values)
  }

  /// The bytes that leave out the member or list item at `span`: in block style its whole lines,
  /// in flow style the unit and one comma beside it. A member that is the first key of a block
  /// list item gives its place after `- ` to the next key.
  func cut(_ span: Range<Int>, item: Bool) -> Range<Int> {
    let newline = UInt8(ascii: "\n")
    let space = UInt8(ascii: " ")
    let lineStart = bytes[..<span.lowerBound].lastIndex(of: newline).map { $0 + 1 } ?? 0
    let prefix = bytes[lineStart..<span.lowerBound]
    let bare = prefix.drop { $0 == space }
    let dash = Array(bare) == Array("- ".utf8)
    if bare.isEmpty || dash {
      let last = max(span.lowerBound, span.upperBound - 1)
      let lineEnd =
        bytes[last] == newline
        ? last + 1 : (bytes[last...].firstIndex(of: newline).map { $0 + 1 } ?? bytes.count)
      guard dash, !item else { return lineStart..<lineEnd }
      return span.lowerBound..<(bytes[lineEnd...].firstIndex { $0 != space } ?? lineEnd)
    }
    let after = bytes[span.upperBound...].firstIndex { $0 != space } ?? bytes.count
    if after < bytes.count, bytes[after] == UInt8(ascii: ",") {
      return span.lowerBound..<(bytes[(after + 1)...].firstIndex { $0 != space } ?? bytes.count)
    }
    if let before = bytes[..<span.lowerBound].lastIndex(where: { $0 != space }),
      bytes[before] == UInt8(ascii: ",")
    {
      return before..<span.upperBound
    }
    return span
  }
}
