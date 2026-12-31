import AppKit
import KeelDesign
import KeelDesignConfig
import SwiftUI

/// The menu's own glyphs, which Keel's set does not have, from the canvas's icon set: the
/// "Log an entry" plus and the prompt rows' speech bubble.
enum MenuGlyph {
  static let plus = GlyphDrawing(
    grid: 16,
    parts: [
      .fill(
        "M 7.5 12.5 V 8.5 H 3.5 A 0.5 0.5 0 0 1 3.5 7.5 H 7.5 V 3.5 A 0.5 0.5 0 0 1 8.5 3.5 V 7.5 "
          + "H 12.5 A 0.5 0.5 0 0 1 12.5 8.5 H 8.5 V 12.5 A 0.5 0.5 0 0 1 7.5 12.5 Z")
    ])
  static let bubble = GlyphDrawing(
    grid: 16,
    parts: [
      .fill(
        "M 12 5.5 A 1 1 0 0 0 11 4.5 H 5 A 1 1 0 0 0 4 5.5 V 9.5 A 1 1 0 0 0 5 10.5 H 6 "
          + "A 0.5 0.5 0 0 1 6.5 11 V 11.959 L 8.188 10.609 A 0.5 0.5 0 0 1 8.5 10.5 H 11 "
          + "A 1 1 0 0 0 12 9.5 Z M 13 9.5 A 2 2 0 0 1 11 11.5 H 8.676 L 6.313 13.39 "
          + "A 0.5 0.5 0 0 1 5.5 13 V 11.5 H 5 A 2 2 0 0 1 3 9.5 V 5.5 A 2 2 0 0 1 5 3.5 H 11 "
          + "A 2 2 0 0 1 13 5.5 Z")
    ])
}

/// The 1 point rule between the menu's sections, in the edge role.
struct MenuRule: View {
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    Rectangle().fill(Color(tokens.color.edge)).frame(height: 1).accessibilityHidden(true)
  }
}

/// A section of the menu's body: its rows 8 in from its edges, under a rule unless the head's
/// rule stands for it.
struct MenuSection<Content: View>: View {
  var ruled = false
  @ViewBuilder let content: Content
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    VStack(alignment: .leading, spacing: tokens.space.s2) { content }
      .padding(tokens.space.s8)
      .frame(maxWidth: .infinity, alignment: .leading)
      .overlay(alignment: .top) { if ruled { MenuRule() } }
  }
}

/// A section's label ("Menu Section Label"): the section role at medium weight in the muted role,
/// in sentence case.
struct MenuSectionLabel: View {
  let text: String
  @Environment(\.keelTokens) private var tokens

  init(_ text: String) { self.text = text }

  var body: some View {
    Text(verbatim: text)
      .keelType(.section, weight: .medium)
      .foregroundStyle(Color(tokens.color.muted))
      .monospacedDigit()
      .keelNumber(text)
      .padding(.horizontal, tokens.space.s8)
      .padding(.top, tokens.space.s4)
      .padding(.bottom, tokens.space.s6)
      .accessibilityAddTraits(.isHeader)
  }
}

/// The raised fill a row of the menu takes while the pointer is on it, at once, as a native menu's
/// does: hover is never animated.
struct MenuHover: ViewModifier {
  @State private var hovering = false
  @Environment(\.keelTokens) private var tokens

  func body(content: Content) -> some View {
    content
      .background(
        RoundedRectangle(cornerRadius: tokens.radius.md)
          .fill(hovering ? Color(tokens.color.raised) : .clear)
          .keelStill()
      )
      .onHover { hovering = $0 }
  }
}

extension View {
  func menuHover() -> some View { modifier(MenuHover()) }
}

/// A command row ("Menu Row"): its glyph in the muted role, its label in the body role, and at
/// its end its detail or its shortcut, which the row answers while the menu shows.
struct MenuCommandRow: View {
  let title: String
  let glyph: GlyphDrawing
  let shortcut: Character?
  let detail: String?
  let action: () -> Void
  @Environment(\.keelTokens) private var tokens

  init(
    _ title: String, glyph: GlyphDrawing, shortcut: Character? = nil, detail: String? = nil,
    action: @escaping () -> Void
  ) {
    self.title = title
    self.glyph = glyph
    self.shortcut = shortcut
    self.detail = detail
    self.action = action
  }

