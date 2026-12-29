#!/bin/sh
# The generated sample folders of PLAN.md §3.12: the stress corpus of §12.3, which is never stored in
# the repository, and the heavy five-year corpus, which is stored under
# spec/format/fixtures/files/samples/heavy and regenerated here. Each comes from its seed alone: no
# clock, no network, no randomness of the machine and no awk's own rand(), so every run on every
# platform writes the same bytes. Every name in them is invented and generic.
#
#   scripts/sample-data.sh stress <folder> [<seed>]   write the stress corpus and print its hash
#   scripts/sample-data.sh heavy <folder>             write the heavy corpus
#   scripts/sample-data.sh hash <folder>              print a folder's corpus hash
#   scripts/sample-data.sh check                      what `make check` runs (below)
#
# A folder's corpus hash is the SHA-256 of the listing that `sha256sum` prints for every file in it,
# `<hash>  ./<path>`, one line per file in byte order of the paths. <folder> must not exist or must be
# empty: the script never writes over a file. With the default seed, `stress` fails unless the corpus
# it wrote has STRESS_SHA256.
#
# `check` regenerates the heavy corpus into a temporary folder and compares it with the stored one,
# then writes a small stress corpus of the same generator, the check corpus, and compares its hash with
# CHECK_SHA256. Both run on every awk CI and the Mac use, so a difference between awks fails here and
# not on the day someone regenerates a corpus.
set -eu
export LC_ALL=C

STRESS_SEED=1
STRESS_SHA256=0eeb9f510b780f2bfc9ac52b936006cac35effb512514e024fb5a4d356bafe54
CHECK_SHA256=c4f31c570aed17e082bb99ca52fc93cc03b2b7bc6188e35ae5b3f3edfc84feef
HEAVY=spec/format/fixtures/files/samples/heavy

usage() {
  echo "usage: scripts/sample-data.sh stress <folder> [<seed>] | heavy <folder> | hash <folder> | check" >&2
  exit 2
}

die() {
  echo "sample-data: $*" >&2
  exit 1
}

# sha256sum where it exists, as on Linux and recent macOS, else Perl's shasum, which prints the same.
if command -v sha256sum >/dev/null 2>&1; then SHA256="sha256sum"; else SHA256="shasum -a 256"; fi

corpus_hash() {
  listing="$(cd "$1" && find . -type f | sort | xargs $SHA256)" || die "could not hash the files of $1"
  [ -n "$listing" ] || die "$1 holds no files"
  printf '%s\n' "$listing" | $SHA256 | cut -c1-64
}

# A folder to write into: absent, or present and empty.
target() {
  if [ -e "$1" ]; then
    [ -d "$1" ] || die "$1 is not a folder"
    [ -z "$(ls -A "$1")" ] || die "$1 is not empty; the script never writes over files"
  fi
  mkdir -p "$1"
}

generate() {
  awk -v mode="$1" -v out="$2" -v seed="$3" -v trackers="$4" -v entries="$5" -v first="$6" -v last="$7" "$PROGRAM"
}

PROGRAM='
# The shared machinery: a Lehmer generator, the civil calendar, the time zone of every log and the
# written forms of ids, instants and clocks. Every number stays an integer below 2^53, so every awk
# computes the same digits, and no number above 2^31 is ever printed or turned into text. A statement
# draws from the generator at most once, because awks differ in the order they evaluate the parts of
# one expression.
function rnd(n) { S = (S * 48271) % 2147483647; return S % n }
function reseed(s) { S = (s % 2147483646) + 1 }
function chance(pct) { return rnd(100) < pct }

function days(y, m, d,   era, yoe, doy) {
  if (m <= 2) y -= 1
  era = int(y / 400); yoe = y - era * 400
  doy = int((153 * (m > 2 ? m - 3 : m + 9) + 2) / 5) + d - 1
  return era * 146097 + yoe * 365 + int(yoe / 4) - int(yoe / 100) + doy - 719468
}
function civil(z,   era, doe, yoe, doy, mp) {
  z += 719468; era = int(z / 146097); doe = z - era * 146097
  yoe = int((doe - int(doe / 1460) + int(doe / 36524) - int(doe / 146096)) / 365)
  doy = doe - (365 * yoe + int(yoe / 4) - int(yoe / 100)); mp = int((5 * doy + 2) / 153)
  CD = doy - int((153 * mp + 2) / 5) + 1; CM = mp < 10 ? mp + 3 : mp - 9; CY = yoe + era * 400 + (CM <= 2 ? 1 : 0)
}
function parse_date(s) { return days(substr(s, 1, 4) + 0, substr(s, 6, 2) + 0, substr(s, 9, 2) + 0) }
function date(z) { civil(z); return sprintf("%04d-%02d-%02d", CY, CM, CD) }
function weekday(z) { return (z + 3) % 7 }
function heading(z) { return "## " date(z) " " WDN[weekday(z) + 1] }
function period(z, per) { civil(z); return per == "year" ? sprintf("%04d", CY) : sprintf("%04d-%02d", CY, CM) }

