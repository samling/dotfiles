#!/usr/bin/env bash
# Arrange panes in a grid with at most MAX_COLS panes per row, rows filled as evenly as possible.
MAX_COLS="${1:-4}"
target="${2:-}"
t=(${target:+-t "$target"})

read -r W H < <(tmux display-message -p "${t[@]}" '#{window_width} #{window_height}')
panes=$(tmux list-panes "${t[@]}" -F '#{pane_id}' | tr -d '%' | tr '\n' ' ')

layout=$(awk -v W="$W" -v H="$H" -v maxc="$MAX_COLS" -v panes="$panes" '
function share(total, n, i,   avail) {
  avail = total - (n - 1)
  return int(avail / n) + (i < avail % n ? 1 : 0)
}
BEGIN {
  n = split(panes, ids, " ")
  rows = int((n + maxc - 1) / maxc)
  out = ""; p = 1; y = 0
  for (r = 0; r < rows; r++) {
    cols = int(n / rows) + (r < n % rows ? 1 : 0)
    h = share(H, rows, r)
    row = ""; x = 0
    for (c = 0; c < cols; c++) {
      w = share(W, cols, c)
      row = row (c ? "," : "") w "x" h "," x "," y "," ids[p++]
      x += w + 1
    }
    if (cols > 1) row = W "x" h ",0," y "{" row "}"
    out = out (r ? "," : "") row
    y += h + 1
  }
  if (rows > 1) out = W "x" H ",0,0[" out "]"
  for (i = 32; i < 127; i++) ord[sprintf("%c", i)] = i
  csum = 0
  for (i = 1; i <= length(out); i++) {
    csum = int(csum / 2) + (csum % 2) * 32768
    csum = (csum + ord[substr(out, i, 1)]) % 65536
  }
  printf "%04x,%s\n", csum, out
}')

tmux select-layout "${t[@]}" "$layout"
