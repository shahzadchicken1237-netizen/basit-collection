"""Basit Mart (Black + Gold) ka logo aur Android icons.

Chalane ka tareeqa (app folder se):
    python tool/generate_basitmart_icons.py

generate_logo.py wala hi design (shopping bag + "B"), bas rang alag. Icons
android/app/src/basitmart/res/ mein jate hain; Android "basitmart" flavor ke
waqt ye main/res wale icons ki jagah le leta hai. Basit Collections ke icons
(main/res) ko ye script nahi chhedti.
"""

from pathlib import Path

import generate_logo as g

APP = Path(__file__).resolve().parent.parent
RES = APP / "android" / "app" / "src" / "basitmart" / "res"
BRANDING = APP / "branding" / "basitmart"

# Black + Gold
g.NAVY_DARK = (0, 0, 0)
g.NAVY = (26, 26, 26)         # #1A1A1A  (bag par "B")
g.NAVY_LIGHT = (58, 58, 58)   # #3A3A3A
g.CORAL = (212, 168, 67)      # #D4A843  (handle - gold)


def main() -> None:
    BRANDING.mkdir(parents=True, exist_ok=True)
    for s in (512, 1024):
        g.full_logo(s).save(BRANDING / f"logo_{s}.png")

    # Purane Android ka icon
    for dpi, s in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        d = RES / f"mipmap-{dpi}"
        d.mkdir(parents=True, exist_ok=True)
        g.full_logo(s, radius=22).save(d / "ic_launcher.png")

    # Adaptive icon (main/res/mipmap-anydpi-v26/ic_launcher.xml: @drawable/ic_launcher_foreground, 16% inset)
    # aur launch screen ka logo
    for dpi, (fg, launch) in {
        "mdpi": (108, 96), "hdpi": (162, 144), "xhdpi": (216, 192), "xxhdpi": (324, 288), "xxxhdpi": (432, 384),
    }.items():
        d = RES / f"drawable-{dpi}"
        d.mkdir(parents=True, exist_ok=True)
        g.full_logo(fg).save(d / "ic_launcher_foreground.png")
        g.full_logo(launch).save(d / "launch_logo.png")

    values = RES / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "colors.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Basit Mart: launch screen aur icon ka background (black) -->
    <color name="splash_bg">#0D0D0D</color>
    <color name="ic_launcher_background">#1A1A1A</color>
</resources>
""",
        encoding="utf-8",
    )
    print("Basit Mart icons ban gaye:", RES)


if __name__ == "__main__":
    main()