# Europe/Belgrade: UTC+2 from the last Sunday of March to the last Sunday of October, else UTC+1.
# Every clock a corpus writes falls between 05:00 and 23:59, after that day'"'"'s change, so the offset
# of a clock is its date'"'"'s.
function last_sunday(y, m,   z) { z = days(y, m, 31); return z - (weekday(z) + 1) % 7 }
function offset(z,   y) {
  civil(z); y = CY
  if (!(y in DST_START)) { DST_START[y] = last_sunday(y, 3); DST_END[y] = last_sunday(y, 10) }
  return z >= DST_START[y] && z < DST_END[y] ? 120 : 60
}
function instant(z, minutes) { return (z * 1440 + minutes - offset(z)) * 60000 }
function clock(minutes) { minutes %= 1440; return sprintf("%02d:%02d", int(minutes / 60), minutes % 60) }
function stamp(ms,   z, r, h, mi, s) {
  z = int(ms / 86400000); r = ms - z * 86400000; civil(z)
  h = int(r / 3600000); r -= h * 3600000; mi = int(r / 60000); r -= mi * 60000; s = int(r / 1000); r -= s * 1000
  return sprintf("%04d-%02d-%02dT%02d:%02d:%02d.%03dZ", CY, CM, CD, h, mi, s, r)
}
function span(minutes,   h) { h = int(minutes / 60); minutes %= 60; return h == 0 ? minutes "m" : (minutes == 0 ? h "h" : sprintf("%dh%02dm", h, minutes)) }
function decimal(tenths) { return tenths % 10 == 0 ? int(tenths / 10) "" : sprintf("%d.%d", int(tenths / 10), tenths % 10) }
function cents(c) { return sprintf("%d.%02d", int(c / 100), c % 100) }

function ulid(ms,   s, i, d) {
  s = ""
  for (i = 0; i < 10; i++) { d = ms % 32; s = substr(B32, d + 1, 1) s; ms = (ms - d) / 32 }
  for (i = 0; i < 16; i++) s = s substr(B32, rnd(32) + 1, 1)
  return s
}
function uuid(   s, i, c) {
  s = ""
  for (i = 0; i < 32; i++) {
    c = i == 12 ? 4 : (i == 16 ? 8 + rnd(4) : rnd(16))
    s = s substr(HEX, c + 1, 1)
    if (i == 7 || i == 11 || i == 15 || i == 19) s = s "-"
  }
  return s
}
function two(n) { return sprintf("%02d", n) }
function three(n) { return sprintf("%03d", n) }
function mkdir(path) { system("mkdir -p \"" path "\"") }

# One clock per entry of a day: count entries spread over the window from lo to hi minutes, each
# moved by up to a quarter of its share, so the clocks ascend.
function clocks(count, lo, hi,   j, share, jitter) {
  share = int((hi - lo) / count); jitter = int(share / 4)
  for (j = 1; j <= count; j++) CLOCK[j] = lo + (j - 1) * share + int(share / 2) - jitter + rnd(2 * jitter + 1)
}

# A log: its frontmatter on the first entry of its period, a heading per day, one blank line around
# each heading and none between entries, as a writer lays it out (spec/format/log.md).
function log_day(dir, tid, per, z, n,   pk, j) {
  pk = period(z, per)
  if (pk != LOG_PERIOD) {
    if (LOG_FILE != "") close(LOG_FILE)
    LOG_FILE = dir "/" pk "." DEVICE ".md"; LOG_PERIOD = pk
    printf "---\nunicord: 1\ntype: log\ntracker: \"%s\"\nperiod: \"%s\"\ndevice: %s\ntz: %s\nrollover: \"04:00\"\n---\n", tid, pk, DEVICE, ZONE > LOG_FILE
    printf "%s\n\n", heading(z) > LOG_FILE
  } else printf "\n%s\n\n", heading(z) > LOG_FILE
  for (j = 1; j <= n; j++) print LINE[j] > LOG_FILE
}
function log_end() { if (LOG_FILE != "") close(LOG_FILE); LOG_FILE = ""; LOG_PERIOD = "" }

function device_file(dir, created, seen,   f) {
  mkdir(dir "/devices"); f = dir "/devices/" DEVICE ".md"
  printf "---\nunicord: 1\ntype: device\ndevice: %s\ntitle: Sample Mac\nplatform: macos\napp_version: \"1.0.0\"\nwrites_format: 1\ncreated: %s\nlast_seen: %s\n---\nThe one Mac that wrote this folder.\n", DEVICE, created, seen > f
  close(f)
}

BEGIN {
  B32 = "0123456789abcdefghjkmnpqrstvwxyz"; HEX = "0123456789abcdef"
  split("Mon Tue Wed Thu Fri Sat Sun", WDN, " ")
  DEVICE = "mac-7f3a"; ZONE = "Europe/Belgrade"
  reseed(seed)
  if (mode == "stress") stress()
  else if (mode == "heavy") heavy()
  exit
}

