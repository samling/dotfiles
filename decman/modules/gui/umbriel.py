import decman
from decman.plugins import aur, pacman

from modules._paths import PKGBUILDS as _PKGBUILDS


class UmbrielModule(decman.Module):
    """Umbriel compositor (Noctalia's own). Separate from NiriModule so either
    can be dropped without touching the other.
    """

    def __init__(self):
        super().__init__("umbriel")

    @pacman.packages
    def pkgs(self) -> set[str]:
        return {
            # Noctalia's file manager; Dolphin stays in GraphicalModule until this is settled.
            "luciole",
        }

    @aur.custom_packages
    def custompkgs(self) -> set[aur.CustomPackage]:
        return {
            # extra/umbriel plus the optimized blur stale backdrop fix. Swap back to
            # the pacman package once the fix ships upstream.
            aur.CustomPackage(
                pkgname="umbriel-patched",
                pkgbuild_directory=str(_PKGBUILDS / "umbriel-patched"),
            ),
        }
