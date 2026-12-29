import KeelDesign
import KeelDesignConfig
import SwiftUI
import UnicordService

/// What the quick-log panel asks of the app: to close it.
public struct QuickLogEffects {
  /// Closes the panel without writing.
  public var close: () -> Void

  /// The effects, closing doing nothing by default.
  public init(close: @escaping () -> Void = {}) {
    self.close = close
  }
}

/// The quick-log panel, as the "Quick Log" artboards draw it: solid, 480 wide, a field for a
/// tracker's name and a line on top; under it the trackers to pick from, or the chosen tracker's
/// form with a control per field kind, the line it logs in the mono face, and the keys that log
/// it. Return logs and closes, ⌘Return logs and keeps the panel open, Escape closes, the arrow
/// keys pick the tracker.
public struct QuickLogPanel: View {
  @Bindable var model: QuickLogModel
  let effects: QuickLogEffects
  @FocusState private var focused: Bool
  @Environment(\.keelTokens) private var tokens

  /// The panel over `model`, closing through `effects`.
  public init(model: QuickLogModel, effects: QuickLogEffects) {
    self.model = model
    self.effects = effects
  }

  public var body: some View {
    let shape = RoundedRectangle(cornerRadius: tokens.radius.xl)
    VStack(alignment: .leading, spacing: 0) {
      command
      if model.picking {
        QuickLogPickList(model: model)
        footer(tr("↑↓ to choose · Return to log · Esc"), trailing: nil)
      } else {
        QuickLogForm(model: model)
        preview
        if model.outcome?.failed == true {
          footer(tr("Fix the line to log"), trailing: tr("Esc"))
        } else {
          footer(tr("Return to log · ⌘Return to log and keep open"), trailing: tr("Esc"))
        }
      }
    }
    .frame(width: QuickLogModel.width)
    .background(shape.fill(Color(tokens.color.surface)))
    .overlay(shape.strokeBorder(Color(tokens.color.edge), lineWidth: 1))
    .clipShape(shape)
    .background { keys }
    .onAppear { focused = true }
  }

  /// ⌘Return logs and keeps the panel open; Escape closes it.
  private var keys: some View {
    ZStack {
      Button {
        submit(keepOpen: true)
      } label: {
        EmptyView()
      }
      .keyboardShortcut(.return, modifiers: .command)
      Button(action: effects.close) { EmptyView() }
        .keyboardShortcut(.cancelAction)
    }
    .buttonStyle(.plain)
    .frame(width: 0, height: 0)
    .opacity(0)
    .accessibilityHidden(true)
  }

  private func submit(keepOpen: Bool) {
    if model.picking {
      if let tracker = model.highlighted { model.choose(tracker) }
      return
    }
    let close = effects.close
    model.log { written in
      if written, !keepOpen { close() }
    }
  }

  // MARK: The field

  private var command: some View {
    HStack(spacing: tokens.space.s12) {
      GlyphView(QuickLogGlyph.search, size: 18, color: Color(tokens.color.muted))
      TextField(tr("Tracker, or a whole entry: water 250 green tea"), text: $model.query)
        .textFieldStyle(.plain)
        .font(.system(size: 15))
        .foregroundStyle(Color(tokens.color.ink))
        .focused($focused)
        .onSubmit { submit(keepOpen: false) }
        .onKeyPress(.upArrow) {
          model.move(-1)
          return .handled
        }
        .onKeyPress(.downArrow) {
          model.move(1)
          return .handled
        }
        .accessibilityLabel(tr("Tracker and entry"))
      if !model.picking {
        Text(tr("↑↓ tracker"))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
          .fixedSize()
      }
    }
    .padding(.horizontal, tokens.space.s16)
    .frame(height: 44)
    .overlay(alignment: .bottom) { MenuRule() }
  }

  // MARK: The preview

  /// What the line logs in words, then the line itself in the mono face; once refused, what keeps
  /// it from logging.
  @ViewBuilder private var preview: some View {
    let failed = model.outcome?.failed == true
    VStack(alignment: .leading, spacing: tokens.space.s8) {
      if let outcome = model.outcome {
        Text(verbatim: failed ? tr("Nothing to log until the line reads right") : outcome.text)
          .keelType(failed ? .body : .caption, weight: failed ? .regular : .medium)
          .foregroundStyle(Color(failed ? tokens.color.body : tokens.color.ok))
          .fixedSize(horizontal: false, vertical: true)
      } else if let summary = model.summary {
        Text(verbatim: summary)
          .keelType(.body, weight: .medium)
          .foregroundStyle(Color(tokens.color.ink))
          .fixedSize(horizontal: false, vertical: true)
      }
      if let line = model.line {
        let shape = RoundedRectangle(cornerRadius: tokens.radius.md)
        Text(verbatim: "- " + line)
          .keelType(.mono)
          .foregroundStyle(Color(failed ? tokens.color.body : tokens.color.ink))
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, tokens.space.s10)
          .padding(.vertical, tokens.space.s8)
          .background(shape.fill(Color(tokens.color.inset)))
          .overlay(
            shape.strokeBorder(
              Color(tokens.color.edge),
              style: StrokeStyle(lineWidth: 1, dash: failed ? [4, 3] : []))
          )
          .accessibilityLabel(tr("The line logged"))
          .accessibilityValue(Text(verbatim: line))
      }
    }
    .padding(.horizontal, tokens.space.s16)
    .padding(.vertical, tokens.space.s12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .overlay(alignment: .top) { MenuRule() }
  }

