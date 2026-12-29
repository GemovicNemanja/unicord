#!/usr/bin/env bash
# The domain-word report a Format sign-off attaches (spec/README.md, checked text): the domain-word test
# over every line of every file under each path, fixtures and spec prose included, which
# `make conventions` leaves out.
#
#   scripts/domain-word-report.sh [<path>...]     spec by default
#
# It reads the same lists as `make conventions` (scripts/domain-words.txt and the reviewed exceptions of
# scripts/domain-words-allow.txt, whose own lines `make conventions` checks) and splits words the same
# way: identifiers split at camelCase and snake_case, lowercased, plurals stripped. Each word found is
# one line naming the file, the line and the word; it fails when it finds one.
set -euo pipefail
export LC_ALL=C

cd "$(git rev-parse --show-toplevel)"
[ "$#" -gt 0 ] || set -- spec

git ls-files -z --cached --others --exclude-standard | WORDS_PATHS="$(printf '%s\n' "$@")" perl -e '
use strict;
use warnings;
binmode STDERR, ":encoding(UTF-8)";

my $bad = 0;
sub refuse { my ($where, $why) = @_; print STDERR "domain-word-report: $where: $why\n"; $bad = 1 }

sub read_file {
  my ($file) = @_;
  open(my $fh, "<:raw", $file) or return undef;
  local $/;
  my $bytes = <$fh>;
  close $fh;
  return $bytes // "";
}

my (%deny, %allow);
for my $line (split /\n/, read_file("scripts/domain-words.txt") // "") {
  $line =~ s/#.*//;
  $deny{lc $1} = 1 if $line =~ /^\s*(\S+)\s*$/;
}
die "domain-word-report: scripts/domain-words.txt holds no words\n" unless %deny;
for my $line (split /\n/, read_file("scripts/domain-words-allow.txt") // "") {
  next if $line =~ /^\s*(?:#|$)/;
  my ($word, $path) = $line =~ /^(\S+)\s+(\S+)\s+\S/ or next;
  $allow{lc $word}{$path} = 1;
}

sub domain_word {
  my ($token) = @_;
  for my $form ($token, ($token =~ /^(.+)ies$/ ? "$1y" : ()), ($token =~ /^(.+?)e?s$/ ? $1 : ()), ($token =~ /^(.+)s$/ ? $1 : ())) {
    return $form if $deny{$form};
  }
  return undef;
}

sub allowed {
  my ($word, $file) = @_;
  for my $path (keys %{ $allow{$word} || {} }) {
    return 1 if $file eq $path || ($path =~ m{/$} && index($file, $path) == 0);
  }
  return 0;
}

my @files = do { local $/ = "\0"; map { chomp; $_ } <STDIN> };
my %done;
for my $path (split /\n/, $ENV{WORDS_PATHS}) {
  $path =~ s{^\./+|/+$}{}g;
  my @under = grep { $path eq "." || $path eq "" || $_ eq $path || index($_, "$path/") == 0 } @files;
  refuse($path, "git tracks no file there; name a file or folder of the repository") unless @under;
  for my $file (grep { !$done{$_}++ && !-l $_ && -f $_ } @under) {
    my $text = read_file($file);
    next unless defined $text && index($text, "\0") < 0 && utf8::decode($text);
    my @lines = split /\n/, $text;
    for my $i (0 .. $#lines) {
      while ($lines[$i] =~ /([A-Za-z][A-Za-z0-9]*)/g) {
        my $run = $1;
        $run =~ s/([a-z0-9])([A-Z])/$1 $2/g;
        $run =~ s/([A-Z]+)([A-Z][a-z])/$1 $2/g;
        for my $token (split / /, lc $run) {
          my $word = domain_word($token) or next;
          next if allowed($word, $file);
          refuse("$file:" . ($i + 1), "the domain word \"$token\"");
        }
      }
    }
  }
}
exit $bad;
'
