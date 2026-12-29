#!/usr/bin/env bash
# Tests Unicord's conventions against a throwaway git repository (`make test-scripts`, part of
# `make test`): Keel's vendored runner over scripts/conventions.rules, with Unicord's own checks
# (scripts/conventions-unicord.pl), the vendored copy's hashes, the domain-word report, the pull
# request check, the hooks and the private check. It copies this repository's tree, checks that the copy passes,
# then plants one violation at a time and expects the refusal that names it, so a rule taken out of the rule file fails here. Keel's
# own tests cover the runner itself. Text the checks refuse is put together at run time, because this
# file is checked by the same rules.
set -euo pipefail
export LC_ALL=C

SRC="$(git rev-parse --show-toplevel)"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/unicord-conventions-test.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
REPO="$WORK/repo"
mkdir -p "$REPO"

# The tree as git would track it.
(cd "$SRC" && git ls-files -z --cached --others --exclude-standard) \
  | (cd "$SRC" && perl -0ne 'chomp; print "$_\0" unless !-e && !-l') \
  | (cd "$SRC" && tar -cf - --null -T -) | (cd "$REPO" && tar -xf -)
# The pre-commit hook runs this with git's variables for the commit in progress, such as GIT_DIR
# and GIT_INDEX_FILE in a worktree. Left set, every git command below would act on that repository
# instead of the throwaway one: rewrite its config, stage into its index and recurse through its
# hook.
# shellcheck disable=SC2046
unset $(git rev-parse --local-env-vars)
cd "$REPO"
REPO="$(pwd -P)"
git init --quiet -b main
if [ "$(git rev-parse --absolute-git-dir)" != "$REPO/.git" ]; then
  echo "conventions-test: git points outside the throwaway repository; refusing to go on" >&2
  exit 1
fi
git config user.name "Conventions Test"
git config user.email "1+conventions-test@users.noreply.github.com"
git add --all
git commit --quiet --no-gpg-sign -m "chore: baseline"

failures=0
cases=0
fail() { echo "conventions-test: FAIL $*" >&2; failures=$((failures + 1)); }
reset_tree() { git reset --quiet --hard; git clean --quiet -fdx; }

# expect_refusal <name> <expected text> -- <command...>
expect_refusal() {
  local name="$1" expected="$2" out
  shift 3
  cases=$((cases + 1))
  if out="$("$@" 2>&1)"; then
    fail "$name: passed, expected a refusal naming \"$expected\""
  elif [[ "$out" != *"$expected"* ]]; then
    fail "$name: refused without \"$expected\":"$'\n'"$out"
  fi
}

expect_pass() {
  local name="$1" out
  shift 2
  cases=$((cases + 1))
  out="$("$@" 2>&1)" || fail "$name: refused:"$'\n'"$out"
}

KEEL=scripts/keel
conventions() { "$KEEL/repo/conventions.sh" "$@"; }

expect_pass "the baseline passes" -- conventions

# Each case plants one violation, runs the check, and resets the tree.
plant() {
  local name="$1" expected="$2"
  shift 2
  "$@"
  expect_refusal "$name" "$expected" -- conventions
  reset_tree
}

# expect_all <name> <expected>...: runs the check once over the violations planted before it and
# expects a refusal naming each expected text, each one a case; then resets the tree.
expect_all() {
  local name="$1" expected out
  shift
  out="$(conventions 2>&1)" || true
  for expected in "$@"; do
    cases=$((cases + 1))
    [[ "$out" == *"$expected"* ]] || fail "$name: no refusal naming \"$expected\":"$'\n'"$out"
  done
  reset_tree
}

# plant_lines <name> <file prefix> <expected> <line> [<expected> <line>]...: writes each line to its
# own file <prefix><n>.swift and expects a refusal naming that file's first line and its text.
plant_lines() {
  local name="$1" prefix="$2" i=0
  local -a expected=()
  shift 2
  mkdir -p "$(dirname "$prefix")"
  while [ "$#" -ge 2 ]; do
    i=$((i + 1))
    printf '%s\n' "$2" > "$prefix$i.swift"
    expected+=("$prefix$i.swift:1: $1")
    shift 2
  done
  expect_all "$name" "${expected[@]}"
}

EMOJI_TEXT="$(printf '\xf0\x9f\x98\x80')"
TICKET="M""1.4"
KEEL_TICKET="K""4"
SPIKE="S-""4"
DECISION="OD-""12"
MILESTONE="Milestone ""2"
HOME_PATH="/Us""ers/someone"

plant "root CLAUDE.md is a file" "CLAUDE.md: must be a symlink to AGENTS.md" \
  sh -c 'rm CLAUDE.md && echo rules > CLAUDE.md'
plant "module CLAUDE.md missing" "Sources/UnicordEngine/CLAUDE.md: must be a symlink" \
  rm Sources/UnicordEngine/CLAUDE.md
plant "module without rules" "Sources/UnicordExtra/AGENTS.md: missing" \
  sh -c 'mkdir -p Sources/UnicordExtra && echo "let x = 1" > Sources/UnicordExtra/X.swift'
plant "app without rules" "apps/other/AGENTS.md: missing" \
  sh -c 'mkdir -p apps/other && echo "let x = 1" > apps/other/X.swift'
plant "Cursor pointer missing" ".cursor/rules/000-core.mdc: missing" \
  rm .cursor/rules/000-core.mdc
plant "agent guide missing" "docs/agent-guide.md: missing" \
  rm docs/agent-guide.md
plant "spec area without README" "spec/engine/README.md: missing" \
  rm spec/engine/README.md
plant "spec folder outside the areas table" "spec/extras/: is not an area in the spec/README.md areas table" \
  sh -c 'mkdir -p spec/extras && echo "# Extras" > spec/extras/README.md'
