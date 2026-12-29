import KeelFixtures
import Testing
import UnicordFormat

// Every case of spec/format/fixtures/expressions.json: a formula parses to the fully bracketed form
// it expects, or is refused with the code it expects.
@Suite struct ExpressionCaseTests {
  static func manifest() throws -> Manifest {
    try SpecFolder.enclosing().manifest(area: "format", group: "expressions")
  }

  @Test(arguments: try manifest().cases)
  func parsesAsTheCaseExpects(_ item: Case) throws {
    let text = try #require(item["input"]?["text"]?.string)
    let expected = try #require(item.expected)
    if let parsed = expected["parsed"]?.string {
      #expect(try Expression.parse(text).bracketed == parsed, "\(item.name)")
    } else {
      let code = try #require(expected["diagnostic"]?["code"]?.string)
      #expect(throws: ExpressionError.self, "\(item.name)") { try Expression.parse(text) }
      do {
        _ = try Expression.parse(text)
      } catch {
        #expect(error.code == code, "\(item.name)")
      }
    }
  }

  @Test func readsAUnitAFileDefines() throws {
    let units = UnitRegistry.builtIn.defining([try EntryBindTests.tracker("{glass: \"250 mL\"}")])
    #expect(try Expression.parse("8 glass", units: units) == .quantity("8", unit: "glass"))
    // Without the file's unit, `glass` is a name after a number, which the grammar refuses.
    #expect(throws: ExpressionError.self) { try Expression.parse("8 glass") }
  }
}

extension ExpressionCaseTests {
  @Test func aBinaryPlusAfterAClosingBracketKeepsItsSpaces() throws {
    #expect(
      try Expression.parse("days_since(value > 0) + 1").bracketed
        == "(+ (days_since (> value 0)) 1)")
    #expect(try Expression.parse("[1] - (2)").bracketed == "(- (list 1) 2)")
    #expect(throws: ExpressionError.self) { try Expression.parse("f(x)+ 1") }
  }
}