# The stress corpus (PLAN.md §12.3): trackers of eight shapes, each with the same number of entries
# spread evenly over the days, three or four a day, in month logs.
function stress(   t, z0, z1, nd, k, z, c, j, n, dir, f, tid, shape) {
  z0 = parse_date(first); z1 = parse_date(last); nd = z1 - z0 + 1
  split("quiet morning|after lunch with the others|short one|a long day of it|felt fine all along|again later on|one more for today|before the rest of it", NOTE, "|")
  split("alpha|beta|gamma|delta", TAG, "|")
  split("quiet|open|mixed", MODE, "|")
  mkdir(out "/trackers")
  for (t = 1; t <= trackers; t++) {
    tid = uuid(); shape = (t - 1) % 8
    f = out "/trackers/series-" three(t) ".md"
    printf "---\nunicord: 1\ntype: tracker\nid: \"%s\"\nname: series-%s\ntitle: Series %s\ncreated: %s\n", tid, three(t), three(t), first > f
    if (shape == 0) print "value: {kind: quantity, dimension: volume, unit: mL, presets: [\"250 mL\", \"500 mL\"]}" > f
    if (shape == 1) { print "value: {kind: count}" > f; print "fields:\n  size: {kind: quantity, dimension: mass, unit: kg}" > f }
    if (shape == 2) { print "value: {kind: scale, min: 1, max: 5}" > f; print "entry_tags: {groups: {context: [alpha, beta, gamma, delta]}, open: false}" > f }
    if (shape == 3) { print "value: {kind: check}" > f; print "schedule: [{from: " first ", daily: true}]" > f }
    if (shape == 4) { print "timing: session" > f; print "fields:\n  mode: {kind: choice, options: [quiet, open, mixed]}" > f }
    if (shape == 5) print "value: {kind: quantity, dimension: length, unit: km}" > f
    if (shape == 6) print "fields:\n  label: {kind: text}" > f
    if (shape == 7) print "fields:\n  parts: {kind: map, keys: [a, b, c], value: {kind: count}}" > f
    printf "---\nA generated series for measuring how Unicord reads a large folder.\n" > f
    close(f)
    dir = out "/trackers/series-" three(t); mkdir(dir)
    k = 0
    for (z = z0; z <= z1; z++) {
      c = int(((z - z0 + 1) * entries + nd - 1) / nd) - k
      if (c <= 0) continue
      k += c; clocks(c, 360, 1290)
      for (j = 1; j <= c; j++) LINE[j] = stress_line(shape, z, CLOCK[j])
      log_day(dir, tid, "month", z, c)
    }
    log_end()
  }
  device_file(out, stamp(instant(z0, 480)), stamp(instant(z1, 1380)))
}

function stress_line(shape, z, m,   at, s, written, d, a, b) {
  at = instant(z, m); s = "- " clock(m)
  if (shape == 0) s = s " " 50 * (1 + rnd(15)) " mL"
  if (shape == 1) { s = s " " 1 + rnd(9); s = s " size=" decimal(20 + rnd(980)) }
  if (shape == 2) { s = s " " 1 + rnd(5); a = rnd(4); b = rnd(4); s = s " #" TAG[1 + (a < b ? a : b)]; if (a != b) s = s " #" TAG[1 + (a < b ? b : a)] }
  if (shape == 3) s = s (chance(90) ? " done" : " skipped")
  if (shape == 4) { d = 15 + rnd(91); s = s ".." clock(m + d) " mode=" MODE[1 + rnd(3)]; at += d * 60000 }
  if (shape == 5) s = s " " decimal(5 + rnd(250)) " km"
  if (shape == 6) { s = s " label=\"" NOTE[1 + rnd(8)]; s = s "\" dur=" span(5 + rnd(56)) }
  if (shape == 7) { s = s " parts.a=" rnd(10); if (chance(50)) s = s " parts.b=" rnd(10); s = s " parts.c=" rnd(10) " by=cli" }
  written = at + rnd(120000)
  if (shape != 7 && chance(25)) s = s " by=widget"
  if (chance(2)) s = s " updated=" stamp(written + 60000 + rnd(86400000)) " ed=window"
  if (chance(66)) s = s " // " NOTE[1 + rnd(8)]
  return s " ^" ulid(written)
}

# The heavy corpus (PLAN.md §3.12): a hundred trackers of every shape over five years, which the
# definitions below describe one by one.
function heavy() {
  H0 = parse_date("2021-12-16"); H1 = parse_date("2026-12-15")
  split("solo|pair|group|review", MODE, "|")
  split("inside|outside|alone|together", CONTEXT, "|")
  split("alpha|beta|gamma|delta|epsilon", TOPIC, "|")
  split("one|two|three|four", WORD, "|")
  split("first|second|third", HOLDER, "|")
  split("low|mid|high", PHASE, "|")
  split("short words|a longer line of words|as before|nothing new|one more time|see above", NOTE, "|")
  split("red|green|blue|gray", HUE, "|")
  heavy_trackers()
  mkdir(out "/trackers"); mkdir(out "/local.nosync/trackers"); mkdir(out "/library/catalog"); mkdir(out "/dashboards")
  heavy_shared()
  for (t = 1; t <= NT; t++) heavy_definition(t)
  for (t = 1; t <= NT; t++) heavy_logs(t)
  device_file(out, stamp(instant(H0, 480)), stamp(instant(H1, 1380)))
}

