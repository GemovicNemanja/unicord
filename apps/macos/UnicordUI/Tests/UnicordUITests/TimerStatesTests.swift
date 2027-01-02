import Foundation
import Synchronization
import Testing
import UnicordService

@testable import UnicordUI

/// A running session timer in the menu ("Timer States", "Menu Stale Timer Question"): its row's
/// words and Stop, the question Needs you asks once it runs past `timers.max_open_hours`, Keep,
/// and the menu bar icon's timer state.
@MainActor struct TimerStatesTests {
  /// 2026-12-20 23:25 in Europe/Belgrade, as the boards' menu bar clock reads.
  nonisolated static let now = Date(timeIntervalSince1970: 1_797_805_500)

  nonisolated static func ago(_ seconds: Int) -> Int {
    Int(now.timeIntervalSince1970) * 1000 - seconds * 1000
  }

  static func library(running seconds: Int, sensitive: Bool = false) -> MemoryLibrary {
    MemoryLibrary(trackers: [
      TrackerToday(
        slug: "deep-work", name: "Deep work", sensitive: sensitive, kind: .session,
        goal: GoalToday(label: "≥ 2h / day", fraction: 0.5, state: .met),
        actions: [ActionSummary(id: "stop", label: "Stop", oneTap: true, timer: .stop)],
        running: RunningTimer(id: "entry-1", started: ago(seconds), staleAfter: 16 * 3600)),
      TrackerToday(
        slug: "reading", name: "Reading", kind: .session,
        actions: [ActionSummary(id: "start", label: "Start", oneTap: true, timer: .start)]),
    ])
  }

