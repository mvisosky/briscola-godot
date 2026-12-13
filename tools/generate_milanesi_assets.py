# /// script
# requires-python = ">=3.10"
# dependencies = [
#     "pillow",
# ]
# ///
"""Generate high-resolution supersampled card back and French suit icons for `milanesi`."""

from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter


SS = 4  # 4x supersampling before Lanczos downsample


def add_ivory_rim(fg: Image.Image, radius: int = 19, rim_color: tuple[int, int, int, int] = (250, 244, 226, 240)) -> Image.Image:
    """Place a smooth warm-ivory outline halo behind `fg` so dark suits read cleanly on dark UI."""
    alpha = fg.getchannel("A")
    # Odd kernel size for MaxFilter
    k = radius * 2 + 1
    dilated = alpha.filter(ImageFilter.MaxFilter(k)).filter(ImageFilter.GaussianBlur(1.5))
    rim_layer = Image.new("RGBA", fg.size, rim_color[:3] + (0,))
    scaled_alpha = dilated.point(lambda a: int(a * rim_color[3] / 255))
    rim_layer.putalpha(scaled_alpha)
    return Image.alpha_composite(rim_layer, fg)


def heart_points(cx: float, cy: float, scale_x: float, scale_y: float, invert: bool = False, steps: int = 180) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for i in range(steps):
        t = (2.0 * math.pi * i) / steps
        x = 16.0 * (math.sin(t) ** 3)
        y = -(13.0 * math.cos(t) - 5.0 * math.cos(2 * t) - 2.0 * math.cos(3 * t) - math.cos(4 * t))
        if invert:
            y = -y
        pts.append((cx + x * scale_x, cy + y * scale_y))
    return pts


def draw_stem(draw: ImageDraw.ImageDraw, cx: float, y_top: float, y_bot: float, half_top: float, half_bot: float, fill: tuple[int, int, int, int]) -> None:
    pts: list[tuple[float, float]] = []
    n = 16
    for i in range(n + 1):
        u = i / n
        y = y_top + (y_bot - y_top) * u
        hw = half_top + (half_bot - half_top) * (u ** 1.7)
        pts.append((cx + hw, y))
    for i in range(n, -1, -1):
        u = i / n
        y = y_top + (y_bot - y_top) * u
        hw = half_top + (half_bot - half_top) * (u ** 1.7)
        pts.append((cx - hw, y))
    draw.polygon(pts, fill=fill)


def make_spade(size: int = 128) -> Image.Image:
    w = size * SS
    fg = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    col = (28, 28, 32, 255)
    # Inverted heart tilted slightly taller for crisp pointed Spade silhouette
    pts = heart_points(w * 0.5, w * 0.455, w * 0.0225, w * 0.0235, invert=True)
    # Sharpen the very top cusp cleanly
    d.polygon(pts, fill=col)
    draw_stem(d, w * 0.5, w * 0.54, w * 0.875, w * 0.028, w * 0.135, col)
    out = add_ivory_rim(fg, radius=13)
    return out.resize((size, size), Image.Resampling.LANCZOS)


def make_club(size: int = 128) -> Image.Image:
    w = size * SS
    fg = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    col = (28, 28, 32, 255)
    r = w * 0.155
    centers = [
        (w * 0.50, w * 0.30),
        (w * 0.335, w * 0.56),
        (w * 0.665, w * 0.56),
    ]
    for cx, cy in centers:
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=col)
    d.polygon(centers, fill=col)
    draw_stem(d, w * 0.5, w * 0.50, w * 0.875, w * 0.030, w * 0.145, col)
    out = add_ivory_rim(fg, radius=13)
    return out.resize((size, size), Image.Resampling.LANCZOS)


def make_diamond(size: int = 128) -> Image.Image:
    w = size * SS
    fg = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    col = (206, 28, 32, 255)
    pts = [
        (w * 0.50, w * 0.12),
        (w * 0.80, w * 0.50),
        (w * 0.50, w * 0.88),
        (w * 0.20, w * 0.50),
    ]
    d.polygon(pts, fill=col)
    out = add_ivory_rim(fg, radius=13)
    return out.resize((size, size), Image.Resampling.LANCZOS)


def make_heart(size: int = 128) -> Image.Image:
    w = size * SS
    fg = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    col = (212, 28, 36, 255)
    pts = heart_points(w * 0.5, w * 0.48, w * 0.0235, w * 0.0235, invert=False)
    d.polygon(pts, fill=col)
    out = add_ivory_rim(fg, radius=13)
    return out.resize((size, size), Image.Resampling.LANCZOS)


