# /// script
# requires-python = ">=3.10"
# ///
"""Install resized regional card decks from `decks/deck-*-resized/` into `assets/decks/`.

Maps `suit_<s>/card_<r:02d>.png` (s=1..4, r=1..10) to `card_<((s-1)*10+r):02d>.png`
and copies `back.png` and `suit_1..4.png` from each deck's existing regional base
folder under `assets/decks/`.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import shutil

DECK_MAPPINGS: tuple[tuple[str, str, str], ...] = (
    ("deck-napoletane-resized", "napoletane", "napoletane"),
    ("deck-piacentine-resized", "piacentine", "piacentine"),
    ("deck-trevisane-resized", "trevisane", "triestine"),
    ("deck-bergamasche-resized", "bergamasche", "bergamasche"),
    ("deck-bresciane-resized", "bresciane", "bresciane"),
    ("deck-trentine-resized", "trentine", "trentine"),
    ("deck-triestine-resized", "triestine", "triestine"),
    ("deck-primiera-bolognese-resized", "primiera_bolognese", "primiera_bolognese"),
    ("deck-sarde-resized", "sarde", "sarde"),
    ("deck-milanesi-resized", "milanesi", "milanesi"),
)


def install_deck(
    decks_root: Path,
    assets_decks_root: Path,
    src_folder: str,
    target_id: str,
    base_id: str,
) -> int:
    """Install one deck (40 faces + back + 4 suit icons = 45 PNGs) and return count."""
    src_dir = decks_root / src_folder
    if not src_dir.is_dir():
        raise FileNotFoundError(f"Source resized deck directory not found: {src_dir}")

    base_dir = assets_decks_root / base_id
    if not base_dir.is_dir():
        raise FileNotFoundError(f"Base deck directory not found: {base_dir}")

    target_dir = assets_decks_root / target_id
    target_dir.mkdir(parents=True, exist_ok=True)

    copied = 0
    for suit in range(1, 5):
        for rank in range(1, 11):
            src_card = src_dir / f"suit_{suit}" / f"card_{rank:02d}.png"
            if not src_card.is_file():
                raise FileNotFoundError(f"Missing source card: {src_card}")
            card_id = (suit - 1) * 10 + rank
            dst_card = target_dir / f"card_{card_id:02d}.png"
            shutil.copy2(src_card, dst_card)
            copied += 1

    src_back = base_dir / "back.png"
    if not src_back.is_file():
        raise FileNotFoundError(f"Missing base back image: {src_back}")
    dst_back = target_dir / "back.png"
    if src_back.resolve() != dst_back.resolve():
        shutil.copy2(src_back, dst_back)
    copied += 1

    for suit in range(1, 5):
        src_suit = base_dir / f"suit_{suit}.png"
        if not src_suit.is_file():
            raise FileNotFoundError(f"Missing base suit icon: {src_suit}")
        dst_suit = target_dir / f"suit_{suit}.png"
        if src_suit.resolve() != dst_suit.resolve():
            shutil.copy2(src_suit, dst_suit)
        copied += 1

    if copied != 45:
        raise RuntimeError(f"{target_id}: expected 45 files installed, got {copied}")
    return copied


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    parser = argparse.ArgumentParser(
        description="Install resized decks from decks/deck-*-resized into assets/decks/."
    )
    parser.add_argument(
        "--decks-root",
        type=Path,
        default=repo_root / "decks",
        help="Path containing deck-*-resized folders (default: <repo>/decks).",
    )
    parser.add_argument(
        "--assets-decks",
        type=Path,
        default=repo_root / "assets" / "decks",
        help="Target assets/decks folder (default: <repo>/assets/decks).",
    )
    args = parser.parse_args()

    decks_root = args.decks_root.resolve()
    assets_decks_root = args.assets_decks.resolve()

    grand_total = 0
    for src_folder, target_id, base_id in DECK_MAPPINGS:
        count = install_deck(decks_root, assets_decks_root, src_folder, target_id, base_id)
        grand_total += count
        print(f"{src_folder:32s} -> {target_id:20s} (base={base_id:12s}) files={count}")

    print(f"Done: installed {grand_total} PNG files across {len(DECK_MAPPINGS)} decks")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
