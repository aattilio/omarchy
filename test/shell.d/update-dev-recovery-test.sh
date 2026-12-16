#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

# A checkout that is really a git repo, with an upstream remote a commit or
# two ahead — the shape omarchy-update-dev meets on a machine that only ever
# updates. Every case here is a state a killed update leaves behind.
upstream="$test_tmp/upstream.git"
checkout="$test_tmp/checkout"
git init -q --bare -b main "$upstream"
git init -q -b main "$checkout"
git -C "$checkout" config user.email "user@example.com"
git -C "$checkout" config user.name "User"
git -C "$checkout" remote add upstream "$upstream"

commit_file() {
  local repo=$1 file=$2 content=$3 message=$4
  mkdir -p "$(dirname "$repo/$file")"
  printf '%s\n' "$content" >"$repo/$file"
  git -C "$repo" add -A
  git -C "$repo" commit -qm "$message"
}

commit_file "$checkout" keep.txt "local" "local base"
commit_file "$checkout" widget.qml "local widget" "local widget"
git -C "$checkout" push -q "$upstream" main

commit_file "$upstream" "$test_tmp/upstream-work" "" "" 2>/dev/null || true
upstream_work="$test_tmp/upstream-work"
git clone -q "$upstream" "$upstream_work"
git -C "$upstream_work" config user.email "dev@example.com"
git -C "$upstream_work" config user.name "Dev"

# A one-file upstream change the checkout can merge cleanly.
printf 'upstream edit\n' >"$upstream_work/keep.txt"
git -C "$upstream_work" commit -qam "upstream edit"
git -C "$upstream_work" push -q origin main

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"
printf '#!/bin/bash\necho "Update Omarchy dev checkout"\n' >"$stub_bin/omarchy-i18n"
# A quiet pgrep by default; the held-lock case swaps in one that reports a git
# process, without depending on what this test machine happens to run.
printf '#!/bin/bash\nexit 1\n' >"$stub_bin/pgrep"
chmod +x "$stub_bin/"*

run_update_dev() {
  OMARCHY_SOURCE_PATH="$checkout" PATH="$stub_bin:$ROOT/bin:$PATH" \
    GIT_CONFIG_GLOBAL="${GIT_CONFIG_GLOBAL_OVERRIDE:-$test_tmp/gitconfig}" \
    GIT_CONFIG_SYSTEM=/dev/null \
    bash "$ROOT/bin/omarchy-update-dev" >"$test_tmp/out" 2>"$test_tmp/err"
}

# A file remote with no promisor config takes the --filter fetch; both remotes
# resolve from the checkout.
git -C "$checkout" fetch -q upstream
git -C "$checkout" symbolic-ref -q refs/remotes/upstream/HEAD refs/remotes/upstream/main ||
  git -C "$checkout" symbolic-ref refs/remotes/upstream/HEAD refs/remotes/upstream/main

# A stale lock from a killed update, with no git process behind it, is removed
# and the update proceeds.
printf 'stale' >"$checkout/.git/index.lock"
run_update_dev || fail "a stale git lock defers the update" "$(cat "$test_tmp/err")"
grep -q "stale git lock" "$test_tmp/out" || fail "a stale git lock is reported when it is removed" "$(cat "$test_tmp/out")"
[[ ! -e $checkout/.git/index.lock ]] || fail "a stale git lock is not left behind"
git -C "$checkout" merge-base --is-ancestor upstream/main HEAD ||
  fail "an update past a stale lock does not merge upstream"
pass "a stale git lock left by a killed update is removed and the update proceeds"

# Diverge: a local-only edit of widget.qml that upstream never sees, so later
# upstream merges cannot fast-forward and can truly conflict.
printf 'locally edited widget\n' >"$checkout/widget.qml"
git -C "$checkout" commit -qam "local widget edit"

# A lock held by a live git process defers the update before any fetch or
# merge, and leaves the checkout alone.
printf 'stale' >"$checkout/.git/index.lock"
printf '#!/bin/bash\nprintf "12345 git merge\\n"\n' >"$stub_bin/pgrep"
head_before=$(git -C "$checkout" rev-parse HEAD)
if run_update_dev; then
  fail "a held git lock does not pass for a finished checkout update"
fi
grep -q "deferred" "$test_tmp/err" || fail "a held git lock says the update is deferred" "$(cat "$test_tmp/err")"
[[ -e $checkout/.git/index.lock ]] || fail "a held git lock is removed anyway"
[[ $(git -C "$checkout" rev-parse HEAD) == "$head_before" ]] ||
  fail "a deferred update still merges upstream"
printf '#!/bin/bash\nexit 1\n' >"$stub_bin/pgrep"
# The other process finished without cleaning up; the next update's recovery
# gets to remove the lock.
rm "$checkout/.git/index.lock"
pass "a lock held by a live git process defers the update untouched"

# An update killed mid-merge with a delete/modify conflict concludes on its
# own, keeping the local side, and then merges the rest.
git -C "$upstream_work" rm -q widget.qml
git -C "$upstream_work" commit -qm "upstream removes the widget"
git -C "$upstream_work" push -q origin main
git -C "$checkout" fetch -q upstream
if git -C "$checkout" merge --no-edit -X ours upstream/main; then
  fail "the fabricated delete/modify conflict did not conflict"
