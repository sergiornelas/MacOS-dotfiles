#!/bin/sh
# Sockets of the nvim running in a Rex pane, best match first, one per line.
# Shared by lazygit-edit.fish, lazygit-select.sh and lazygit-history.sh:
#
#   sh nvim-sockets.sh <nvim pid> [<block>]
#
# <nvim pid> is the pane's foreground nvim (the TUI) and <block> the pane.
# Sockets live at $TMPDIR/nvim.$USER/<random>/nvim.<pid>.0, held by nvim's
# server: normally the TUI's `nvim --embed` child. After :restart (ZR) the new
# server is no longer the TUI's child (it hangs from launchd), so it's
# recognized by the REX_BLOCK it inherited from the pane's shell. An nvim
# nested in an nvim :terminal also has that REX_BLOCK, but $NVIM set: skipped.
# Nothing here talks to an nvim, so a hung one can't block the caller.

PID=$1 BLOCK=$2
[ -n "$PID" ] || exit 0
TMP=${TMPDIR:-$(getconf DARWIN_USER_TEMP_DIR)}
RUNDIR="${TMP%/}/nvim.$USER"

FOUND=
for pid in "$PID" $(pgrep -P "$PID"); do
	for sock in "$RUNDIR"/*/nvim."$pid".0; do
		[ -S "$sock" ] || continue
		echo "$sock"
		FOUND=1
	done
done
[ -z "$FOUND" ] && [ -n "$BLOCK" ] || exit 0

for sock in "$RUNDIR"/*/nvim.*.0; do
	[ -S "$sock" ] || continue
	pid=${sock##*/nvim.}
	pid=${pid%.0}
	# ps eww: the command line followed by the environment.
	env=$(ps eww -o command= -p "$pid" 2>/dev/null) || continue
	printf "%s\n" "$env" | grep -qE " REX_BLOCK=$BLOCK( |\$)" || continue
	printf "%s\n" "$env" | grep -qE " NVIM=" && continue
	echo "$sock"
done
