#!/bin/sh
# Adds thousands separators to the clipboard if it holds only a plain number.
sleep 0.2
result=$(pbpaste | perl -0777 -ne 'if (/\A-?\d+(\.\d+)?\z/) { 1 while s/^(-?\d+)(\d{3})/$1,$2/; print }')
[ -n "$result" ] && printf '%s' "$result" | pbcopy