  /// The shortcut as the row shows it, "⌘L".
  static func label(_ key: Character) -> String { "⌘" + String(key).uppercased() }

  var body: some View {
    Button(action: action) {
      HStack(spacing: tokens.space.s10) {
        GlyphView(glyph, size: 18, color: Color(tokens.color.muted))
        Text(verbatim: title).keelType(.body).foregroundStyle(Color(tokens.color.body))
        Spacer(minLength: 0)
        if let detail {
          Text(verbatim: detail).keelType(.caption).foregroundStyle(Color(tokens.color.muted))
        }
        if let shortcut {
          Text(verbatim: Self.label(shortcut))
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .frame(minWidth: tokens.space.s24, alignment: .trailing)
        }
      }
      .padding(.horizontal, tokens.space.s8)
      .padding(.vertical, tokens.space.s6)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.wholeLabel)
    .keyboardShortcut(shortcut.map { KeyboardShortcut(KeyEquivalent($0), modifiers: .command) })
    .menuHover()
    .accessibilityLabel(title)
  }
}

/// A row's 28 point tile at the medium radius: a glyph on a fill.
struct MenuTile: View {
  let glyph: GlyphDrawing
  let fill: Color
  let ink: Color
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: tokens.radius.md).fill(fill)
      GlyphView(glyph, size: 18, color: ink)
    }
    .frame(width: 28, height: 28)
    .accessibilityHidden(true)
  }
}

/// A row that leads somewhere ("Menu Waiting Row"): its tile, its title at medium weight with its
/// detail under it, and a chevron.
struct MenuWaitingRow: View {
  let title: String
  let detail: String
  let tile: MenuTile
  var open = false
  let action: (() -> Void)?
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    Button {
      action?()
    } label: {
      HStack(spacing: tokens.space.s12) {
        tile
        VStack(alignment: .leading, spacing: 0) {
          Text(verbatim: title)
            .keelType(.body, weight: .medium)
            .foregroundStyle(Color(tokens.color.ink))
            .lineLimit(1)
            .truncationMode(.middle)
          Text(verbatim: detail)
            .keelType(.caption)
            .foregroundStyle(Color(tokens.color.muted))
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
        if action != nil {
          GlyphView(
            open ? .chevronDown : .chevronRight, size: 16, color: Color(tokens.color.muted)
          )
          .keelCrossfade(open)
        }
      }
      .padding(tokens.space.s8)
      .frame(maxWidth: .infinity, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.wholeLabel)
    .disabled(action == nil)
    .menuHover()
    .accessibilityElement(children: .combine)
  }
}

/// A small secondary button led by Keel's copy glyph, reading "Copy", or "Copied" once used.
struct CopyButton: View {
  let copied: Bool
  let action: () -> Void
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    Button(action: action) {
      HStack(spacing: tokens.space.s6) {
        GlyphView(copied ? .check : .copy, size: 14, color: Color(tokens.color.body))
          .keelCrossfade(copied)
        Text(verbatim: copied ? tr("Copied") : tr("Copy"))
      }
    }
    .buttonStyle(.keel(.secondary, size: .small))
    .keelAnimates(.state, value: copied)
  }
}

// MARK: Needs you

/// Needs you: each problem the folder holds, by its file, which the row opens in the person's
/// editor, with its message under it.
struct NeedsYouSection: View {
  @Bindable var model: MenuModel
  let effects: MenuEffects
  let ruled: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    MenuSection(ruled: ruled) {
      MenuSectionLabel(model.needsYouLabel)
      ForEach(model.staleTimers) { timer in
        StaleTimerRow(model: model, timer: timer).keelTransition(.list)
      }
      ForEach(model.problems) { problem in
        MenuWaitingRow(
          title: problem.path, detail: problem.message,
          tile: MenuTile(
            glyph: KeelGlyph.warning.drawing(size: 18), fill: Color(tokens.color.warnBg),
            ink: Color(tokens.color.warn)),
          action: problem.file.map { file in { effects.openFile(file) } }
        )
        .keelTransition(.list)
      }
    }
    .keelAnimates(.list, value: model.staleTimers.map(\.id) + model.problems.map(\.id))
  }
}

