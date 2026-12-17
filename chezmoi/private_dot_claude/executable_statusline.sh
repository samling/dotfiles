#!/usr/bin/env bash

# Catppuccin Mocha color definitions
# Model colors
REGULAR_COLOR='\033[1;38;2;243;139;168m'    # Red - regular models
BOLD_1M_COLOR='\033[0;38;2;30;30;46;48;2;249;226;175m'  # Dark on yellow bg - 1M models
# UI element colors
DIR_COLOR='\033[0;38;2;137;180;250m'        # Blue - directory
HOST_COLOR='\033[0;38;2;148;226;213m'       # Teal - hostname
# Context usage gradient (Catppuccin Mocha)
CTX_GREEN='\033[0;38;2;166;227;161m'        # Green - low usage (0-50%)
CTX_YELLOW='\033[0;38;2;249;226;175m'       # Yellow - moderate (50-75%)
CTX_PEACH='\033[0;38;2;250;179;135m'        # Peach - high (75-90%)
CTX_RED='\033[1;38;2;243;139;168m'          # Red bold - critical (90%+)
RESET='\033[0m'

# Read JSON input from stdin
input=$(cat)

# Extract values using jq
MODEL_DISPLAY=$(echo "$input" | jq -r '.model.display_name')
# Abbreviate home directory with ~
CURRENT_DIR=$(echo "$input" | jq -r '.cwd' | sed "s|^$HOME|~|")

# Shorten to last 4 path components (matching %(5~|%-1~/…/%3~|%4~) logic)
component_count=$(echo "$CURRENT_DIR" | tr -cd '/' | wc -c)
if [[ "$component_count" -gt 4 ]]; then
    first=$(echo "$CURRENT_DIR" | cut -d'/' -f1-2)
    last3=$(echo "$CURRENT_DIR" | rev | cut -d'/' -f1-3 | rev)
    CURRENT_DIR="$first/.../$last3"
fi

# Extract context window info using current_usage (actual context state)
CTX_SIZE=$(echo "$input" | jq -r '.context_window.context_window_size // 200000')
CTX_USED=$(echo "$input" | jq -r '((.context_window.current_usage.input_tokens // 0) + (.context_window.current_usage.cache_creation_input_tokens // 0) + (.context_window.current_usage.cache_read_input_tokens // 0)) | floor')

# Choose color based on whether model has "1M" in the name
if [[ "$MODEL_DISPLAY" =~ 1M ]]; then
    MODEL_COLOR="$BOLD_1M_COLOR"
else
    MODEL_COLOR="$REGULAR_COLOR"
fi

# Calculate context usage percentage
if [[ "$CTX_SIZE" -gt 0 && "$CTX_USED" -gt 0 ]]; then
    CTX_PCT=$(awk "BEGIN {printf \"%.1f\", $CTX_USED * 100 / $CTX_SIZE}")
else
    CTX_PCT="0.0"
fi

# Choose context color based on usage percentage
CTX_PCT_INT=${CTX_PCT%.*}
CTX_PCT_INT=${CTX_PCT_INT:-0}
if [[ "$CTX_PCT_INT" -ge 90 ]]; then
    CTX_COLOR="$CTX_RED"
elif [[ "$CTX_PCT_INT" -ge 75 ]]; then
    CTX_COLOR="$CTX_PEACH"
elif [[ "$CTX_PCT_INT" -ge 50 ]]; then
    CTX_COLOR="$CTX_YELLOW"
else
    CTX_COLOR="$CTX_GREEN"
fi

# Format token counts compactly (e.g. 45.2k, 1M)
fmt_tokens() {
    awk -v n="$1" 'BEGIN {
        if (n >= 1000000) { v = sprintf("%.1f", n / 1000000); sub(/\.0$/, "", v); print v "M" }
        else if (n >= 1000) { v = sprintf("%.1f", n / 1000); sub(/\.0$/, "", v); print v "k" }
        else print n
    }'
}

# Line 1: model, host and context usage, with the account email right-aligned
HOST=$(hostname -s)
LINE1="${RESET}[${MODEL_COLOR}${MODEL_DISPLAY}${RESET}] on ${HOST_COLOR}${HOST}${RESET} at ${CTX_COLOR}$(fmt_tokens "$CTX_USED")/$(fmt_tokens "$CTX_SIZE") (${CTX_PCT}%)${RESET} ctx"

EMAIL=$(jq -r '.oauthAccount.emailAddress // empty' "$HOME/.claude.json" 2>/dev/null)
if [[ -n "$EMAIL" ]]; then
    EMAIL_COLOR='\033[0;38;2;108;112;134m'  # Overlay0
    COLS=$({ stty size </dev/tty; } 2>/dev/null | awk '{print $2}')
    COLS=${COLS:-${COLUMNS:-0}}
    LEFT_LEN=$(printf '%b' "$LINE1" | sed 's/\x1b\[[0-9;]*m//g' | wc -m)
    PAD=$((COLS - LEFT_LEN - ${#EMAIL} - 4))
    if [[ "$PAD" -ge 2 ]]; then
        LINE1="${LINE1}$(printf '%*s' "$PAD" '')${EMAIL_COLOR}${EMAIL}${RESET}"
    else
        LINE1="${LINE1} | ${EMAIL_COLOR}${EMAIL}${RESET}"
    fi
fi

# Line 2: path and git branch
CWD_RAW=$(echo "$input" | jq -r '.cwd')
BRANCH=$(git --no-optional-locks -C "$CWD_RAW" symbolic-ref -q --short HEAD 2>/dev/null \
    || git --no-optional-locks -C "$CWD_RAW" rev-parse --short HEAD 2>/dev/null)
BRANCH_COLOR='\033[0;38;2;249;226;175m'  # Yellow
LINE2="${DIR_COLOR}${CURRENT_DIR}${RESET}"
[[ -n "$BRANCH" ]] && LINE2="${LINE2} ${BRANCH_COLOR}${BRANCH}${RESET}"

echo -e "${LINE1}\n${LINE2}"
