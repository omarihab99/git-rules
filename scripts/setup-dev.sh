#!/bin/sh
# One-time setup for every developer, run from the repository root after cloning:
#     sh scripts/setup-dev.sh
# Works on Linux, macOS and Git Bash on Windows.
set -e

root=$(git rev-parse --show-toplevel)
cd "$root"

# 1. Use the repository's shared hooks
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit .githooks/pre-merge-commit .githooks/commit-msg .githooks/pre-push 2>/dev/null || true

# 2. Never create merge commits by accident
git config pull.rebase true            # `git pull` rebases instead of merging
git config merge.ff only               # `git merge` refuses anything but fast-forward
git config branch.autoSetupRebase always
git config rebase.autoStash true       # stash/unstash local changes around a rebase
git config rebase.updateRefs true      # keep stacked branches in sync during rebase
git config rerere.enabled true         # remember conflict resolutions across rebases

# 3. Safer, tidier pushing and fetching
git config push.default simple
git config push.autoSetupRemote true
git config push.useForceIfIncludes true
git config fetch.prune true
git config fetch.pruneTags true

# 4. Workflow aliases
git config alias.start '!f() { [ -z "$1" ] && echo "usage: git start <type>/<name>" && exit 1; git fetch origin --prune && git switch -c "$1" origin/main --no-track; }; f'
git config alias.sync  '!git fetch origin --prune && git rebase origin/main'
git config alias.pushf 'push --force-with-lease --force-if-includes'
git config alias.tidy  '!git fetch origin --prune && git branch -vv | awk "/: gone]/{print \$1}" | xargs -r git branch -D'
git config alias.lg    'log --graph --oneline --decorate'

echo "✔ Git workflow configured for $(basename "$root")"
echo "  Hooks: .githooks   Aliases: git start | git sync | git pushf | git tidy | git lg"