/// A running timer past `timers.max_open_hours` ("Menu Stale Timer Question"): its tile in the
/// warning tone, the tracker's name, the question in the warning ink, when it started, and Keep,
/// which asks no more until the app quits.
struct StaleTimerRow: View {
  @Bindable var model: MenuModel
  let timer: StaleTimer
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(alignment: .top, spacing: tokens.space.s12) {
      MenuTile(
        glyph: KeelGlyph.recent.drawing(size: 18), fill: Color(tokens.color.warnBg),
        ink: Color(tokens.color.warn))
      VStack(alignment: .leading, spacing: tokens.space.s8) {
        VStack(alignment: .leading, spacing: 0) {
          Text(verbatim: timer.title)
            .keelType(.body, weight: .medium)
            .foregroundStyle(Color(tokens.color.ink))
            .lineLimit(1)
          Text(verbatim: timer.question)
            .keelType(.caption, weight: .medium)
            .foregroundStyle(Color(tokens.color.warn))
            .fixedSize(horizontal: false, vertical: true)
          if let started = timer.started {
            Text(verbatim: started)
              .keelType(.caption)
              .foregroundStyle(Color(tokens.color.muted))
              .monospacedDigit()
          }
        }
        Button(tr("Keep")) { model.keep(timer.id) }
          .buttonStyle(.keel(.secondary, size: .small))
      }
      Spacer(minLength: 0)
    }
    .padding(tokens.space.s8)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

// MARK: Get started

/// The body while the folder has no trackers ("Menu Empty"): the note, how to connect an agent,
/// two prompts to copy into one, and the Templates window's two ways in.
struct GetStartedSection: View {
  @Bindable var model: MenuModel
  let effects: MenuEffects
  let ruled: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    MenuSection(ruled: ruled) {
      KeelNotice(tr("No trackers yet."), glyph: .infoCircle)
        .padding(.horizontal, tokens.space.s8)
        .padding(.top, tokens.space.s8)
        .padding(.bottom, tokens.space.s4)
      MenuSectionLabel(tr("Get started"))
      MenuWaitingRow(
        title: tr("Connect an agent"), detail: tr("Let Claude Code or Codex set up trackers"),
        tile: MenuTile(
          glyph: KeelGlyph.link.drawing(size: 18), fill: Color(tokens.color.raised),
          ink: Color(tokens.color.body)),
        open: model.connectOpen, action: { model.toggleConnect() })
      if model.connectOpen { connectSteps.keelTransition(.reveal) }
      ForEach(Array(MenuModel.ideas.enumerated()), id: \.offset) { index, text in
        idea(text, key: "idea-\(index)").keelTransition(.list)
      }
      HStack(spacing: tokens.space.s8) {
        Button {
          effects.openTemplates()
        } label: {
          HStack(spacing: tokens.space.s8) {
            GlyphView(.grid, size: 18, color: Color(tokens.color.body))
            Text(verbatim: tr("Browse templates"))
          }
        }
        .buttonStyle(.keel(.secondary))
        Button {
          effects.openTemplates()
        } label: {
          HStack(spacing: tokens.space.s8) {
            GlyphView(MenuGlyph.plus, size: 16, color: Color(tokens.color.muted))
            Text(verbatim: tr("New tracker"))
          }
        }
        .buttonStyle(.keel(.quiet))
      }
      .padding(tokens.space.s8)
    }
    .keelAnimates(.reveal, value: model.connectOpen)
  }

  /// How to connect Claude Code: the command to run, with its Copy button, under the row.
  private var connectSteps: some View {
    VStack(alignment: .leading, spacing: tokens.space.s8) {
      Text(verbatim: tr("Run this in Terminal, then ask Claude Code to set up a tracker."))
        .keelType(.caption)
        .foregroundStyle(Color(tokens.color.muted))
        .fixedSize(horizontal: false, vertical: true)
      HStack(alignment: .top, spacing: tokens.space.s8) {
        Text(verbatim: model.connectCommand)
          .keelType(.mono)
          .foregroundStyle(Color(tokens.color.ink))
          .fixedSize(horizontal: false, vertical: true)
          .frame(maxWidth: .infinity, alignment: .leading)
        CopyButton(copied: model.copied == "connect") {
          effects.copy(model.connectCommand)
          model.markCopied("connect")
        }
      }
      .padding(tokens.space.s8)
      .background(
        RoundedRectangle(cornerRadius: tokens.radius.md).fill(Color(tokens.color.inset))
      )
      .overlay(
        RoundedRectangle(cornerRadius: tokens.radius.md)
          .strokeBorder(Color(tokens.color.edge), lineWidth: 1)
      )
    }
    .padding(.leading, tokens.space.s8 + 28 + tokens.space.s12)
    .padding(.trailing, tokens.space.s8)
    .padding(.bottom, tokens.space.s8)
  }

