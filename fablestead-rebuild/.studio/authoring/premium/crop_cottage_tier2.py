#!/usr/bin/env python3
"""Technical alpha-crop/import preparation for the one original cottage tier pilot.
The input is generated artwork derived from the project's original cottage.
No artwork is synthesized or recolored here; original source stays archived.
"""
import hashlib
import json
from pathlib import Path
import argparse
from PIL import Image

parser = argparse.ArgumentParser()
parser.add_argument("source", type=Path)
parser.add_argument("--project", type=Path, default=Path(__file__).resolve().parents[3])
args = parser.parse_args()
root = args.project
art = root / "assets" / "lookdev"
source = args.source
sha = lambda f: hashlib.sha256(f.read_bytes()).hexdigest()
im = Image.open(source).convert("RGBA")
im.putalpha(im.getchannel("A").point(lambda a: 0 if a <= 3 else a))
bounds = im.getchannel("A").getbbox()
if bounds is None:
    raise SystemExit("Input has no visible artwork")
asset = im.crop(bounds)
asset.thumbnail((900, 900), Image.Resampling.LANCZOS)
asset.putalpha(asset.getchannel("A").point(lambda a: 0 if a <= 3 else a))
asset = asset.crop(asset.getchannel("A").getbbox())
out = Image.new("RGBA", (asset.width + 4, asset.height + 4))
out.paste(asset, (2, 2))
dst = art / "house_tier2.png"
out.save(dst, optimize=True)
record = {
    "status": "one bounded original lookdev Tier 2 cottage pilot; owner exact in-game art approval pending",
    "asset": {
        "path": "assets/lookdev/house_tier2.png",
        "sha256": sha(dst),
        "source_render_sha256": sha(source),
        "base_house_sha256": sha(art / "house.png"),
        "source": "original generated art from the game's exact existing original premium cottage reference; no proprietary franchise art",
        "source_size": list(im.size),
        "source_alpha_bbox": list(bounds),
        "alpha_bbox": list(out.getchannel("A").getbbox()),
        "size": list(out.size),
        "pivot": [0.5, 1.0 - 2.0 / out.height],
        "transparent_noise_floor": 3,
        "resize_method": "Pillow Lanczos max 900 pix; exact alpha crop + 2px transparent padding",
        "footprint": [2, 2],
        "level": 2,
    },
}
(art / "cottage_tier2_manifest.json").write_text(json.dumps(record, indent=2) + "\n")
print(record["asset"]["sha256"])
