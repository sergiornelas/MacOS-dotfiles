#!/bin/sh
# For ctrl+tab (lazygit_toggle with log=true in rex/lazygit/lazygit.lua): the
# file an nvim is editing, if git has history for it, to open lazygit filtered
# to that file's commits (lazygit -f). Same as kitty/open_lazygit.py `log`.
#
#   sh lazygit-history.sh <nvim pid>
#
# Prints the absolute path. Otherwise exits 1, and if that nvim answered, says
# so inside it instead of opening a lazygit with nothing to show.

PID=$1
[ -n "$PID" ] || exit 1
# Run by the Rex server, whose PATH has no Homebrew.
PATH="/opt/homebrew/bin:$PATH"
HERE=$(dirname "$0")

# Same socket lookup as lazygit-select.sh.
TMP=${TMPDIR:-$(getconf DARWIN_USER_TEMP_DIR)}
RUNDIR="${TMP%/}/nvim.$USER"
SOCK=
FILE=
for pid in "$PID" $(pgrep -P "$PID"); do
	for sock in "$RUNDIR"/*/nvim."$pid".0; do
		[ -S "$sock" ] || continue
		SOCK=$sock
		FILE=$(nvim -u NONE -l "$HERE/lazygit-current-file.lua" "$sock" 2>/dev/null) && break 2
	done
done
[ -n "$SOCK" ] || exit 1

# Untracked or outside any repo: no commits to list.
if [ -n "$FILE" ] &&
	[ -n "$(git -C "$(dirname "$FILE")" log -1 --format=%H -- "$FILE" 2>/dev/null)" ]; then
	printf "%s\n" "$FILE"
	exit 0
fi

# vim.notify, so it goes through whatever notifier that nvim has set up.
nvim --server "$SOCK" --remote-expr \
	'luaeval("vim.notify(_A, vim.log.levels.WARN, { title = \"lazygit\" })", "No git history for this buffer")' \
	</dev/null >/dev/null 2>&1
exit 1