  /// A prompt to copy into an agent: its bubble tile, the prompt, and Copy.
  private func idea(_ text: String, key: String) -> some View {
    HStack(alignment: .top, spacing: tokens.space.s12) {
      MenuTile(
        glyph: MenuGlyph.bubble, fill: Color(tokens.color.raised), ink: Color(tokens.color.body))
      Text(verbatim: text)
        .keelType(.body)
        .foregroundStyle(Color(tokens.color.body))
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
      CopyButton(copied: model.copied == key) {
        effects.copy(text.trimmingCharacters(in: CharacterSet(charactersIn: "“”")))
        model.markCopied(key)
      }
    }
    .padding(tokens.space.s8)
  }
}

// MARK: Today

/// Today ("Menu Busy", its Today section): the trackers still open, each with its ring or tile,
/// its meta line and its one-tap actions, then the trackers done today folded into one line.
struct TodaySection: View {
  @Bindable var model: MenuModel
  let ruled: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    MenuSection(ruled: ruled) {
      MenuSectionLabel(model.todayLabel)
      ForEach(model.openRows) { row in
        TodayRowView(model: model, row: row).keelTransition(.list)
      }
      if let line = model.doneLine {
        Button {
          model.toggleDone()
        } label: {
          HStack(spacing: tokens.space.s10) {
            GlyphView(.check, size: 16, color: Color(tokens.color.ok))
              .frame(width: 28)
            Text(verbatim: line)
              .keelType(.caption)
              .foregroundStyle(Color(tokens.color.muted))
              .lineLimit(1)
              .keelNumber(line)
            Spacer(minLength: 0)
            GlyphView(
              model.doneOpen ? .chevronDown : .chevronRight, size: 16,
              color: Color(tokens.color.muted)
            )
            .keelCrossfade(model.doneOpen)
          }
          .padding(.horizontal, tokens.space.s8)
          .padding(.vertical, tokens.space.s8)
          .contentShape(Rectangle())
        }
        .buttonStyle(.wholeLabel)
        .menuHover()
        .keelTransition(.list)
        if model.doneOpen {
          ForEach(model.doneRows) { row in
            TodayRowView(model: model, row: row).keelTransition(.list)
          }
        }
      }
    }
    .keelAnimates(.list, value: shape)
  }

  /// What the section's rows are, by their trackers: a row that joins, leaves or folds into the
  /// done line animates on `list`.
  struct Rows: Equatable {
    let open: [String]
    let done: [String]
    let doneOpen: Bool
  }

  private var shape: Rows {
    Rows(open: model.openRows.map(\.id), done: model.doneRows.map(\.id), doneOpen: model.doneOpen)
  }
}

/// One Today row: the tracker's ring, or its tile when it has no goal, its name and its lines,
/// and at its end its one-tap actions: as buttons while they are as many as the "Menu Busy"
/// artboard's row holds, else one Log menu that lists them all. A
/// sensitive tracker's lines are one blurred stand-in, with the eye that shows them until the menu
/// closes; its actions wait until it shows.
struct TodayRowView: View {
  @Bindable var model: MenuModel
  let row: TrackerRow
  @Environment(\.keelTokens) private var tokens

  /// What a hidden line shows under its blur: a stand-in shaped like a line of values, as the
  /// artboard blurs one, so the values never reach the screen, an image or a screen reader while
  /// they are hidden, nor their length or how many lines there are.
  static let veiled = "0,000 · 00:00 – 00:00"
  /// The blur over a hidden line, as the "Sleep Detail Blurred" layer draws it.
  static let veilBlur: CGFloat = 3
  /// The most one-tap actions a row shows as buttons, as many as the artboard's row holds.
  static let buttons = 2