function add(kind, count, rate, per,   i) {
  for (i = 1; i <= count; i++) {
    NT++; TK[NT] = kind; TI[NT] = i; TR[NT] = rate; TP[NT] = per
    TN[NT] = kind "-" two(i)
    TC[NT] = H0 + (NT * 37) % 300
  }
}
function heavy_trackers(   t) {
  add("amount", 1, 300, "month"); add("amount", 3, 120, "month")
  add("amount", 12, 20, "year")
  add("level", 3, 100, "month"); add("level", 13, 20, "year")
  add("check", 12, 90, "year")
  add("count", 2, 150, "month"); add("count", 10, 10, "year")
  add("session", 8, 30, "year")
  add("derived", 6, 0, "")
  add("stock", 3, 4, "year")
  add("event", 8, 6, "year")
  add("notes", 10, 8, "year")
  add("imported", 4, 50, "year")
  add("night", 1, 95, "month"); add("rounds", 1, 43, "month"); add("per-item", 1, 300, "month")
  add("local-only", 1, 50, "year"); add("private", 1, 60, "year")
  for (t = 1; t <= NT; t++) {
    # The amount trackers keep their two-digit names across both groups.
    if (TK[t] == "amount") { TI[t] = t; TN[t] = "amount-" two(t) }
    if (TK[t] == "level") { TI[t] = t - 16; TN[t] = "level-" two(t - 16) }
    if (TK[t] == "count") { TI[t] = t - 44; TN[t] = "count-" two(t - 44) }
    if (TK[t] == "night" || TK[t] == "rounds" || TK[t] == "per-item" || TK[t] == "local-only" || TK[t] == "private") TN[t] = TK[t]
    TID[t] = uuid()
    TD[t] = (TK[t] == "local-only" ? out "/local.nosync/trackers/" : out "/trackers/") TN[t]
  }
  # The trackers that other trackers read start with the corpus, so every formula has data from its
  # first day.
  for (t = 1; t <= NT; t++) if (TK[t] == "amount" || TK[t] == "level" || TK[t] == "check" || TK[t] == "derived") TC[t] = H0
}

function heavy_shared(   f, i, g, a, b) {
  f = out "/registry.md"
  print "---\nunicord: 1\ntype: registry\noption_sets:\n  sides: [left, right]\ndefine:\n  \"half(x)\": \"x / 2\"\n---\nShared by every tracker of the heavy corpus." > f
  close(f)
  f = out "/library/catalog.md"
  printf "---\nunicord: 1\ntype: collection\nid: \"%s\"\nname: catalog\ntitle: Catalog\nitem_title: Item\nfields:\n", uuid() > f
  print "  every_days: {kind: count, min: 1, default: 7}\n  group: {kind: choice, options: [g1, g2, g3, g4, g5]}\n  size: {kind: quantity, dimension: mass, unit: g}\n---\nThe two hundred things the per-item tracker keeps a series for, each a partition." > f
  close(f)
  for (i = 1; i <= 200; i++) {
    f = out "/library/catalog/item-" three(i) ".md"
    printf "---\nunicord: 1\ntype: library\ncollection: catalog\nid: \"%s\"\nname: item-%s\ntitle: Item %s\n", uuid(), three(i), three(i) > f
    if (i > 10) printf "parent: item-%s\n", three(1 + (i - 1) % 10) > f
    a = 3 + rnd(28); g = 1 + rnd(5); b = 10 * (1 + rnd(50))
    printf "every_days: %d\ngroup: g%d\nsize: \"%d g\"\n---\n", a, g, b > f
    close(f)
  }
  f = out "/dashboards/overview.md"
  printf "---\nunicord: 1\ntype: dashboard\nid: \"%s\"\nname: overview\ntitle: Overview\nperiod: month\norder: 1\npanels:\n", uuid() > f
  print "  - {tracker: amount-01, chart: bars, period: week, bucket: day, goal: daily}" > f
  print "  - {tracker: check-01, chart: strip, period: month, show: [streak]}" > f
  print "  - {tracker: night, chart: line, period: {rolling: 30d}, bucket: day}" > f
  print "  - {tracker: rounds, chart: bars, period: year, bucket: month, compare: previous_period}" > f
  print "  - {tracker: per-item, source: partitions, columns: [{field: value, stat: sum}], sort: \"value desc\", limit: 20}" > f
  print "  - {tracker: derived-02, field: since_first, chart: number}" > f
  print "  - {trackers: [level-01, level-02, level-03], chart: line, period: quarter, bucket: week}" > f
  print "---\nA dashboard over the busiest trackers." > f
  close(f)
}

