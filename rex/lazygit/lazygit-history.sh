#!/bin/sh
# For ctrl+tab (lazygit_toggle with log=true in rex/lazygit/lazygit.lua): the
# file an nvim is editing, if git has history for it, to show that file's
# commits (lazygit --filter, with --line-range for a visual selection).
#
#   sh lazygit-history.sh <nvim pid> <nvim block>
#
# Prints two lines: the absolute path, and "<start>,<end>" of the visual
# selection (empty outside visual mode). Otherwise exits 1, and
# if that nvim answered, says so inside it instead of opening a lazygit with
# nothing to show.

PID=$1 NVIM_BLOCK=$2
[ -n "$PID" ] || exit 1
# Run by the Rex server, whose PATH has no Homebrew.
PATH="/opt/homebrew/bin:$PATH"
HERE=$(dirname "$0")

# The nvim's socket, also after a :restart (nvim-sockets.sh).
SOCK=
OUT=
for sock in $(sh "$HERE/nvim-sockets.sh" "$PID" "$NVIM_BLOCK"); do
	SOCK=$sock
	OUT=$(nvim -u NONE -l "$HERE/lazygit-current-file.lua" "$sock" --range 2>/dev/null) && break
done
[ -n "$SOCK" ] || exit 1
FILE=$(printf "%s\n" "$OUT" | sed -n 1p)

# Untracked or outside any repo: no commits to list.
if [ -n "$FILE" ] &&
	[ -n "$(git -C "$(dirname "$FILE")" log -1 --format=%H -- "$FILE" 2>/dev/null)" ]; then
	printf "%s\n" "$OUT"
	exit 0
fi

# vim.notify, so it goes through whatever notifier that nvim has set up.
nvim --server "$SOCK" --remote-expr \
	'luaeval("vim.notify(_A, vim.log.levels.WARN, { title = \"lazygit\" })", "No git history for this buffer")' \
	</dev/null >/dev/null 2>&1
exit 1
