import KeelDesign
import KeelDesignConfig
import SwiftUI
import UnicordService

/// The chosen tracker's form: how a typed line was read, the tracker's row with today's line,
/// "Repeat last" while it is offered, then one row per control, each a label 64 points wide and
/// the control for its field's kind, the tags, the time, and the note when there is room. A
/// refused line's diagnostics show under what they are about, each fix as a link that writes it.
struct QuickLogForm: View {
  @Bindable var model: QuickLogModel
  @State private var tag = ""
  @Environment(\.keelTokens) private var tokens

  static let labelWidth: CGFloat = 64
  static let numberWidth: CGFloat = 120

  var body: some View {
    VStack(alignment: .leading, spacing: tokens.space.s2) {
      if let chips = model.readAs { readAs(chips) }
      if let row = model.chosenRow { match(row) }
      if model.repeatOffered { repeatRow }
      ForEach(model.controls) { control in
        line(control.label) { input(control) }
        problems(control.id)
      }
      if model.tagsShown { tags }
      if model.session {
        let days = model.spanDays
        line(tr("From")) {
          field("", name: tr("From"), key: Self.start, width: 72)
          if let day = days?.start { dayLabel(day) }
        }
        line(tr("To")) {
          field("", name: tr("To"), key: Self.end, width: 72)
          if let day = days?.end { dayLabel(day) }
        }
        if let length = model.spanLength {
          line(tr("Length")) {
            Text(verbatim: length)
              .keelType(.body)
              .monospacedDigit()
              .foregroundStyle(Color(tokens.color.ink))
          }
        }
      } else {
        line(tr("When")) {
          Text(verbatim: model.whenLine)
            .keelType(.body)
            .monospacedDigit()
            .foregroundStyle(Color(tokens.color.body))
        }
      }
      if model.noteShown {
        line(tr("Note")) {
          TextField(tr("Add a note"), text: text(Self.note))
            .textFieldStyle(.plain)
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.ink))
            .accessibilityLabel(Text(tr("Note")))
        }
      }
      problems(nil)
    }
    .padding(tokens.space.s8)
  }

  // MARK: Rows

  /// "Read as" and a chip per part of the typed line, each saying what it became.
  private func readAs(_ chips: [String]) -> some View {
    line(tr("Read as")) {
      KeelFlowLayout(spacing: tokens.space.s6) {
        ForEach(chips, id: \.self) { chip in
          Text(verbatim: chip)
            .keelType(.mono)
            .foregroundStyle(Color(tokens.color.body))
            .padding(.horizontal, tokens.space.s6)
            .padding(.vertical, tokens.space.s2)
            .background(
              RoundedRectangle(cornerRadius: tokens.radius.sm).fill(Color(tokens.color.raised)))
        }
      }
    }
  }

  /// The line's tags as badges, then a field that adds one while the tracker takes new ones.
  private var tags: some View {
    line(tr("Tags")) {
      HStack(spacing: tokens.space.s6) {
        ForEach(model.form?.tags ?? [], id: \.self) { KeelBadge($0) }
        if model.tagsOpen {
          TextField(tr("Add a tag"), text: $tag)
            .textFieldStyle(.plain)
            .keelType(.body)
            .foregroundStyle(Color(tokens.color.ink))
            .onSubmit {
              model.addTag(tag)
              tag = ""
            }
            .accessibilityLabel(Text(tr("Add a tag")))
        }
      }
    }
  }

  private func dayLabel(_ day: String) -> some View {
    Text(verbatim: day)
      .keelType(.body)
      .foregroundStyle(Color(tokens.color.body))
      .lineLimit(1)
  }

  private func match(_ row: TrackerRow) -> some View {
    HStack(spacing: tokens.space.s10) {
      QuickLogTile(row: row, side: 20)
      Text(verbatim: row.title)
        .keelType(.body, weight: .medium)
        .foregroundStyle(Color(tokens.color.ink))
      Spacer(minLength: 0)
      Text(verbatim: row.sensitive ? tr("Hidden from agents") : row.lines.first ?? "")
        .keelType(.caption)
        .monospacedDigit()
        .foregroundStyle(Color(tokens.color.muted))
        .lineLimit(1)
    }
    .padding(.horizontal, tokens.space.s8)
    .frame(height: 36)
    .background(
      RoundedRectangle(cornerRadius: tokens.radius.md).fill(Color(tokens.color.raised)))
  }

  private var repeatRow: some View {
    HStack(spacing: tokens.space.s12) {
      Button(action: model.repeatLast) {
        Text(tr("Repeat last"))
      }
      .buttonStyle(.keel(.secondary, size: .small, glyph: .retry))
      if let prefilled = model.prefilledLine {
        Text(verbatim: prefilled)
          .keelType(.body, weight: .medium)
          .foregroundStyle(Color(tokens.color.ink))
      }
    }
    .padding(.horizontal, tokens.space.s8)
    .padding(.vertical, tokens.space.s4)
  }

  private func line<Content: View>(_ label: String, @ViewBuilder content: () -> Content)
    -> some View
  {
    HStack(spacing: tokens.space.s12) {
      // A longer label wraps under itself rather than widening the column or losing words.
      Text(verbatim: label)
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: Self.labelWidth, alignment: .leading)
      content()
      Spacer(minLength: 0)
    }
    .padding(.horizontal, tokens.space.s8)
    .frame(minHeight: 36)
  }

  /// The diagnostics about `field`, or about the line for nil, each with its fix as a link.
  @ViewBuilder private func problems(_ field: String?) -> some View {
    ForEach(Array(model.problems(field).enumerated()), id: \.offset) { _, diagnostic in
      HStack(spacing: tokens.space.s6) {
        GlyphView(.warning, size: 14, color: Color(tokens.color.danger))
        Text(verbatim: Self.sentence(diagnostic))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.danger))
          .fixedSize(horizontal: false, vertical: true)
        if diagnostic.fix != nil {
          Button {
            model.useFix(diagnostic)
          } label: {
            Text(tr("Use it")).underline()
          }
          .buttonStyle(.keel(.link, size: .small))
        }
      }
      .padding(.leading, tokens.space.s8 + Self.labelWidth + tokens.space.s12)
      .padding(.trailing, tokens.space.s8)
      .padding(.bottom, tokens.space.s4)
    }
  }

  /// What a diagnostic says: the part it is about, the registry's message, and the fix it offers.
  static func sentence(_ diagnostic: EntryDiagnostic) -> String {
    var text = diagnostic.part.map { "“\($0)” " } ?? ""
    text += diagnostic.message
    if let fix = diagnostic.fix { text += " " + tr("Did you mean \(fix)?") }
    return text
  }

  // MARK: Controls

  /// A control for its field's kind: a narrow field with the unit and the presets for a number or
  /// a length, a chip per point of a short scale (with its word on the value's), a chip per option
  /// of a choice, a box for a check, and a field across the row otherwise.
  @ViewBuilder private func input(_ control: QuickLogControl) -> some View {
    let spec = control.field
    let value = model.value(control.id)
    let set = { @MainActor (text: String) in model.set(control.id, to: text) }
    switch spec.kind {
    case "quantity", "count", "duration", "number":
      HStack(spacing: tokens.space.s8) {
        field("", name: control.label, key: control.id, width: Self.numberWidth)
        if spec.kind == "duration" {
          // The presets show the form a length takes; with none, a hint does.
          if spec.presets.isEmpty {
            Text(tr("like 1h30m or 45m"))
              .keelType(.caption)
              .foregroundStyle(Color(tokens.color.muted))
              .lineLimit(1)
          }
        } else if let unit = model.unit(control.id) {
          if spec.units.count > 1 {
            KeelSelect(unit, name: tr("Unit"), ground: \.inset) {
              ForEach(spec.units, id: \.self) { choice in
                Button(choice) { model.setUnit(control.id, to: choice) }
              }
            }
          } else {
            Text(verbatim: unit)
              .keelType(.body)
              .foregroundStyle(Color(tokens.color.body))
              .fixedSize()
          }
        }
        Spacer(minLength: 0)
        ForEach(spec.presets, id: \.self) { preset in
          Button(model.presetLabel(control.id, preset)) { model.usePreset(control.id, preset) }
            .buttonStyle(.keel(.secondary, size: .small))
        }
      }
    case "scale" where !control.points.isEmpty:
      HStack(spacing: tokens.space.s6) {
        ForEach(control.points, id: \.value) { point in
          QuickLogPoint(
            number: point.value, word: control.value ? point.label?.capitalizedFirst : nil,
            isOn: value == point.value || value == point.label
          ) { set(value == point.value ? "" : point.value) }
        }
        if !control.value && value.isEmpty {
          Text(tr("Optional · not rated"))
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .lineLimit(1)
        }
      }
    case "choice" where !(spec.options ?? []).isEmpty:
      let chosen = Set(value.split(separator: ",").map(String.init))
      KeelFlowLayout(spacing: tokens.space.s6) {
        ForEach(spec.options ?? [], id: \.self) { option in
          let on = chosen.contains(option)
          Button(option) {
            if spec.multiple {
              let next = on ? chosen.subtracting([option]) : chosen.union([option])
              set((spec.options ?? []).filter(next.contains).joined(separator: ","))
            } else {
              set(on ? "" : option)
            }
          }
          .buttonStyle(.keel(on ? .primary : .secondary, size: .small))
          .accessibilityAddTraits(on ? .isSelected : [])
        }
      }
    case "check":
      let words = control.value ? ("done", "") : ("true", "")
      let on = value == words.0
      Button {
        set(on ? words.1 : words.0)
      } label: {
        KeelCheckbox(isOn: on)
      }
      .buttonStyle(.plain)
      .accessibilityLabel(Text(verbatim: control.label))
      .accessibilityAddTraits(on ? .isSelected : [])
    default:
      field("", name: control.label, key: control.id, width: nil)
    }
  }

  /// The keys of the fields that are not a control's: the note, and a session's two ends.
  static let note = " note"
  static let start = " start"
  static let end = " end"

  /// The text of the field `key` names, written back into the line at each change.
  private func text(_ key: String) -> Binding<String> {
    Binding(
      get: {
        switch key {
        case Self.note: model.form?.note ?? ""
        case Self.start: model.span.start
        case Self.end: model.span.end
        default: model.value(key)
        }
      },
      set: { text in
        switch key {
        case Self.note: model.setNote(text)
        case Self.start: model.setSpan(start: text)
        case Self.end: model.setSpan(end: text)
        default: model.set(key, to: text)
        }
      })
  }

  /// A plain text field in the field's chrome, writing each change back: on the inset ground, or
  /// on the danger ground inside a danger edge while a diagnostic is about it.
  private func field(_ prompt: String, name: String, key: String, width: CGFloat?) -> some View {
    let refused = !model.problems(key).isEmpty
    return TextField(prompt, text: text(key))
      .textFieldStyle(.plain)
      .keelType(.body)
      .monospacedDigit()
      .foregroundStyle(Color(tokens.color.ink))
      .frame(width: width.map { $0 - 2 * tokens.space.s12 - 2 })
      .keelFieldChrome(ground: refused ? \.dangerBg : \.inset)
      .overlay {
        if refused {
          RoundedRectangle(cornerRadius: tokens.radius.md)
            .strokeBorder(Color(tokens.color.danger), lineWidth: 1)
        }
      }
      .accessibilityLabel(Text(verbatim: name))
  }
}

/// One point of a short scale: its number over its word, raised with an ink edge when chosen.
struct QuickLogPoint: View {
  let number: String
  let word: String?
  let isOn: Bool
  let action: () -> Void
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let shape = RoundedRectangle(cornerRadius: tokens.radius.md)
    Button(action: action) {
      VStack(spacing: 0) {
        Text(verbatim: number).keelType(.body, weight: .medium)
        if let word { Text(verbatim: word).keelType(.caption) }
      }
      .foregroundStyle(Color(isOn ? tokens.color.ink : tokens.color.body))
      .frame(minWidth: word == nil ? 22 : 56)
      .padding(.horizontal, word == nil ? 0 : tokens.space.s6)
      .padding(.vertical, word == nil ? tokens.space.s2 : tokens.space.s4)
      .background(shape.fill(Color(isOn ? tokens.color.raised : tokens.color.surface)))
      .overlay(
        shape.strokeBorder(
          Color(isOn ? tokens.color.ink : tokens.color.controlEdge), lineWidth: 1)
      )
      .contentShape(shape)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(verbatim: word.map { "\(number), \($0)" } ?? number))
    .accessibilityAddTraits(isOn ? .isSelected : [])
  }
}
