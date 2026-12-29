#!/usr/bin/env bash
# The pull request job's check (.github/workflows/pull-request.yml), from CI's environment (PR_TITLE,
# PR_BODY, HEAD_REF, BASE_REF, BASE_SHA, HEAD_SHA): every commit's author and committer address is one
# of GitHub's no-reply ones, since a commit's address lines are public for good (AGENTS.md §9); then
# Keel's conventions runner, `conventions.sh pr`, for every branch but Dependabot's.
#
# Dependabot capitalises its verb when every conventional commit it samples on main has a capital
# after a colon somewhere in its message, as each co-author trailer gives it, and later copies its
# own last subject; no dependabot.yml setting changes that. On its own branches, its exact subject,
# `ci: Bump <action> from <version> to <version>` with the prefix dependabot.yml sets, may keep the
# capital; every other subject rule still applies, and the pull request still goes into the protected
# branch. Its body is its own, so no section is required of it.
set -euo pipefail
export LC_ALL=C

cd "$(git rev-parse --show-toplevel)"
KEEL=scripts/keel

# A merge commit carries its maker's address too. The message leaves the address out, since a
# refusal is often pasted into a report.
addresses="$(git log --format='%h|%ae|%ce' "${BASE_SHA:?}..${HEAD_SHA:?}")" \
  || { echo "conventions: git can't list the commits in $BASE_SHA..$HEAD_SHA" >&2; exit 1; }
bad=0
while IFS='|' read -r commit author committer; do
  [ -n "$commit" ] || continue
  for pair in "author|$author" "committer|$committer"; do
    case "${pair#*|}" in
      *@users.noreply.github.com | noreply@github.com) ;;
      *) echo "conventions: commit $commit's ${pair%%|*}: use your GitHub no-reply address, <id>+<login>@users.noreply.github.com" >&2; bad=1 ;;
    esac
  done
done <<< "$addresses"

case "${HEAD_REF:?}" in
  dependabot/*) ;;
  *) "$KEEL/repo/conventions.sh" pr || bad=1; exit $bad ;;
esac

form='^ci: Bump [A-Za-z0-9._-]+/[A-Za-z0-9._/-]+ from [A-Za-z0-9.+-]+ to [A-Za-z0-9.+-]+$'
check_subject() {
  local subject="$1"
  if [[ "$subject" =~ $form ]]; then subject="ci: bump ${subject#ci: Bump }"; fi
  "$KEEL/repo/conventions.sh" subject "$subject"
}

ok=$bad
protected="$("$KEEL/product.sh" get repository.branches.protected)"
[ "${BASE_REF:?}" = "$protected" ] || { echo "conventions: pull requests go into $protected, not $BASE_REF" >&2; ok=1; }
check_subject "${PR_TITLE:?}" || ok=1
# Listed here rather than inside a process substitution, whose failure the shell never sees. Each
# subject is listed after a '>', so an empty one still makes a line.
range="${BASE_SHA:?}..${HEAD_SHA:?}"
subjects="$(git log --no-merges --format='>%s' "$range")" \
  || { echo "conventions: git can't list the commits in $range" >&2; ok=1; subjects=; }
if [ -n "$subjects" ]; then
  while IFS= read -r subject; do
    check_subject "${subject#>}" || ok=1
  done <<< "$subjects"
fi
exit $ok
