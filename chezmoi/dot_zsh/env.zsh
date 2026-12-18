#=== Environment
export LC_ALL=en_US.UTF-8
export LC_CTYPE=en_US.UTF-8
export LANG=en_US.UTF-8

#=== Colors
export LS_COLORS="${LS_COLORS:+${LS_COLORS}:}ow=30;42"

#=== zsh
export HISTFILE=${HOME}/.zhistory

#=== Colorized man pages
export MANPAGER="sh -c 'sed -u -e \"s/\\x1B\[[0-9;]*m//g; s/.\\x08//g\" | bat -p -lman'"

#=== Default editor
export EDITOR="nvim"

#=== Pi
# pi-background-tasks: keep background jobs and delegates; drop Fusion, attested runs, and attribution.
export PI_BG_FEATURES="process,delegate"

#=== ripgrep
# ripgrep has no XDG default; without this var the config file is ignored.
export RIPGREP_CONFIG_PATH="$HOME/.ripgreprc"

#=== Default browser (WSL: hand URLs to host Chrome via interop wrapper)
if [ -n "${WSL_DISTRO_NAME:-}" ]; then
  export BROWSER="$HOME/.local/bin/google-chrome"
fi

#=== fzf
# Enable separate tmux pane for fzf
export FZF_TMUX=0 # '1' will open a new tmux pane for fzf completion
export FZF_TMUX_OPTS=""
# export FZF_TMUX_OPTS="-p" # enables floating pane for ctrl-T/R commands

# Set ag to be the default grep tool for fzf
#export FZF_DEFAULT_COMMAND='ag -g ""'

# Unset opts to prevent appending multiple times in nested shells
unset FZF_ALT_C_OPTS FZF_CTRL_R_OPTS FZF_DEFAULT_OPTS

#export FZF_COMPLETION_TRIGGER=''
#bindkey '^T' fzf-completion
#bindkey '^I' $fzf_default_completion

# Alt-C opts
export FZF_ALT_C_OPTS="--preview 'ls {1..} | bat --color=always -pl sh' \
  --walker-skip .git,node_modules,target \
  --preview-window 'wrap,down,5' \
  --layout=default \
  --bind '?:toggle-preview'"

# Ctrl-R opts
export FZF_CTRL_R_OPTS="--preview 'echo {2..} | bat --color=always -pl sh' \
  --preview-window 'wrap,down,5' \
  --bind 'ctrl-/:change-preview-window(wrap,down,40|)' \
  --bind='ctrl-y:execute-silent(echo -n {2..} | wl-copy -n)+abort' \
  --color=label:italic \
  --cycle \
  --border \
  --border-label='[C-/] Expand preview [C-y] Copy to clipboard' \
  --border-label-pos=0:bottom \
  --bind 'ctrl-u:page-up' \
  --bind 'ctrl-d:page-down'"

# Ctrl-T opts
export FZF_CTRL_T_OPTS="--preview '~/.zsh/scripts/preview_all.sh {}' \
  --walker-skip .git,node_modules,target \
  --preview-window 'down,50%,wrap,noinfo' \
  --keep-right \
  --layout=reverse \
  --bind 'ctrl-/:change-preview-window(right,50%,wrap,noinfo|down,50%,wrap,noinfo)' \
  --bind 'ctrl-\:change-preview-window(75%,wrap,noinfo|hidden|50%,wrap,noinfo)' \
  --multi \
  --cycle \
  --color=label:italic \
  --bind 'ctrl-u:page-up' \
  --bind 'ctrl-d:page-down' \
  --border \
  --border-label='[C-/] Change layout [C-\\] Resize preview [S-↑/↓] Scroll preview [Tab] Mark entry' \
  --border-label-pos=0:bottom"

FZF_COLORS="--color=bg+:-1,selected-bg:-1,spinner:#f5e0dc,hl:#f38ba8 --color=fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc --color=marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8 --color=border:#313244,label:#cdd6f4,preview-border:#a6adc8"
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS}${FZF_COLORS} \
--info=right \
--pointer ▶ \
--marker ⇒"
#--tmux=120,60%

# Hide the gutter
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }--gutter ' '"

# Exact-match rather than fuzzy matching by default (use ' to negate)
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }--exact"

# Prevent fzf from reducing height to 40% by default
export FZF_DEFAULT_OPTS="${FZF_DEFAULT_OPTS:+$FZF_DEFAULT_OPTS }--no-height"

