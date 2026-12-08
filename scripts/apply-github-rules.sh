#!/bin/sh
# Applies the server-side rules to a GitHub repository. Run once by a repo admin
# (and again whenever you change .github/rulesets/*.json). Safe to re-run.
#
#   gh auth login                       # needs admin rights on the repo
#   sh scripts/apply-github-rules.sh owner/repo
#
# Requires: gh (GitHub CLI). Rulesets on private repos need GitHub Pro, Team or
# Enterprise; they are free on public repos.
set -e

repo=${1:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
echo "Configuring $repo"

# 1. Repository merge settings: only squash/rebase, tidy branches, PR-title commits
gh api --method PATCH "repos/$repo" --silent \
  -F allow_merge_commit=false \
  -F allow_squash_merge=true \
  -F allow_rebase_merge=true \
  -F allow_auto_merge=true \
  -F allow_update_branch=true \
  -F delete_branch_on_merge=true \
  -f squash_merge_commit_title=PR_TITLE \
  -f squash_merge_commit_message=PR_BODY
echo "  ✔ merge settings: squash + rebase only, auto-delete merged branches"

# 2. Rulesets (create or update by name)
for file in "$root"/.github/rulesets/*.json; do
  name=$(sed -n 's/^ *"name": *"\(.*\)",*$/\1/p' "$file" | head -n 1)
  id=$(gh api "repos/$repo/rulesets?per_page=100" --jq ".[] | select(.name == \"$name\") | .id")
  if [ -n "$id" ]; then
    gh api --method PUT "repos/$repo/rulesets/$id" --input "$file" --silent
    echo "  ✔ updated ruleset: $name"
  else
    gh api --method POST "repos/$repo/rulesets" --input "$file" --silent
    echo "  ✔ created ruleset: $name"
  fi
done

echo "Done. Review them at https://github.com/$repo/settings/rules"