fi
printf '%s\n%s\n' "$(git -C "$checkout" rev-parse HEAD)" "$(git -C "$checkout" rev-parse MERGE_HEAD)" >"$(git -C "$checkout" rev-parse --path-format=absolute --git-path omarchy-update-merge)"
[[ -e $checkout/.git/MERGE_HEAD && -n $(git -C "$checkout" ls-files -u) ]] ||
  fail "the fabricated merge state is not an unconcluded merge with conflicts"
run_update_dev || fail "an interrupted merge defers the update" "$(cat "$test_tmp/err")"
[[ ! -e $checkout/.git/MERGE_HEAD ]] || fail "an interrupted merge is not concluded"
[[ -f $checkout/widget.qml ]] || fail "concluding an interrupted merge keeps the local side of delete/modify"
git -C "$checkout" merge-base --is-ancestor upstream/main HEAD ||
  fail "concluding an interrupted merge misses the upstream tip"
pass "an interrupted merge with conflicts concludes itself, local side winning"

# An update killed after git staged an auto-mergeable merge but before the
# commit concludes without touching anything else.
commit_file "$upstream_work" another.txt "upstream" "upstream adds a file"
git -C "$upstream_work" push -q origin main
git -C "$checkout" fetch -q upstream
git -C "$checkout" merge --no-commit --no-ff upstream/main
printf '%s\n%s\n' "$(git -C "$checkout" rev-parse HEAD)" "$(git -C "$checkout" rev-parse MERGE_HEAD)" >"$(git -C "$checkout" rev-parse --path-format=absolute --git-path omarchy-update-merge)"
[[ -e $checkout/.git/MERGE_HEAD && -z $(git -C "$checkout" ls-files -u) ]] ||
  fail "the fabricated state is not an uncommitted clean merge"
run_update_dev || fail "an uncommitted clean merge defers the update" "$(cat "$test_tmp/err")"
[[ ! -e $checkout/.git/MERGE_HEAD ]] || fail "an uncommitted clean merge is not concluded"
pass "an interrupted clean merge concludes itself"

# The published downstream branch is the new shoe: a conflicting hunk in it
# kicks out what the checkout held, and what it deleted stays deleted.
downstream="$test_tmp/downstream.git"
git init -q --bare -b local "$downstream"
git -C "$checkout" remote add aattilio "$downstream"
downstream_work="$test_tmp/downstream-work"
git init -q -b local "$downstream_work"
git -C "$downstream_work" config user.email "dev@example.com"
git -C "$downstream_work" config user.name "Dev"
git -C "$downstream_work" remote add origin "$downstream"
commit_file "$downstream_work" widget.qml "published widget" "the published version"
git -C "$downstream_work" push -q origin local
git -C "$checkout" fetch -q aattilio '+refs/heads/local:refs/remotes/aattilio/local'
if git -C "$checkout" merge --no-edit --allow-unrelated-histories refs/remotes/aattilio/local; then
  fail "the fabricated downstream conflict did not conflict"
fi
[[ -e $checkout/.git/MERGE_HEAD ]] || fail "the fabricated downstream merge did not leave conflicts"
# Concluding it by hand stands in for the interrupted-update case: MERGE_HEAD
# is the published ref, so the recovery resolves to the published side.
[[ $(git -C "$checkout" rev-parse MERGE_HEAD) == $(git -C "$checkout" rev-parse refs/remotes/aattilio/local) ]] ||
  fail "MERGE_HEAD is not the published downstream tip"
git -C "$checkout" checkout --theirs -- widget.qml 2>/dev/null || true
git -C "$checkout" add widget.qml
git -C "$checkout" commit -q --no-edit
run_update_dev || fail "the downstream update defers the update" "$(cat "$test_tmp/err")"
grep -q "published downstream branch" "$test_tmp/out" ||
  fail "the downstream merge is not announced" "$(cat "$test_tmp/out")"
[[ $(git -C "$checkout" show HEAD:widget.qml) == "published widget" ]] ||
  fail "the published version does not win the conflict" "$(git -C "$checkout" show HEAD:widget.qml)"
git -C "$checkout" merge-base --is-ancestor refs/remotes/aattilio/local HEAD ||
  fail "the update does not land on the published downstream tip"
pass "the published downstream version wins conflicts"

# A fresh install has no git identity; the update's own commits still land.
rm -rf "$test_tmp/gitconfig"
git -C "$checkout" config --unset user.email
git -C "$checkout" config --unset user.name
commit_file "$upstream_work" third.txt "upstream" "upstream adds another file"
git -C "$upstream_work" push -q origin main
run_update_dev || fail "an update without a git identity fails" "$(cat "$test_tmp/err")"
git -C "$checkout" merge-base --is-ancestor upstream/main HEAD ||
  fail "an update without a git identity does not merge upstream"
pass "an update commits its conflict resolutions without a git identity"