def make_back() -> Image.Image:
    w, h = 256 * SS, 416 * SS
    pad = 8 * SS
    cw, ch = 240 * SS, 400 * SS
    canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)

    # Outer warm-white card body with hairline border
    card_box = (pad, pad, pad + cw - 1, pad + ch - 1)
    d.rounded_rectangle(
        card_box,
        radius=16 * SS,
        fill=(251, 249, 242, 255),
        outline=(55, 50, 44, 255),
        width=2 * SS,
    )

    # Deep Milanese emerald inner field
    m1 = 10 * SS
    emerald_box = (pad + m1, pad + m1, pad + cw - m1 - 1, pad + ch - m1 - 1)
    d.rounded_rectangle(
        emerald_box,
        radius=10 * SS,
        fill=(14, 62, 37, 255),
        outline=(212, 174, 72, 255),
        width=2 * SS,
    )

    # Double inner gold frame
    m2 = 17 * SS
    inner_box = (pad + m2, pad + m2, pad + cw - m2 - 1, pad + ch - m2 - 1)
    d.rounded_rectangle(
        inner_box,
        radius=7 * SS,
        fill=(11, 50, 30, 255),
        outline=(240, 210, 118, 220),
        width=max(2, round(1.5 * SS)),
    )

    # Clipped diamond lattice filigree pattern inside inner box
    lattice = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ld = ImageDraw.Draw(lattice)
    step = 18 * SS
    gold_line = (224, 186, 84, 76)
    cx_mid = w // 2
    cy_mid = h // 2
    span = max(cw, ch)
    for k in range(-span, span + 1, step):
        ld.line([(cx_mid + k - span, cy_mid - span), (cx_mid + k + span, cy_mid + span)], fill=gold_line, width=max(2, SS))
        ld.line([(cx_mid + k + span, cy_mid - span), (cx_mid + k - span, cy_mid + span)], fill=gold_line, width=max(2, SS))

    clip_mask = Image.new("L", (w, h), 0)
    cm = ImageDraw.Draw(clip_mask)
    m_clip = 19 * SS
    cm.rounded_rectangle(
        (pad + m_clip, pad + m_clip, pad + cw - m_clip - 1, pad + ch - m_clip - 1),
        radius=6 * SS,
        fill=255,
    )
    lattice.putalpha(Image.composite(lattice.getchannel("A"), Image.new("L", (w, h), 0), clip_mask))
    canvas = Image.alpha_composite(canvas, lattice)
    d = ImageDraw.Draw(canvas)

    # Small gold corner diamonds inside the filigree field
    corner_off_x = 30 * SS
    corner_off_y = 32 * SS
    dr = 5 * SS
    for sx in (pad + corner_off_x, pad + cw - corner_off_x):
        for sy in (pad + corner_off_y, pad + ch - corner_off_y):
            d.polygon([(sx, sy - dr), (sx + dr, sy), (sx, sy + dr), (sx - dr, sy)], fill=(238, 206, 108, 220))

    # Centered ornate Milanese medallion
    r_outer = 44 * SS
    r_mid = 35 * SS
    r_inner = 23 * SS
    d.ellipse((cx_mid - r_outer, cy_mid - r_outer, cx_mid + r_outer, cy_mid + r_outer), fill=(11, 50, 30, 255), outline=(228, 190, 86, 255), width=2 * SS)
    d.ellipse((cx_mid - r_mid, cy_mid - r_mid, cx_mid + r_mid, cy_mid + r_mid), fill=(128, 22, 28, 255), outline=(244, 218, 128, 240), width=max(2, round(1.5 * SS)))
    d.ellipse((cx_mid - r_inner, cy_mid - r_inner, cx_mid + r_inner, cy_mid + r_inner), fill=(214, 174, 72, 255), outline=(250, 242, 210, 240), width=max(2, round(1.2 * SS)))

    # 8-point rosette star inside medallion
    star_pts: list[tuple[float, float]] = []
    for i in range(16):
        ang = (math.pi * i) / 8.0
        rad = (17 * SS) if (i % 2 == 0) else (7 * SS)
        star_pts.append((cx_mid + math.cos(ang) * rad, cy_mid + math.sin(ang) * rad))
    d.polygon(star_pts, fill=(14, 62, 37, 255))
    r_dot = 4 * SS
    d.ellipse((cx_mid - r_dot, cy_mid - r_dot, cx_mid + r_dot, cy_mid + r_dot), fill=(246, 224, 146, 255))

    return canvas.resize((256, 416), Image.Resampling.LANCZOS)


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "assets" / "decks" / "milanesi"
    out_dir.mkdir(parents=True, exist_ok=True)

    make_spade(128).save(out_dir / "suit_1.png", format="PNG")
    make_club(128).save(out_dir / "suit_2.png", format="PNG")
    make_diamond(128).save(out_dir / "suit_3.png", format="PNG")
    make_heart(128).save(out_dir / "suit_4.png", format="PNG")
    make_back().save(out_dir / "back.png", format="PNG")
    print(f"Generated Milanesi back.png and suit_1..4.png in {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