function heavy_definition(t,   f, k, i, c, u) {
  f = TD[t] ".md"; k = TK[t]; i = TI[t]; c = date(TC[t])
  printf "---\nunicord: 1\ntype: tracker\nid: \"%s\"\nname: %s\ntitle: %s\ncreated: %s\n", TID[t], TN[t], heavy_title(t), c > f
  if (TP[t] == "year") print "log_period: year" > f
  if (k == "amount") {
    u = (i - 1) % 3
    if (u == 0) print "value: {kind: quantity, dimension: volume, unit: mL, presets: [\"250 mL\", \"500 mL\"]}" > f
    if (u == 1) print "value: {kind: quantity, dimension: mass, unit: g}" > f
    if (u == 2) print "value: {kind: quantity, dimension: length, unit: km}" > f
    if (i == 1) {
      print "computed:" > f
      print "  rank: \"rank_desc(recent(each(entries), 1000).value, value)\"" > f
      print "  low_ten: \"mean(slice(sort(recent(each(entries), 1000).value), 1, 10))\"" > f
      print "  step: \"value - prev(value)\"" > f
    }
    print "metrics:\n  trend: {level: day, formula: \"sma(value, 7)\"}\n  since_last: {level: now, formula: \"since(@self)\"}" > f
    if (u == 0) print "goals:\n  daily: [{from: " c ", period: day, at_least: 1500}]" > f
    if (u == 1) print "goals:\n  weekly: [{from: " c ", period: week, at_least: 500}]" > f
    if (u == 2) print "goals:\n  weekly: [{from: " c ", period: week, at_least: 20}]" > f
    print "view: {chart: bars, period: week}" > f
  }
  if (k == "level") {
    if (i % 4 == 1) print "value: {kind: scale, min: -2, max: 2, labels: [lowest, low, even, high, highest]}" > f
    else print "value: {kind: scale, min: 1, max: 5}" > f
    print "entry_tags: {groups: {context: [inside, outside, alone, together]}, open: true}\nquick_log: [value]" > f
  }
  if (k == "check") {
    print "value: {kind: check}" > f
    if (i <= 4) print "schedule: [{from: " c ", daily: true}]" > f
    else print "schedule: [{from: " c ", weekdays: [mon, wed, fri]}]" > f
    if (i % 2) print "streak: {enabled: true, never_miss_twice: true}" > f
    else print "streak: {enabled: true, freezes: {count: 1, per: month}}" > f
    print "consistency: {half_life_days: auto}\nview: {chart: strip, period: week, tile: streak}" > f
  }
  if (k == "count") {
    print "value: {kind: count, presets: [1, 2]}" > f
    if (i % 2 == 0) print "polarity: limit\nday: {empty: zero}\ngoals:\n  cap: [{from: " c ", period: day, at_most: 3}]" > f
    else print "goals:\n  daily: [{from: " c ", period: day, at_least: 2}]" > f
  }
  if (k == "session") {
    print "timing: session" > f
    if (i <= 4) print "exclusive: desk" > f
    print "fields:\n  mode: {kind: choice, options: [solo, pair, group, review]}\n  parts_done: {kind: count}" > f
    print "aggregate: {dur: union_duration}\ngoals:\n  weekly: [{from: " c ", period: week, field: dur, at_least: \"3h\"}]" > f
    if (i <= 4) print "actions:\n  - {id: start, label: Start, start: {switch: true}}" > f
  }
  if (k == "derived") {
    print "log: false" > f
    if (i == 1) print "metrics:\n  value: {formula: \"sum(@amount-01) + sum(@amount-04)\", unit: mL}\n  smooth: {level: day, formula: \"sma(@amount-01.trend, 7)\", unit: mL}" > f
    if (i == 2) print "primary: since_first\nmetrics:\n  since_first: {level: now, formula: \"days_since(@check-01)\"}\n  streak: {level: now, formula: \"streak_current(@check-02)\"}" > f
    if (i == 3) print "metrics:\n  value: \"ratio(@amount-02, @amount-05, 28)\"" > f
    if (i == 4) print "metrics:\n  value: \"count(entries(@level-02)[value >= 4])\"" > f
    if (i == 5) print "primary: latest\nmetrics:\n  latest: {level: now, formula: \"asof(@amount-03, 7)\", unit: km}" > f
    if (i == 6) print "metrics:\n  value: \"mean(@level-02) - mean(@level-03)\"" > f
  }
  if (k == "stock") {
    print "value: {kind: quantity, dimension: currency, unit: EUR}\nfields:\n  holder: {kind: choice, options: [first, second, third], required: true}" > f
    print "stock_flow: stock\npartition_by: holder\ncombine: sum_of_lasts\nmetrics:\n  monthly_change: \"delta(value, 30)\"" > f
  }
  if (k == "event") {
    if (i == 1) print "value: {kind: choice, options: [one, two, three, four], open: true}\nfields:\n  until: {kind: date}" > f
    if (i == 2) print "fields:\n  at: {kind: geo}\n  with: {kind: list, of: {kind: link, to: catalog}, max_items: 4}" > f
    if (i == 3) print "value: {kind: range, of: {kind: count}}" > f
    if (i == 4) print "value: {kind: position, unit: km}" > f
    if (i == 5) print "fields:\n  score: {kind: scale, min: 0, max: 10, step: 0.5}\nrecords:\n  - {of: score, best: max, level: entry}" > f
    if (i == 6) print "fields:\n  parts: {kind: map, keys: open, unit_suffix: true, value: {kind: quantity, min: 0}}" > f
    if (i == 7) print "fields:\n  known: {kind: date, approx: allowed}\n  words: {kind: list, of: {kind: text}}" > f
    if (i == 8) print "value: {kind: choice, multiple: true, options: [red, green, blue, gray]}" > f
  }
  if (k == "notes") {
    if (i == 1) print "value: {kind: tags}\nentry_tags: {groups: {topic: [alpha, beta, gamma, delta, epsilon]}, intensity: {min: 1, max: 3}, open: false}\nreview: agents" > f
    else print "fields:\n  topic: {kind: choice, options: [one, two, three, four], open: true}\n  detail: {kind: text, max_length: 200}" > f
  }
  if (k == "imported") {
    print "value: {kind: quantity, dimension: currency, unit: EUR}\nfields:\n  kind_of: {kind: choice, options: [one, two, three, four], open: true}" > f
    print "polarity: limit\nday: {empty: zero}\nsources: [\"import:\", menu]" > f
  }
  if (k == "night") {
    print "timing: session\nsensitivity: sensitive\nday: {attribute_to: end}\nvalue: {kind: duration, label: Asleep}\nfields:\n  quality: {kind: scale, min: 1, max: 5}" > f
    print "children:\n  phases:\n    fields:\n      phase: {kind: choice, options: [low, mid, high], required: true}\n      span: {kind: range, of: {kind: time}, required: true}" > f
    print "computed:\n  high: \"sum(phases[phase == '"'"'high'"'"'].span.dur)\"\n  efficiency: {formula: \"value / entry.dur\", unit: \"%\"}" > f
    print "sources: [\"import:export\", menu]" > f
  }
  if (k == "rounds") {
    print "timing: session\nfields:\n  effort: {kind: scale, min: 1, max: 10}" > f
    print "children:\n  blocks:\n    fields:\n      label: {kind: choice, options: [one, two, three, four], required: true}\n    children:\n      sets:" > f
    print "        fields:\n          size: {kind: quantity, dimension: mass, unit: kg, unit_keys: true}\n          times: {kind: count, min: 1, required: true}" > f
    print "        children:\n          parts:\n            fields:\n              side: {kind: choice, options: $sides}\n              hold: {kind: duration}" > f
    print "        computed:\n          load: \"size * times\"\n          half_load: \"half(load)\"\n    computed:\n      total: \"sum(sets.load)\"" > f
    print "computed:\n  volume: \"sum(blocks.total)\"\nprimary: volume\naggregate: {blocks.sets.size: max}" > f
    print "records:\n  - {of: blocks.sets.size, best: max, group_by: blocks.label}" > f
  }
  if (k == "per-item") {
    print "value: {kind: count}\nfields:\n  thing: {kind: link, to: catalog, positional: true, required: true}\npartition_by: thing" > f
    print "schedule:\n  - {from: " c ", after_last_days: \"= thing.every_days\", due_window_days: 3}" > f
    print "goals:\n  weekly: [{from: " c ", period: week, scope: pooled, measure: entries, at_least: 10}]" > f
  }
  if (k == "local-only") print "value: {kind: scale, min: 1, max: 5}\nsync: false" > f
  if (k == "private") print "value: {kind: scale, min: 1, max: 5}\nsensitivity: sensitive\nwidget_controls: none" > f
  printf "---\n%s\n", heavy_body(t) > f
  close(f)
}