# Default command to run in fzf
export FZF_DEFAULT_COMMAND='rg --files --no-ignore-vcs --hidden'

#=== CUDA (DGX/Ubuntu uses /usr/local/cuda; Arch uses /opt/cuda)
if [[ -z ${CUDA_HOME:-} ]]; then
  for cuda_dir in /usr/local/cuda /opt/cuda; do
    if [[ -d $cuda_dir ]]; then
      export CUDA_HOME="$cuda_dir"
      break
    fi
  done
  unset cuda_dir
fi
[[ -n ${CUDA_HOME:-} ]] && export PATH="$PATH:$CUDA_HOME/bin"

#=== GCC (Apple's -arch flag is not supported by Linux compilers)
if [[ $OSTYPE == darwin* ]]; then
  export ARCHFLAGS="-arch $(uname -m)"
fi

#=== GoLang
unset GOROOT
unset GOPATH
export PATH=$PATH:/usr/local/go/bin
export PATH=$PATH:$HOME/go/bin/
# Avoid forking `go env GOPATH`; honor GOPATH override but default to $HOME/go.
export PATH=$PATH:${GOPATH:-$HOME/go}/bin
if command -v asdf &> /dev/null; then
  if asdf plugin list 2>/dev/null | grep -qx golang; then
    export PATH=$PATH:$(asdf where golang)/bin
  else
    echo "golang not installed with asdf"
  fi
fi

#=== Krew
export PATH="${KREW_ROOT:-$HOME/.krew}/bin:$PATH"

#=== Kubernetes
# Consume all *.yaml kubeconfigs in ${HOME}/.kube/kubeconfigs.
# Keep the merged config separately so a tmux pane can override KUBECONFIG
# without losing the global context used by kubectx and the tmux status bar.
kubeconfigs=("$HOME/.kube/config" "$HOME"/.kube/kubeconfigs/*.(yaml|yml)(N))
export KUBECONFIG_GLOBAL="${(j.:.)kubeconfigs}"
if [[ -n "${KUBECONFIG_PANE:-}" ]]; then
  export KUBECONFIG="$KUBECONFIG_PANE:$KUBECONFIG_GLOBAL"
else
  export KUBECONFIG="$KUBECONFIG_GLOBAL"
fi
unset kubeconfigs

#=== Locales
export LANG=en_US.UTF-8

#=== Pulumi
export PATH="$HOME/.pulumi/bin:$PATH"

#=== Pyenv
# export PATH="$HOME/.pyenv/bin:$PATH"
#export PYENV_ROOT="$HOME/.pyenv"
#[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"

#=== Rust
export PATH=$PATH:$HOME/.cargo/bin

#=== Snap
export PATH=$PATH:/snap/bin

#=== Terminal
# export TERM=screen-256color

#=== VI Mode
export KEYTIMEOUT=1

#=== Hyprland
# Update instance signature to prevent issues with stale signatures from restored tmux sessions.
# Skip entirely when not inside a Hyprland session (e.g. WSL) — the hyprctl+jq fork costs ~130ms.
if [[ -n $HYPRLAND_INSTANCE_SIGNATURE ]] && command -v hyprctl >/dev/null && command -v jq >/dev/null; then
  local _hypr_sig
  _hypr_sig=$(hyprctl instances -j 2>/dev/null | jq -r '.[0].instance' 2>/dev/null)
  [ -n "$_hypr_sig" ] && export HYPRLAND_INSTANCE_SIGNATURE="$_hypr_sig"
fi

#=== X11 Forwarding
export XAUTHORITY=$HOME/.Xauthority

#=== Zoxide
export _ZO_DOCTOR=0
export _ZO_FZF_OPTS="${FZF_DEFAULT_OPTS} --preview '~/.zsh/scripts/preview_all.sh -s zoxide {}' \
  --walker-skip .git,node_modules,target \
  --preview-window 'down,5' \
  --height 100% \
  --border \
  --border-label='[C-/] Change Layout' \
  --border-label-pos=0:bottom \
  --bind 'ctrl-/:change-preview-window(down,40|)' \
  --color=label:italic"

#export _ZO_FZF_OPTS="--exact --no-sort --bind=ctrl-z:ignore,btab:up,tab:down --cycle --keep-right --border=sharp --height=45% --info=inline --layout=reverse --tabstop=1 --exit-0 --preview='command -p ls {2..}'"
