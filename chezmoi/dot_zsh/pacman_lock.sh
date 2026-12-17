# POSIX sh so both zsh (functions.zsh) and the Justfile's sh recipes can source it.

# Remove /var/lib/pacman/db.lck only if no process holds it, waiting briefly for a live sync.
pacman_unlock() {
  _lock=/var/lib/pacman/db.lck
  _waited=0
  [ -e "$_lock" ] || return 0
  # Root needed: fuser can't see fds of root-owned processes otherwise.
  while sudo fuser -s "$_lock" 2>/dev/null; do
    if [ "$_waited" -ge "${PACMAN_UNLOCK_WAIT:-30}" ]; then
      echo "pacman_unlock: $_lock is held by a running process:" >&2
      sudo fuser -v "$_lock" >&2
      return 1
    fi
    [ "$_waited" -eq 0 ] && echo "pacman_unlock: waiting for the process holding $_lock..." >&2
    sleep 2
    _waited=$((_waited + 2))
  done
  [ -e "$_lock" ] || return 0
  echo "pacman_unlock: removing stale $_lock" >&2
  sudo "rm" -f "$_lock"
}
