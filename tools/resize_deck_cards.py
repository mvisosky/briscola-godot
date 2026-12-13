# /// script
# requires-python = ">=3.10"
# dependencies = [
#     "pillow",
# ]
# ///
"""Resize extracted Briscola deck cards into game-ready padded PNGs.

Processes each `deck-*` subdirectory directly under `--input` (skipping any
existing `*-resized` directories), resizes every PNG inside each `suit_*` child
directory to `(width + 2*pad) x (height + 2*pad)` RGBA with `pad` pixels of
transparent margin (default: 240x400 card inside a 256x416 canvas), and writes
them to `<deck-name>-resized/suit_*/<card>.png`.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys

from PIL import Image


def trim_alpha(img: Image.Image) -> Image.Image:
    """Crop outer rows and columns that are completely transparent."""
    alpha_bbox = img.getchannel("A").getbbox()
    if alpha_bbox is not None:
        return img.crop(alpha_bbox)
    return img


def clear_stale_pngs(directory: Path) -> None:
    """Remove existing top-level `.png` files in `directory` before writing."""
    if not directory.exists():
        return
    for old_file in directory.glob("*.png"):
        if old_file.is_file():
            old_file.unlink()


def resize_card(
    src_path: Path,
    dst_path: Path,
    *,
    width: int,
    height: int,
    pad: int,
    fit_mode: str,
) -> None:
    """Trim, resize, and center one card on a transparent `(width+2*pad)x(height+2*pad)` canvas."""
    with Image.open(src_path) as raw_img:
        img = trim_alpha(raw_img.convert("RGBA"))

        if fit_mode == "stretch":
            resized = img.resize((width, height), Image.Resampling.LANCZOS)
            x_off = pad
            y_off = pad
        elif fit_mode == "contain":
            scale = min(width / img.width, height / img.height)
            rw = max(1, round(img.width * scale))
            rh = max(1, round(img.height * scale))
            resized = img.resize((rw, rh), Image.Resampling.LANCZOS)
            x_off = pad + (width - rw) // 2
            y_off = pad + (height - rh) // 2
        else:
            raise ValueError(f"Unsupported fit_mode: {fit_mode}")

        canvas = Image.new("RGBA", (width + pad * 2, height + pad * 2), (0, 0, 0, 0))
        canvas.paste(resized, (x_off, y_off))
        canvas.save(dst_path, format="PNG")


def process_deck_dir(
    deck_dir: Path,
    *,
    width: int,
    height: int,
    pad: int,
    fit_mode: str,
    suffix: str,
) -> tuple[Path, int, int]:
    """Resize all `suit_*/*.png` images in `deck_dir` into its sibling resized directory."""
    out_deck_dir = deck_dir.parent / f"{deck_dir.name}{suffix}"
    suit_dirs = sorted(
        p for p in deck_dir.iterdir() if p.is_dir() and p.name.startswith("suit_")
    )
    if not suit_dirs:
        raise ValueError(f"{deck_dir.name}: no suit_* subdirectories found")

    out_deck_dir.mkdir(parents=True, exist_ok=True)
    card_count = 0

    for suit_dir in suit_dirs:
        out_suit_dir = out_deck_dir / suit_dir.name
        out_suit_dir.mkdir(parents=True, exist_ok=True)
        clear_stale_pngs(out_suit_dir)

        png_files = sorted(
            p for p in suit_dir.iterdir() if p.is_file() and p.suffix.lower() == ".png"
        )
        for src_path in png_files:
            resize_card(
                src_path,
                out_suit_dir / src_path.name,
                width=width,
                height=height,
                pad=pad,
                fit_mode=fit_mode,
            )
            card_count += 1

    return out_deck_dir, len(suit_dirs), card_count


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    default_decks = Path(__file__).resolve().parent.parent / "decks"
    parser = argparse.ArgumentParser(
        description="Resize card PNGs inside decks/deck-*/suit_* into sibling *-resized directories."
    )
    parser.add_argument(
        "-i",
        "--input",
        type=Path,
        default=default_decks,
        help="Root decks directory containing deck-* folders (default: <repo>/decks).",
    )
    parser.add_argument(
        "--width",
        type=int,
        default=240,
        help="Target visible card width in pixels (default: 240).",
    )
    parser.add_argument(
        "--height",
        type=int,
        default=400,
        help="Target visible card height in pixels (default: 400).",
    )
    parser.add_argument(
        "--pad",
        type=int,
        default=8,
        help="Transparent padding in pixels added on each side (default: 8).",
    )
    parser.add_argument(
        "--fit-mode",
        choices=("stretch", "contain"),
        default="stretch",
        help="Resize mode: 'stretch' to exact width x height, or 'contain' preserving aspect ratio (default: stretch).",
    )
    parser.add_argument(
        "--suffix",
        type=str,
        default="-resized",
        help="Suffix for sibling output directories (default: -resized).",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.width < 1 or args.height < 1:
        raise ValueError("--width and --height must be >= 1")
    if args.pad < 0:
        raise ValueError("--pad must be >= 0")
    if not args.suffix:
        raise ValueError("--suffix must be non-empty")

    root_dir: Path = args.input.resolve()
    if not root_dir.is_dir():
        raise FileNotFoundError(f"Input directory does not exist: {root_dir}")

    if any(p.is_dir() and p.name.startswith("suit_") for p in root_dir.iterdir()):
        deck_dirs = [root_dir]
    else:
        deck_dirs = sorted(
            d
            for d in root_dir.iterdir()
            if d.is_dir() and d.name.startswith("deck-") and not d.name.endswith(args.suffix)
        )
    if not deck_dirs:
        print(f"No deck-* directories found under {root_dir}", file=sys.stderr)
        return 1

    out_w = args.width + args.pad * 2
    out_h = args.height + args.pad * 2
    grand_total = 0

    for deck_dir in deck_dirs:
        out_deck_dir, suit_count, card_count = process_deck_dir(
            deck_dir,
            width=args.width,
            height=args.height,
            pad=args.pad,
            fit_mode=args.fit_mode,
            suffix=args.suffix,
        )
        grand_total += card_count
        print(
            f"{deck_dir.name:28s} -> {out_deck_dir.name:36s} "
            f"suits={suit_count} cards={card_count:2d} size={out_w}x{out_h}"
        )

    print(
        f"Done: resized {grand_total} cards across {len(deck_dirs)} decks "
        f"to {out_w}x{out_h} ({args.width}x{args.height} + {args.pad}px pad)"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
