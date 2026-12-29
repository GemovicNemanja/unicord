import AppKit
import KeelDesign
import KeelDesignConfig
import SwiftUI

/// The Progress Horn, Unicord's mark: five bands rising up a horn on a 24 point grid, each a
/// stroke with round caps. The menu bar draws it in one colour as a template image; the menu's
/// head draws the two back bands at 40% of the ink, the wordmark lockup's two tones.
public enum ProgressHorn {
  /// Each band's two ends on the 24 point grid, from the back of the horn to its mouth.
  static let bands: [(CGPoint, CGPoint)] = [
    (CGPoint(x: 14.64, y: 3.2), CGPoint(x: 14.65, y: 3.2)),
    (CGPoint(x: 12.94, y: 7.48), CGPoint(x: 15.06, y: 6.16)),
    (CGPoint(x: 11.22, y: 11.92), CGPoint(x: 15.45, y: 9.27)),
    (CGPoint(x: 9.49, y: 16.36), CGPoint(x: 15.84, y: 12.38)),
    (CGPoint(x: 7.76, y: 20.8), CGPoint(x: 16.24, y: 15.5)),
  ]
  /// How many of the bands, from the back, the two-tone mark draws faint.
  static let faintBands = 2
  /// The faint bands' share of the ink.
  static let faintOpacity = 0.4
  /// The grid the bands are placed on.
  static let grid: CGFloat = 24
  /// The menu bar glyph's side and stroke on the grid (the "Menu Bar Glyph Actual Size" artboard).
  static let menuBarSize: CGFloat = 18
  static let menuBarStroke: CGFloat = 2.4
  /// The menu head's glyph: its side and its stroke on the grid ("Menu Head", "Progress Horn Glyph").
  public static let headSize: CGFloat = 20
  static let headStroke: CGFloat = 2.6

  /// One band as path data, with a space after each command letter.
  static func data(_ band: (CGPoint, CGPoint)) -> String {
    func number(_ value: CGFloat) -> String {
      let rounded = (value * 100).rounded() / 100
      return rounded == rounded.rounded() ? String(Int(rounded)) : String(Double(rounded))
    }
    return "M \(number(band.0.x)) \(number(band.0.y)) L \(number(band.1.x)) \(number(band.1.y))"
  }

  /// The bands from `range`, stroked `lineWidth` wide on the grid.
  static func drawing(_ range: Range<Int>, lineWidth: CGFloat) -> GlyphDrawing {
    GlyphDrawing(
      grid: Double(grid),
      parts: bands[range].map { .stroke(data($0), lineWidth: Double(lineWidth)) })
  }

  /// The menu bar's icon: every band in black at full strength, 18 points square, marked as a
  /// template so the menu bar tints it for its own appearance.
  public static func menuBarImage() -> NSImage {
    let side = menuBarSize
    let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
      guard let context = NSGraphicsContext.current?.cgContext else { return false }
      context.scaleBy(x: side / grid, y: side / grid)
      context.setLineCap(.round)
      context.setLineJoin(.round)
      context.setLineWidth(menuBarStroke)
      context.setStrokeColor(NSColor.black.cgColor)
      for band in bands {
        context.move(to: band.0)
        context.addLine(to: band.1)
      }
      context.strokePath()
      return true
    }
    image.isTemplate = true
    return image
  }
}

/// The two-tone mark in one ink: the back bands faint, the rest at full strength.
struct ProgressHornMark: View {
  let size: CGFloat
  let color: Color

  var body: some View {
    let count = ProgressHorn.bands.count
    let faint = ProgressHorn.faintBands
    ZStack {
      GlyphView(
        ProgressHorn.drawing(0..<faint, lineWidth: ProgressHorn.headStroke), size: size,
        color: color.opacity(ProgressHorn.faintOpacity))
      GlyphView(
        ProgressHorn.drawing(faint..<count, lineWidth: ProgressHorn.headStroke), size: size,
        color: color)
    }
    .frame(width: size, height: size)
    .accessibilityHidden(true)
  }
}

/// The lockup in the menu's head: the two-tone mark, then "Uni" bold in the ink and "cord" regular
/// in the muted role, in the heading role, heard as the product's name.
struct BrandLockup: View {
  @Environment(\.keelTokens) private var tokens

  var body: some View {
    HStack(spacing: tokens.space.s8) {
      ProgressHornMark(size: ProgressHorn.headSize, color: Color(tokens.color.ink))
      HStack(alignment: .firstTextBaseline, spacing: 0) {
        Text(verbatim: "Uni").keelType(.heading, weight: .bold)
          .foregroundStyle(Color(tokens.color.ink))
        Text(verbatim: "cord").keelType(.heading)
          .foregroundStyle(Color(tokens.color.muted))
      }
      // The wordmark's own tracking, part of the brand rather than the type scale.
      .tracking(-0.3)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(Text(verbatim: "Unicord"))
    .accessibilityAddTraits(.isHeader)
  }
}