plant "spec README without an areas table" "no areas table under '## Areas'" \
  sh -c 'sed "s/^## Areas$/## Parts/" spec/README.md > spec/README.tmp && mv spec/README.tmp spec/README.md'
plant "emoji" "remove the emoji" \
  sh -c "echo 'A line $EMOJI_TEXT here' >> README.md"
plant "plan identifier" "remove the plan identifier" \
  sh -c "echo 'Done in $TICKET.' >> docs/agent-guide.md"
for id in "$KEEL_TICKET" "$SPIKE" "$DECISION" "$MILESTONE"; do
  echo "Waits for $id." > "docs/planted-${id// /-}.md"
done
expect_all "every plan identifier" "docs/planted-$KEEL_TICKET.md:1: remove the plan identifier \"$KEEL_TICKET\"" \
  "docs/planted-$SPIKE.md:1: remove the plan identifier \"$SPIKE\"" \
  "docs/planted-$DECISION.md:1: remove the plan identifier \"$DECISION\"" \
  "docs/planted-${MILESTONE// /-}.md:1: remove the plan identifier \"$MILESTONE\""
plant "absolute home path" "an absolute home path" \
  sh -c "echo 'See $HOME_PATH/notes.' >> README.md"
# The caps: each capped file one line past its cap.
over_cap() { local file="$1" cap="$2"; mkdir -p "$(dirname "$file")"; touch "$file"
  seq 1 "$((cap + 1 - $(wc -l < "$file")))" | sed 's/^/line /' >> "$file"; }
over_cap AGENTS.md 260
over_cap docs/agent-guide.md 150
over_cap PLAN.md 2550
over_cap Sources/UnicordEngine/AGENTS.md 150
over_cap spec/decisions/0001-a-title.md 200
expect_all "the caps" "AGENTS.md: 261 lines, over its cap of 260;" \
  "docs/agent-guide.md: 151 lines, over its cap of 150;" "PLAN.md: 2551 lines, over its cap of 2550;" \
  "Sources/UnicordEngine/AGENTS.md: 151 lines, over its cap of 150;" \
  "spec/decisions/0001-a-title.md: 201 lines, over its cap of 200;"
over_cap AGENTS.md 259
over_cap docs/agent-guide.md 149
over_cap PLAN.md 2549
over_cap Sources/UnicordEngine/AGENTS.md 149
over_cap spec/decisions/0001-a-title.md 199
printf '| [0001](0001-a-title.md) | A title | A decision |\n' >> spec/decisions/README.md
expect_pass "files at their caps pass" -- conventions
reset_tree
plant "long line in the rules" "over the line cap" \
  sh -c 'printf -- "- %0450d\n" 0 >> AGENTS.md'
plant "broken link" "links to missing.md, which does not exist" \
  sh -c 'echo "[gone](missing.md)" >> README.md'
# A Mac's file system can't hold two names that differ only in case, so the second goes in the index.
plant "case conflict" "differs only in case" \
  sh -c 'git update-index --add --cacheinfo "100644,$(git hash-object -w README.md),readme.md"'
plant "trailing whitespace" "trailing whitespace" \
  sh -c 'printf "text   \n" >> README.md'
plant "carriage return" "a carriage return" \
  sh -c 'printf "text\r\n" >> README.md'
plant "invalid JSON" "not valid JSON" \
  sh -c 'echo "{" > .claude/settings.json'
plant "conflict marker" "a merge conflict marker" \
  sh -c 'printf "<<<<<<< HEAD\n" >> README.md'
plant "large file" "larger than 512 KB" \
  sh -c 'head -c 600000 /dev/zero | tr "\0" "a" > docs/big.txt'
# The planted records take numbers no real record will reach, so they never collide with one.
plant "decision without index row" "has no row in the spec/decisions/README.md index" \
  sh -c 'printf "# 9998 — A title\n" > spec/decisions/9998-a-title.md'
plant "index row without decision" "which has no file" \
  sh -c 'printf "| [9999](9999-gone.md) | Gone | Gone |\n" >> spec/decisions/README.md'
# File over app: the shared rule's block in AGENTS.md is Keel's copy byte for byte, once.
plant "the rule block edited" "differs from the shared rule file-over-app" \
  sh -c 'sed "s/^\*\*File over app\.\*\* The person/**File over app.** A person/" AGENTS.md > A.tmp && mv A.tmp AGENTS.md'
plant "the rule block without its markers" 'holds no block from "<!-- file-over-app: begin -->"' \
  sh -c 'grep -v "^<!-- file-over-app: begin -->$" AGENTS.md > A.tmp && mv A.tmp AGENTS.md'
plant "the rule block twice" "holds the file-over-app block more than once" \
  sh -c 'cat scripts/keel/repo/rules/file-over-app.md >> AGENTS.md'
# The state register: its schema, what the schema cannot say, and the tags in the shipped Swift.
REGISTER=spec/store/state-register.json
in_register() { perl -0pi -e "$1" "$REGISTER"; }
plant "the register missing" "the state register $REGISTER is missing" rm "$REGISTER"
plant "a register its schema refuses" "$REGISTER at /formatVersion" in_register 's/"formatVersion": 1/"formatVersion": 2/'
plant "an authoritative entry kept for a cache" "an authoritative entry's reasons are trust, secret or history" \
  in_register 's/"class": "rebuildable"/"class": "authoritative"/'
plant "a class Unicord does not allow" "the class authoritative is not in allowedClasses" \
  in_register 's/"class": "disposable",(\s+"reason": \[\s*"trust")/"class": "authoritative",$1/'
