# Git Workflow Sandbox — PR-only merges, protected branches, linear history

> Throwaway repo for testing the workflow. See **TESTING.md** to try every rule.


A drop-in kit that makes one rule impossible to break: **code reaches `main`
only through a reviewed Pull Request on GitHub.** No local merges, no direct
pushes, no merge commits, no force-pushes or deletions of shared branches.

---

## 1. The rules

| # | Rule | Why |
|---|------|-----|
| 1 | Nobody commits or pushes directly to `main`, `develop`, `release/*` — not even admins | Every change is reviewed and tested |
| 2 | No local merges. Branches are combined only by the PR merge button | One audited place where integration happens |
| 3 | History is linear: update your branch with **rebase**, never merge | Clean `git log`, easy `git bisect` and revert |
| 4 | PRs merge with **squash** (default) or **rebase** — merge commits are disabled | One PR = one commit on `main` |
| 5 | ≥1 approval, from a CODEOWNER, after the last push; all threads resolved | Real review, no "approve then sneak a commit in" |
| 6 | CI (`workflow-guard` + your build/tests) must pass on an up-to-date branch | `main` is always green |
| 7 | Branch names: `feature/…` `bugfix/…` `hotfix/…` `chore/…` `docs/…` `refactor/…` `test/…` `perf/…` `ci/…` `release/…` | Readable, filterable, automatable |
| 8 | Commit messages and PR titles follow Conventional Commits: `feat(scope): …` | Changelogs and versioning can be automated |
| 9 | Protected branches and `v*` release tags cannot be deleted or rewritten | Releases are immutable |
| 10 | Merged branches are auto-deleted on GitHub; `git tidy` cleans them locally | No branch graveyard |

## 2. How it is enforced — three layers

Local hooks give fast, friendly feedback, but **anyone can skip them** with
`--no-verify` or by never running the setup script. The real lock is on
GitHub, which nobody can bypass from their laptop.

| Rule | Layer 1: local Git config + hooks | Layer 2: CI (`workflow-guard`) | Layer 3: GitHub rulesets (the real lock) |
|---|---|---|---|
| No commits on protected branches | `pre-commit` | — | — (nothing can reach the server anyway) |
| No direct push / deletion of protected branches | `pre-push` | — | Ruleset 01: PR required, deletion + force-push blocked, **no bypass list** |
| No local merges | `merge.ff=only`, `pull.rebase=true`, `pre-merge-commit`, `pre-commit` (conflicted merges) | "No merge commits in the PR" | Ruleset 02: linear history on **all** branches — a local merge commit can't be pushed anywhere |
| Merge only via PR, squash/rebase | — | — | Ruleset 01 `allowed_merge_methods` + repo settings |
| Branch naming | `pre-push` | "Branch name" check | Ruleset 03: only admins may create branches outside the allowed prefixes |
| Conventional commits / PR title | `commit-msg` | Commit + PR title checks | Required status check `workflow-guard` |
| Release tags immutable | — | — | Ruleset 04 |
| Conflict markers | `pre-commit` | Diff check | Required status check |

> **Bottom line:** even if a developer disables every hook and creates a
> local merge, GitHub rejects the push. The only way to combine branches is
> the PR merge button.

## 3. What's in the kit

```
.githooks/
  workflow.conf        ← policy: protected branches, naming & commit regexes
  _lib.sh              ← shared helpers
  pre-commit           ← blocks commits on protected branches, conflicted merges, conflict markers
  pre-merge-commit     ← blocks `git merge` / `git pull` merge commits
  commit-msg           ← Conventional Commits
  pre-push             ← blocks protected pushes/deletes, bad branch names, merge commits
scripts/
  setup-dev.sh         ← every developer, once (Linux / macOS / Git Bash)
  setup-dev.ps1        ← same, from PowerShell on Windows
  apply-github-rules.sh← repo admin, once: rulesets + merge settings via GitHub CLI
.github/
  rulesets/01…04.json  ← server-side rules (also importable in the GitHub UI)
  workflows/workflow-guard.yml ← required CI check
  CODEOWNERS           ← required reviewers (edit the placeholders)
  pull_request_template.md
```

## 4. Setup

### Repo admin (once per repository)

1. Copy the kit into the repo root and edit:
   - `.github/CODEOWNERS` → real users/teams (keep `/.githooks/` and `/.github/`
     owned by leads so nobody can quietly weaken the rules).
   - `.githooks/workflow.conf` → protected branches / prefixes if you differ.
2. Commit it to `main` (before the rules exist) — or through a PR afterwards.
3. Apply the server rules:
   ```sh
   gh auth login
   sh scripts/apply-github-rules.sh your-org/your-repo
   ```
   Alternatively, in GitHub: **Settings → Rules → Rulesets → New ruleset → Import a ruleset**
   and import each JSON file; then in **Settings → General → Pull Requests**
   untick *Allow merge commits* and tick *Automatically delete head branches*.
