# Testing the workflow in this sandbox

This repository exists only to prove the Git workflow rules work. Break things freely.

Sandbox differences from the real kit:
- `src/` + `test/` hold a tiny bilingual module so CI has something real to run.
- `build-and-test` is a second required check, next to `workflow-guard`.
- Ruleset 01 requires **0 approvals** so one person can finish a PR alone.
  To test reviews, set `required_approving_review_count` to `1`, add a
  collaborator, and re-run `scripts/apply-github-rules.sh`.

## Automated: try every forbidden move against GitHub

```sh
git clone https://github.com/<you>/git-workflow-sandbox && cd git-workflow-sandbox
sh scripts/test-server-rules.sh
```

Every local hook is skipped (`--no-verify`), so only GitHub's rules are tested:

| Scenario | Expected |
|---|---|
| Push a commit straight to `main` | rejected |
| Force-push rewritten history to `main` | rejected |
| Delete `main` | rejected |
| Push a branch containing a local merge commit | rejected |
| Push a local merge into `main` | rejected |
| Create a branch named `Random_Name_…` | rejected (repo admins bypass this rule, so as owner it is accepted) |
| Create a branch named `feature/…` | accepted |
| Push a `v*` release tag | rejected (admins bypass, so as owner it is accepted) |
| PR with bad title + bad commit message | `workflow-guard` fails, merge blocked |
| Good PR merged with a merge commit | rejected |
| Good PR squash-merged | accepted |

> Because you own the repo, the two "admins bypass" rows show as accepted
> for you. To see them rejected, run the script as a collaborator with Write
> access, or temporarily remove the bypass actor from rulesets 03 and 04.

## Automated: local hooks

```sh
sh scripts/setup-dev.sh
git switch main && git commit --allow-empty -m "fix: x"     # blocked by pre-commit
git switch -c Bad_Name && git push                          # blocked by pre-push
git switch -c feature/demo && git commit --allow-empty -m "oops"    # blocked by commit-msg
git merge --no-ff origin/main                               # blocked (merge.ff=only / pre-merge-commit)
```

## Manual checks in the GitHub UI

1. Open any PR: the merge button offers **Squash and merge** and **Rebase and
   merge** only. No "Create a merge commit".
2. Make `main` move ahead of a PR branch: the PR shows "out-of-date" and can't
   merge until updated. **Update branch** (merge) is rejected;
   **Update with rebase** works.
3. Try editing a file on `main` in the web editor: GitHub forces you to create a
   branch and PR.
4. **Settings → Rules → Rulesets** shows the four rulesets; **Insights** on each
   shows every blocked attempt.
5. After a merge, the PR branch is deleted automatically.