plant "a name used twice" '"defaults domain" names another entry too' \
  in_register 's/"name": "url cache"/"name": "defaults domain"/'
plant "a place the register does not declare" "where starts at <nowhere>, which places does not declare" \
  in_register 's{"<home>/\.local/bin/unicord"}{"<nowhere>/.local/bin/unicord"}'
plant "a record that is no decision record" "the record spec/decisions/gone.md is no decision record" \
  in_register 's{"spec/decisions/0021-connect-edits-host-configs\.md"}{"spec/decisions/gone.md"}'
plant "a record without its index row" \
  "the record spec/decisions/0026-classify-state-outside-the-data-folder.md has no row in the spec/decisions/README.md index" \
  sh -c 'grep -v "^| \[0026\]" spec/decisions/README.md > R.tmp && mv R.tmp spec/decisions/README.md'
plant "a spec that does not exist" "the spec spec/store/gone.md does not exist" \
  in_register 's{"spec": "spec/store/protected\.md"}{"spec": "spec/store/gone.md"}'
plant "a writer that matches no file" "the writer Sources/UnicordGone/ matches no file" \
  in_register 's{"Sources/UnicordMCP/"}{"Sources/UnicordGone/"}'
plant "the patterns file missing" "the patterns file scripts/state-apis.txt is missing" rm scripts/state-apis.txt
untagged="creates persistent state without a state: <entry> tag"
plant_lines "untagged state in the app" apps/macos/Unicord/PlantedState \
  "$untagged" 'let defaults = UserDefaults.standard' \
  "$untagged" '@AppStorage("x") var x = 1' \
  "$untagged" 'let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "g")' \
  "$untagged" 'let service = SMAppService.mainApp' \
  "$untagged" 'let keeper = LoginItemKeeper(service: MainAppLoginItem())' \
  "$untagged" 'let data = try await URLSession.shared.data(from: url)' \
  "$untagged" 'let granted = try await center.requestAuthorization(options: [.alert])' \
  "$untagged" 'let config = home.appending(path: ".claude.json")' \
  "$untagged" 'let config = home.appending(path: ".codex/config.toml")' \
  "$untagged" 'let request = UNNotificationRequest(identifier: "r", content: c, trigger: nil)'
plant_lines "untagged state in a module" Sources/UnicordStore/PlantedState \
  "$untagged" 'let status = sqlite3_open(path, &db)' \
  "$untagged" 'let caches = URL.cachesDirectory' \
  "$untagged" 'let name = "claude_desktop_config.json"'
plant_lines "a tag naming no entry" apps/macos/Unicord/PlantedState \
  'the tag names "window sizes", which spec/store/state-register.json does not list' \
  'let defaults = UserDefaults.standard  // state: window sizes'
plant_lines "a tag outside its entry's writers" Sources/UnicordService/PlantedState \
  'writes "defaults domain", but none of its writers in spec/store/state-register.json matches' \
  'let defaults = UserDefaults.standard  // state: defaults domain'
plant "a tag that does not stand alone above" "$untagged" \
  sh -c 'printf "let a = 1  // state: defaults domain\nlet defaults = UserDefaults.standard\n" > apps/macos/Unicord/PlantedState.swift'
printf 'let defaults = UserDefaults.standard  // state: defaults domain\n' > apps/macos/Unicord/PlantedState1.swift
printf '// state: defaults domain\nlet defaults = UserDefaults.standard\n' > apps/macos/Unicord/PlantedState2.swift
printf '// state: claude code config\nlet config = home.appending(path: ".claude.json")\n' > apps/macos/Unicord/PlantedState3.swift
printf 'let keeper = LoginItemKeeper(service: MainAppLoginItem())  // state: login item\n' > apps/macos/Unicord/PlantedState4.swift
printf 'let status = sqlite3_open(path, &db)  /* state: index */\n' > Sources/UnicordStore/PlantedState.swift
mkdir -p apps/macos/UnicordTests Sources/unicord-eval
printf 'let defaults = UserDefaults(suiteName: "test")\n' > Tests/UnicordStoreTests/PlantedState.swift
printf 'let defaults = UserDefaults(suiteName: "test")\n' > apps/macos/UnicordTests/PlantedState.swift
printf 'let defaults = UserDefaults(suiteName: "eval")\n' > Sources/unicord-eval/PlantedState.swift
expect_pass "tagged state, tests and the eval pass" -- conventions
reset_tree
plant "fixture manifest not listed" "is not listed in spec/engine/README.md" \
  sh -c 'mkdir -p spec/engine/fixtures && echo "# Engine" > spec/engine/README.md && echo "{}" > spec/engine/fixtures/goals.json'
# The domain-word test splits identifiers, string literals and comments into words and strips plurals.
plant_lines "domain words in Swift" Sources/UnicordEngine/Planted \
  'the domain word "meals"' 'let mealsPerDay = 3' \
  'the domain word "calories"' 'let daily_calories = 1' \
  'the domain word "workout"' 'struct WorkoutLog {}' \
  'the domain word "protein"' 'let title = "Protein"' \
  'the domain word "recipes"' '// Counts the recipes.' \
  'the domain word "kcal"' 'let kcalTotal = 1'
plant_lines "domain words in the app" apps/macos/Unicord/Planted \
  'the domain word "workout"' 'let label = "Log a workout"'
plant "domain word in a spec table" "the domain word \"workout\"" \
  sh -c 'mkdir -p spec/format && printf "# Format\n\n| Kind | Use |\n|---|---|\n| number | a workout |\n" > spec/format/README.md'
plant "domain word in spec JSON" "spec/format/planted.json:1: the domain word \"kcal\"" \
  sh -c 'echo "{\"unit\": \"kcal\"}" > spec/format/planted.json'
