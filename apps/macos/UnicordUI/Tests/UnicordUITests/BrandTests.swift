import AppKit
import Testing

@testable import UnicordUI

/// The status item's mark.
@MainActor struct BrandTests {
  @Test func theMenuBarIconIsTheHornAsATemplate() {
    let image = ProgressHorn.menuBarImage()
    #expect(image.isTemplate)
    #expect(image.size == NSSize(width: 18, height: 18))
    #expect(ProgressHorn.bands.count == 5)
    #expect(ProgressHorn.data(ProgressHorn.bands[1]) == "M 12.94 7.48 L 15.06 6.16")
    #expect(ProgressHorn.drawing(0..<2, lineWidth: 2.6).parts.count == 2)
  }
}
