#!/usr/bin/env perl
# The checks only Unicord needs, run by Keel's conventions runner through the `check` line of
# scripts/conventions.rules, from the repository root with the file list, NUL-separated, on standard
# input. Each refusal is one line that names the file and the fix.
#
# - Every folder under spec/ is an area named in the areas table of spec/README.md, its one home.
# - The module boundaries (PLAN.md §2.2) and the pure modules' inputs (AGENTS.md §4).
# - Each module, its tests and each app import only the Keel products in their row of the Keel
#   column of PLAN.md §2.2, read from there at run time; every test target may import KeelFixtures.
# - Unsafe code appears only in apps/macos and UnicordStore, with its `// SAFETY:` comment on the line
#   directly above (AGENTS.md §5); the runner's safety rule checks the comment block.
# - No test reaches the person's home folder or the app's real containers (AGENTS.md §12).
# - Each line of scripts/single-home.tsv is a valid pattern whose home exists.
# - Every line of the standard define pack (spec/format/defines/) passes the domain-word test, prose
#   included, through scripts/domain-word-report.sh (PLAN.md §4.1, §4.10).
#
# scripts/conventions-test.sh plants a violation for every check and expects its refusal.
use strict;
use warnings;
# The source is UTF-8: its refusals name sections with "§", which STDERR encodes once.
use utf8;
binmode STDERR, ":encoding(UTF-8)";

my $bad = 0;
sub refuse { my ($where, $why) = @_; print STDERR "conventions: $where: $why\n"; $bad = 1 }

sub read_file {
  my ($file) = @_;
  open(my $fh, "<:raw", $file) or return undef;
  local $/;
  my $bytes = <$fh>;
  close $fh;
  return $bytes // "";
}

# Module boundaries (PLAN.md §2.2). The two pure modules take bytes, values, an injected clock and
# an injected time zone; nothing outside apps/macos touches a UI or system framework.
my $ui = qr/^(?:SwiftUI|AppKit|UIKit|WidgetKit|AppIntents|UserNotifications|ServiceManagement)$/;
my %forbidden_imports = (
  UnicordFormat  => qr/$ui|^Unicord(?:Engine|Store|Service|MCP)$/,
  UnicordEngine  => qr/$ui|^Unicord(?:Store|Service|MCP)$/,
  UnicordStore   => qr/$ui|^Unicord(?:Service|MCP)$/,
  UnicordService => qr/$ui|^UnicordMCP$/,
  UnicordMCP     => qr/$ui|^UnicordStore$/,
  "unicord"      => $ui,
  "unicord-eval" => $ui,
);
my $impure = qr/\bFileManager\b|\bDate\(\)|\bDate\.now\b|\bTimeZone\.current\b|\bLocale\.current\b|\bProcessInfo\b|\bURLSession\b/;
my %pure = (UnicordFormat => 1, UnicordEngine => 1);
# The module an import line names, past any attributes (`@testable`, `@preconcurrency`, `@_spi(...)`),
# an access level (`internal import`, Swift 6) and a declaration kind (`import struct M.T`). The
# module boundaries and the Keel import check both read it.
my $import_line = qr/^\s*(?:\@\w+(?:\([^)]*\))?\s+)*(?:(?:public|package|internal|fileprivate|private)\s+)?import\s+(?:(?:struct|class|enum|protocol|func|var|let|typealias)\s+)?([A-Za-z_][A-Za-z0-9_]*)/;
# What reaches the person's home folder or the app's real containers from a test (AGENTS.md §12):
# a home path, the home and user-domain folders Foundation names (every domain mask that includes the
# user's), the HOME variable, the passwd entry, and the App Group and iCloud containers.
my $home_in_test = qr{
  ~/ | /Users/ | \bNSHomeDirectory | \bhomeDirectory | \bexpandingTildeInPath\b | \b(?:userDomain|allDomains)Mask\b
  | \b(?:caches|library|user|documents?|desktop|applicationSupport|downloads|movies|music|pictures|sharedPublic|trash)Directory\b
  | "HOME" | \bgetpwuid | \bforSecurityApplicationGroupIdentifier\b | \bforUbiquityContainerIdentifier\b
}x;
# The runner's pattern for unsafe code, so both checks find the same lines.
my $unsafe = qr/\@unchecked\s+Sendable|\bnonisolated\(unsafe\)|\bunowned\(unsafe\)|\b(?:Autoreleasing)?Unsafe(?:Mutable)?(?:Raw)?(?:Buffer)?Pointer\b|\bOpaquePointer\b|\bunsafeBitCast\b/;

# The spec areas.
my $areas_text = read_file("spec/README.md") // "";
my ($on, %areas) = (0);
for my $line (split /\n/, $areas_text) {
  $on = $line eq "## Areas" if $line =~ /^## /;
  $areas{$1} = 1 if $on && $line =~ /^\| `([a-z0-9-]+)` \|/;
}
refuse("spec/README.md", "no areas table under '## Areas'") unless %areas;
for my $dir (sort glob("spec/*/")) {
  (my $name = $dir) =~ s{^spec/|/$}{}g;
  refuse("spec/$name/", "is not an area in the spec/README.md areas table; add its row or move it") unless $areas{$name};
}