plant "domain word in the define pack's prose" 'the domain word "workout" in the standard define pack' \
  sh -c 'echo "Every workout is a define." >> spec/format/defines/standard.md'
plant "define pack report that fails" "failed without naming a word" \
  sh -c 'printf "#!/bin/sh\nexit 3\n" > scripts/domain-word-report.sh'
plant "stale allowlist entry" "does not exist; remove the line" \
  sh -c 'echo "kcal spec/format/absent.json the unit registry names the symbol" >> scripts/domain-words-allow.txt'
plant "allowlist word not denied" '"banana" is not a domain word' \
  sh -c 'echo "banana README.md not a domain word here" >> scripts/domain-words-allow.txt'
plant "allowlist line without a reason" "write <word> <path> <reason>" \
  sh -c 'echo "kcal README.md" >> scripts/domain-words-allow.txt'
plant "empty denylist" "scripts/domain-words.txt: holds no words" \
  sh -c 'echo "# no words" > scripts/domain-words.txt && grep "^#" scripts/domain-words-allow.txt > allow.tmp && mv allow.tmp scripts/domain-words-allow.txt'
LIMIT_TEXT="At most ""three agents work here."
plant "single-home fact" "states a fact whose one home is AGENTS.md" \
  sh -c "echo '$LIMIT_TEXT' >> README.md"
printf 'a pattern without a home\n(unclosed\tAGENTS.md\nsome fact\tdocs/gone.md\n' >> scripts/single-home.tsv
lines="$(wc -l < scripts/single-home.tsv | tr -d ' ')"
expect_all "single-home lines" "scripts/single-home.tsv:$((lines - 2)): write <pattern><tab><home>" \
  "scripts/single-home.tsv:$((lines - 1)): \"(unclosed\" is not a valid Perl pattern" \
  "scripts/single-home.tsv:$lines: docs/gone.md does not exist"
plant "UI import in a core module" "UnicordStore must not import SwiftUI" \
  sh -c 'printf "import SwiftUI\n" > Sources/UnicordStore/View.swift'
plant "MCP imports the store" "UnicordMCP must not import UnicordStore (PLAN.md §2.2)" \
  sh -c 'printf "import UnicordStore\n" > Sources/UnicordMCP/Server.swift'
# The Keel imports come from the Keel column of PLAN.md §2.2: each module and app imports only the
# products in its row, a product named "in its tests" only from its tests, and every test target
# KeelFixtures.
plant_lines "Keel products outside their rows" Sources/UnicordFormat/PlantedKeel \
  'UnicordFormat must not import KeelFiles' 'import KeelFiles' \
  'UnicordFormat must not import KeelText' 'import struct KeelText.Diff'
plant_lines "Keel imports behind an attribute or an access level" Sources/UnicordFormat/PlantedKeel \
  'UnicordFormat must not import KeelFiles' 'internal import KeelFiles' \
  'UnicordFormat must not import KeelText' '@preconcurrency import KeelText' \
  'UnicordFormat must not import KeelFiles' '@_spi(Testing) public import KeelFiles'
plant "a UI import behind an access level" "UnicordStore must not import SwiftUI" \
  sh -c 'printf "internal import SwiftUI\n" > Sources/UnicordStore/View.swift'
plant_lines "the fixture loader in module code" Sources/UnicordEngine/PlantedKeel \
  'UnicordEngine must not import KeelFixtures; the Keel column of PLAN.md §2.2' 'import KeelFixtures'
plant_lines "a Darwin product in the CLI" Sources/unicord/PlantedKeel \
  'unicord must not import KeelDesign' 'import KeelDesign'
plant_lines "a test-only product in the app" apps/macos/Unicord/PlantedKeel \
  'apps/macos must not import KeelSnapshots' 'import KeelSnapshots'
plant_lines "another module's product in tests" Tests/UnicordEngineTests/PlantedKeel \
  'UnicordEngine tests must not import KeelFiles' '@testable import KeelFiles'
plant "the Keel column missing" 'no module table with a "Keel products" column' \
  sh -c 'sed "s/| Keel products it imports/| Imports/" PLAN.md > PLAN.tmp && mv PLAN.tmp PLAN.md'
mkdir -p apps/macos/UnicordTests
printf 'import KeelYAML\n' > Sources/UnicordFormat/PlantedKeel.swift
printf 'import KeelFiles\nimport KeelWatch\n' > Sources/UnicordStore/PlantedKeel.swift
printf 'import KeelMCP\nimport KeelJSONSchema\n' > Sources/UnicordMCP/PlantedKeel.swift
printf 'import KeelFixtures\n' > Tests/UnicordEngineTests/PlantedKeel.swift
printf 'import KeelFixtures\n@testable import KeelYAML\n' > Tests/UnicordFormatTests/PlantedKeel.swift
printf 'import KeelDesign\n' > apps/macos/Unicord/PlantedKeel.swift
printf 'import KeelFixtures\nimport KeelSnapshots\n' > apps/macos/UnicordTests/PlantedKeel.swift
expect_pass "Keel products in their rows pass" -- conventions
reset_tree
plant "clock in a pure module" "in the pure module UnicordEngine" \
  sh -c 'printf "let now = Date()\n" > Sources/UnicordEngine/Now.swift'
plant "fatalError outside tests" "outside tests; return a typed error" \
  sh -c 'printf "func f() { fatalError(\"x\") }\n" > Sources/UnicordService/F.swift'
plant "unsafe code outside the platform modules" "outside apps/macos and UnicordStore" \
  sh -c 'printf "final class A: @unchecked Sendable {}\n" > Sources/UnicordService/A.swift'
plant "unsafe code without SAFETY" "needs a // SAFETY: comment" \
  sh -c 'printf "final class A: @unchecked Sendable {}\n" > Sources/UnicordStore/A.swift'
