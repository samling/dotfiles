#!/usr/bin/env bash
# Cycle a window through the preset layouts plus the 4-per-row grid. Usage: layout_cycle.sh [next|prev] [window]
dir="${1:-next}"
t=(${2:+-t "$2"})
layouts=(even-horizontal even-vertical main-horizontal main-horizontal-mirrored main-vertical main-vertical-mirrored tiled grid)

idx=$(tmux show-options -wqv "${t[@]}" @layout_idx)
idx=${idx:--1}
if [[ $dir == prev ]]; then idx=$(( (idx - 1 + ${#layouts[@]}) % ${#layouts[@]} ))
else idx=$(( (idx + 1) % ${#layouts[@]} )); fi
tmux set-option -w "${t[@]}" @layout_idx "$idx"

name=${layouts[$idx]}
if [[ $name == grid ]]; then "$(dirname "$0")/grid_layout.sh" 4 "${2:-}"
else tmux select-layout "${t[@]}" "$name"; fi
tmux display-message "${t[@]}" "Layout: $name"
