"""Basit Collection logo + Android app icons generator.

Chalane ka tareeqa (app folder se):
    python tool/generate_logo.py

Ye banata hai:
  - branding/logo_512.png, branding/logo_1024.png     (Play Store / social media)
  - android mipmap-*/ic_launcher.png                  (purane Android ka icon)
  - android drawable/ic_launcher_foreground.png +     (Android 8+ adaptive icon)
    ic_launcher_background.png, mipmap-anydpi-v26/ic_launcher.xml
  - android drawable-*/launch_logo.png                (launch screen ka logo)

Logo ka design (100x100 units): navy gradient rounded square, us par safed
shopping bag, coral handle, aur bag par navy "B". Yahi geometry
lib/widgets/brand_logo.dart mein Flutter ke liye bhi hai - dono ko saath badlein.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

APP = Path(__file__).resolve().parent.parent
RES = APP / "android" / "app" / "src" / "main" / "res"
BRANDING = APP / "branding"

NAVY_DARK = (20, 40, 66)       # #142842
NAVY = (31, 58, 95)            # #1F3A5F
NAVY_LIGHT = (61, 90, 128)     # #3D5A80
CORAL = (224, 122, 95)         # #E07A5F
WHITE = (255, 255, 255)

FONT_CANDIDATES = [
    r"C:\Windows\Fonts\ariblk.ttf",
    r"C:\Windows\Fonts\seguibl.ttf",
    r"C:\Windows\Fonts\arialbd.ttf",
]

SS = 4  # supersampling, taake kinare smooth hon


def _font(px: int) -> ImageFont.FreeTypeFont:
    for f in FONT_CANDIDATES:
        if Path(f).exists():
            return ImageFont.truetype(f, px)
    return ImageFont.load_default()


def _gradient(w: int, h: int) -> Image.Image:
    """Upar-left NAVY_DARK se neeche-right NAVY_LIGHT tak diagonal gradient."""
    small = Image.new("RGB", (64, 64))
    px = small.load()
    for y in range(64):
        for x in range(64):
            t = (x + y) / 126
            if t < 0.5:
                a, b, k = NAVY_DARK, NAVY, t / 0.5
            else:
                a, b, k = NAVY, NAVY_LIGHT, (t - 0.5) / 0.5
            px[x, y] = tuple(round(a[i] + (b[i] - a[i]) * k) for i in range(3))
    return small.resize((w, h), Image.BICUBIC)


def _draw_bag(img: Image.Image, k: float = 1.0, dy: float = 0.0) -> None:
    """Bag + handle + B. k = scale (1 = poora logo), dy = upar/neeche shift (units)."""
    W = img.width
    d = ImageDraw.Draw(img)

    def p(x: float, y: float) -> tuple[float, float]:
        return ((50 + (x - 50) * k) * W / 100, (50 + (y - 50 + dy) * k) * W / 100)

    def s(v: float) -> float:
        return v * k * W / 100

    # Handle (coral): chaura aadha daira + do tangein (bag ke andar tak)
    hw = 4.6  # handle ki motai
    x0, y0 = p(34, 20)
    x1, y1 = p(66, 52)
    d.arc([x0, y0, x1, y1], 180, 360, fill=CORAL, width=round(s(hw)))
    for lx in (34, 66 - hw):
        a = p(lx, 35.5)
        b = p(lx + hw, 46)
        d.rectangle([a, b], fill=CORAL)

    # Bag ki body (safed): upar se patli, neeche se chaudi, gol kone
    top, bottom = 38.0, 84.0
    r = 7.0  # konon ki golai
    pts = [(28 + r, top + r), (72 - r, top + r), (78 - r, bottom - r), (22 + r, bottom - r)]
    poly = [p(*q) for q in pts]
    d.polygon(poly, fill=WHITE)
    d.line(poly + [poly[0]], fill=WHITE, width=round(s(2 * r)), joint="curve")
    for q in poly:
        rr = s(r)
        d.ellipse([q[0] - rr, q[1] - rr, q[0] + rr, q[1] + rr], fill=WHITE)

    # Handle lagne ki jagah do chhote navy daire
    for cx in (34 + hw / 2, 66 - hw / 2):
        c = p(cx, 47.5)
        rr = s(2.4)
        d.ellipse([c[0] - rr, c[1] - rr, c[0] + rr, c[1] + rr], fill=NAVY)

    # "B"
    font = _font(round(s(30)))
    c = p(50, 65.5)
    d.text(c, "B", font=font, fill=NAVY, anchor="mm")


def full_logo(size: int, radius: float = 26) -> Image.Image:
    """Gradient rounded-square ke saath poora logo (RGBA)."""
    W = size * SS
    base = _gradient(W, W).convert("RGBA")
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, W - 1, W - 1], radius=W * radius / 100, fill=255)
    out = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    out.paste(base, (0, 0), mask)
    _draw_bag(out)
    return out.resize((size, size), Image.LANCZOS)


def adaptive_foreground(size: int) -> Image.Image:
    """Android adaptive icon ka foreground: sirf bag, safe-zone (66/108) ke andar."""
    W = size * SS
    out = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    _draw_bag(out, k=0.62, dy=-3)
    return out.resize((size, size), Image.LANCZOS)


def adaptive_background(size: int) -> Image.Image:
    return _gradient(size, size).convert("RGBA")


def main() -> None:
    BRANDING.mkdir(exist_ok=True)
    for s in (512, 1024):
        full_logo(s).save(BRANDING / f"logo_{s}.png")
        print("branding/logo_%d.png" % s)

    # Purane launcher icons
    legacy = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    for dpi, s in legacy.items():
        folder = RES / f"mipmap-{dpi}"
        folder.mkdir(exist_ok=True)
        full_logo(s, radius=22).save(folder / "ic_launcher.png")

    # Adaptive icon (Android 8+)
    adaptive = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}
    for dpi, s in adaptive.items():
        folder = RES / f"mipmap-{dpi}"
        adaptive_foreground(s).save(folder / "ic_launcher_foreground.png")
        adaptive_background(s).save(folder / "ic_launcher_background.png")
    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""",
        encoding="utf-8",
    )

    # Launch screen ka logo (96dp)
    launch = {"mdpi": 96, "hdpi": 144, "xhdpi": 192, "xxhdpi": 288, "xxxhdpi": 384}
    for dpi, s in launch.items():
        folder = RES / f"drawable-{dpi}"
        folder.mkdir(exist_ok=True)
        full_logo(s).save(folder / "launch_logo.png")

    print("Android icons ban gaye:", RES)


if __name__ == "__main__":
    main()