plant "SAFETY comment not directly above" "needs its // SAFETY: comment on the line directly above" \
  sh -c 'printf "// SAFETY: the value is never mutated after init.\n// More about the class.\nfinal class A: @unchecked Sendable {}\n" > apps/macos/A.swift'
plant "SAFETY comment apart from the code" "needs a // SAFETY: comment" \
  sh -c 'printf "// SAFETY: the value is never mutated after init.\n\nfinal class A: @unchecked Sendable {}\n" > Sources/UnicordStore/A.swift'
# Every way a test reaches the home folder or a real container.
in_test="a home folder or a real container in a test"
plant_lines "home folders in tests" Tests/UnicordStoreTests/Planted \
  "$in_test (\"~/\")" 'let a = "~/x"' \
  "$in_test (\"/Us""ers/\")" "let a = \"/Us""ers/\" + name" \
  "$in_test (\"NSHomeDirectory\")" 'let a = NSHomeDirectory()' \
  "$in_test (\"homeDirectory\")" 'let a = FileManager.default.homeDirectoryForCurrentUser' \
  "$in_test (\"homeDirectory\")" 'let a = URL.homeDirectory' \
  "$in_test (\"expandingTildeInPath\")" 'let a = ("x" as NSString).expandingTildeInPath' \
  "$in_test (\"userDomainMask\")" 'let a = FileManager.default.urls(for: .autosavedInformationDirectory, in: .userDomainMask)' \
  "$in_test (\"documentDirectory\")" 'let a = FileManager.default.urls(for: .documentDirectory, in: .allDomainsMask)' \
  "$in_test (\"allDomainsMask\")" 'let a = FileManager.default.urls(for: .autosavedInformationDirectory, in: .allDomainsMask)' \
  "$in_test (\"applicationSupportDirectory\")" 'let a = URL.applicationSupportDirectory' \
  "$in_test (\"\"HOME\"\")" 'let a = ProcessInfo.processInfo.environment["HOME"]' \
  "$in_test (\"getpwuid\")" 'let a = getpwuid(getuid())' \
  "$in_test (\"forSecurityApplicationGroupIdentifier\")" \
  'let a = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "g")' \
  "$in_test (\"forUbiquityContainerIdentifier\")" 'let a = FileManager.default.url(forUbiquityContainerIdentifier: nil)'
plant_lines "home folders in app tests" apps/macos/UnicordTests/Planted \
  "$in_test (\"homeDirectory\")" 'let a = URL.homeDirectory'

# What passes: an allowlisted word in its file, and unsafe code with its SAFETY comment.
printf 'let protein = 1\n' > Sources/UnicordEngine/Allowed.swift
echo "protein Sources/UnicordEngine/Allowed.swift a reviewed exception for this test" >> scripts/domain-words-allow.txt
printf '// SAFETY: the value is never mutated after init.\nfinal class B: @unchecked Sendable {}\n' > Sources/UnicordStore/B.swift
printf 'let kcal = 1\n' > Sources/UnicordFormat/Units.swift
echo "kcal Sources/UnicordFormat/ a reviewed exception for this folder" >> scripts/domain-words-allow.txt
expect_pass "allowlisted word and documented unsafe code pass" -- conventions
reset_tree

# What the always-on check leaves out and the words report covers: fixtures, spec prose and
# templates. A temporary folder is fine in a test.
mkdir -p spec/format/fixtures/cases templates/demo
printf '# Planted\n\nAn invented workout makes the example.\n' > spec/format/planted.md
printf '{"note": "a workout from %s"}\n' "$DECISION" > spec/format/fixtures/cases/a.json
printf 'A recipe.\n' > templates/demo/a.md
mkdir -p Tests/UnicordStoreTests
printf 'let a = FileManager.default.temporaryDirectory\n' > Tests/UnicordStoreTests/Temporary.swift
expect_pass "fixtures, spec prose, templates and the temporary folder pass" -- conventions
words() { scripts/domain-word-report.sh "$@"; }
expect_refusal "the words report covers fixtures" \
  'spec/format/fixtures/cases/a.json:1: the domain word "workout"' -- words
expect_refusal "the words report covers spec prose" 'spec/format/planted.md:3: the domain word "workout"' \
  -- words spec/format/
expect_refusal "the words report covers what it is given" 'templates/demo/a.md:1: the domain word "recipe"' \
  -- words templates
expect_refusal "the words report on a path git does not track" "spec/none: git tracks no file there" \
  -- words spec/none
echo "workout spec/format/ invented examples in this test" >> scripts/domain-words-allow.txt
expect_pass "the words report honours the allowlist" -- words spec/format/planted.md spec/format/fixtures/cases
reset_tree

# Keel's tooling is vendored and never edited: a changed, added or missing file, or a missing hash
# list, is refused, and the product file must be the root's only one.
plant "a modified vendored file" "scripts/keel/repo/size.sh differs from the vendored copy" \
  sh -c 'echo "# edited" >> scripts/keel/repo/size.sh'
plant "a file added to the vendored copy" "scripts/keel/repo/extra.sh is not in the vendored copy" \
  sh -c 'echo "echo" > scripts/keel/repo/extra.sh'
plant "a vendored file removed" "scripts/keel/public/publish.sh is missing" \
  rm scripts/keel/public/publish.sh
plant "the hash list removed" "scripts/keel/SHA256SUMS is missing" \
  rm scripts/keel/SHA256SUMS
plant "a second product file" "holds 2 product files" \
  cp unicord.keel.json other.keel.json
expect_pass "the vendored copy matches its hash list" -- "$KEEL/sync.sh" --verify .
expect_pass "the product file has the shape Keel reads" -- "$KEEL/product.sh" check