  var body: some View {
    let hidden = row.sensitive && !model.revealed.contains(row.id)
    let outcome = model.outcomes[row.id]
    let lines = hidden ? [Self.veiled] : row.lines
    HStack(spacing: tokens.space.s10) {
      TrackerTile(row: row)
      VStack(alignment: .leading, spacing: 0) {
        Text(verbatim: row.title)
          .keelType(.body, weight: .medium)
          .foregroundStyle(Color(tokens.color.ink))
          .lineLimit(1)
        ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
          let text = index == 0 ? outcome?.text ?? line : line
          Text(verbatim: text)
            .keelType(.caption)
            .foregroundStyle(
              Color(
                index == 0 && outcome?.failed == true ? tokens.color.danger : tokens.color.muted)
            )
            .monospacedDigit()
            // A line too long beside the row's buttons wraps rather than cutting a number off.
            .fixedSize(horizontal: false, vertical: true)
            .keelNumber(text)
            .blur(radius: hidden && outcome == nil ? Self.veilBlur : 0)
            .accessibilityHidden(hidden)
        }
      }
      Spacer(minLength: 0)
      if !hidden, let running = row.running {
        // A running timer's one button stops it and says how long it has run.
        Button {
          model.stopTimer(row.id)
        } label: {
          HStack(spacing: tokens.space.s6) {
            GlyphView(.square, size: 14, color: Color(tokens.color.body))
            Text(verbatim: running.elapsed).monospacedDigit().keelNumber(running.elapsed)
          }
        }
        .buttonStyle(.keel(.secondary, size: .small))
        .disabled(model.busy.contains(row.id))
        .accessibilityLabel(tr("Stop · \(running.elapsed)"))
      } else if !hidden && row.actions.count <= Self.buttons {
        // The buttons sit 4 apart, as the artboard's presets do.
        HStack(spacing: tokens.space.s4) {
          ForEach(row.actions) { action in
            Button {
              model.perform(action: action.id, tracker: row.id)
            } label: {
              if action.starts {
                HStack(spacing: tokens.space.s6) {
                  GlyphView(.play, size: 14, color: Color(tokens.color.body))
                  Text(verbatim: action.title)
                }
              } else {
                Text(verbatim: action.title)
              }
            }
            .buttonStyle(.keel(.secondary, size: .small))
            .disabled(model.busy.contains(row.id))
          }
        }
      } else if !hidden {
        Menu {
          ForEach(row.actions) { action in
            Button(action.title) { model.perform(action: action.id, tracker: row.id) }
          }
        } label: {
          HStack(spacing: tokens.space.s4) {
            Text(verbatim: tr("Log"))
            GlyphView(.chevronDown, size: 14, color: Color(tokens.color.muted))
          }
        }
        .menuStyle(.button)
        .buttonStyle(.keel(.secondary, size: .small))
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(model.busy.contains(row.id))
      }
      if row.sensitive {
        KeelIconButton(
          hidden ? .eye : .eyeOff, label: hidden ? tr("Show values") : tr("Hide values")
        ) { model.toggleReveal(row.id) }
      }
    }
    .padding(.horizontal, tokens.space.s8)
    .padding(.vertical, tokens.space.s4)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

/// A tracker's 28 point mark, in the data hue its colour names, or its hue by place: with a goal
/// that adds up, its icon inside a ring filled to the share of the goal reached, in that hue
/// whatever the goal's state, so a limit is never coloured as a judgement; without one, or with a
/// goal on a level, its icon on a tile of its hue; sensitive, its icon on a
/// tile of the slate hue with no ring, as the "Menu Sensitive Sleep Blurred" artboard draws it, so
/// the mark says which tracker it is and nothing of its values.
struct TrackerTile: View {
  let row: TrackerRow
  @Environment(\.keelTokens) private var tokens

  /// The ring's drawing on its 28 point square, as the "Progress Ring" of the Today rows has it:
  /// its stroke, its track's and its tint's share of the hue, and the tint's inset.
  static let ringStroke: CGFloat = 2.5
  static let trackOpacity = 0.22
  static let tintOpacity = 0.16
  static let tintInset: CGFloat = 3

