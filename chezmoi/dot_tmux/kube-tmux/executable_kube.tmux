#!/usr/bin/env bash

# Kubernetes status line for tmux
# Displays current context and namespace

# Copyright 2018 Jon Mosco
#
#  Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# tmux starts a fresh process every status-interval, so the result is cached on
# disk and kubectl only runs when a kubeconfig file's metadata changes.

KUBE_TMUX_BINARY="${KUBE_TMUX_BINARY:-kubectl}"
KUBE_TMUX_SYMBOL="${KUBE_TMUX_SYMBOL-⎈ }"
KUBE_TMUX_NS_ENABLE="${KUBE_TMUX_NS_ENABLE:-true}"
KUBE_TMUX_DIVIDER="${KUBE_TMUX_DIVIDER-:}"
KUBE_TMUX_CACHE="${KUBE_TMUX_CACHE:-${XDG_RUNTIME_DIR:-/tmp}/kube-tmux-${UID}}"

_kube_tmux_signature() {
  local -a files
  IFS=: read -r -a files <<<"${KUBECONFIG:-${HOME}/.kube/config}"
  printf '%s\n' "${KUBECONFIG:-}" "$KUBE_TMUX_NS_ENABLE"
  # Missing files drop out of the output, which also changes the signature.
  stat -L -c '%n %d %i %s %.9Y %Z' -- "${files[@]}" 2>/dev/null
}

_kube_tmux_fetch() {
  local raw context namespace
  command -v "$KUBE_TMUX_BINARY" >/dev/null || { printf 'BINARY-N/A\tN/A'; return; }
  raw=$("$KUBE_TMUX_BINARY" config view --minify \
    --output 'jsonpath={.current-context}{"\t"}{..namespace}' 2>/dev/null) || return 1
  IFS=$'\t' read -r context namespace <<<"$raw"
  [[ -n "$context" ]] || return 1
  printf '%s\t%s' "$context" "${namespace:-default}"
}

kube_tmux() {
  local signature cached_signature="" cached_value="" value context namespace out
  signature=$(_kube_tmux_signature)

  if [[ -r "$KUBE_TMUX_CACHE" ]]; then
    cached_value=$(tail -n 1 -- "$KUBE_TMUX_CACHE")
    cached_signature=$(head -n -1 -- "$KUBE_TMUX_CACHE")
  fi

  if [[ -n "$cached_value" && "$signature" == "$cached_signature" ]]; then
    value=$cached_value
  elif value=$(_kube_tmux_fetch); then
    printf '%s\n%s\n' "$signature" "$value" >"${KUBE_TMUX_CACHE}.$$" &&
      mv -f -- "${KUBE_TMUX_CACHE}.$$" "$KUBE_TMUX_CACHE"
  else
    # A kubeconfig caught mid-write reads as invalid; keep the last good value
    # and leave the cache stale so the next tick retries.
    value=${cached_value:-$'N/A\tN/A'}
  fi

  IFS=$'\t' read -r context namespace <<<"$value"
  out="#[fg=blue]${KUBE_TMUX_SYMBOL}#[fg=colour${1}]#[fg=${2}]${context}"
  if [[ "$KUBE_TMUX_NS_ENABLE" == true ]]; then
    [[ -n "$KUBE_TMUX_DIVIDER" ]] && out+="#[fg=colour250]${KUBE_TMUX_DIVIDER}"
    out+="#[fg=${3}]${namespace}"
  fi
  echo "$out"
}

kube_tmux "$@"