4. Add your real build/test job names to `required_status_checks` in ruleset 01
   (next to `workflow-guard`) and re-run the script.

**Notes**
- Rulesets on **private** repos need GitHub Pro, Team or Enterprise; on public repos they're free.
- **Solo repo?** Set `required_approving_review_count` to `0` and
  `require_code_owner_review` to `false` — you can't approve your own PR.
  The PR + CI + linear-history rules still apply.
- Ruleset 01 has an **empty bypass list**: admins are bound too. An admin can
  still edit the ruleset in an emergency, and that edit is logged.
- Ruleset 03 and 04 let repository **admins** bypass (actor id 5 = Admin role) so
  they can create `develop` and cut `v*` release tags.

### Every developer (once per clone)

```sh
sh scripts/setup-dev.sh                                         # Linux / macOS / Git Bash
powershell -ExecutionPolicy Bypass -File scripts\setup-dev.ps1  # Windows PowerShell
```

This sets `core.hooksPath=.githooks`, rebase-only pulls, `merge.ff=only`,
`rerere`, auto-prune, `push.autoSetupRemote`, and adds these aliases:

| Alias | Does |
|---|---|
| `git start feature/x` | fetch, then create `feature/x` from the latest `origin/main` |
| `git sync` | fetch and rebase your branch onto `origin/main` |
| `git pushf` | `push --force-with-lease --force-if-includes` (safe force push after a rebase) |
| `git tidy` | delete local branches whose remote branch was merged and deleted |
| `git lg` | compact graph log |

> Tip: make setup automatic. In a Node project add
> `"prepare": "git config core.hooksPath .githooks"` to `package.json`;
> in .NET, run it from a `Directory.Build.targets` task or use Husky.Net.

## 5. Daily workflow

```sh
git start feature/booking-form          # 1. branch from fresh main
# …work…
git add -A
git commit -m "feat(booking): add bilingual booking form"   # 2. small, conventional commits
git sync                                # 3. keep up to date by REBASING (resolve conflicts, `git rebase --continue`)
git push                                # 4. first push (upstream set automatically)
gh pr create --fill                     # 5. open the PR (or use the GitHub UI)
# review feedback → more commits → git sync → git pushf
# 6. approved + green → "Squash and merge" (or enable auto-merge)
git switch main && git pull && git tidy # 7. clean up
```

**Updating a PR branch on GitHub:** use *Update branch → Update with rebase*.
The plain "Update branch" button creates a merge commit, which ruleset 02 rejects.

### Hotfix

```sh
git start hotfix/fix-login-redirect
git commit -m "fix(auth): correct redirect after sign-in"
git push && gh pr create --fill --label hotfix   # same PR rules, prioritised review
```
If you maintain release branches, open a second PR (or `git cherry-pick`)
targeting `release/x.y` — never merge locally.

### Release

1. Admin creates `release/1.4` from `main` (optionally; trunk-only is fine).
2. Fixes go into `main` by PR, then are cherry-picked into the release branch by PR.
3. Admin tags: `git tag -s v1.4.0 && git push origin v1.4.0` — tags are then locked.

## 6. When a hook blocks you

| Message | Fix |
|---|---|
| *Direct commits to 'main' are not allowed* | `git switch -c feature/<name>` — staged changes move with you |
| *Local merges are not allowed* | `git merge --abort`, then `git sync` (rebase) |
| *Merge commits cannot be pushed* | `git sync` (rebasing drops merge commits), then `git pushf` |
| *Direct pushes to 'main' are not allowed* (you committed on main by mistake) | `git branch feature/<name>` → `git reset --hard origin/main` → `git switch feature/<name>` → push and open a PR |
| *Branch name … does not follow the convention* | `git branch -m feature/<name>` |
| *Commit message does not follow Conventional Commits* | `git commit --amend -m "fix: …"` (or `git rebase -i` for older commits) |
| GitHub rejects your push with *"must not contain merge commits"* | same as the merge-commit row above |

## 7. Optional hardening

- **Signed commits:** add `{ "type": "required_signatures" }` to ruleset 01 and have devs set up SSH/GPG signing.
- **Merge queue:** add a `merge_queue` rule to ruleset 01 for busy repos, and add `merge_group:` to the CI triggers.
- **Secret scanning & push protection:** enable in *Settings → Code security*.
- **Org-wide:** create the same rulesets at the organisation level to cover every repo at once.
- **Pin the status check** to GitHub Actions by adding its `integration_id` to the check, so no other app can report `workflow-guard`.
