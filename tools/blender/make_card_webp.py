"""Crop a Blender car still to the car and write the 800x500 rail card as WebP.

The studio stills are composed for a full-size view, with the air a poster wants around
the car. A rail card is ~240 px wide, so the same car shrinks into a dark rectangle and
reads as "low quality" even though the render is clean. This step finds the car in the
still (everything that differs from the four-corner backdrop colour), crops to it with a
margin, forces the 16:10 card aspect and resizes with Lanczos.

    python3 tools/blender/make_card_webp.py <stills dir> <out dir> [slug|all]
"""

import os
import sys

from PIL import Image, ImageEnhance

SLUGS = ["pride", "tara", "megan", "pride132", "quick", "samand"]
CARD = (800, 500)


def crop_to_car(path: str, margin: float = 0.16, bright: float = 1.10,
                contrast: float = 1.05) -> Image.Image:
    im = Image.open(path).convert("RGB")
    w, h = im.size
    px = im.load()
    # The backdrop is a smooth gradient, so the four corners bracket its colour well enough
    # to separate car + shadow from background.
    ref = [px[4, 4], px[w - 5, 4], px[4, h - 5], px[w - 5, h - 5]]
    ref = tuple(sum(c[i] for c in ref) // len(ref) for i in range(3))
    small = im.resize((w // 4, h // 4), Image.BILINEAR)
    sp = small.load()
    xs, ys = [], []
    for y in range(small.height):
        for x in range(small.width):
            r, g, b = sp[x, y]
            if abs(r - ref[0]) + abs(g - ref[1]) + abs(b - ref[2]) > 34:
                xs.append(x)
                ys.append(y)
    if not xs:
        return im.resize(CARD, Image.LANCZOS)
    lo_x, hi_x = min(xs) * 4, (max(xs) + 1) * 4
    lo_y, hi_y = min(ys) * 4, (max(ys) + 1) * 4
    box_w = (hi_x - lo_x) * (1 + margin * 2)
    box_h = (hi_y - lo_y) * (1 + margin)
    cx, cy = (lo_x + hi_x) / 2, (lo_y + hi_y) / 2 - box_h * 0.04
    aspect = CARD[0] / CARD[1]
    if box_w / box_h < aspect:
        box_w = box_h * aspect
    else:
        box_h = box_w / aspect
    box = (int(cx - box_w / 2), int(cy - box_h / 2), int(cx + box_w / 2), int(cy + box_h / 2))
    box = (max(0, box[0]), max(0, box[1]), min(w, box[2]), min(h, box[3]))
    out = im.crop(box).resize(CARD, Image.LANCZOS)
    out = ImageEnhance.Brightness(out).enhance(bright)
    return ImageEnhance.Contrast(out).enhance(contrast)


def main() -> None:
    src = sys.argv[1] if len(sys.argv) > 1 else "/tmp/k2cards"
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "assets/ui/vehicle_cards"
    want = sys.argv[3] if len(sys.argv) > 3 else "all"
    slugs = SLUGS if want == "all" else [want]
    for slug in slugs:
        path = os.path.join(src, slug + ".png")
        if not os.path.exists(path):
            print("  missing", path)
            continue
        dst = os.path.join(out_dir, "card_%s.webp" % slug)
        crop_to_car(path).save(dst, "WEBP", quality=91, method=6)
        print("  %-30s %4d KB" % (dst, os.path.getsize(dst) // 1024))


if __name__ == "__main__":
    main()
