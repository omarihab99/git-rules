# Shared helpers for the hooks in this folder. Sourced, not executed.

HOOKS_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# shellcheck source=/dev/null
. "$HOOKS_DIR/workflow.conf"

if [ -t 2 ]; then
  RED=$(printf '\033[31m'); YEL=$(printf '\033[33m'); BOLD=$(printf '\033[1m'); RST=$(printf '\033[0m')
else
  RED=''; YEL=''; BOLD=''; RST=''
fi

# block "title" "line" "line" ...  -> prints a boxed error and exits 1
block() {
  title=$1; shift
  {
    printf '\n%s%s✖ BLOCKED: %s%s\n' "$RED" "$BOLD" "$title" "$RST"
    for line in "$@"; do printf '  %s\n' "$line"; done
    printf '\n'
  } >&2
  exit 1
}

warn() { printf '%s⚠ %s%s\n' "$YEL" "$*" "$RST" >&2; }

# is_protected <branch-name>  -> 0 if the branch matches PROTECTED_BRANCHES
is_protected() {
  for pattern in $PROTECTED_BRANCHES; do
    # shellcheck disable=SC2254
    case "$1" in $pattern) return 0 ;; esac
  done
  return 1
}

current_branch() { git symbolic-ref --short -q HEAD 2>/dev/null; }

ZERO_SHA=0000000000000000000000000000000000000000
