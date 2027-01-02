/// A dashboard as it stands today (`spec/format/dashboard.md`): its title and its panels in the
/// order written, each computed by the engine (`spec/engine/panels.md`).
public struct DashboardToday: Sendable, Equatable, Codable, Identifiable {
  /// The name its file is saved under in `dashboards/`.
  public var name: String
  public var title: String
  public var icon: String?
  public var order: Int?
  public var panels: [PanelToday]

  public var id: String { name }

  public init(
    name: String, title: String, icon: String? = nil, order: Int? = nil, panels: [PanelToday] = []
  ) {
    self.name = name
    self.title = title
    self.icon = icon
    self.order = order
    self.panels = panels
  }
}

/// One panel computed for its tracker: the chart, the days it covers, each bucket's value with
/// its coverage and judgement, and the numbers its summary sentence states. Values are numbers in
/// `unit`, a duration in seconds; a missing value is nil, never zero.
public struct PanelToday: Sendable, Equatable, Codable {
  /// One bar, point or cell.
  public struct Bucket: Sendable, Equatable, Codable {
    /// Its first and last day, as `yyyy-mm-dd`.
    public var first: String
    public var last: String
    /// `closed`, `open` (it holds today, so its value is so far) or `future`.
    public var state: String
    public var value: Double?
    /// The days it counts and those with an entry.
    public var days: Int
    public var daysWithData: Int
    /// The goal's judgement of it: `met`, `missed`, `open`, `uncertain`, `notJudged`,
    /// `beforeStart` or `future`; nil when the goal judges periods of another length.
    public var goal: String?
    /// For a day, how it was marked: `done`, `partial`, `excused`, `skipped`, `na`, `failed` or
    /// `missed`; nil without an entry.
    public var mark: String?

    public init(
      first: String, last: String, state: String, value: Double?, days: Int = 1,
      daysWithData: Int = 0, goal: String? = nil, mark: String? = nil
    ) {
      self.first = first
      self.last = last
      self.state = state
      self.value = value
      self.days = days
      self.daysWithData = daysWithData
      self.goal = goal
      self.mark = mark
    }
  }

  /// A goal as the panel draws it: how it judges, its targets, and today's period so far.
  public struct Goal: Sendable, Equatable, Codable {
    public var name: String
    /// `at_least`, `at_most`, `exactly` or `between`.
    public var comparator: String
    /// The target, or a range's upper end; `low` is a range's lower end.
    public var target: Double
    public var low: Double?
    /// Today's period: its value so far, what is left (`GoalToday.remaining`), its state and
    /// last day; nil members when the goal has no period in force today.
    public var value: Double?
    public var remaining: Double?
    public var state: String?
    public var ends: String?

    public init(
      name: String, comparator: String, target: Double, low: Double? = nil, value: Double? = nil,
      remaining: Double? = nil, state: String? = nil, ends: String? = nil
    ) {
      (self.name, self.comparator, self.target, self.low) = (name, comparator, target, low)
      (self.value, self.remaining, self.state, self.ends) = (value, remaining, state, ends)
    }
  }

  /// One group of a panel split by a field.
  public struct Group: Sendable, Equatable, Codable {
    public var name: String
    public var values: [Double?]
  }

  /// A query panel's rows: one per group, each with how many entries or days it holds, so a
  /// split always shows each group's size, and its value in each column.
  public struct Table: Sendable, Equatable, Codable {
    public struct Column: Sendable, Equatable, Codable {
      public var id: String
      public var label: String?
      public var stat: String
      /// The unit of its values; nil for a count, a duration in seconds.
      public var unit: String?
      public var duration = false

      public init(
        id: String, label: String?, stat: String, unit: String? = nil, duration: Bool = false
      ) {
        (self.id, self.label, self.stat, self.unit, self.duration) = (
          id, label, stat, unit, duration
        )
      }
    }

    public struct Row: Sendable, Equatable, Codable {
      /// The group's value as written; `(none)` for the elements without one.
      public var key: String
      /// The field's label for the value, when it declares one.
      public var label: String?
      public var size: Int
      public var values: [Double?]

      public init(key: String, label: String? = nil, size: Int, values: [Double?]) {
        (self.key, self.label, self.size, self.values) = (key, label, size, values)
      }
    }

    /// `entries` or `days`.
    public var source: String
    /// The label of the field the groups are values of, when it declares one.
    public var group: String?
    public var columns: [Column]
    public var rows: [Row]
    /// The entries or days read, each counted once.
    public var elements: Int
    /// An element can fall in several groups, so the groups do not add up to the whole.
    public var multi = false
    /// More groups were found than one result holds, and the rest are cut.
    public var cut = false
    /// The groups are ISO weekdays, 1 for Monday.
    public var weekdays = false

    public init(
      source: String, group: String? = nil, columns: [Column], rows: [Row], elements: Int,
      multi: Bool = false, cut: Bool = false, weekdays: Bool = false
    ) {
      (self.source, self.group, self.columns, self.rows) = (source, group, columns, rows)
      (self.elements, self.multi, self.cut, self.weekdays) = (elements, multi, cut, weekdays)
    }
  }

