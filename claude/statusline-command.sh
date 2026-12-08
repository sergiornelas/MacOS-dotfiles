#!/bin/sh
input=$(cat)

used=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
ctx=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
model=$(echo "$input" | jq -r '.model.display_name // empty')
effort=$(echo "$input" | jq -r '.effort.level // empty')
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
cost=$(echo "$input" | jq -r '.cost.total_cost_usd // empty')


filled_color='\033[38;2;255;127;0m'
cost_color='\033[38;2;255;127;0m'
model_color='\033[38;2;104;157;106m'
branch_color='\033[38;2;215;153;33m'
ctx_color='\033[38;2;91;122;194m'
effort_color='\033[38;2;175;135;255m'
effort_max_color='\033[38;2;255;110;0m'
added_color='\033[38;2;104;157;106m'
modified_color='\033[38;2;251;73;52m'
untracked_color='\033[38;2;173;158;130m'
sep_color='\033[38;2;146;131;116m'
reset='\033[0m'

sep=" ${sep_color}|${reset} "
git_icon='\xee\x82\xa0'
model_icon='\xef\x8b\x9b'
ctx_icon='\xf3\xb0\x86\xbc'
effort_icon='\xf3\xb1\x90\x8b'

# Barra de uso de 5h (solo si Claude Code envía rate_limits)
usage_out=""
if [ -n "$used" ]; then
  used_int=$(printf '%.0f' "$used")
  filled=$(( (used_int + 5) / 10 ))
  empty=$(( 10 - filled ))
  bar=""
  i=0
  while [ $i -lt $filled ]; do
    bar="${bar}${filled_color}█${reset}"
    i=$(( i + 1 ))
  done
  i=0
  while [ $i -lt $empty ]; do
    bar="${bar}░"
    i=$(( i + 1 ))
  done
  usage_out="${used_int}% [${bar}]"
elif [ -n "$cost" ]; then
  # Cuentas por API: costo acumulado de la sesión en lugar de la barra de uso
  usage_out="${cost_color}\$$(printf '%.2f' "$cost")${reset}"
fi

# Git branch + detailed status (if inside a repo)
branch=""
dirty=""
if [ -n "$cwd" ]; then
  branch=$(git -C "$cwd" rev-parse --abbrev-ref HEAD 2>/dev/null)
  if [ -n "$branch" ]; then
    porcelain=$(git -C "$cwd" status --porcelain 2>/dev/null)
    added=$(printf '%s\n' "$porcelain" | grep -c '^[MADRC]')
    modified=$(printf '%s\n' "$porcelain" | grep -c '^.[MD]')
    untracked=$(printf '%s\n' "$porcelain" | grep -c '^??')
    [ -z "$porcelain" ] && added=0 && modified=0 && untracked=0
    [ "$added" -gt 0 ] && dirty="${dirty} ${added_color}+${added}${reset}"
    [ "$modified" -gt 0 ] && dirty="${dirty} ${modified_color}!${modified}${reset}"
    [ "$untracked" -gt 0 ] && dirty="${dirty} ${untracked_color}?${untracked}${reset}"
  fi
fi

effort_out=""
if [ -n "$effort" ]; then
  if [ "$effort" = "max" ]; then
    effort_out=" ${effort_max_color}${effort_icon} ${effort}${reset}"
  else
    effort_out=" ${effort_color}${effort_icon} ${effort}${reset}"
  fi
fi

# Une los segmentos no vacíos con el separador
out=""
add() {
  [ -z "$1" ] && return
  if [ -z "$out" ]; then out="$1"; else out="${out}${sep}$1"; fi
}

[ -n "$model" ] && add "${model_color}${model_icon}  ${model}${reset}${effort_out}"
add "$usage_out"
if [ -n "$ctx" ]; then
  ctx_int=$(printf '%.0f' "$ctx")
  add "${ctx_color}${ctx_icon} ctx ${ctx_int}%${reset}"
fi
[ -n "$branch" ] && add "${branch_color}${git_icon} ${branch}${reset}${dirty}"

printf "%b\n" "$out"