function heavy_title(t,   k) {
  k = TK[t]
  if (k == "per-item") return "Per item"
  if (k == "local-only") return "Local only"
  if (TN[t] == k) return toupper(substr(k, 1, 1)) substr(k, 2)
  return toupper(substr(k, 1, 1)) substr(k, 2) " " two(TI[t])
}
function heavy_body(t,   k) {
  k = TK[t]
  if (k == "derived") return "Computed from other trackers; it has no logs of its own."
  if (k == "local-only") return "Kept on this Mac only."
  if (k == "night") return "Each night, filed under the day it ends."
  if (k == "rounds") return "Sessions of blocks, sets and parts: rows three levels deep."
  if (k == "per-item") return "One series for each of the catalog'"'"'s two hundred items."
  return "A generated tracker of the heavy corpus."
}

function heavy_logs(t,   z, n, j, k) {
  k = TK[t]
  if (k == "derived") return
  mkdir(TD[t])
  for (z = TC[t]; z <= H1; z++) {
    n = heavy_day(t, z)
    if (n > 0) log_day(TD[t], TID[t], TP[t], z, n)
  }
  log_end()
}

# The entries of one tracker on one day, into LINE; the count is returned.
function heavy_day(t, z,   k, i, n, j, wd, r) {
  k = TK[t]; i = TI[t]; r = TR[t]; wd = weekday(z)
  n = int(r / 100) + (chance(r % 100) ? 1 : 0)
  if (k == "check" && i > 4) n = (wd == 0 || wd == 2 || wd == 4) ? (chance(90) ? 1 : 0) : 0
  if (k == "check" && n > 1) n = 1
  if (n == 0) return 0
  if (k == "night") { LINE[1] = night_line(z); return 1 }
  if (k == "rounds") { LINE[1] = rounds_entry(z); return 1 }
  if (k == "session") {
    if (i <= 4) clocks(1, 480 + (i - 1) * 150, 510 + (i - 1) * 150)
    else clocks(1, 540, 1200)
    LINE[1] = session_line(z, CLOCK[1], i <= 4 ? 25 + rnd(96) : 20 + rnd(160))
    return 1
  }
  clocks(n, 360, 1290)
  for (j = 1; j <= n; j++) LINE[j] = heavy_line(t, z, CLOCK[j], j)
  return n
}

