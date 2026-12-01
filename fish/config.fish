# Default editor
set -gx EDITOR nvim

# Map ctrl-o for up search
bind ctrl-o up-or-search

# Node default version (you have to open terminal twice to apply)
set --universal nvm_default_version lts

# Fish_prompt:
set -g fish_greeting

# Tide: Do not truncate the git branch name
set -g tide_git_truncation_length 0

# pipx, Claude Code
fish_add_path ~/.local/bin