  /// One record of a `stat: records` panel (`spec/engine/panels.md`, Records).
  public struct Record: Sendable, Equatable, Codable {
    /// `declared`, `best_day`, `longest_streak` or `longest_gap`.
    public var kind: String
    public var label: String?
    public var group: String?
    /// Nil when nothing set it yet, or when it is not computed; never a stand-in zero.
    public var value: Double?
    public var first: String?
    public var last: String?
    /// A streak's unit; whether the run or gap reaches today; whether the engine computes it.
    public var per: String?
    public var open = false
    public var computed = true
    public var unit: String?
    public var duration = false

    public init(kind: String, label: String? = nil, group: String? = nil, value: Double? = nil) {
      (self.kind, self.label, self.group, self.value) = (kind, label, group, value)
    }
  }

  /// What the summary sentence states, over the closed buckets from the tracker's start.
  public struct Summary: Sendable, Equatable, Codable {
    public var closed = 0
    public var withData = 0
    public var mean: Double?
    public var met = 0
    public var judged = 0
    public var highest: Double?
    /// The first and the last bucket with a value, open ones included.
    public var first: Double?
    public var last: Double?

    public init() {}
  }

  /// One series of a chart of several, read by its own tracker over the panel's buckets.
  public struct Series: Sendable, Equatable, Codable {
    public var tracker: String
    public var title: String
    public var color: String?
    /// Its name in the legend, when the panel writes one; the path drawn, nil for the primary.
    public var label: String?
    public var field: String?
    /// `line` or `bars`; `left`, the upper of the two stacked plots, or `right`, the lower.
    public var chart: String
    public var axis: String
    public var unit: String?
    public var duration = false
    public var buckets: [Bucket] = []
    public var trend: [Double?] = []
    public var compare: [Double?] = []
    public var summary = Summary()

    public init(tracker: String, title: String, chart: String, axis: String) {
      (self.tracker, self.title, self.chart, self.axis) = (tracker, title, chart, axis)
    }
  }

  /// Where today's goal period should be by now, its days elapsed, today counted, of all its
  /// days, the share of it passed, by the clock for a day, and the value less it: above zero past
  /// the pace line (over it, for an `at_most` ceiling), nil without a value.
  public struct Pace: Sendable, Equatable, Codable {
    public var expected: Double
    public var elapsed: Int
    public var days: Int
    public var share: Double
    public var difference: Double?

    public init(
      expected: Double, elapsed: Int, days: Int, share: Double, difference: Double? = nil
    ) {
      (self.expected, self.elapsed, self.days, self.share, self.difference) = (
        expected, elapsed, days, share, difference
      )
    }
  }

  public var tracker: String
  public var title: String
  public var icon: String?
  public var color: String?
  public var sensitive: Bool
  /// `number`, `progress`, `ring`, `bars`, `line`, `heatmap` or `strip`.
  public var chart: String
  public var label: String?
  /// `s`, `m`, `l` or `xl`; nil when the panel writes none.
  public var size: String?
  public var surfaces: [String] = ["menu", "window", "widget"]
  public var show: [String] = []
  /// The path drawn, nil for the primary, and its label when the tracker gives one.
  public var field: String?
  public var fieldLabel: String?
  public var unit: String?
  public var duration = false
  /// Whether the values count days (`distinct_days`), and whether its days are marked done or
  /// not, as a check's are, so an average of them says nothing.
  public var countsDays = false
  public var marks = false
  /// Whether the tracker logs sessions, each whole once written, so a day of them is no running
  /// total; and the range of a scale it draws, which its value axis spans.
  public var session = false
  public var scale: ClosedRange<Double>?
  /// The span: `day`, `week`, `month`, `quarter`, `year`, `lifetime`, `rolling`, `dates` or
  /// `cycle`, its days, and its first and last day.
  public var period: String
  public var days: Int
  public var first: String
  public var last: String
  /// The bucket's period, nil when the whole span is one value.
  public var bucket: String?
  public var buckets: [Bucket] = []
  /// The first day of its weeks, as an ISO weekday: 1 for Monday to 7 for Sunday.
  public var weekStart = 1
  /// The whole span as one value, with its coverage; `uncertain` when it is not computed.
  public var value: Double?
  public var daysWithData = 0
  public var daysCounted = 0
  public var uncertain = false
  /// A metric's value as shown, when the path is a metric.
  public var text: TodayValue?
  public var goal: Goal?
  /// Whether the goal's targets are drawn as a line or band over the buckets.
  public var line = false
  public var trend: [Double?] = []
  public var compare: [Double?] = []
  public var groups: [Group] = []
  public var table: Table?
  public var records: [Record]?
  public var streak: StreakToday?
  public var summary = Summary()
  /// The series of a chart of several, in the order written; its own `buckets` are then empty.
  public var series: [Series] = []
  /// For `show: [pace]` on a progress bar or ring, the pace of today's goal period.
  public var pace: Pace?
  /// The diagnostic codes the panel raises (`chart_unsupported`, `panel_invalid`,
  /// `link_unresolved`).
  public var problems: [String] = []
  /// False when nothing is drawn: its keys do not agree, its tracker is left out, or it asks for
  /// what the engine does not compute.
  public var drawn = true

  public init(
    tracker: String, title: String, chart: String, period: String = "day", days: Int = 1,
    first: String, last: String, sensitive: Bool = false
  ) {
    self.tracker = tracker
    self.title = title
    self.chart = chart
    self.period = period
    self.days = days
    self.first = first
    self.last = last
    self.sensitive = sensitive
  }
}
