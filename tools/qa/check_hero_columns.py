"""Validate HD hero sheets and optionally assemble a contact sheet."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageOps

ROOT = Path(__file__).resolve().parents[2]
ALPHA_CUTOFF = 64


def check_sheet(asset_id, asset, image):
    grid = asset["grid"]
    cell_w, cell_h = grid["cell"]
    mask = image.getchannel("A").point(lambda alpha: 255 if alpha >= ALPHA_CUTOFF else 0)
    directions = grid["dir_cols"]
    if set(directions.values()) != set(range(grid["cols"])):
        yield f"{asset_id}: each direction needs a distinct column"
        return

    def frame(col, row):
        x, y = col * cell_w, row * cell_h
        return mask.crop((x, y, x + cell_w, y + cell_h))

    for name, col in directions.items():
        bounds = [frame(col, row).getbbox() for row in range(grid["rows"])]
        if any(bound is None for bound in bounds):
            yield f"{asset_id}: {name} has a blank frame"
            continue
        centers = [(bound[0] + bound[2]) / 2 for bound in bounds]
        if max(centers) - min(centers) > cell_w * 0.05:
            yield f"{asset_id}: {name} shifts sideways between frames"
        if any(abs(bound[3] - asset["foot_y"]) > cell_h * 0.05 for bound in bounds):
            yield f"{asset_id}: {name} drifts away from the foot anchor"

    for row in range(grid["rows"]):
        left = frame(directions["left"], row)
        right = frame(directions["right"], row)
        if ImageChops.difference(left, right).getbbox() is None:
            yield f"{asset_id}: row {row + 1} repeats the left silhouette in the right column"
        reflected = ImageOps.mirror(left)
        overlap = ImageChops.multiply(reflected, right)
        union = ImageChops.lighter(reflected, right)
        if overlap.histogram()[255] < union.histogram()[255] * 0.75:
            yield f"{asset_id}: row {row + 1} has mismatched lateral silhouettes"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--preview", type=Path)
    args = parser.parse_args()
    assets = json.loads((ROOT / "assets/manifest.json").read_text(encoding="utf-8"))["assets"]
    heroes = [(aid, a) for aid, a in assets.items() if a["category"] == "hero" and "grid" in a]
    failures = []
    previews = []
    for asset_id, asset in heroes:
        with Image.open(ROOT / "assets" / asset["path"]) as image:
            failures.extend(check_sheet(asset_id, asset, image))
            if args.preview:
                previews.append(image.copy())
    if args.preview and previews:
        contact = Image.new("RGBA", (sum(image.width for image in previews), max(image.height for image in previews)), "#192831")
        x = 0
        for image in previews:
            contact.alpha_composite(image, (x, 0))
            x += image.width
        contact.save(args.preview)
    for failure in failures:
        print("HEROCOL FAIL:", failure)
    if not failures:
        print(f"HEROCOL PASS: {len(heroes)} sheets")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(main())
