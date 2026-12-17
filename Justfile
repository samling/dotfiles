root := justfile_directory()
host := `hostname`

# Clear a stale pacman lock (e.g. left by a killed background `pacman -Sy`) before decman runs.
_unlock:
    . {{root}}/chezmoi/dot_zsh/pacman_lock.sh && pacman_unlock

init: _unlock
    chezmoi init --source={{root}}
    /usr/bin/python {{root}}/decman/check_declared_asdeps.py --source={{root}}/decman/source.py
    sudo SYSTEMD_LOG_LEVEL=warning decman --source={{root}}/decman/source.py

[linux]
apply: _unlock
    /usr/bin/python {{root}}/decman/check_declared_asdeps.py --source={{root}}/decman/source.py
    sudo SYSTEMD_LOG_LEVEL=warning decman

# Retry a failed AUR batch, reusing matching cached development builds too.
# Recovery only: cached VCS packages may not contain the latest upstream commits.
[linux]
resume-aur: _unlock
    /usr/bin/python {{root}}/decman/check_declared_asdeps.py --source={{root}}/decman/source.py
    sudo DECMAN_AUR_RESUME=1 SYSTEMD_LOG_LEVEL=warning decman

# macOS counterpart to decman: brew bundle + pyinfra config modules.
[macos]
apply:
    command -v uv >/dev/null 2>&1 || brew install uv
    DOTFILES_ROOT={{root}} uvx pyinfra @local {{root}}/macos/deploy.py

dry-run: _unlock
    /usr/bin/python {{root}}/decman/check_declared_asdeps.py --source={{root}}/decman/source.py --dry-run
    sudo SYSTEMD_LOG_LEVEL=warning decman --dry-run

update: _unlock
    /usr/bin/python {{root}}/decman/check_declared_asdeps.py --source={{root}}/decman/source.py
    sudo DECMAN_NO_UPGRADE=1 SYSTEMD_LOG_LEVEL=warning decman

# Discover validpgpkeys from @aur.packages PKGBUILDs (or pass specific
# package names for transitive deps) and append unknown fingerprints
# to decman/modules/common/aur_keys.toml after y/N prompts. Run when
# an AUR build fails with "unknown public key <id>".
sync-aur-keys *pkgs:
    /usr/bin/python {{root}}/decman/sync_aur_keys.py {{pkgs}}
