import Foundation
import Testing
import UnicordService

@testable import UnicordUI

@MainActor struct MenuModelTests {
  func loaded(_ library: MemoryLibrary = .sample()) async -> MenuModel {
    let model = MenuModel(library: library)
    await model.refresh()
    return model
  }

  @Test func rowsShowTodaysValueGoalStreakAndOneTapActions() async throws {
    let model = await loaded()
    #expect(model.rows.map(\.id) == ["water", "focus", "stretch", "journal"])
    let water = try #require(model.rows.first)
    #expect(water.value == "3 glass")
    #expect(water.lines == ["3\u{00A0}glass · 8 glass a day"])
    #expect(water.fraction == 3.0 / 8.0)
    #expect(water.actions.map(\.title) == ["+1 glass"])
    #expect(model.rows.map(\.place) == [0, 1, 2, 3])
    let stretch = try #require(model.rows.first { $0.id == "stretch" })
    #expect(stretch.lines == ["No entry yet · Every day"])
    let journal = try #require(model.rows.last)
    #expect(journal.value == nil)
    #expect(journal.sensitive)
    #expect(journal.lines == ["No entry yet · 1 problem"])
    #expect(journal.fraction == nil)
    #expect(!journal.hasGoal)
  }

  @Test func aRingNeverDrawsPastItsEnds() {
    let over = TrackerToday(
      slug: "t", name: "T", goal: GoalToday(label: "x", fraction: 1.4, state: .met))
    let under = TrackerToday(
      slug: "u", name: "U", goal: GoalToday(label: "x", fraction: -0.2, state: .open))
    #expect(MenuModel.row(over, place: 0).fraction == 1)
    #expect(MenuModel.row(under, place: 0).fraction == 0)
  }

  @Test func doneTrackersFoldIntoOneLineUnderTheTodayCount() async {
    let library = MemoryLibrary(trackers: [
      TrackerToday(slug: "a", name: "A", goal: GoalToday(label: "x", fraction: 1, state: .met)),
      TrackerToday(slug: "b", name: "B", goal: GoalToday(label: "x", fraction: 0.5, state: .open)),
      TrackerToday(slug: "c", name: "C", goal: GoalToday(label: "x", fraction: 1, state: .met)),
      TrackerToday(slug: "d", name: "D"),
    ])
    let model = await loaded(library)
    #expect(model.todayLabel == "Today · 2 of 3")
    #expect(model.openRows.map(\.id) == ["b", "d"])
    #expect(model.doneRows.map(\.id) == ["a", "c"])
    #expect(model.doneLine == "2 done · A, C")
    model.toggleDone()
    #expect(model.doneOpen)
    #expect(model.escape())
    #expect(!model.doneOpen)
  }

  @Test func withoutGoalsTodayIsJustToday() async {
    let model = await loaded(MemoryLibrary(trackers: [TrackerToday(slug: "a", name: "A")]))
    #expect(model.todayLabel == "Today")
    #expect(model.doneLine == nil)
  }

  @Test func onlyOneTapActionsGetAButton() {
    let tracker = TrackerToday(
      slug: "t", name: "T",
      actions: [
        ActionSummary(id: "a", label: "A", oneTap: true),
        ActionSummary(id: "b", label: "B", oneTap: false),
      ])
    #expect(MenuModel.row(tracker, place: 0).actions.map(\.id) == ["a"])
  }

  @Test func goalStatesReadAsWordsFirst() {
    #expect(TodayLines.goalWords(.init(label: "8 a day", state: .met)) == "Goal met · 8 a day")
    #expect(TodayLines.goalWords(.init(label: "8 a day", state: .missed)) == "Missed · 8 a day")
    #expect(TodayLines.goalWords(.init(label: "8 a day", state: .uncertain)) == "No data · 8 a day")
    #expect(TodayLines.goalWords(.init(label: "8 a day", state: .open)) == "8 a day")
  }