# The hooks in .githooks hand over to Keel's vendored ones.
printf 'fix: A thing\n' > "$WORK/message"
expect_refusal "the commit-msg hook checks the subject" "start the summary with a lowercase letter" \
  -- .githooks/commit-msg "$WORK/message"
printf 'fix: a thing\n\nDone in %s.\n' "$TICKET" > "$WORK/message"
expect_refusal "the commit-msg hook checks the message" "the commit message: remove plan identifiers" \
  -- .githooks/commit-msg "$WORK/message"
printf 'fix: a thing\n\nWhy it was needed.\n' > "$WORK/message"
expect_pass "the commit-msg hook passes a good message" -- .githooks/commit-msg "$WORK/message"
# `git commit -v` leaves the staged diff below git's scissors line; the diff is no part of the message.
scissors="# $(printf -- '-%.0s' {1..24}) >8 $(printf -- '-%.0s' {1..24})"
printf 'fix: a thing\n\n%s\n# Do not modify or remove the line above.\n+%s %s\n' "$scissors" "$TICKET" "$EMOJI_TEXT" \
  > "$WORK/message"
expect_pass "the commit-msg hook ignores the diff of git commit -v" -- .githooks/commit-msg "$WORK/message"
printf 'fix: a thing\n\nDone in %s.\n%s\n' "$TICKET" "$scissors" > "$WORK/message"
expect_refusal "the commit-msg hook still checks the message above the diff" \
  "the commit message: remove plan identifiers" -- .githooks/commit-msg "$WORK/message"
expect_refusal "the pre-commit hook on main" "never commit to main" -- .githooks/pre-commit

# Subjects and branch names.
expect_pass "a good subject" -- conventions subject "feat(engine): judge each period by its goal version"
expect_refusal "unknown type" "with a type from" -- conventions subject "feature: add a thing"
expect_refusal "capital summary" "start the summary with a lowercase letter" -- conventions subject "fix: Add a thing"
expect_refusal "trailing period" "drop the trailing period" -- conventions subject "fix: add a thing."
expect_refusal "long subject" "keep it under 70 characters" -- conventions subject "fix: $(printf 'a%.0s' $(seq 1 70))"
expect_refusal "emoji subject" "remove the emoji" -- conventions subject "fix: add a thing $EMOJI_TEXT"
expect_refusal "plan identifier subject" "remove plan identifiers" -- conventions subject "fix: finish $TICKET"
expect_refusal "Keel ticket subject" "remove plan identifiers" -- conventions subject "fix: finish $KEEL_TICKET"
expect_pass "a good branch" -- conventions branch "feat/goal-versions"
expect_refusal "bad branch" "name topic branches" -- conventions branch "Feature/Goal_Versions"
expect_refusal "plan identifier branch" "remove plan identifiers" -- conventions branch "feat/k4-goal-versions"

# Pull requests, as CI describes them.
base="$(git rev-parse HEAD)"
git checkout --quiet -b feat/a-thing
echo "x" > docs/x.txt
git add docs/x.txt
git commit --quiet --no-gpg-sign -m "feat: add a thing"
headsha="$(git rev-parse HEAD)"
body=$'## Summary\n\nA thing.\n\n## Why\n\nPlan ticket: none\n\n## Test plan\n\nmake check'
expect_pass "a good pull request" -- env PR_TITLE="feat: add a thing" PR_BODY="$body" HEAD_REF=feat/a-thing \
  BASE_REF=main BASE_SHA="$base" HEAD_SHA="$headsha" scripts/pull-request.sh
expect_refusal "pull request without a test plan" "needs a '## Test plan' section" -- env PR_TITLE="feat: add a thing" \
  PR_BODY=$'## Summary\n\nA thing.\n\n## Why\n\nnone' HEAD_REF=feat/a-thing BASE_REF=main BASE_SHA="$base" HEAD_SHA="$headsha" \
  scripts/pull-request.sh
expect_refusal "pull request into another branch" "pull requests go into main" -- env PR_TITLE="feat: add a thing" \
  PR_BODY="$body" HEAD_REF=feat/a-thing BASE_REF=release BASE_SHA="$base" HEAD_SHA="$headsha" scripts/pull-request.sh
expect_pass "a dependabot pull request with its own body" -- env PR_TITLE="ci: bump actions/checkout from 6.1.0 to 6.2.0" \
  PR_BODY="Bumps actions/checkout." HEAD_REF=dependabot/github_actions/actions/checkout-6.2.0 BASE_REF=main \
  BASE_SHA="$base" HEAD_SHA="$headsha" scripts/pull-request.sh
expect_refusal "a dependabot pull request with a bad title" "with a type from" -- env PR_TITLE="Bump actions/checkout" \
  PR_BODY="Bumps actions/checkout." HEAD_REF=dependabot/github_actions/actions/checkout-6.2.0 BASE_REF=main \
  BASE_SHA="$base" HEAD_SHA="$headsha" scripts/pull-request.sh
expect_refusal "a dependabot pull request into another branch" "pull requests go into main" -- \
  env PR_TITLE="ci: bump actions/checkout from 6.1.0 to 6.2.0" PR_BODY="Bumps actions/checkout." \
  HEAD_REF=dependabot/github_actions/actions/checkout-6.2.0 BASE_REF=release BASE_SHA="$base" HEAD_SHA="$headsha" \
  scripts/pull-request.sh
