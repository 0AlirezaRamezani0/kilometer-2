"""Kilometer 2 — composes the replacement-car UI art from the Blender studio stills.

Inputs:  /tmp/k2cards/{dena_plus,pars_tu5,206_sd}.png  (1600x1000 Cycles stills)
Outputs (into the live source tree):
  assets/ui/vehicle_cards/card_<slug>.webp      800x500 rail cards
  assets/ui/vehicle_thumbs/thumb_<slug>.png     800x500 fallback thumbnails
  assets/ui/loading/plate_<slug>.png            1600x900 loading plates
  assets/ui/loading/plate_<slug>_portrait.png   900x1600 portrait plates
  assets/ui/loading/plate_intro.png             1600x900 three-car intro plate
  assets/ui/loading/plate_intro_portrait.png    900x1600 portrait intro

All of it is built from the SAME studio stills the rail cards come from, so the
menu, the loading screens and the intro share one render language.

    python3 tools/blender/make_replacement_plates.py
"""

import os
import sys

import json

from PIL import Image, ImageEnhance

SRC = sys.argv[1] if len(sys.argv) > 1 else "/tmp/k2cards"
SLUGS = ["dena_plus", "pars_tu5", "206_sd"]


def _sidecar_bbox(slug: str):
    """The renderer writes the exact projected car bbox; the gradient world
    defeats corner-difference detection, so the sidecar is the primary source."""
    path = os.path.join(SRC, slug + ".bbox.json")
    if os.path.exists(path):
        with open(path) as f:
            box = json.load(f)["car"]
        return tuple(int(round(v)) for v in box)
    return None
CARD = (800, 500)
PLATE = (1600, 900)
PLATE_PORTRAIT = (900, 1600)