function finish(s, written) { return s " ^" ulid(written) }
function untimed(z) { return instant(z, 1260 + rnd(120)) }

function heavy_line(t, z, m, j,   k, i, s, at, u, a, b, v) {
  k = TK[t]; i = TI[t]; at = instant(z, m) + rnd(90000); s = "- " clock(m)
  if (k == "amount") {
    u = (i - 1) % 3
    if (u == 0) s = s " " 50 * (1 + rnd(12)) " mL"
    if (u == 1) s = s " " 5 * (1 + rnd(80)) " g"
    if (u == 2) s = s " " decimal(5 + rnd(200)) " km"
    if (chance(3)) s = s " src=estimate conf=low estimated=value"
    else if (chance(8)) s = s " by=widget"
    return finish(s, at)
  }
  if (k == "level") {
    s = s " " (i % 4 == 1 ? rnd(5) - 2 : 1 + rnd(5))
    if (chance(40)) s = s " #" CONTEXT[1 + rnd(4)]
    if (chance(10)) s = s " // " NOTE[1 + rnd(6)]
    return finish(s, at)
  }
  if (k == "check") {
    if (chance(5)) { s = "- skipped // " NOTE[1 + rnd(6)]; return finish(s, untimed(z)) }
    return finish(s " done", at)
  }
  if (k == "count") {
    if (i == 1 && chance(1)) return finish("- ~~" clock(m) " " 1 + rnd(3) "~~ deleted=" stamp(at + 3600000) " deleted_by=window", at)
    s = s " " 1 + rnd(3)
    if (chance(10)) s = s " by=widget"
    return finish(s, at)
  }
  if (k == "stock") {
    a = 1 + rnd(3); BAL[t, a] += rnd(40001) - 15000; if (BAL[t, a] < 0) BAL[t, a] = 0
    return finish("- " cents(BAL[t, a] + 100000 * a) " EUR holder=" HOLDER[a], untimed(z))
  }
  if (k == "event") {
    if (i == 1) { s = "- " WORD[1 + rnd(4)]; s = s " until=" date(z + 1 + rnd(20)); s = s " // " NOTE[1 + rnd(6)]; return finish(s, untimed(z)) }
    if (i == 2) {
      a = rnd(10000); b = rnd(10000); s = s " at=" sprintf("44.%04d,20.%04d", a, b) " with=[[item-" three(1 + rnd(200)) "]]"
      if (chance(50)) s = s ",[[item-" three(1 + rnd(200)) "]]"
      return finish(s, at)
    }
    if (i == 3) { a = 5 + rnd(20); return finish(s " " a ".." a + rnd(15), at) }
    if (i == 4) { if (!(t in ODO)) ODO[t] = 48000; a = ODO[t]; ODO[t] = a + 20 + rnd(400); return finish(s " " a ".." ODO[t], at) }
    if (i == 5) return finish(s " score=" decimal(5 * rnd(21)), at)
    if (i == 6) { s = s " parts.mass_g=" 5 * (1 + rnd(40)); return finish(s " parts.span_km=" decimal(1 + rnd(99)), at) }
    if (i == 7) { civil(z - 1000 - rnd(2000)); s = "- known=" sprintf("%04d-%02d", CY, CM) " words=" WORD[1 + rnd(4)]; s = s "," WORD[1 + rnd(4)]; return finish(s, untimed(z)) }
    if (i == 8) { a = 1 + rnd(4); b = 1 + rnd(4); s = s " " HUE[a < b ? a : b]; if (a != b) s = s "," HUE[a < b ? b : a]; return finish(s, at) }
  }
  if (k == "notes") {
    if (i == 1) {
      a = 1 + rnd(5); b = 1 + rnd(5); s = s " #" TOPIC[a < b ? a : b] ":" 1 + rnd(3); if (a != b) s = s " #" TOPIC[a < b ? b : a]
      if (z >= H1 - 2) return "- [ ] " substr(s, 3) " by=helper ^" ulid(at)
      return finish(s, at)
    }
    s = s " topic=" WORD[1 + rnd(4)]
    return finish(s " detail=\"" NOTE[1 + rnd(6)] "\"", at)
  }
  if (k == "imported") {
    IMPORTED[t]++
    v = "- " cents(100 + rnd(9900)) " EUR"
    v = v " kind_of=" WORD[1 + rnd(4)] " by=import:csv key=csv:row:" sprintf("%06d", IMPORTED[t]) " src=import"
    a = z + 3 + rnd(4)
    return finish(v, instant(a < H1 ? a : H1, 1200 + rnd(60)))
  }
  if (k == "per-item") { s = s " [[item-" three(z - H0 < 200 && j == 1 ? 1 + z - H0 : 1 + rnd(200)) "]]"; return finish(s " " 1 + rnd(5), at) }
  if (k == "local-only" || k == "private") return finish(s " " 1 + rnd(5), at)
}

