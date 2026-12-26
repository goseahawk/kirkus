#!/bin/bash
# Takes Kirkshell's new version into kirkus's own (kirkshell/source): everything that changed in Kirkshell
# (github.com/goseahawk/Kirkshell) since the version kirkus's has merged in last (kirkshell/upstream), with
# kirkus's own changes kept. It's a git merge ("git subtree", squashed: Kirkshell's history stays out of
# kirkus's), in a commit of its own.
#
#     kirkshell/merge.sh [REF]                         Kirkshell's newest version, or REF (a branch, a commit)
#     KIRKSHELL_REPO=~/Kirkshell kirkshell/merge.sh    from a copy on this computer
#
# Then run kirkshell/update.sh, which puts the result in overlay/installed, try it, and commit that too
# (DEVELOPMENT.md, "Kirkshell"). The Kirkshell workflow does all of it every hour.
#
# Where one of Kirkshell's changes and one of kirkus's change the same lines, git stops and names the files.
# Keep both changes, then "git add" the files and "git commit" (or "git merge --abort" to give up). With
# --abort-on-clash, as the Kirkshell workflow runs it, it gives up by itself and exits with 3.
set -euo pipefail
cd "$(dirname "$0")/.."
REPO=${KIRKSHELL_REPO:-https://github.com/goseahawk/Kirkshell}
PREFIX=kirkshell/source
UPSTREAM=kirkshell/upstream
fail() { echo "kirkshell/merge.sh: $*" >&2; exit 1; }

abort=no
if [[ ${1:-} == --abort-on-clash ]]; then abort=yes; shift; fi
REF=${1:-HEAD}

log=$(git rev-parse --git-dir)/kirkshell-merge.log
! git rev-parse -q --verify MERGE_HEAD >/dev/null || fail "a merge is waiting to be finished (git commit) or given up (git merge --abort)"
git diff-index --quiet HEAD -- || fail "commit your changes first (or put them aside: git stash)"
# The last of Kirkshell's versions that went in: a commit of its files alone, which names it (as git subtree
# makes them, so its commands work too)
last=$(git log -1 --format=%H --grep="^git-subtree-dir: $PREFIX/*\$" HEAD)
has=${last:+$(git log -1 --format=%B "$last" | sed -n 's/^git-subtree-split: *//p')}
[[ $has =~ ^[0-9a-f]{40}$ ]] || fail "couldn't find the last version of Kirkshell that went into $PREFIX"
# (no password questions for a repository that isn't there)
GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true git fetch -q "$REPO" "$REF" || fail "couldn't download $REF from $REPO"
new=$(git rev-parse 'FETCH_HEAD^{commit}')
if [[ $new == "$has" ]]; then
  echo "kirkus's Kirkshell has every change up to ${new:0:7} already."
  exit 0
fi
date=$(git log -1 --format=%cs "$new") time=$(git log -1 --format=%ct "$new")
nice=$(date -d "$date" '+%-d %B %Y')

# Kirkshell's new files, in a commit that follows the last one: merging it brings in what changed between the two
files=$(printf '%s\n' "Squashed '$PREFIX/' content from commit ${new:0:7}" "" "git-subtree-dir: $PREFIX" \
  "git-subtree-split: $new" | git commit-tree "$new^{tree}" -p "$last")

# The note of which version it has goes in the same commit as the merge
note() {
  sed -i -e "s/^commit=.*/commit=$new/" -e "s/^date=.*/date=$date/" -e "s/^time=.*/time=$time/" "$UPSTREAM"
  git add "$UPSTREAM"
}
message="Take in Kirkshell's changes up to $nice

github.com/goseahawk/Kirkshell $new"
if git merge -q --no-ff -Xsubtree="$PREFIX" -m "$message" "$files" > "$log" 2>&1; then
  note
  git commit -q --amend --no-edit
  echo "Took in Kirkshell's changes up to ${new:0:7} ($date). Next: kirkshell/update.sh"
  exit 0
fi

clashes=$(git diff --name-only --diff-filter=U)
if [[ -z $clashes ]]; then
  cat "$log" >&2
  ! git rev-parse -q --verify MERGE_HEAD >/dev/null || git merge --abort
  fail "couldn't merge Kirkshell's version ${new:0:7}"
fi
if [[ $abort == yes ]]; then
  git merge --abort
  echo "Kirkshell's changes up to ${new:0:7} ($date) clash with kirkus's in:"
  sed 's/^/  /' <<<"$clashes"
  exit 3
fi
note
echo "Kirkshell's changes up to ${new:0:7} ($date) clash with kirkus's in:"
sed 's/^/  /' <<<"$clashes"
echo "Keep both changes in each file, then: git add FILE..., git commit, and kirkshell/update.sh"
echo "(or give up: git merge --abort)"
exit 1