  private func footer(_ hint: String, trailing: String?) -> some View {
    HStack(spacing: tokens.space.s12) {
      Text(verbatim: hint)
      Spacer(minLength: 0)
      if let trailing { Text(verbatim: trailing) }
    }
    .keelType(.caption)
    .foregroundStyle(Color(tokens.color.muted))
    .padding(.horizontal, tokens.space.s16)
    .padding(.vertical, tokens.space.s6)
    .frame(minHeight: 32)
    .overlay(alignment: .top) { MenuRule() }
  }
}

/// The trackers to pick from, by section, the arrow keys' tracker raised.
struct QuickLogPickList: View {
  let model: QuickLogModel
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    VStack(alignment: .leading, spacing: tokens.space.s2) {
      ForEach(model.sections) { section in
        Text(verbatim: section.title)
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.body))
          .padding(.horizontal, tokens.space.s8)
          .padding(.top, tokens.space.s8)
          .padding(.bottom, tokens.space.s4)
        ForEach(section.rows) { pick in
          Button {
            model.choose(pick.id)
          } label: {
            QuickLogPickRow(
              row: pick.row, line: pick.line, highlighted: model.highlighted == pick.id)
          }
          .buttonStyle(.plain)
        }
      }
      if model.sections.isEmpty {
        Text(tr("No tracker has that name."))
          .keelType(.body)
          .foregroundStyle(Color(tokens.color.muted))
          .padding(tokens.space.s8)
      }
    }
    .padding(tokens.space.s8)
  }
}

/// One tracker to pick: its mark, its title and today's line, or `line` in its place; a sensitive
/// one says only that it is sensitive.
struct QuickLogPickRow: View {
  let row: TrackerRow
  let line: String?
  let highlighted: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(spacing: tokens.space.s10) {
      QuickLogTile(row: row, side: 24)
      Text(verbatim: row.title)
        .keelType(.body, weight: .medium)
        .foregroundStyle(Color(tokens.color.ink))
        .fixedSize()
      if !row.sensitive, let line = line ?? row.lines.first {
        Text(verbatim: line)
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
          .lineLimit(1)
      }
      Spacer(minLength: 0)
      if row.sensitive {
        HStack(spacing: tokens.space.s4) {
          GlyphView(.eyeOff, size: 14, color: Color(tokens.color.muted))
          Text(tr("Sensitive"))
        }
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
      } else if highlighted {
        Text(tr("Return"))
          .keelType(.caption)
          .foregroundStyle(Color(tokens.color.muted))
      }
    }
    .padding(.horizontal, tokens.space.s8)
    .frame(height: 40)
    .background(
      RoundedRectangle(cornerRadius: tokens.radius.md)
        .fill(highlighted ? Color(tokens.color.raised) : .clear)
    )
    .contentShape(Rectangle())
  }
}

/// A tracker's square mark in its hue, its icon on it in the surface colour; slate when sensitive.
struct QuickLogTile: View {
  let row: TrackerRow
  let side: CGFloat
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let order = tokens.data.hueOrder
    let hue: DataHue =
      row.sensitive
      ? .slate
      : TrackerGlyph.hue(row.color) ?? (order.isEmpty ? .slate : order[row.place % order.count])
    ZStack {
      RoundedRectangle(cornerRadius: side > 24 ? tokens.radius.md : tokens.radius.sm)
        .fill(Color(tokens.data.hue(hue)))
      TrackerIcon(name: row.icon, size: side * 0.64, color: Color(tokens.color.surface))
    }
    .frame(width: side, height: side)
    .accessibilityHidden(true)
  }
}

/// The panel's own glyphs, which Keel's set does not have, from the canvas's icon set: the
/// field's magnifier.
enum QuickLogGlyph {
  static let search = GlyphDrawing(
    grid: 16,
    parts: [
      .fill(
        "M 10 7 A 3 3 0 1 0 4 7 A 3 3 0 0 0 10 7 Z M 11 7 A 3.98 3.98 0 0 1 10.158 9.451 "
          + "L 12.854 12.146 A 0.5 0.5 0 1 1 12.147 12.853 L 9.45 10.159 A 4 4 0 1 1 11 7 Z")
    ])
}