def car_bbox(im: Image.Image, threshold: int = 34):
    w, h = im.size
    px = im.load()
    ref = [px[4, 4], px[w - 5, 4], px[4, h - 5], px[w - 5, h - 5]]
    ref = tuple(sum(c[i] for c in ref) // len(ref) for i in range(3))
    small = im.resize((w // 4, h // 4), Image.BILINEAR)
    sp = small.load()
    xs, ys = [], []
    for y in range(small.height):
        for x in range(small.width):
            r, g, b = sp[x, y]
            if abs(r - ref[0]) + abs(g - ref[1]) + abs(b - ref[2]) > threshold:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return min(xs) * 4, min(ys) * 4, (max(xs) + 1) * 4, (max(ys) + 1) * 4


def crop_to_car(path: str, margin: float = 0.16, bright: float = 1.27,
                contrast: float = 1.06) -> Image.Image:
    im = Image.open(path).convert("RGB")
    slug = os.path.splitext(os.path.basename(path))[0]
    bbox = _sidecar_bbox(slug) or car_bbox(im)
    if bbox is None:
        return im.resize(CARD, Image.LANCZOS)
    lo_x, lo_y, hi_x, hi_y = bbox
    box_w = (hi_x - lo_x) * (1 + margin * 2)
    box_h = (hi_y - lo_y) * (1 + margin)
    cx, cy = (lo_x + hi_x) / 2, (lo_y + hi_y) / 2 - box_h * 0.04
    aspect = CARD[0] / CARD[1]
    if box_w / box_h < aspect:
        box_w = box_h * aspect
    else:
        box_h = box_w / aspect
    w, h = im.size
    box = (int(cx - box_w / 2), int(cy - box_h / 2), int(cx + box_w / 2), int(cy + box_h / 2))
    box = (max(0, box[0]), max(0, box[1]), min(w, box[2]), min(h, box[3]))
    out = im.crop(box).resize(CARD, Image.LANCZOS)
    out = ImageEnhance.Brightness(out).enhance(bright)
    return ImageEnhance.Contrast(out).enhance(contrast)


def _top_shade(size, top_alpha: float = 0.55, bottom_alpha: float = 0.10) -> Image.Image:
    w, h = size
    shade = Image.new("L", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        shade.putpixel((0, y), int(255 * (top_alpha + (bottom_alpha - top_alpha) * t)))
    return shade.resize((w, h))


def _vgrad(size, top=(20, 22, 27), bottom=(8, 9, 11)) -> Image.Image:
    w, h = size
    grad = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / max(1, h - 1)
        grad.putpixel((0, y), tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return grad.resize((w, h))


def car_sticker(still: Image.Image, scale_w: int, margin: float = 0.10,
                bbox=None) -> Image.Image:
    if bbox is None:
        bbox = car_bbox(still)
    if bbox is None:
        return still.resize((scale_w, int(scale_w * still.height / still.width)), Image.LANCZOS)
    lo_x, lo_y, hi_x, hi_y = bbox
    box_w = (hi_x - lo_x) * (1 + margin * 2)
    box_h = (hi_y - lo_y) * (1 + margin)
    cx, cy = (lo_x + hi_x) / 2, (lo_y + hi_y) / 2
    w, h = still.size
    box = (int(cx - box_w / 2), int(cy - box_h / 2), int(cx + box_w / 2), int(cy + box_h / 2))
    box = (max(0, box[0]), max(0, box[1]), min(w, box[2]), min(h, box[3]))
    crop = still.crop(box)
    out_h = int(scale_w * crop.height / crop.width)
    return crop.resize((scale_w, out_h), Image.LANCZOS)


def main() -> None:
    stills = {}
    fronts = {}
    for slug in SLUGS:
        path = os.path.join(SRC, slug + ".png")
        if not os.path.exists(path):
            raise SystemExit("missing still: %s" % path)
        stills[slug] = Image.open(path).convert("RGB")
        fpath = os.path.join(SRC, slug + "_front.png")
        if os.path.exists(fpath):
            fronts[slug] = Image.open(fpath).convert("RGB")

    os.makedirs("assets/ui/vehicle_cards", exist_ok=True)
    os.makedirs("assets/ui/vehicle_thumbs", exist_ok=True)
    os.makedirs("assets/ui/loading", exist_ok=True)

    for slug, still in stills.items():
        # Rail card + fallback thumb, same crop as the official card maker.
        still_box = _sidecar_bbox(slug)
        card = crop_to_car(os.path.join(SRC, slug + ".png"))
        card.save("assets/ui/vehicle_cards/card_%s.webp" % slug, "WEBP", quality=91, method=6)
        card.save("assets/ui/vehicle_thumbs/thumb_%s.png" % slug, "PNG")

        # Landscape loading plate: the full-bleed studio still, cropped to 16:9
        # and shaded toward the loading-screen tone (dark at the top).
        w, h = still.size
        top = max(0, (h - PLATE[1]) // 2)
        plate = still.crop((0, top, w, top + PLATE[1])).resize(PLATE, Image.LANCZOS)
        plate = Image.composite(
            Image.new("RGB", PLATE, (6, 7, 9)), plate, _top_shade(PLATE))
        plate.save("assets/ui/loading/plate_%s.png" % slug, "PNG")

        # Portrait loading plate: a head-on studio still of the car, sized like
        # the original cars' portrait plates (~95% width, lower-centre placement).
        pp = _vgrad(PLATE_PORTRAIT, (24, 26, 31), (10, 11, 13))
        src = fronts.get(slug)
        if src is None:
            src = still
            fbox = still_box
        else:
            fbox = _sidecar_bbox(slug + "_front") or car_bbox(src)
        sticker = car_sticker(src, 855, margin=0.03, bbox=fbox)
        x = (PLATE_PORTRAIT[0] - sticker.width) // 2
        y = int(PLATE_PORTRAIT[1] * 0.66 - sticker.height / 2)
        pp.paste(sticker, (x, y), None)
        pp = Image.composite(
            Image.new("RGB", PLATE_PORTRAIT, (6, 7, 9)), pp,
            _top_shade(PLATE_PORTRAIT, 0.45, 0.05))
        pp.save("assets/ui/loading/plate_%s_portrait.png" % slug, "PNG")
        print("  done", slug)

    # Intro plate: a single hero car, full-bleed like the original three cars'
    # plates (the previous three-car line-up read small and dark). The flagship
    # Dena still, mirrored so the intro sits opposite the per-car plate.
    hero = stills[SLUGS[0]]
    w, h = hero.size
    top = max(0, (h - PLATE[1]) // 2)
    intro = hero.crop((0, top, w, top + PLATE[1])).resize(PLATE, Image.LANCZOS)
    intro = intro.transpose(Image.FLIP_LEFT_RIGHT)
    intro = ImageEnhance.Brightness(intro).enhance(1.05)
    intro = Image.composite(Image.new("RGB", PLATE, (6, 7, 9)), intro, _top_shade(PLATE, 0.45, 0.08))
    intro.save("assets/ui/loading/plate_intro.png", "PNG")

    ip = _vgrad(PLATE_PORTRAIT, (24, 26, 31), (10, 11, 13))
    hero_src = fronts.get(SLUGS[0], stills[SLUGS[0]])
    hero_box = _sidecar_bbox(SLUGS[0] + "_front") or _sidecar_bbox(SLUGS[0])
    hero_st = car_sticker(hero_src, 855, margin=0.03, bbox=hero_box)
    x = (PLATE_PORTRAIT[0] - hero_st.width) // 2
    y = int(PLATE_PORTRAIT[1] * 0.46 - hero_st.height / 2)
    ip.paste(hero_st, (x, y), None)
    ip = Image.composite(
        Image.new("RGB", PLATE_PORTRAIT, (6, 7, 9)), ip, _top_shade(PLATE_PORTRAIT, 0.45, 0.05))
    ip.save("assets/ui/loading/plate_intro_portrait.png", "PNG")
    print("intro plates done")


if __name__ == "__main__":
    main()
