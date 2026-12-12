import decman
from decman.plugins import pacman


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
            "umbriel",
        }
