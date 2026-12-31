from pathlib import Path

import decman
from decman.plugins import aur, pacman, systemd

from modules._systemd import _systemctl_user, reconcile_units


class ClipboardModule(decman.Module):

    def __init__(self):
        super().__init__("clipboard")

    @pacman.packages
    def pkgs(self) -> set[str]:
        return {
            "wl-clipboard",
            "wtype",
        }

    @aur.packages
    def aurpkgs(self) -> set[str]:
        return {"stashd"}

    @systemd.user_units
    def user_units(self) -> dict[str, set[str]]:
        return {"sboynton": {"stashd.service"}}

    def on_change(self, store):
        # Decman disables the old units but leaves their wl-paste processes running.
        _systemctl_user("sboynton", ["stop", "clipse-watch-*.service"])
        home = Path("~sboynton").expanduser()
        history = home / ".config/clipse/clipboard_history.json"
        database = home / ".local/share/stashd/stashd.db"
        if history.is_file() and not database.exists():
            decman.prg(
                ["stashd", "import-clipse"],
                user="sboynton",
                mimic_login=True,
                check=False,
            )
        reconcile_units(self, store)
