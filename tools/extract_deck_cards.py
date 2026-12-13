# /// script
# requires-python = ">=3.10"
# dependencies = [
#     "pillow",
#     "numpy",
# ]
# ///
"""Extract individual playing cards from transparent sprite-sheet PNGs.

Detects card connected components by alpha threshold, groups them into horizontal
lines (rows) ordered top-to-bottom and left-to-right, cleans surrounding cutout
dust while preserving interior card transparency holes and anti-aliased edges,
and writes each card to `<output>/<sheet_stem>/line_<row>/card_<col:02d>.png`.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys
from typing import Iterable

import numpy as np
from PIL import Image, ImageDraw, ImageFilter


def find_card_components(
    opaque: np.ndarray,
    min_area: int,
) -> tuple[np.ndarray, list[tuple[int, int, int, int, int, int]]]:
    """Label 4-connected opaque regions and return `(label_map, cards)`.

    `label_map` is an `int32` array matching `opaque.shape` whose nonzero values
    are exclusively the kept card `root_id`s (components smaller than `min_area`
    remain `0` so stray dust never masks real card pixels).
    Each card tuple is `(root_id, x0, y0, x1, y1, area)`.
    """
    height, width = opaque.shape
    parent: list[int] = [0]
    boxes: dict[int, list[int]] = {}
    all_runs: list[tuple[int, int, int, int]] = []

    def find(node: int) -> int:
        while parent[node] != node:
            parent[node] = parent[parent[node]]
            node = parent[node]
        return node

    def union(a: int, b: int) -> int:
        ra, rb = find(a), find(b)
        if ra == rb:
            return ra
        if ra > rb:
            ra, rb = rb, ra
        parent[rb] = ra
        ba, bb = boxes[ra], boxes[rb]
        if bb[0] < ba[0]:
            ba[0] = bb[0]
        if bb[1] < ba[1]:
            ba[1] = bb[1]
        if bb[2] > ba[2]:
            ba[2] = bb[2]
        if bb[3] > ba[3]:
            ba[3] = bb[3]
        ba[4] += bb[4]
        del boxes[rb]
        return ra

    prev_runs: list[tuple[int, int, int]] = []
    for y in range(height):
        row = opaque[y]
        if not row.any():
            prev_runs = []
            continue
        padded_row = np.empty(width + 2, dtype=np.int8)
        padded_row[0] = 0
        padded_row[-1] = 0
        padded_row[1:-1] = row.view(np.int8)
        diff = np.diff(padded_row)
        starts = np.flatnonzero(diff == 1)
        ends = np.flatnonzero(diff == -1)

        cur_runs: list[tuple[int, int, int]] = []
        pi = 0
        n_prev = len(prev_runs)
        for s_np, e_np in zip(starts, ends):
            s = int(s_np)
            e = int(e_np)
            rid = len(parent)
            parent.append(rid)
            boxes[rid] = [s, y, e, y + 1, e - s]
            while pi < n_prev and prev_runs[pi][1] <= s:
                pi += 1
            pj = pi
            while pj < n_prev and prev_runs[pj][0] < e:
                rid = union(rid, prev_runs[pj][2])
                pj += 1
            cur_runs.append((s, e, rid))
            all_runs.append((y, s, e, rid))
        prev_runs = cur_runs

    cards: list[tuple[int, int, int, int, int, int]] = []
    kept_roots: set[int] = set()
    for root_id, (x0, y0, x1, y1, area) in boxes.items():
        if area >= min_area:
            cards.append((root_id, x0, y0, x1, y1, area))
            kept_roots.add(root_id)

    lut = np.zeros(len(parent), dtype=np.int32)
    for node_id in range(1, len(parent)):
        root_id = find(node_id)
        if root_id in kept_roots:
            lut[node_id] = root_id

    label_map = np.zeros((height, width), dtype=np.int32)
    for y, s, e, rid in all_runs:
        mapped = int(lut[rid])
        if mapped != 0:
            label_map[y, s:e] = mapped

    return label_map, cards


def group_into_lines(
    cards: list[tuple[int, int, int, int, int, int]],
    lines: int,
    sheet_name: str,
) -> list[list[tuple[int, int, int, int, int, int]]]:
    """Cluster detected cards into `lines` top-to-bottom rows, left-to-right."""
    if len(cards) < lines:
        raise ValueError(
            f"{sheet_name}: expected at least {lines} cards to form {lines} lines, "
            f"found {len(cards)}"
        )

    sorted_y = sorted(cards, key=lambda c: (c[2] + c[4]) * 0.5)
    cys = [(c[2] + c[4]) * 0.5 for c in sorted_y]
    gaps = [(cys[i + 1] - cys[i], i + 1) for i in range(len(cys) - 1)]

    if lines > 1:
        ranked_gaps = sorted(gaps, key=lambda g: g[0], reverse=True)
        chosen = ranked_gaps[: lines - 1]
        remaining = ranked_gaps[lines - 1 :]
        min_row_gap = min(g for g, _ in chosen)
        if remaining:
            max_inrow_gap = remaining[0][0]
            if min_row_gap < 2.0 * max_inrow_gap:
                print(
                    f"WARNING: {sheet_name}: smallest inter-row gap ({min_row_gap:.1f}px) "
                    f"< 2x largest in-row gap ({max_inrow_gap:.1f}px)",
                    file=sys.stderr,
                )
        split_indices = [0] + sorted(idx for _, idx in chosen) + [len(sorted_y)]
    else:
        split_indices = [0, len(sorted_y)]

    grouped: list[list[tuple[int, int, int, int, int, int]]] = []
    for row_idx in range(lines):
        row_cards = sorted_y[split_indices[row_idx] : split_indices[row_idx + 1]]
        row_cards.sort(key=lambda c: (c[1] + c[3]) * 0.5)
        grouped.append(row_cards)
    return grouped


def fill_holes_and_dilate(card_mask: np.ndarray) -> np.ndarray:
    """Fill interior holes inside `card_mask` and dilate by 2px for AA fringes."""
    ch, cw = card_mask.shape
    padded = np.zeros((ch + 2, cw + 2), dtype=np.uint8)
    padded[1:-1, 1:-1] = np.where(card_mask, 255, 0)
    pil_mask = Image.fromarray(padded, mode="L")
    ImageDraw.floodfill(pil_mask, (0, 0), 128)
    filled = (np.asarray(pil_mask)[1:-1, 1:-1] != 128).astype(np.uint8) * 255
    dilated = Image.fromarray(filled, mode="L").filter(ImageFilter.MaxFilter(5))
    return np.asarray(dilated) > 0


def trim_transparent(rgba: np.ndarray) -> np.ndarray:
    """Crop away outer rows and columns that are completely transparent."""
    alpha = rgba[:, :, 3]
    ys = np.flatnonzero(alpha.any(axis=1))
    xs = np.flatnonzero(alpha.any(axis=0))
    if ys.size == 0 or xs.size == 0:
        return rgba
    return rgba[int(ys[0]) : int(ys[-1]) + 1, int(xs[0]) : int(xs[-1]) + 1]


def clear_stale_cards(line_dir: Path) -> None:
    """Remove any existing `card_*.png` files in `line_dir` before saving."""
    if not line_dir.exists():
        return
    for old_file in line_dir.glob("card_*.png"):
        if old_file.is_file():
            old_file.unlink()


def extract_sheet(
    sheet_path: Path,
    output_root: Path,
    *,
    lines: int,
    alpha_threshold: int,
    min_area: int,
    pad: int,
    clean_mask: bool,
) -> tuple[int, list[int], tuple[int, int], tuple[int, int]]:
    """Cut one sprite-sheet PNG into `<output_root>/<stem>/line_<r>/card_<c>.png`."""
    img = Image.open(sheet_path).convert("RGBA")
    arr = np.asarray(img)
    height, width = arr.shape[:2]

    opaque = arr[:, :, 3] >= alpha_threshold
    label_map, cards = find_card_components(opaque, min_area=min_area)
    grouped = group_into_lines(cards, lines=lines, sheet_name=sheet_path.name)

    sheet_out = output_root / sheet_path.stem
    sheet_out.mkdir(parents=True, exist_ok=True)

    margin = 2
    widths: list[int] = []
    heights: list[int] = []
    row_counts: list[int] = []

    for row_idx, row_cards in enumerate(grouped, start=1):
        line_dir = sheet_out / f"line_{row_idx}"
        line_dir.mkdir(parents=True, exist_ok=True)
        clear_stale_cards(line_dir)
        row_counts.append(len(row_cards))

        for col_idx, (root_id, x0, y0, x1, y1, _area) in enumerate(row_cards, start=1):
            cx0 = max(0, x0 - margin)
            cy0 = max(0, y0 - margin)
            cx1 = min(width, x1 + margin)
            cy1 = min(height, y1 + margin)

            crop = arr[cy0:cy1, cx0:cx1].copy()
            if clean_mask:
                lbl = label_map[cy0:cy1, cx0:cx1]
                card_mask = lbl == root_id
                other_card_mask = (lbl != 0) & (lbl != root_id)
                dilated = fill_holes_and_dilate(card_mask)
                keep = dilated & ~other_card_mask
                crop[~keep] = 0

            crop = trim_transparent(crop)
            if pad > 0:
                crop = np.pad(
                    crop,
                    ((pad, pad), (pad, pad), (0, 0)),
                    mode="constant",
                    constant_values=0,
                )

            ch, cw = crop.shape[:2]
            widths.append(cw)
            heights.append(ch)
            out_path = line_dir / f"card_{col_idx:02d}.png"
            Image.fromarray(crop, mode="RGBA").save(out_path, format="PNG")

    total = sum(row_counts)
    return total, row_counts, (min(widths), max(widths)), (min(heights), max(heights))


def collect_input_sheets(input_path: Path) -> Iterable[Path]:
    """Yield top-level `.png` files from a directory or a single `.png` file."""
    if input_path.is_file():
        if input_path.suffix.lower() != ".png":
            raise ValueError(f"Expected a .png file, got: {input_path}")
        return [input_path]
    if input_path.is_dir():
        return sorted(
            p for p in input_path.iterdir() if p.is_file() and p.suffix.lower() == ".png"
        )
    raise FileNotFoundError(f"Input path does not exist: {input_path}")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    default_decks = Path(__file__).resolve().parent.parent / "decks"
    parser = argparse.ArgumentParser(
        description="Cut transparent deck sprite-sheet PNGs into per-line card images."
    )
    parser.add_argument(
        "-i",
        "--input",
        type=Path,
        default=default_decks,
        help="Directory of sheet PNGs or a single sheet PNG (default: <repo>/decks).",
    )
    parser.add_argument(
        "-o",
        "--output",
        type=Path,
        default=None,
        help="Output root directory (default: same directory as --input).",
    )
    parser.add_argument(
        "--lines",
        type=int,
        default=4,
        help="Expected number of card rows per sheet (default: 4).",
    )
    parser.add_argument(
        "--alpha-threshold",
        type=int,
        default=128,
        help="Alpha cutoff [1..255] for card component detection (default: 128).",
    )
    parser.add_argument(
        "--min-area",
        type=int,
        default=10000,
        help="Minimum opaque pixel area for a connected component to count as a card (default: 10000).",
    )
    parser.add_argument(
        "--pad",
        type=int,
        default=0,
        help="Optional transparent margin in pixels added to all 4 sides of each card (default: 0).",
    )
    parser.add_argument(
        "--no-clean-mask",
        action="store_true",
        help="Disable connected-component dust masking around extracted cards.",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    if args.lines < 1:
        raise ValueError("--lines must be >= 1")
    if not (1 <= args.alpha_threshold <= 255):
        raise ValueError("--alpha-threshold must be between 1 and 255")
    if args.min_area < 1:
        raise ValueError("--min-area must be >= 1")
    if args.pad < 0:
        raise ValueError("--pad must be >= 0")

    input_path: Path = args.input.resolve()
    sheets = list(collect_input_sheets(input_path))
    if not sheets:
        print(f"No top-level .png sheets found in {input_path}", file=sys.stderr)
        return 1

    if args.output is not None:
        output_root = args.output.resolve()
    elif input_path.is_dir():
        output_root = input_path
    else:
        output_root = input_path.parent

    grand_total = 0
    for sheet in sheets:
        total, row_counts, (w_min, w_max), (h_min, h_max) = extract_sheet(
            sheet,
            output_root,
            lines=args.lines,
            alpha_threshold=args.alpha_threshold,
            min_area=args.min_area,
            pad=args.pad,
            clean_mask=not args.no_clean_mask,
        )
        grand_total += total
        print(
            f"{sheet.name:30s} cards={total:2d} lines={row_counts} "
            f"w=[{w_min}..{w_max}] h=[{h_min}..{h_max}]"
        )

    print(f"Done: extracted {grand_total} cards from {len(sheets)} sheets into {output_root}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