# Dependabot's own capitalised subject passes on its branches only, and only in its exact form.
git checkout --quiet main
botref=dependabot/github_actions/main/actions/checkout-7.0.1
bot="ci: Bump actions/checkout from 6.1.0 to 7.0.1"
git checkout --quiet -b "$botref"
echo "x" > docs/x.txt
git add docs/x.txt
git commit --quiet --no-gpg-sign -m "$bot"
botsha="$(git rev-parse HEAD)"
expect_pass "a dependabot pull request with its capitalised subject" -- env PR_TITLE="$bot" PR_BODY="Bumps actions/checkout." \
  HEAD_REF="$botref" BASE_REF=main BASE_SHA="$base" HEAD_SHA="$botsha" scripts/pull-request.sh
expect_refusal "dependabot's capitalised subject on another branch" "start the summary with a lowercase letter" -- \
  env PR_TITLE="$bot" PR_BODY="$body" HEAD_REF=ci/bump-checkout BASE_REF=main BASE_SHA="$base" HEAD_SHA="$botsha" \
  scripts/pull-request.sh
expect_refusal "dependabot's capitalised commit under a lowercase title on another branch" \
  "'$bot': start the summary with a lowercase letter" -- env PR_TITLE="ci: bump actions/checkout from 6.1.0 to 7.0.1" \
  PR_BODY="$body" HEAD_REF=ci/bump-checkout BASE_REF=main BASE_SHA="$base" HEAD_SHA="$botsha" scripts/pull-request.sh
for title in "ci: Bump actions/checkout to the newest release" "build: Bump actions/checkout from 6.1.0 to 7.0.1" \
  "ci: Bump actions/checkout from 6.1.0 to 7.0.1 and pin it" "ci: Update actions/checkout from 6.1.0 to 7.0.1"; do
  expect_refusal "a dependabot pull request titled '$title'" "start the summary with a lowercase letter" -- \
    env PR_TITLE="$title" PR_BODY="Bumps actions/checkout." HEAD_REF="$botref" BASE_REF=main BASE_SHA="$base" \
    HEAD_SHA="$botsha" scripts/pull-request.sh
done
expect_refusal "dependabot's subject over the length cap" "keep it under 70 characters" -- \
  env PR_TITLE="ci: Bump actions/checkout from 6.1.0 to 7.0.1-with-a-very-long-prerelease-tag" \
  PR_BODY="Bumps actions/checkout." HEAD_REF="$botref" BASE_REF=main BASE_SHA="$base" HEAD_SHA="$botsha" \
  scripts/pull-request.sh
git checkout --quiet main
reset_tree

# The private check (scripts/check-private.sh): what a made-up account, a reserved example domain and a
# GitHub no-reply address write passes; each planted leak is refused, and a private word is refused
# without being printed. It reads the files git tracks, so each planted file is added.
AT="@"
mkdir -p docs
printf '%s\n' "Write to 1+someone${AT}users.noreply.github.com or person${AT}example.com." \
  "The checkout sits in /Users/""person/Code, never in /Users/""Shared." > docs/allowed.md
git add docs/allowed.md
expect_pass "the private check passes made-up accounts and reserved addresses" -- scripts/check-private.sh
reset_tree
WORD="zebra""corn"
SECTION="§"
mkdir -p .git/info
printf '# a comment line\n%s\n' "$WORD" > .git/info/private-words
printf '%s\n' "contact: someone${AT}inbox.io" > docs/address.md
printf '%s\n' "cd /Users/""alex/Code" > docs/home.md
printf '%s\n' "git clone git${AT}github.com-personal:owner/repo.git" > docs/alias.md
printf '%s\n' "-----BEGIN ""OPENSSH PRIVATE KEY-----" > docs/key.txt
printf 'a %s here\n' "$WORD" > docs/word.md
printf 'See [the notes](missing.md).\n' > docs/link.md
printf 'As AGENTS.md %s99 says.\n' "$SECTION" > docs/cite.md
# An image whose text chunk names the word.
perl -e 'my $d = "Comment\0a $ARGV[0] here"; print "\x89PNG\r\n\x1a\n", pack("N", length $d), "tEXt", $d, "\0\0\0\0"' \
  "$WORD" > docs/image.png
head -c 5242881 /dev/zero > docs/large.bin
git add docs
out="$(scripts/check-private.sh 2>&1)" && fail "the private check: passed the planted leaks"
for expected in "docs/address.md:1: an email address outside the reserved and no-reply domains" "docs/home.md:1: the home folder path of a real account" \
  'docs/alias.md:1: a git address through a host alias' 'docs/key.txt:1: a private key' \
  'docs/word.md:1: a word on line 2 of your list of private words' \
  'docs/link.md:1: links to missing.md, which the repository does not hold' \
  "docs/cite.md:1: cites AGENTS.md ${SECTION}99, which AGENTS.md has no heading for" \
  'docs/image.png: its text: a word on line 2 of your list of private words' 'docs/large.bin: larger than 5 MB'; do
  cases=$((cases + 1))
  [[ "$out" == *"$expected"* ]] || fail "the private check: no refusal naming \"$expected\":"$'\n'"$out"
done
cases=$((cases + 1))
[[ "$out" != *"$WORD"* ]] || fail "the private check printed a private word"
# A public CI log shows what the check prints, so it never repeats an address or an account name.
cases=$((cases + 1))
[[ "$out" != *"inbox.io"* && "$out" != *'"alex"'* ]] || fail "the private check printed an address or an account"
# The secret scan needs gitleaks; without it, --secrets refuses to pass.
printf 'token = "ghp_%s"\n' "$(head -c 4000 /dev/urandom | LC_ALL=C tr -dc 'A-Za-z0-9' | head -c 36)" > docs/token.txt
git add docs/token.txt
if command -v gitleaks >/dev/null; then
  expect_refusal "the secret scan" "gitleaks found a secret" -- scripts/check-private.sh --secrets
