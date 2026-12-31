# /// script
# requires-python = ">=3.11"
# dependencies = []
# ///
"""Validates all Gettext .po files under assets/locale/ against messages.pot.

Checks:
  - Valid .po syntax and UTF-8 encoding
  - Exact key set parity with messages.pot (zero missing, zero extra, zero empty)
  - Exact sequential %s / %d placeholder sequence parity (GDScript % does not support %1$s)
  - Valid Plural-Forms header and exact msgstr[0..nplurals-1] coverage on plural entries
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LOCALE_DIR = ROOT / "assets" / "locale"
POT_PATH = LOCALE_DIR / "messages.pot"

EXPECTED_LOCALES = [
    "en", "it", "ar", "bg", "ca", "zh_CN", "hr", "cs", "da", "nl",
    "et", "fi", "fr", "de", "el", "he", "hi", "hu", "is", "ja",
    "ko", "lv", "lt", "nb", "pl", "pt", "ro", "ru", "sk", "sl",
    "es", "sv", "tr", "uk", "vi", "zu",
]

FMT_RE = re.compile(r"%(?:%|[sd])")
BAD_POS_RE = re.compile(r"%\d+\$[sd]")
NPLURALS_RE = re.compile(r"nplurals\s*=\s*(\d+)")


def unescape_po(s: str) -> str:
    out: list[str] = []
    i = 0
    n = len(s)
    while i < n:
        ch = s[i]
        if ch == "\\" and i + 1 < n:
            nxt = s[i + 1]
            if nxt == "n":
                out.append("\n")
            elif nxt == "t":
                out.append("\t")
            elif nxt == '"':
                out.append('"')
            elif nxt == "\\":
                out.append("\\")
            else:
                out.append("\\" + nxt)
            i += 2
        else:
            out.append(ch)
            i += 1
    return "".join(out)


def parse_po(path: Path) -> tuple[dict[str, str], dict[str, dict]]:
    text = path.read_text(encoding="utf-8")
    entries: dict[str, dict] = {}
    header = ""
    cur: dict | None = None
    field: str | None = None
    plural_idx: int | None = None

    def flush() -> None:
        nonlocal header, cur
        if cur is None:
            return
        mid = cur["msgid"]
        if mid == "":
            header = cur["msgstr"]
        else:
            if mid in entries:
                raise ValueError(f"{path.name}: duplicate msgid '{mid}'")
            entries[mid] = cur
        cur = None

    for lineno, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line:
            flush()
            field = None
            plural_idx = None
            continue
        if line.startswith("#"):
            continue
        if line.startswith("msgid "):
            flush()
            cur = {"msgid": unescape_po(_extract_str(line[6:], path, lineno)), "msgid_plural": None, "msgstr": "", "msgstr_plural": {}}
            field = "msgid"
            plural_idx = None
        elif line.startswith("msgid_plural "):
            if cur is None:
                raise ValueError(f"{path.name}:{lineno}: msgid_plural without msgid")
            cur["msgid_plural"] = unescape_po(_extract_str(line[13:], path, lineno))
            field = "msgid_plural"
            plural_idx = None
        elif line.startswith("msgstr["):
            if cur is None:
                raise ValueError(f"{path.name}:{lineno}: msgstr[n] without msgid")
            m = re.match(r"msgstr\[(\d+)\]\s+(.*)", line)
            if not m:
                raise ValueError(f"{path.name}:{lineno}: malformed msgstr[n]")
            plural_idx = int(m.group(1))
            cur["msgstr_plural"][plural_idx] = unescape_po(_extract_str(m.group(2), path, lineno))
            field = "msgstr_plural"
        elif line.startswith("msgstr "):
            if cur is None:
                raise ValueError(f"{path.name}:{lineno}: msgstr without msgid")
            cur["msgstr"] = unescape_po(_extract_str(line[7:], path, lineno))
            field = "msgstr"
            plural_idx = None
        elif line.startswith('"'):
            val = unescape_po(_extract_str(line, path, lineno))
            if cur is None or field is None:
                raise ValueError(f"{path.name}:{lineno}: stray string literal")
            if field == "msgstr_plural" and plural_idx is not None:
                cur["msgstr_plural"][plural_idx] += val
            elif field in ("msgid", "msgid_plural", "msgstr"):
                cur[field] += val
        else:
            raise ValueError(f"{path.name}:{lineno}: unexpected line '{line}'")
    flush()

    hdr_map: dict[str, str] = {}
    for hline in header.splitlines():
        if ":" in hline:
            k, v = hline.split(":", 1)
            hdr_map[k.strip()] = v.strip()
    return hdr_map, entries


def _extract_str(part: str, path: Path, lineno: int) -> str:
    s = part.strip()
    if len(s) < 2 or not s.startswith('"') or not s.endswith('"'):
        raise ValueError(f"{path.name}:{lineno}: invalid quoted string '{s}'")
    return s[1:-1]


def placeholders(s: str) -> list[str]:
    return [m for m in FMT_RE.findall(s) if m != "%%"]


def generate_pot_from_en() -> None:
    en_path = LOCALE_DIR / "en.po"
    en = en_path.read_text(encoding="utf-8")
    pot = re.sub(r'^msgstr "(?!").*"$', 'msgstr ""', en, flags=re.M)
    pot = re.sub(r'^(msgstr\[\d+\]) ".*"$', r'\1 ""', pot, flags=re.M)
    pot = pot.replace('"Language: en\\n"', '"Language: \\n"')
    POT_PATH.write_text(pot, encoding="utf-8")
    print(f"Generated {POT_PATH.relative_to(ROOT)} from en.po")


def scan_src_keys() -> set[str]:
    keys: set[str] = set()
    lit_re = re.compile(r'Locales\.t\(\s*"([A-Z0-9_]+)"\s*\)')
    pl_re = re.compile(r'Locales\.tn\(\s*"([A-Z0-9_]+)"\s*,\s*"([A-Z0-9_]+)"')
    for gd in (ROOT / "src").rglob("*.gd"):
        txt = gd.read_text(encoding="utf-8")
        keys.update(lit_re.findall(txt))
        for sing, _plur in pl_re.findall(txt):
            keys.add(sing)
    return keys


def main() -> int:
    if "--update-pot" in sys.argv:
        generate_pot_from_en()
    if not POT_PATH.exists():
        print(f"ERROR: missing template {POT_PATH}")
        return 1

    _, pot = parse_po(POT_PATH)
    en_path = LOCALE_DIR / "en.po"
    if not en_path.exists():
        print(f"ERROR: missing baseline {en_path}")
        return 1
    _, en_entries = parse_po(en_path)

    errors: list[str] = []
    for k in sorted(scan_src_keys()):
        if k not in pot:
            errors.append(f"src/ references key '{k}' missing from messages.pot")
    allow_partial = "--partial" in sys.argv
    po_files = sorted(LOCALE_DIR.glob("*.po"))
    found_codes = [p.stem for p in po_files]

    if not allow_partial:
        missing_files = [c for c in EXPECTED_LOCALES if c not in found_codes]
        extra_files = [c for c in found_codes if c not in EXPECTED_LOCALES]
        if missing_files:
            errors.append(f"Missing locale files ({len(missing_files)}): {', '.join(missing_files)}")
        if extra_files:
            errors.append(f"Unexpected locale files ({len(extra_files)}): {', '.join(extra_files)}")

    for po_path in po_files:
        try:
            hdr, entries = parse_po(po_path)
        except Exception as exc:
            errors.append(str(exc))
            continue

        code = po_path.stem
        pf = hdr.get("Plural-Forms", "")
        m_np = NPLURALS_RE.search(pf)
        if not m_np:
            errors.append(f"{po_path.name}: missing or invalid Plural-Forms header")
            nplurals = 2
        else:
            nplurals = int(m_np.group(1))

        missing_keys = [k for k in pot if k not in entries]
        extra_keys = [k for k in entries if k not in pot]
        if missing_keys:
            errors.append(f"{po_path.name}: missing {len(missing_keys)} key(s): {', '.join(missing_keys[:8])}")
        if extra_keys:
            errors.append(f"{po_path.name}: extra {len(extra_keys)} key(s): {', '.join(extra_keys[:8])}")

        for key, pot_entry in pot.items():
            if key not in entries:
                continue
            ent = entries[key]
            en_ent = en_entries.get(key, pot_entry)
            if pot_entry["msgid_plural"] is not None:
                if ent["msgid_plural"] != pot_entry["msgid_plural"]:
                    errors.append(f"{po_path.name}: key '{key}' msgid_plural mismatch")
                expected_ph = placeholders(en_ent["msgstr_plural"].get(0, ""))
                for idx in range(nplurals):
                    val = ent["msgstr_plural"].get(idx, "")
                    if not val.strip():
                        errors.append(f"{po_path.name}: key '{key}' msgstr[{idx}] is empty")
                        continue
                    if BAD_POS_RE.search(val):
                        errors.append(f"{po_path.name}: key '{key}' msgstr[{idx}] uses unsupported positional %n$s")
                    got_ph = placeholders(val)
                    if got_ph != expected_ph:
                        errors.append(f"{po_path.name}: key '{key}' msgstr[{idx}] placeholders {got_ph} != {expected_ph}")
            else:
                val = ent["msgstr"]
                if not val.strip():
                    errors.append(f"{po_path.name}: key '{key}' is empty")
                    continue
                if BAD_POS_RE.search(val):
                    errors.append(f"{po_path.name}: key '{key}' uses unsupported positional %n$s")
                expected_ph = placeholders(en_ent["msgstr"])
                got_ph = placeholders(val)
                if got_ph != expected_ph:
                    errors.append(f"{po_path.name}: key '{key}' placeholders {got_ph} != {expected_ph}")

    if errors:
        print(f"VALIDATION FAILED ({len(errors)} error(s) across {len(po_files)} .po files):")
        for err in errors[:60]:
            print(f"  - {err}")
        if len(errors) > 60:
            print(f"  ... and {len(errors) - 60} more")
        return 1

    print(f"OK: {len(po_files)} .po file(s), {len(pot)} keys each — 100% coverage & placeholder parity.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
