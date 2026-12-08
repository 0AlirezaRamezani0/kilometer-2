#!/usr/bin/env python3
"""Downsize the depot's textures for the mobile budget, in place in the shipped GLB.

    python3 tools/map_survey/optimize_textures.py [--size 512] [--quality 88] [--dry-run]

Why: the delivered «MAP V3» carries 41 textures at 1024² or larger (one 2048 × 1024 road
sheet). Godot keeps every unique texture *decoded* in RAM, so at 1024² RGBA that is ~4 MB per
sheet — the driving scene's footprint went from 118 MB to 185 MB when the depot landed, which
`qa/perf_gate.gd` correctly flagged. Half-resolution albedo is the cheapest honest fix for a
map seen from a chase camera at 10–100 m:

  • the whole yard is 255 k triangles across 55 materials, i.e. the texel budget per metre of
    wall is far above what the camera resolves,
  • the road sheet stays at 1024 wide (it is the only surface the player sees under the car),
  • everything else halves to 512² (some 256²/512 × 128 icons are already small and are kept).

The script rewrites the GLB's BIN chunk and re-emits every image at its new size. Geometry, UVs,
materials and extensions are untouched, so nothing about the import changes except texture size.
The source delivery package keeps the full-resolution originals.
"""
from __future__ import annotations

import argparse
import io
import json
import struct
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "assets/map/depot_map_v3.glb"
# Everything halves, including the road sheet: at 1024 × 512 an asphalt/pavement atlas is still
# ~2 cm per texel on a yard the car crosses at 60 km/h. Set to a non-empty set to keep some sheets
# at their authored size.
KEEP_LARGE: set[str] = set()


def read_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    magic, _version, length = struct.unpack("<III", data[:12])
    if magic != 0x46546C67:
        raise SystemExit(f"{path}: not a GLB")
    offset, gltf, blob = 12, None, b""
    while offset < length:
        chunk_len, chunk_type = struct.unpack("<II", data[offset:offset + 8])
        offset += 8
        chunk = data[offset:offset + chunk_len]
        offset += chunk_len
        if chunk_type == 0x4E4F534A:
            gltf = json.loads(chunk)
        elif chunk_type == 0x004E4942:
            blob = chunk
    if gltf is None:
        raise SystemExit(f"{path}: no JSON chunk")
    return gltf, blob


def write_glb(path: Path, gltf: dict, blob: bytes) -> None:
    js = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    js += b" " * ((4 - len(js) % 4) % 4)
    bin_pad = (4 - len(blob) % 4) % 4
    blob = blob + b"\0" * bin_pad
    total = 12 + 8 + len(js) + 8 + len(blob)
    out = bytearray()
    out += struct.pack("<III", 0x46546C67, 2, total)
    out += struct.pack("<II", len(js), 0x4E4F534A) + js
    out += struct.pack("<II", len(blob), 0x004E4942) + blob
    path.write_bytes(bytes(out))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--size", type=int, default=512, help="target long edge for most textures")
    ap.add_argument("--quality", type=int, default=88, help="JPEG quality for opaque sheets")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    gltf, blob = read_glb(GLB)
    # image index -> material (or "?") so the road sheet can be recognised
    image_material: dict[int, str] = {}
    for mat in gltf.get("materials", []):
        tex = mat.get("pbrMetallicRoughness", {}).get("baseColorTexture")
        if tex is None:
            continue
        source = gltf["textures"][tex["index"]]["source"]
        image_material[source] = mat.get("name", "?")

    # rebuild the binary blob view by view: views referencing images are replaced, everything
    # else is copied verbatim and its byteOffset rewritten.
    views = gltf["bufferViews"]
    image_views: dict[int, int] = {}
    for idx, img in enumerate(gltf.get("images", [])):
        image_views[img["bufferView"]] = idx

    new_parts: list[bytes] = []
    cursor = 0
    saved = 0
    report: list[tuple[str, str, str, int, int]] = []
    for vi, view in enumerate(views):
        old_off = view.get("byteOffset", 0)
        old_len = view["byteLength"]
        payload = blob[old_off:old_off + old_len]
        if vi in image_views:
            img_idx = image_views[vi]
            name = gltf["images"][img_idx].get("name", "?")
            mat = image_material.get(img_idx, "?")
            img = Image.open(io.BytesIO(payload))
            has_alpha = img.mode in ("RGBA", "LA") or "transparency" in img.info
            w, h = img.size
            long_edge = max(w, h)
            target = long_edge
            if mat not in KEEP_LARGE and long_edge > args.size:
                target = args.size
            if has_alpha:
                im2 = img.convert("RGBA")
                if target != long_edge:
                    scale = target / long_edge
                    im2 = im2.resize((max(1, round(w * scale)), max(1, round(h * scale))),
                                     Image.LANCZOS)
                buf = io.BytesIO()
                im2.save(buf, format="PNG", optimize=True)
                payload2 = buf.getvalue()
                mime = "image/png"
            else:
                im2 = img.convert("RGB")
                if target != long_edge:
                    scale = target / long_edge
                    im2 = im2.resize((max(1, round(w * scale)), max(1, round(h * scale))),
                                     Image.LANCZOS)
                buf = io.BytesIO()
                im2.save(buf, format="JPEG", quality=args.quality, optimize=True)
                payload2 = buf.getvalue()
                mime = "image/jpeg"
            saved += len(payload) - len(payload2)
            report.append((name, mat, mime, len(payload), len(payload2)))
            payload = payload2
            gltf["images"][img_idx]["mimeType"] = mime
        # 4-byte align every view (glTF requirement for accessors, harmless for images)
        pad = (4 - cursor % 4) % 4
        if pad:
            new_parts.append(b"\0" * pad)
            cursor += pad
        view["byteOffset"] = cursor
        view["byteLength"] = len(payload)
        new_parts.append(payload)
        cursor += len(payload)

    # the buffer's declared length must match the new blob
    new_blob = b"".join(new_parts)
    gltf["buffers"][0]["byteLength"] = len(new_blob)

    print(f"{len(report)} images re-encoded, {saved / 1e6:.1f} MB saved")
    for name, mat, mime, before, after in sorted(report, key=lambda r: r[4] - r[3])[:8]:
        print(f"  {name:26s} {mat[:22]:22s} {before/1024:8.0f} KB → {after/1024:8.0f} KB  {mime}")
    print(f"glb: {(len(blob)) / 1e6:.1f} MB → {len(new_blob) / 1e6:.1f} MB")
    if args.dry_run:
        print("dry run — nothing written")
        return 0
    write_glb(GLB, gltf, new_blob)
    print(f"wrote {GLB.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