  func model(_ library: MemoryLibrary, at date: Date = TimerStatesTests.now) async -> MenuModel {
    let model = MenuModel(
      library: library, now: { date }, timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    return model
  }

  @Test func aRunningRowSaysHowLongAndStaysOpenWithItsStop() async throws {
    var heard: [Bool] = []
    let model = MenuModel(
      library: Self.library(running: 3900), now: { Self.now },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    model.onTimers = { heard.append($0) }
    await model.refresh()
    let row = try #require(model.rows.first)
    #expect(row.lines == ["Running · 1 h 05 min"])
    #expect(row.running?.elapsed == "1h 05m" && row.running?.stale == false)
    // Its goal is met, yet the row stays open, where its Stop is.
    #expect(!row.done && model.openRows.map(\.id) == ["deep-work", "reading"])
    #expect(model.timerRunning && heard == [true])
    #expect(model.staleTimers.isEmpty && !model.needsYou)
    let reading = try #require(model.rows.last)
    #expect(reading.running == nil && reading.actions.map(\.starts) == [true])
    #expect(reading.actions.map(\.title) == ["Start"])
  }

  @Test func shortAndLongRunsReadAsTheBoardsWriteThem() {
    let words = TimerWords(
      locale: Locale(identifier: "en_GB"), calendar: Calendar(identifier: .gregorian))
    #expect(words.line(25 * 60) == "25 min" && words.line(30) == "0 min")
    #expect(words.line(3600 + 5 * 60) == "1 h 05 min" && words.line(16 * 3600) == "16 h 00 min")
    #expect(words.button(12 * 60, whole: false) == "12m")
    #expect(words.button(3600 + 5 * 60, whole: false) == "1h 05m")
    #expect(words.button(2 * 3600, whole: false) == "2h")
    #expect(words.button(16 * 3600 + 3 * 60, whole: true) == "16h")
  }

  @Test func aStaleTimerIsAskedAboutUntilKept() async throws {
    let model = await model(Self.library(running: 16 * 3600 + 60))
    let row = try #require(model.rows.first)
    #expect(row.lines == ["Running · needs a check"] && row.running?.elapsed == "16h")
    let asked = try #require(model.staleTimers.first)
    #expect(asked.title == "Deep work")
    #expect(asked.question == "Running for 16 h · still running?")
    #expect(asked.started == "Started 07:24")
    #expect(model.needsYou && model.needsYouLabel == "Needs you · 1")

    model.keep("deep-work")
    #expect(model.staleTimers.isEmpty && !model.needsYou)
    #expect(model.rows.first?.lines == ["Running · 16 h 01 min"])
    // Reading the folder again keeps the answer; the panel closing does too.
    await model.refresh()
    model.panelClosed()
    #expect(model.staleTimers.isEmpty)
  }

  @Test func aTimerStartedOnAnotherDaySaysWhichDay() async throws {
    let model = await model(Self.library(running: 30 * 3600))
    #expect(model.staleTimers.first?.started == "Started Sat 17:25")
  }

  @Test func aHiddenSensitiveTimerAsksWithoutItsNumbers() async throws {
    let model = await model(Self.library(running: 17 * 3600, sensitive: true))
    let asked = try #require(model.staleTimers.first)
    #expect(asked.question == "Still running?" && asked.started == nil)
    model.toggleReveal("deep-work")
    #expect(model.staleTimers.first?.question == "Running for 17 h · still running?")
  }

  @Test func retellingMovesTheTime() async throws {
    let date = Mutex(Self.now)
    let library = Self.library(running: 60)
    let model = MenuModel(
      library: library, now: { date.withLock { $0 } },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    await model.refresh()
    #expect(model.rows.first?.lines == ["Running · 1 min"])
    date.withLock { $0 = Self.now.addingTimeInterval(25 * 60) }
    model.retell()
    #expect(model.rows.first?.lines == ["Running · 26 min"])
  }

  @Test func stopRunsTheTrackersStopAction() async throws {
    let library = Self.library(running: 600)
    let model = await model(library)
    model.stopTimer("deep-work")
    await model.settle()
    #expect(library.logged.map(\.tracker) == ["deep-work"])
  }

  @Test func aStopThatStayedOnItsStartDaySaysWhyInItsRow() {
    let entry = LoggedEntry(tracker: "deep-work", line: "21:00..07:00", day: "2026-12-31")
    #expect(MenuModel.outcome(entry) == WriteOutcome(text: "Logged “21:00..07:00”", failed: false))
    var stayed = entry
    stayed.stayed = .validationFailed("trackers/deep-work/2026-12.a1b2c3.md: block_orphan")
    #expect(
      MenuModel.outcome(stayed)
        == WriteOutcome(
          text: "Stopped on its start day: moving it would leave an invalid file.", failed: true))
    stayed.stayed = .storageFailed("trackers/deep-work/2027-01.a1b2c3.md")
    #expect(
      MenuModel.outcome(stayed)
        == WriteOutcome(
          text: "Stopped on its start day: Unicord couldn’t write to the disk.", failed: true))
  }

  @Test func aSensitiveTrackersTimerNeverLightsTheHorn() async throws {
    var heard: [Bool] = []
    let model = MenuModel(
      library: Self.library(running: 600, sensitive: true), now: { Self.now },
      timeZone: TimeZone(identifier: "Europe/Belgrade") ?? .gmt,
      locale: Locale(identifier: "en_GB"))
    model.onTimers = { heard.append($0) }
    await model.refresh()
    #expect(model.timerRunning && !model.hornLit && heard == [false])
    // Revealing its row tells the menu bar nothing either.
    model.toggleReveal("deep-work")
    #expect(!model.hornLit)
  }

  @Test func theRowsAreRetoldOnlyWhileATimerRuns() async throws {
    let running = await model(Self.library(running: 600))
    #expect(running.ticking == nil)
    running.start()
    await running.refresh()
    #expect(running.ticking != nil)
    running.stop()
    #expect(running.ticking == nil)

    let idle = await model(
      MemoryLibrary(trackers: [TrackerToday(slug: "reading", name: "Reading", kind: .session)]))
    idle.start()
    await idle.refresh()
    #expect(idle.ticking == nil)
    idle.stop()
  }

  @Test func theHornTurnsOneBandUpTheSpiralWhileATimerRuns() {
    var reduced = false
    let horn = HornTimer(reducesMotion: { reduced })
    #expect(horn.lit == nil && horn.label == "Unicord")
    horn.advance()
    #expect(horn.lit == 4)
    horn.advance()
    horn.advance()
    horn.advance()
    horn.advance()
    #expect(horn.lit == 0)
    horn.advance()
    #expect(horn.lit == 4)
    reduced = true
    horn.advance()
    #expect(horn.lit == ProgressHorn.stillBand && horn.label == "Unicord, a timer is running")
    horn.follow(running: false)
    #expect(horn.lit == nil)
    horn.follow(running: true)
    #expect(horn.lit == ProgressHorn.stillBand)
    horn.follow(running: false)
    #expect(horn.lit == nil)
    #expect(ProgressHorn.menuBarImage(lit: 3).isTemplate)
  }
}