function session_line(z, m, d,   s, p, end) {
  s = "- " clock(m) ".." clock(m + d) " mode=" MODE[1 + rnd(4)]
  if (chance(50)) s = s " parts_done=" rnd(6)
  if (d > 60 && chance(20)) { p = m + 20 + rnd(d - 50); s = s " pause=" clock(p) ".." clock(p + 5 + rnd(10)) }
  return finish(s, instant(z, m + d) + rnd(60000))
}

# A night filed by its end: the start on the evening before is written with its date.
function night_line(z,   start, end, asleep, a, b, c, d, s) {
  start = 1320 + rnd(115); end = 330 + rnd(120)
  asleep = 1440 - start + end - 10 - rnd(36)
  s = "- " date(z - 1) "T" clock(start) ".." clock(end) " " span(asleep) " quality=" 1 + rnd(5)
  if (chance(60)) s = s " by=import:export"
  s = finish(s, instant(z, end) + 60000 + rnd(1200000))
  a = start + 5 + rnd(16); b = a + 30 + rnd(31); c = b + 40 + rnd(51); d = c + 20 + rnd(31)
  s = s "\n  ```yaml\n  phases:"
  s = s "\n    - {phase: low, span: \"" clock(a) ".." clock(b) "\"}"
  s = s "\n    - {phase: mid, span: \"" clock(b) ".." clock(c) "\"}"
  s = s "\n    - {phase: high, span: \"" clock(c) ".." clock(d) "\"}"
  return s "\n  ```"
}

# A session with rows three levels deep, written as a writer writes them: a row whose rows have
# rows as a block mapping, and a leaf row as one flow mapping (spec/format/entries.md, Rows).
function rounds_entry(z,   m, d, s, nb, b, ns, n, size, hold) {
  m = 1050 + rnd(90); d = 40 + rnd(50)
  s = "- " clock(m) ".." clock(m + d) " effort=" 4 + rnd(7)
  s = finish(s, instant(z, m + d) + rnd(300000))
  s = s "\n  ```yaml\n  blocks:"
  nb = 1 + rnd(3)
  for (b = 1; b <= nb; b++) {
    s = s "\n    - label: " WORD[b] "\n      sets:"
    ns = 2 + rnd(3)
    for (n = 1; n <= ns; n++) {
      size = decimal(25 * (8 + rnd(40)))
      if (chance(25)) {
        hold = 10 * (1 + rnd(6))
        s = s "\n        - kg: " size "\n          times: " 1 + rnd(8) "\n          parts:"
        s = s "\n            - {side: left, hold: \"" hold "s\"}\n            - {side: right, hold: \"" hold "s\"}"
      } else s = s "\n        - {kg: " size ", times: " 1 + rnd(8) "}"
    }
  }
  return s "\n  ```"
}
'

cmd="${1:-}"
case "$cmd" in
  stress)
    [ "$#" -ge 2 ] && [ "$#" -le 3 ] || usage
    seed="${3:-$STRESS_SEED}"
    case "$seed" in '' | *[!0-9]*) die "the seed is a whole number" ;; esac
    target "$2"
    generate stress "$2" "$seed" 200 5500 2021-12-01 2026-11-30
    hash="$(corpus_hash "$2")"
    echo "$hash"
    if [ "$seed" = "$STRESS_SEED" ] && [ "$hash" != "$STRESS_SHA256" ]; then
      die "the stress corpus of seed $seed hashes to $hash, not $STRESS_SHA256"
    fi
    ;;
  heavy)
    [ "$#" -eq 2 ] || usage
    target "$2"
    generate heavy "$2" 5 0 0 - -
    ;;
  hash)
    [ "$#" -eq 2 ] || usage
    [ -d "$2" ] || die "$2 is not a folder"
    corpus_hash "$2"
    ;;
  check)
    [ "$#" -eq 1 ] || usage
    cd "$(dirname "$0")/.."
    work="$(mktemp -d "${TMPDIR:-/tmp}/unicord-sample-data.XXXXXX")"
    trap 'rm -rf "$work"' EXIT
    generate heavy "$work/heavy" 5 0 0 - -
    diff -r "$HEAVY" "$work/heavy" >/dev/null || die "$HEAVY differs from what the generator writes; run make sample"
    generate stress "$work/check" 7 16 300 2026-09-01 2026-11-30
    hash="$(corpus_hash "$work/check")"
    [ "$hash" = "$CHECK_SHA256" ] || die "the check corpus hashes to $hash, not $CHECK_SHA256"
    ;;
  *) usage ;;
esac