else
  expect_refusal "the secret scan without gitleaks" "--secrets needs gitleaks on PATH" -- scripts/check-private.sh --secrets
fi
# Messages and texts.
printf 'fix: a thing\n\nAbout the %s.\n' "$WORD" > "$WORK/message"
expect_refusal "the commit-msg hook refuses a private word" "commit message:3: a word on line 2 of your list of private words" \
  -- .githooks/commit-msg "$WORK/message"
expect_refusal "a text refuses a private word" "text:1: a word on line 2 of your list of private words" \
  -- sh -c "printf 'a %s\n' '$WORD' | scripts/check-private.sh --text -"
expect_refusal "a text refuses a private word a wrap broke" "text:1: with the next line, a word on line 2 of your list of private words" \
  -- sh -c "printf 'the zebra\\ncorn of it\\n' | scripts/check-private.sh --text -"
expect_pass "a text without one passes" -- sh -c "printf 'a plain title\n' | scripts/check-private.sh --text -"
rm -f .git/info/private-words
reset_tree
# The addresses a commit would carry, in the pre-commit hook; they come first, on any branch.
expect_refusal "the pre-commit hook refuses another author address" "the commit's author: use your GitHub no-reply address" \
  -- env GIT_AUTHOR_EMAIL="someone${AT}example.invalid" .githooks/pre-commit
expect_refusal "the pre-commit hook refuses another committer address" "the commit's committer: use your GitHub no-reply address" \
  -- env GIT_COMMITTER_EMAIL="someone${AT}example.invalid" .githooks/pre-commit
# The history: what one commit adds and the next removes is read all the same, and so are its
# author and committer.
base="$(git rev-parse HEAD)"
git checkout --quiet -b fix/a-history
printf '%s\n' "contact: someone${AT}inbox.io" > docs/address.md
git add docs/address.md
git commit --quiet --no-gpg-sign -m "docs: add an address"
added="$(git rev-parse --short=10 HEAD)"
git rm --quiet docs/address.md
git commit --quiet --no-gpg-sign -m "docs: remove the address"
expect_refusal "the history check reads a removed line" "commit $added: docs/address.md:1: an email address outside" \
  -- scripts/check-private.sh --history "$base"
expect_refusal "the pre-push hook reads every commit the remote lacks" "brings something this repository must not hold" \
  -- sh -c "printf 'refs/heads/fix/a-history %s refs/heads/fix/a-history %040d\n' '$(git rev-parse HEAD)' 0 | .githooks/pre-push origin '$WORK/none.git'"
git checkout --quiet main
git branch --quiet -D fix/a-history
GIT_AUTHOR_EMAIL="someone${AT}inbox.io" git commit --quiet --no-gpg-sign --allow-empty -m "chore: another author"
other="$(git rev-parse --short=10 HEAD)"
expect_refusal "the history check reads the author" "commit $other: author: an email address outside" \
  -- scripts/check-private.sh --history "$base"
git reset --quiet --hard "$base"
GIT_AUTHOR_EMAIL="someone${AT}example.invalid" GIT_COMMITTER_EMAIL="someone${AT}example.invalid" \
  git commit --quiet --no-gpg-sign --allow-empty -m "chore: a made-up author"
madeup="$(git rev-parse --short HEAD)"
expect_refusal "the pull request check refuses an address that is not a no-reply one" \
  "commit $madeup's author: use your GitHub no-reply address" -- env PR_TITLE="chore: a made-up author" \
  PR_BODY="$body" HEAD_REF=chore/a-made-up-author BASE_REF=main BASE_SHA="$base" HEAD_SHA="$(git rev-parse HEAD)" \
  scripts/pull-request.sh
git reset --quiet --hard "$base"
expect_pass "the history check passes a no-reply history" -- scripts/check-private.sh --history "$base"
expect_pass "the pre-push hook passes a clean branch" \
  -- sh -c "printf 'refs/heads/main %s refs/heads/main %040d\n' '$(git rev-parse HEAD)' 0 | .githooks/pre-push origin '$WORK/none.git'"
reset_tree

# The hooks are copies in the clone's git folder (scripts/hooks.sh); git never runs them from the
# work tree. The copies are removed again, so no later commit here runs them.
git config core.hooksPath .githooks
expect_pass "the hooks install" -- scripts/hooks.sh install
cases=$((cases + 1))
for hook in commit-msg pre-commit pre-push; do
  cmp -s ".githooks/$hook" ".git/hooks/$hook" && [ -x ".git/hooks/$hook" ] || fail "the hooks install: no copy of $hook"
done
cases=$((cases + 1))
! git config --get core.hooksPath >/dev/null || fail "the hooks install left core.hooksPath set"
cases=$((cases + 1))
out="$(env -u CI scripts/hooks.sh check 2>&1)"
[ -z "$out" ] || fail "the hooks check after an install:"$'\n'"$out"
echo "# changed" >> .githooks/pre-commit
cases=$((cases + 1))
out="$(env -u CI scripts/hooks.sh check 2>&1)"
[[ "$out" == *"pre-commit hook is missing or out of date"* ]] || fail "the hooks check missed a changed hook:"$'\n'"$out"
reset_tree
printf '#!/bin/sh\n' > .git/hooks/post-checkout
expect_refusal "the hooks install keeps a hook it didn't make" "hooks this script didn't make" -- scripts/hooks.sh install
rm -f .git/hooks/post-checkout .git/hooks/commit-msg .git/hooks/pre-commit .git/hooks/pre-push .git/info/unicord-hooks
reset_tree

if [ "$failures" -gt 0 ]; then
  echo "conventions-test: $failures of $cases cases failed" >&2
  exit 1
fi
echo "conventions-test: $cases cases passed"
