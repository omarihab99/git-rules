#!/bin/sh
# Attacks the GitHub repository with every move the workflow forbids, with all
# local hooks SKIPPED (--no-verify), so only GitHub's rulesets can stop them.
# Each forbidden move must be REJECTED; the allowed moves must SUCCEED.
#
#   sh scripts/test-server-rules.sh            # from a clone of the sandbox repo
#
# Requires: git, gh (for the pull-request scenarios). Leaves only test branches
# and PRs named test/… or feature/test-… behind; cleans most of them up.
set -u
remote=origin
repo=$(git remote get-url "$remote" | sed -E 's#(git@github.com:|https://github.com/)##; s#\.git$##; s#.*/github.com/##')
stamp=$(date +%s)
pass=0; fail=0

expect() {  # expect <reject|accept> <description> <command...>
  want=$1; desc=$2; shift 2
  if "$@" >/tmp/scenario.log 2>&1; then got=accept; else got=reject; fi
  if [ "$got" = "$want" ]; then
    pass=$((pass+1)); printf '  ✔ %-62s %s\n' "$desc" "($got)"
  else
    fail=$((fail+1)); printf '  ✖ %-62s expected %s, got %s\n' "$desc" "$want" "$got"
    sed 's/^/      /' /tmp/scenario.log | tail -n 6
  fi
}

git fetch -q "$remote"
git switch -q --detach "$remote/main"
echo "Testing $repo"
echo "Direct changes to protected branches"

git commit -q --allow-empty --no-verify -m "fix: direct commit $stamp"
expect reject "push a new commit straight to main" \
  git push --no-verify "$remote" HEAD:refs/heads/main

git reset -q --hard "$remote/main"
orphan=$(git commit-tree "$remote/main^{tree}" -m "fix: rewritten history $stamp")
expect reject "force-push rewritten history to main" \
  git push --no-verify --force "$remote" "$orphan:refs/heads/main"

expect reject "delete main" \
  git push --no-verify "$remote" :refs/heads/main

echo "Local merges"
base=$(git rev-parse "$remote/main")
git switch -q -c "feature/test-a-$stamp" "$base"
git commit -q --allow-empty --no-verify -m "feat: side a"
git switch -q -c "feature/test-b-$stamp" "$base"
git commit -q --allow-empty --no-verify -m "feat: side b"
git -c merge.ff=true merge --no-verify --no-ff -q -m "Merge side a" "feature/test-a-$stamp"
expect reject "push a branch containing a local merge commit" \
  git push --no-verify "$remote" "HEAD:refs/heads/feature/test-merge-$stamp"

git switch -q --detach "$base"
git -c merge.ff=true merge --no-verify --no-ff -q -m "Local merge into main" "feature/test-a-$stamp"
expect reject "push a local merge of a branch into main" \
  git push --no-verify "$remote" HEAD:refs/heads/main

echo "Branch naming and tags"
git switch -q --detach "$base"
git commit -q --allow-empty --no-verify -m "feat: badly named"
expect reject "create branch 'Random_Name' (admins bypass this rule)" \
  git push --no-verify "$remote" "HEAD:refs/heads/Random_Name_$stamp"
git push -q --no-verify "$remote" ":refs/heads/Random_Name_$stamp" 2>/dev/null

expect accept "create branch 'feature/test-ok-$stamp'" \
  git push --no-verify "$remote" "HEAD:refs/heads/feature/test-ok-$stamp"
git push -q --no-verify "$remote" ":refs/heads/feature/test-ok-$stamp" 2>/dev/null

git tag "v0.0.$stamp" "$base"
expect reject "push release tag v0.0.$stamp (admins bypass this rule)" \
  git push --no-verify "$remote" "refs/tags/v0.0.$stamp"
git push -q --no-verify "$remote" ":refs/tags/v0.0.$stamp" 2>/dev/null
git tag -d "v0.0.$stamp" >/dev/null

echo "Pull requests"
if ! gh api "repos/$repo" --silent >/dev/null 2>&1; then
  echo "  (skipped: gh cannot reach repos/$repo — run 'gh auth login' and re-run)"
  echo; echo "Result: $pass passed, $fail failed"; [ "$fail" -eq 0 ]; exit
fi
git switch -q --detach "$base"
git commit -q --allow-empty --no-verify -m "added some stuff"
git push -q --no-verify "$remote" "HEAD:refs/heads/feature/test-bad-pr-$stamp"
bad_pr=$(gh api --method POST "repos/$repo/pulls" -f title="added some stuff" \
  -f head="feature/test-bad-pr-$stamp" -f base=main -f body="Should FAIL workflow-guard (bad title and commit message)." --jq .number)
echo "  → opened PR #$bad_pr (bad title/commit): workflow-guard should fail"

git switch -q --detach "$base"
echo "// touched $stamp" >> src/greet.js
git commit -q --no-verify -am "feat(greet): good change $stamp"
git push -q --no-verify "$remote" "HEAD:refs/heads/feature/test-good-pr-$stamp"
good_pr=$(gh api --method POST "repos/$repo/pulls" -f title="feat(greet): good change" \
  -f head="feature/test-good-pr-$stamp" -f base=main -f body="Should PASS all checks and merge by squash." --jq .number)
echo "  → opened PR #$good_pr (good): checks should pass"

echo "  waiting for checks…"
for pr in "$bad_pr" "$good_pr"; do
  sha=$(gh api "repos/$repo/pulls/$pr" --jq .head.sha)
  for _ in $(seq 1 40); do
    states=$(gh api "repos/$repo/commits/$sha/check-runs" --jq '[.check_runs[] | .name + "=" + (.conclusion // "pending")] | join(" ")')
    case "$states" in *pending*|"") sleep 10 ;; *) break ;; esac
  done
  echo "    PR #$pr: $states"
done

expect reject "merge the bad PR #$bad_pr" \
  gh api --method PUT "repos/$repo/pulls/$bad_pr/merge" -f merge_method=squash
expect reject "merge the good PR #$good_pr with a merge commit" \
  gh api --method PUT "repos/$repo/pulls/$good_pr/merge" -f merge_method=merge
expect accept "squash-merge the good PR #$good_pr" \
  gh api --method PUT "repos/$repo/pulls/$good_pr/merge" -f merge_method=squash

gh api --method PATCH "repos/$repo/pulls/$bad_pr" -f state=closed --silent 2>/dev/null
git push -q --no-verify "$remote" ":refs/heads/feature/test-bad-pr-$stamp" 2>/dev/null
git switch -q main 2>/dev/null || git switch -q -c main --track "$remote/main"
git reset -q --hard "$remote/main"
git branch -q -D "feature/test-a-$stamp" "feature/test-b-$stamp" 2>/dev/null

echo
echo "Result: $pass passed, $fail failed"
[ "$fail" -eq 0 ]