# Single-home lines the runner reads: each pattern must compile and each home must exist.
my $n = 0;
for my $line (split /\n/, read_file("scripts/single-home.tsv") // "") {
  $n++;
  next if $line =~ /^\s*(?:#|$)/;
  my ($pattern, $home) = split /\t+/, $line;
  next unless defined $home;
  refuse("scripts/single-home.tsv:$n", "\"$pattern\" is not a valid Perl pattern") unless eval { qr/$pattern/; 1 };
  refuse("scripts/single-home.tsv:$n", "$home does not exist; point at the fact's home or remove the line") unless -e $home;
}

# The Keel products each module may import: the Keel column of the module table in PLAN.md §2.2,
# its one home, read here so the column and the check never drift apart. A product a row names "in
# its tests" is open to that module's tests only, and every test target may import KeelFixtures, the
# shared fixture loader. A module or app the table does not name imports no Keel product.
my (%keel_imports, %keel_test_imports);
{
  my ($table) = (read_file("PLAN.md") // "") =~ /^### 2\.2 Modules\n(.*?)(?=^#{1,3} |\z)/ms;
  my $column;
  for my $row (grep { /^\|/ } split /\n/, $table // "") {
    my @cells = map { s/^\s+|\s+$//gr } split /\|/, substr($row, 1);
    if (!defined $column) { ($column) = grep { $cells[$_] =~ /^Keel products/ } 0 .. $#cells; next }
    my ($owner) = $cells[0] =~ /^`([^`]+)`$/ or next;
    $keel_imports{$owner} = {};
    $keel_test_imports{$owner} = { KeelFixtures => 1 };
    for my $part (split /;/, $cells[$column] // "") {
      my $into = $part =~ /\bin its tests\b/ ? $keel_test_imports{$owner} : $keel_imports{$owner};
      $into->{$1} = 1 while $part =~ /`(Keel[A-Za-z0-9]*)`/g;
    }
  }
  refuse("PLAN.md", "no module table with a \"Keel products\" column under \"### 2.2 Modules\"; the Keel import check reads it")
    unless defined $column && %keel_imports;
}

my @files = do { local $/ = "\0"; map { chomp; $_ } <STDIN> };
for my $file (@files) {
  next unless $file =~ /\.swift$/;
  next if -l $file || !-f $file;
  my $text = read_file($file);
  next unless defined $text && utf8::decode($text);
  my $test_source = $file =~ m{Tests/};
  my ($module) = $file =~ m{^Sources/([^/]+)/};
  # Whose Keel imports the file may make: its module's, or the app's (PLAN.md §2.2).
  my ($keel_owner) = $file =~ m{^Sources/([^/]+)/};
  ($keel_owner) = $file =~ m{^Tests/([^/]+)Tests/} unless defined $keel_owner;
  ($keel_owner) = $file =~ m{^(apps/[^/]+)/} unless defined $keel_owner;
  my $platform = $file =~ m{^(?:apps/macos|Sources/UnicordStore)/};
  my @above;
  my @lines = split /\n/, $text;
  for my $i (0 .. $#lines) {
    my $line = $lines[$i];
    my $where = "$file:" . ($i + 1);
    (my $code = $line) =~ s{//.*$}{};
    my ($imported) = $code =~ $import_line;
    if (defined $keel_owner && defined $imported && $imported =~ /^Keel/) {
      my $allowed = $keel_imports{$keel_owner}{$imported} || ($test_source && $keel_test_imports{$keel_owner}{$imported});
      my $who = $test_source ? "$keel_owner tests" : $keel_owner;
      refuse($where, "$who must not import $imported; the Keel column of PLAN.md §2.2 says which Keel products each module imports")
        unless $allowed;
    }
    if ($test_source) {
      refuse($where, "a home folder or a real container in a test (\"$&\"); tests use a disposable folder under the temporary directory")
        if $line =~ $home_in_test;
      next;
    }
    if ($module && defined $imported) {
      my $forbidden = $forbidden_imports{$module};
      refuse($where, "$module must not import $imported (PLAN.md §2.2)") if $forbidden && $imported =~ $forbidden;
    }
    refuse($where, "\"$&\" in the pure module $module; take it as an injected input") if $module && $pure{$module} && $code =~ $impure;
    if ($code =~ $unsafe) {
      my $escape = $&;
      if (!$platform) { refuse($where, "\"$escape\" outside apps/macos and UnicordStore") }
      # The runner's safety rule accepts a SAFETY comment anywhere in the comment block above; this
      # keeps it on the line directly above, where a reader of that line finds it.
      elsif (grep({ m{^\s*//\s*SAFETY:\s*\S} } @above) && $above[-1] !~ m{//\s*SAFETY:}) {
        refuse($where, "\"$escape\" needs its // SAFETY: comment on the line directly above");
      }
    }
    if ($line =~ m{^\s*//}) { push @above, $line } else { @above = () }
  }
}

# The standard define pack ships to every person and is read in full, so the domain-word test covers
# every line of it, not only its tables (PLAN.md §4.1). The report reads the same word lists and splits
# words the same way; each word it names is refused here.
if (grep { m{^spec/format/defines/} } @files) {
  my $report = qx{scripts/domain-word-report.sh spec/format/defines/ 2>&1};
  my $failed = $? != 0;
  my $named = 0;
  for my $line (split /\n/, $report) {
    next unless $line =~ /^domain-word-report: (\S+): (the domain word "[^"]+")/;
    refuse($1, "$2 in the standard define pack, which is checked line by line; keep it generic");
    $named = 1;
  }
  # A report that fails without naming a word checked nothing, so the pack is not taken as passing.
  if ($failed && !$named) {
    my ($first) = split /\n/, $report;
    refuse("spec/format/defines/", "scripts/domain-word-report.sh failed without naming a word (" . ($first // "no output") . "); fix the report");
  }
}

exit $bad;
