"""Build or validate the bundled BuTui Serif SC glyph subset."""
import argparse
import os
from pathlib import Path
import re

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[1]
FONT = ROOT / "fonts" / "BuTuiSerifSC.ttf"
SKIP = {".git", ".godot", "build", "_shots", "addons", "tools", "tests"}
BASE = (
    "".join(chr(c) for c in range(0x20, 0x7F))
    + "　、。〈〉《》「」『』【】〔〕！？：；，．·…—～＋（）％"
)
# Symbols from Godot's platform font / broad Unicode fallback.
SYSTEM_SYMBOLS = set("⚠⬛🟢✅⛔🎵🔥💥⚡️↔⇄◀▶➤")


def collect_chars():
    chars = set(BASE)
    for root, dirs, files in os.walk(ROOT):
        dirs[:] = [directory for directory in dirs if directory not in SKIP]
        for name in files:
            path = Path(root) / name
            if path.suffix not in {".gd", ".tscn", ".tres"} and path.parent != ROOT / "data":
                continue
            text = path.read_text(encoding="utf-8-sig")
            if path.suffix == ".gd":
                text = re.sub(r'"(?:\\.|[^"\\])*"|#[^\n]*', lambda match: match[0] if match[0].startswith('"') else "", text)
            chars.update(c for c in text if c.isprintable())
    return chars


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    parser.add_argument("--source", type=Path,
                        default=Path(os.environ.get("WINDIR", "C:/Windows")) / "Fonts" / "NotoSerifSC-VF.ttf")
    args = parser.parse_args()
    chars = collect_chars()

    if not args.check:
        with TTFont(args.source) as font:
            if "fvar" in font:
                instantiateVariableFont(font, {"wght": 400}, inplace=True)
            fonts = subset.Subsetter()
            fonts.populate(text="".join(sorted(chars)))
            fonts.subset(font)
            for record in font["name"].names:
                names = {1: "BuTui Serif SC", 2: "Regular", 3: "BuTui Serif SC Regular",
                         4: "BuTui Serif SC Regular", 6: "BuTuiSerifSC-Regular",
                         16: "BuTui Serif SC", 17: "Regular"}
                if record.nameID in names:
                    record.string = names[record.nameID].encode(record.getEncoding())
            font.save(FONT)

    with TTFont(FONT) as font:
        available = set(font.getBestCmap())
    missing = sorted(c for c in chars - SYSTEM_SYMBOLS if ord(c) not in available)
    if missing:
        print("SUBSET FAIL:", "".join(missing))
        return 1
    print("SUBSET PASS: %d glyphs, %.1f KiB" % (len(available), FONT.stat().st_size / 1024))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
