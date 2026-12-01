#!/usr/bin/env bash
#
# Tests for skills/gene/scripts/sync-push — rebase onto origin/main, then push.
# Run: hooks/test/sync_push_test.sh
#
# The tree is shared: another session's uncommitted edits must survive the rebase,
# a conflicting rebase must leave main and those edits exactly as they were, and
# nothing may be pushed unless the rebase landed. Commits are made unsigned so the
# suite does not depend on the user's signing setup.
set -u
DIR="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$DIR/../../skills/gene/scripts/sync-push"
ROOT="$(mktemp -d)"; trap 'rm -rf "$ROOT"' EXIT
pass=0; fail=0

ok()  { pass=$((pass + 1)); printf '  ok    %s\n' "$1"; }
bad() { fail=$((fail + 1)); printf '  FAIL  %s\n' "$1"; }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

g() { git -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@"; }

# A bare remote, the shared checkout, and a second clone standing in for the
# other machine that pushes to main meanwhile.
setup() {
  rm -rf "$ROOT"/*
  git init -q --bare -b main "$ROOT/remote.git"
  g clone -q "$ROOT/remote.git" "$ROOT/here" 2>/dev/null
  (cd "$ROOT/here" && git checkout -q -b main 2>/dev/null
   printf 'a\n' > shared.txt; printf 'x\n' > other.txt
   g add . && g commit -qm base && git push -q origin main)
  g clone -q "$ROOT/remote.git" "$ROOT/there"
}
there_commit() { (cd "$ROOT/there" && printf '%s\n' "$2" > "$1" && g commit -qam "there: $1" && git push -q origin main); }
here_commit()  { (cd "$ROOT/here"  && printf '%s\n' "$2" > "$1" && g commit -qam "here: $1"); }
run() { (cd "$ROOT/here" && GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=commit.gpgsign GIT_CONFIG_VALUE_0=false "$SCRIPT" "$@") >"$ROOT/out" 2>&1; }
remote_head() { git --git-dir="$ROOT/remote.git" rev-parse main; }

echo "== behind and ahead: rebases, then pushes =="
setup
there_commit other.txt "from there"
here_commit shared.txt "from here"
run; check "exits 0" "[ \$? -eq 0 ]"
check "remote has both commits, linear" "[ \"\$(git --git-dir=$ROOT/remote.git log --oneline main | wc -l | tr -d ' ')\" = 3 ]"
check "remote main is local main" "[ \"\$(remote_head)\" = \"\$(git -C $ROOT/here rev-parse HEAD)\" ]"
check "no merge commit" "[ -z \"\$(git -C $ROOT/here rev-list --merges HEAD)\" ]"
check "no temp worktree left" "[ \"\$(git -C $ROOT/here worktree list | wc -l | tr -d ' ')\" = 1 ]"
check "working tree clean" "[ -z \"\$(git -C $ROOT/here status --porcelain)\" ]"

echo "== another session's uncommitted edit survives the rebase =="
setup
there_commit other.txt "from there"
here_commit shared.txt "from here"
printf 'in flight\n' > "$ROOT/here/wip.txt"
printf 'b\nin flight\n' > "$ROOT/here/shared.txt"
run; check "exits 0" "[ \$? -eq 0 ]"
check "untracked edit kept" "[ \"\$(cat $ROOT/here/wip.txt)\" = 'in flight' ]"
check "tracked edit kept" "[ \"\$(cat $ROOT/here/shared.txt)\" = \"\$(printf 'b\nin flight')\" ]"
check "upstream change applied" "[ \"\$(cat $ROOT/here/other.txt)\" = 'from there' ]"
check "no stash left behind" "[ -z \"\$(git -C $ROOT/here stash list)\" ]"

echo "== conflicting rebase: aborts, keeps main, pushes nothing =="
setup
there_commit shared.txt "there wins"
here_commit shared.txt "here wins"
before="$(git -C "$ROOT/here" rev-parse HEAD)"; remote_before="$(remote_head)"
printf 'in flight\n' > "$ROOT/here/other.txt"
run; check "exits non-zero" "[ \$? -ne 0 ]"
check "says it conflicted" "grep -q 'conflicted' $ROOT/out"
check "local main unchanged" "[ \"\$(git -C $ROOT/here rev-parse HEAD)\" = \"$before\" ]"
check "remote untouched" "[ \"\$(remote_head)\" = \"$remote_before\" ]"
check "no rebase in progress" "[ ! -d $ROOT/here/.git/rebase-merge ] && [ ! -d $ROOT/here/.git/rebase-apply ]"
check "other session's edit restored" "[ \"\$(cat $ROOT/here/other.txt)\" = 'in flight' ]"

echo "== uncommitted edit overlapping an upstream change: refuses, touches nothing =="
setup
there_commit shared.txt "upstream"
here_commit other.txt "mine"
before="$(git -C "$ROOT/here" rev-parse HEAD)"; remote_before="$(remote_head)"
printf 'in flight\n' > "$ROOT/here/shared.txt"
run; check "exits non-zero" "[ \$? -ne 0 ]"
check "edit untouched on disk" "[ \"\$(cat $ROOT/here/shared.txt)\" = 'in flight' ]"
check "no stash left behind" "[ -z \"\$(git -C $ROOT/here stash list)\" ]"
check "no unmerged paths" "[ -z \"\$(git -C $ROOT/here diff --name-only --diff-filter=U)\" ]"
check "local main unchanged" "[ \"\$(git -C $ROOT/here rev-parse HEAD)\" = \"$before\" ]"
check "remote untouched" "[ \"\$(remote_head)\" = \"$remote_before\" ]"
check "no temp worktree left" "[ \"\$(git -C $ROOT/here worktree list | wc -l | tr -d ' ')\" = 1 ]"

echo "== another session's staged edit stays staged =="
setup
there_commit other.txt "from there"
here_commit shared.txt "from here"
printf 'staged\n' > "$ROOT/here/new.txt"; git -C "$ROOT/here" add new.txt
run; check "exits 0" "[ \$? -eq 0 ]"
check "still staged" "git -C $ROOT/here diff --cached --name-only | grep -qx new.txt"
check "pushed" "[ \"\$(remote_head)\" = \"\$(git -C $ROOT/here rev-parse HEAD)\" ]"
check "index matches HEAD apart from the staged file" "[ \"\$(git -C $ROOT/here diff --cached --name-only)\" = new.txt ]"

echo "== up to date: pushes local commits without rebasing =="
setup
here_commit shared.txt "only here"
run; check "exits 0" "[ \$? -eq 0 ]"
check "remote advanced" "[ \"\$(remote_head)\" = \"\$(git -C $ROOT/here rev-parse HEAD)\" ]"

echo "== nothing to push =="
setup
run; check "exits 0" "[ \$? -eq 0 ]"
check "says nothing to push" "grep -q 'nothing to push' $ROOT/out"

echo "== dry run changes nothing =="
setup
there_commit other.txt "from there"
here_commit shared.txt "from here"
before="$(git -C "$ROOT/here" rev-parse HEAD)"; remote_before="$(remote_head)"
run --dry-run; check "exits 0" "[ \$? -eq 0 ]"
check "local untouched" "[ \"\$(git -C $ROOT/here rev-parse HEAD)\" = \"$before\" ]"
check "remote untouched" "[ \"\$(remote_head)\" = \"$remote_before\" ]"

echo "== off main: refuses =="
setup
(cd "$ROOT/here" && git checkout -q -b feature)
run; check "exits non-zero" "[ \$? -ne 0 ]"
check "names the branch" "grep -q \"on 'feature'\" $ROOT/out"

printf '\n%d passed, %d failed\n' "$pass" "$fail"
[ "$fail" -eq 0 ]