  var body: some View {
    let order = tokens.data.hueOrder
    let hue: DataHue =
      row.sensitive
      ? .slate
      : TrackerGlyph.hue(row.color) ?? (order.isEmpty ? .slate : order[row.place % order.count])
    let color = Color(tokens.data.hue(hue))
    ZStack {
      if let fraction = row.fraction, !row.sensitive {
        Circle().fill(color.opacity(Self.tintOpacity)).padding(Self.tintInset)
        Circle().inset(by: Self.ringStroke / 2)
          .stroke(color.opacity(Self.trackOpacity), lineWidth: Self.ringStroke)
        Circle().inset(by: Self.ringStroke / 2)
          .trim(from: 0, to: fraction)
          .stroke(color, style: StrokeStyle(lineWidth: Self.ringStroke, lineCap: .round))
          .rotationEffect(.degrees(-90))
          .keelAnimates(.state, value: fraction)
        TrackerIcon(name: row.icon, size: 14, color: color)
      } else {
        RoundedRectangle(cornerRadius: tokens.radius.md).fill(color)
        TrackerIcon(name: row.icon, size: 18, color: Color(tokens.color.surface))
      }
    }
    .frame(width: 28, height: 28)
    .accessibilityHidden(true)
  }
}

/// A tracker's icon: the Keel glyph its icon names, or the fallback glyph (`TrackerGlyph`).
struct TrackerIcon: View {
  let name: String?
  let size: CGFloat
  let color: Color

  var body: some View {
    GlyphView(TrackerGlyph.glyph(name), size: size, color: color)
  }
}

// MARK: Foot parts

/// The log field under "Log an entry": the tracker it writes to, the line, and the last line's
/// outcome. Return logs the line.
struct LogField: View {
  @Bindable var model: MenuModel
  @FocusState private var focused: Bool
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    let chosen = model.rows.first { $0.id == model.logTracker }
    VStack(alignment: .leading, spacing: tokens.space.s6) {
      HStack(spacing: tokens.space.s6) {
        Menu {
          ForEach(model.rows) { row in
            Button(row.title) { model.logTracker = row.id }
          }
        } label: {
          HStack(spacing: tokens.space.s4) {
            Text(verbatim: chosen?.title ?? MenuModel.missing).lineLimit(1)
            GlyphView(.chevronDown, size: 14, color: Color(tokens.color.muted))
          }
        }
        .menuStyle(.button)
        .buttonStyle(.keel(.secondary, size: .small))
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel(tr("Tracker"))
        TextField(tr("Log a line"), text: $model.logDraft)
          .textFieldStyle(.plain)
          .keelType(.caption)
          .focused($focused)
          .padding(.horizontal, tokens.space.s8)
          .padding(.vertical, tokens.space.s6)
          .background(
            RoundedRectangle(cornerRadius: tokens.radius.md).fill(Color(tokens.color.inset))
          )
          .overlay(
            RoundedRectangle(cornerRadius: tokens.radius.md)
              .strokeBorder(Color(tokens.color.controlEdge), lineWidth: 1)
          )
          .onSubmit { model.submitLog() }
          .disabled(model.logTracker.map { model.busy.contains($0) } ?? true)
      }
      if let outcome = model.logOutcome {
        Text(verbatim: outcome.text)
          .keelType(.caption)
          .foregroundStyle(Color(outcome.failed ? tokens.color.danger : tokens.color.muted))
          .fixedSize(horizontal: false, vertical: true)
          .keelTransition(.reveal)
      }
    }
    .keelAnimates(.reveal, value: model.logOutcome)
    .padding(.leading, tokens.space.s8 + 18 + tokens.space.s10)
    .padding(.trailing, tokens.space.s8)
    .padding(.bottom, tokens.space.s6)
    .onAppear { focused = true }
  }
}

/// The Appearance row: its glyph, its label and the glass switch of System, Light and Dark,
/// which draws the app in the one chosen.
struct AppearanceRow: View {
  @Bindable var model: MenuModel
  let effects: MenuEffects
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(spacing: tokens.space.s10) {
      GlyphView(.contrast, size: 18, color: Color(tokens.color.muted))
      Text(verbatim: tr("Appearance")).keelType(.body).foregroundStyle(Color(tokens.color.body))
      Spacer(minLength: 0)
      KeelSegmentedSwitch(
        tr("Appearance"),
        selection: Binding(
          get: { model.appearance },
          set: { choice in
            model.choose(appearance: choice)
            effects.setAppearance(choice)
          }),
        options: AppearanceChoice.allCases, title: \.title)
    }
    .padding(.horizontal, tokens.space.s8)
    .padding(.vertical, tokens.space.s6)
  }
}