  @Test func problemsAreCountedAndListedWithTheirFile() async {
    let model = await loaded()
    #expect(model.needsYouLabel == "Needs you · 1")
    #expect(model.problems.map(\.path) == ["trackers/journal.md"])
    #expect(model.problems.first?.file == URL(filePath: "/memory/sample/trackers/journal.md"))
    #expect(
      MenuModel.file("/elsewhere/a.md", in: URL(filePath: "/f/"))
        == URL(filePath: "/elsewhere/a.md"))
    #expect(MenuModel.file("", in: URL(filePath: "/f/")) == nil)
  }

  @Test func settingsShowOnlyWhileTheFolderHasTheFile() async throws {
    let root = FileManager.default.temporaryDirectory.appending(
      path: "unicord-ui-settings-\(UUID())", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    let model = await loaded(MemoryLibrary(folder: root.path))
    #expect(model.settingsFile == nil)
    let file = root.appending(path: "unicord.yaml")
    try Data("version: 1\n".utf8).write(to: file)
    await model.refresh()
    #expect(model.settingsFile?.path == file.path)
  }

  @Test func theLogFieldOpensOnTheFirstTrackerAndLogsALine() async throws {
    let library = MemoryLibrary.sample()
    let model = await loaded(library)
    model.toggleLog()
    #expect(model.logOpen)
    #expect(model.logTracker == "water")
    model.logDraft = "2 glass"
    model.submitLog()
    await model.settle()
    #expect(library.logged.map(\.line) == ["2 glass"])
    #expect(model.logDraft == "")
    #expect(model.logOpen)
    #expect(model.logOutcome == WriteOutcome(text: "Logged “2 glass”", failed: false))
    #expect(model.rows.first?.value == "5 glass")
    #expect(model.busy.isEmpty)
    model.toggleLog()
    #expect(!model.logOpen)
    #expect(model.logOutcome == nil)
  }

  @Test func aRefusedLineStaysInTheFieldWithItsError() async {
    let model = await loaded()
    model.toggleLog()
    model.logTracker = "gone"
    model.logDraft = "1"
    model.submitLog()
    await model.settle()
    #expect(model.logDraft == "1")
    #expect(model.logOutcome == WriteOutcome(text: "Nothing named “gone” exists.", failed: true))
  }

  @Test func aTrackerThatIsGoneIsNoLongerChosen() async throws {
    let library = MemoryLibrary.sample()
    let model = await loaded(library)
    model.logTracker = "gone"
    await model.refresh()
    #expect(model.logTracker == nil)
  }

  @Test func anEmptyLineWritesNothing() async {
    let library = MemoryLibrary.sample()
    let model = await loaded(library)
    model.toggleLog()
    model.logDraft = "   "
    model.submitLog()
    await model.settle()
    #expect(library.logged.isEmpty)
    #expect(model.logOutcome == nil)
  }

  @Test func aOneTapActionLogsItsLineAndSaysSoInItsRow() async {
    let library = MemoryLibrary.sample()
    let model = await loaded(library)
    model.perform(action: "done", tracker: "stretch")
    await model.settle()
    #expect(library.logged.map(\.line) == ["done"])
    #expect(model.outcomes["stretch"] == WriteOutcome(text: "Logged “done”", failed: false))
  }

  @Test func escapeClosesTheInnermostPartFirst() async {
    let model = await loaded()
    #expect(!model.hasOpenPart)
    #expect(!model.escape())
    model.toggleConnect()
    model.toggleLog()
    #expect(model.hasOpenPart)
    #expect(model.escape())
    #expect(!model.logOpen && model.connectOpen)
    #expect(model.escape())
    #expect(!model.hasOpenPart)
    #expect(!model.escape())
  }

  @Test func theConnectCommandRunsTheBundledCli() {
    let model = MenuModel(library: MemoryLibrary())
    #expect(
      model.connectCommand
        == "claude mcp add unicord -- /Applications/Unicord.app/Contents/Helpers/unicord mcp")
    let moved = MenuModel(library: MemoryLibrary(), helper: "/opt/My Apps/unicord")
    #expect(moved.connectCommand == "claude mcp add unicord -- '/opt/My Apps/unicord' mcp")
  }

  @Test func copyingMarksItsRowUntilThePanelCloses() {
    let model = MenuModel(library: MemoryLibrary())
    model.markCopied("connect")
    #expect(model.copied == "connect")
    model.panelClosed()
    #expect(model.copied == nil)
  }

  @Test func theAppearanceIsChosenAndKeptAcrossOpenings() {
    let model = MenuModel(library: MemoryLibrary())
    #expect(model.appearance == .system)
    model.choose(appearance: .dark)
    model.panelClosed()
    #expect(model.appearance == .dark)
    #expect(AppearanceChoice.allCases.map(\.title) == ["System", "Light", "Dark"])
  }

  @Test func theExamplePromptsAreTheArtboardsOwn() {
    #expect(MenuModel.ideas.count == 2)
    #expect(MenuModel.ideas.allSatisfy { $0.hasPrefix("“") && $0.hasSuffix("”") })
  }

  @Test func aChangeMadeElsewhereShowsWithoutAReopen() async throws {
    let library = MemoryLibrary.sample()
    let model = MenuModel(library: library)
    model.start()
    defer { model.stop() }
    try await waitUntil { model.rows.count == 4 }
    _ = try await library.log(tracker: "water", line: "4")
    try await waitUntil { model.rows.first?.value == "7 glass" }
  }

  @Test func sensitiveValuesBlurAgainWhenThePanelCloses() async {
    let model = await loaded()
    model.toggleReveal("journal")
    #expect(model.revealed == ["journal"])
    model.toggleReveal("journal")
    #expect(model.revealed.isEmpty)
    model.toggleReveal("journal")
    model.toggleLog()
    model.toggleConnect()
    model.toggleDone()
    model.panelClosed()
    #expect(model.revealed.isEmpty)
    #expect(!model.hasOpenPart)
  }

  @Test func everyErrorReadsAsASentence() {
    let errors: [LibraryError] = [
      .notFound("x"), .invalidArguments("line"), .invalidArguments("goal"),
      .validationFailed("bad"), .nameUnavailable("x"), .folderBusy, .writeOvertaken("x"),
      .dataFolderUnavailable("missing"), .storageFailed("io"),
    ]
    let messages = errors.map(MenuModel.message)
    #expect(Set(messages).count == errors.count)
    #expect(messages.allSatisfy { !$0.contains("'") })
  }

  @Test func theHeaderReadsTheInjectedDay() {
    let model = MenuModel(
      library: MemoryLibrary(), now: { Date(timeIntervalSince1970: 1_766_448_000) },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    #expect(model.dateLine == "Tue 23 Dec")
  }

  @Test func aFailureBeforeTheLibraryShowsAboveTheRows() async {
    let model = MenuModel(library: MemoryLibrary(), failure: "No folder")
    await model.refresh()
    #expect(model.failure == "No folder")
  }

  /// Lets the model's tasks run until `condition` holds, failing after many turns, never sleeping.
  func waitUntil(_ condition: () -> Bool) async throws {
    for _ in 0..<10_000 {
      if condition() { return }
      await Task.yield()
    }
    Issue.record("the condition never held")
  }
}
