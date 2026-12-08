#!/usr/bin/env python3
"""Survey «MAP V3» (the depot) into the two plans the game needs at runtime.

    python3 tools/map_survey/survey.py            # writes assets/map/{ground,obstacles}.json
    python3 tools/map_survey/survey.py --preview  # also writes /tmp/map_survey_preview.png

Why a survey at all: the shipped GLB is one merged mesh with 61 primitives and 255,306
triangles. Godot's glTF importer brings that in as a MeshInstance3D and nothing else — no
collision — and handing a 255k-triangle trimesh to Jolt for a static body is exactly the sort of
thing that costs a phone its frame budget. So the art is surveyed offline, once, into:

  obstacles.json  axis-aligned boxes (meters, world space) covering everything in the yard the
                  car must not drive through, decomposed greedily from a 1 m occupancy grid.
                  Coarse boxes cost a phone nothing: a few hundred static box shapes instead of
                  a quarter of a million triangles.
  ground.json     the flat drive surface: the yard plane's height and the surveyed clear spawn
                  point (widest obstacle-free patch on the depot's own road network).

Coordinates are WORLD space, i.e. the map's own glTF space with the `MapModel` offset applied
(the scene file lifts the art by +11.5 m so the yard plane lands on y = 0).

The GLB is parsed directly (no Blender, no trimesh): only POSITION/indices are needed, and the
file has no Draco/meshopt extensions by design.
"""
from __future__ import annotations

import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
GLB = ROOT / "assets/map/depot_map_v3.glb"
OUT_DIR = ROOT / "assets/map"

# The art sits 11.5 m below the world origin in glTF space; the scene file lifts it back up.
MAP_LIFT = 11.5
# Surfaces that are *ground*: the seamless yard asphalt and the road ribbon (asphalt + pavement).
GROUND_MATERIALS = {"Seamless_asphalt_v1", "Road_with_pavements_v1"}
# Flat decals / paint on the ground and overhead wiring: neither is a wall.
DECAL_MATERIALS = {"Atlas"}
# Anything this close to the yard plane is trim (kerbs, door thresholds), not a wall.
MIN_OBSTACLE_HEIGHT = 0.35
GRID = 1.0          # meters per cell for the obstacle raster
ROAD_GRID = 0.5     # meters per cell for the spawn survey
PAD = 0             # no padding: the boxes are the art

COMPONENT_FORMAT = {5120: ("b", 1), 5121: ("B", 1), 5122: ("h", 2), 5123: ("H", 2), 5125: ("I", 4), 5126: ("f", 4)}
TYPE_COUNT = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def load_glb(path: Path) -> tuple[dict, bytes]:
    data = path.read_bytes()
    _magic, _version, length = struct.unpack("<III", data[:12])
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


def accessor(gltf: dict, blob: bytes, index: int) -> np.ndarray:
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    count = TYPE_COUNT[acc["type"]]
    fmt, size = COMPONENT_FORMAT[acc["componentType"]]
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    stride = view.get("byteStride") or size * count
    out = np.zeros((acc["count"], count), dtype=np.float64)
    for row in range(acc["count"]):
        out[row] = np.frombuffer(blob, dtype=np.dtype(fmt), count=count, offset=start + row * stride)
    return out


def primitives(gltf: dict, blob: bytes):
    names = [m.get("name", "?") for m in gltf["materials"]]
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            positions = accessor(gltf, blob, prim["attributes"]["POSITION"])
            indices = accessor(gltf, blob, prim["indices"]).astype(np.int64).ravel()
            yield names[prim.get("material", 0)], positions[indices.reshape(-1, 3)]


def rasterize(triangles: np.ndarray, grid: float, shape: tuple[int, int], origin: tuple[float, float],
              height_filter) -> np.ndarray:
    """Splat XZ-projected triangles onto a boolean grid (row = z, col = x)."""
    rows, cols = shape
    mask = np.zeros(shape, dtype=bool)
    min_x, min_z = origin
    for tri in triangles:
        if not height_filter(tri[:, 1]):
            continue
        xs, zs = tri[:, 0], tri[:, 2]
        c0 = max(0, int(math.floor((xs.min() - min_x) / grid)))
        c1 = min(cols - 1, int(math.ceil((xs.max() - min_x) / grid)))
        r0 = max(0, int(math.floor((zs.min() - min_z) / grid)))
        r1 = min(rows - 1, int(math.ceil((zs.max() - min_z) / grid)))
        if c1 < c0 or r1 < r0:
            continue
        gx = (np.arange(c0, c1 + 1) + 0.5) * grid + min_x
        gz = (np.arange(r0, r1 + 1) + 0.5) * grid + min_z
        gxx, gzz = np.meshgrid(gx, gz)
        d1 = (gxx - xs[1]) * (zs[0] - zs[1]) - (xs[0] - xs[1]) * (gzz - zs[1])
        d2 = (gxx - xs[2]) * (zs[1] - zs[2]) - (xs[1] - xs[2]) * (gzz - zs[2])
        d3 = (gxx - xs[0]) * (zs[2] - zs[0]) - (xs[2] - xs[0]) * (gzz - zs[0])
        inside = ~(((d1 < 0) | (d2 < 0) | (d3 < 0)) & ((d1 > 0) | (d2 > 0) | (d3 > 0)))
        mask[r0:r1 + 1, c0:c1 + 1][inside] = True
    return mask


def greedy_rects(mask: np.ndarray, grid: float, origin: tuple[float, float]) -> list[dict]:
    """Cover `mask` with maximal axis-aligned rectangles (rows then columns), in world metres."""
    remaining = mask.copy()
    rows, cols = mask.shape
    min_x, min_z = origin
    out: list[dict] = []
    for r in range(rows):
        c = 0
        while c < cols:
            if not remaining[r, c]:
                c += 1
                continue
            c_end = c
            while c_end + 1 < cols and remaining[r, c_end + 1]:
                c_end += 1
            r_end = r
            while r_end + 1 < rows and remaining[r_end + 1, c:c_end + 1].all():
                r_end += 1
            remaining[r:r_end + 1, c:c_end + 1] = False
            out.append({
                "x0": round(min_x + c * grid, 2),
                "z0": round(min_z + r * grid, 2),
                "x1": round(min_x + (c_end + 1) * grid, 2),
                "z1": round(min_z + (r_end + 1) * grid, 2),
            })
            c = c_end + 1
    return out


def merge_rects(rects: list[dict], grid: float) -> list[dict]:
    """Second pass: join rectangles that share an edge and a full span, so a row of containers
    becomes one box instead of three."""
    changed = True
    while changed:
        changed = False
        rects.sort(key=lambda b: (b["x0"], b["z0"]))
        for i in range(len(rects)):
            for j in range(i + 1, len(rects)):
                a, b = rects[i], rects[j]
                same_x = abs(a["x0"] - b["x0"]) < 1e-6 and abs(a["x1"] - b["x1"]) < 1e-6
                same_z = abs(a["z0"] - b["z0"]) < 1e-6 and abs(a["z1"] - b["z1"]) < 1e-6
                if same_x and abs(a["z1"] - b["z0"]) < 1e-6:
                    a["z1"] = b["z1"]; rects.pop(j); changed = True; break
                if same_x and abs(b["z1"] - a["z0"]) < 1e-6:
                    a["z0"] = b["z0"]; rects.pop(j); changed = True; break
                if same_z and abs(a["x1"] - b["x0"]) < 1e-6:
                    a["x1"] = b["x1"]; rects.pop(j); changed = True; break
                if same_z and abs(b["x1"] - a["x0"]) < 1e-6:
                    a["x0"] = b["x0"]; rects.pop(j); changed = True; break
            if changed:
                break
    _ = grid
    return rects


def main() -> int:
    preview = "--preview" in sys.argv
    gltf, blob = load_glb(GLB)
    surface_names = sorted({n for n, _ in primitives(gltf, blob)})
    print(f"glb: {len(gltf['meshes'])} mesh, "
          f"{sum(len(m['primitives']) for m in gltf['meshes'])} primitives, {len(surface_names)} materials")

    tris_by_name: dict[str, list[np.ndarray]] = {}
    bounds_min = np.array([1e9, 1e9, 1e9])
    bounds_max = np.array([-1e9, -1e9, -1e9])
    for name, tris in primitives(gltf, blob):
        tris_by_name.setdefault(name, []).append(tris)
        bounds_min = np.minimum(bounds_min, tris.reshape(-1, 3).min(0))
        bounds_max = np.maximum(bounds_max, tris.reshape(-1, 3).max(0))
    print("bounds", np.round(bounds_min, 2), np.round(bounds_max, 2))

    ground_tris = [t for n, ts in tris_by_name.items() if n in GROUND_MATERIALS for t in ts]
    ground_y = float(np.median(np.concatenate([t[:, :, 1].ravel() for t in ground_tris])))
    print(f"yard plane (glTF y) {ground_y:.2f}  -> world y {ground_y + MAP_LIFT:.2f}")

    # ---- obstacles -------------------------------------------------------------------
    min_x = float(bounds_min[0]) - 1.0
    min_z = float(bounds_min[2]) - 1.0
    cols = int(math.ceil((float(bounds_max[0]) - min_x) / GRID)) + 1
    rows = int(math.ceil((float(bounds_max[2]) - min_z) / GRID)) + 1
    origin = (min_x, min_z)

    def is_obstacle(y: np.ndarray) -> bool:
        return float(y.max()) > ground_y + MIN_OBSTACLE_HEIGHT

    obstacle_mask = np.zeros((rows, cols), dtype=bool)
    for name, ts in tris_by_name.items():
        if name in GROUND_MATERIALS or name in DECAL_MATERIALS:
            continue
        obstacle_mask |= rasterize(np.concatenate(ts), GRID, (rows, cols), origin, is_obstacle)

    # The depot's own fence is thin; the raster closes its gaps so the car cannot slip through
    # a 0.4 m seam that the art happens to have.
    from scipy import ndimage
    obstacle_mask = ndimage.binary_closing(obstacle_mask, np.ones((3, 3)))
    obstacle_mask = ndimage.binary_fill_holes(obstacle_mask)

    rects = merge_rects(greedy_rects(obstacle_mask, GRID, origin), GRID)
    print(f"obstacles: {int(obstacle_mask.sum())} cells -> {len(rects)} boxes")

    # ---- spawn: the roomiest straight stretch of the depot's own road -----------------
    def is_ground(y: np.ndarray, gy: float = ground_y) -> bool:
        return float(y.min()) < gy + 0.6

    road_mask = np.zeros((rows, cols), dtype=bool)
    if "Road_with_pavements_v1" in tris_by_name:
        road_mask |= rasterize(np.concatenate(tris_by_name["Road_with_pavements_v1"]), GRID,
                               (rows, cols), origin, is_ground)
    ground_mask = np.zeros((rows, cols), dtype=bool)
    for name in GROUND_MATERIALS:
        if name in tris_by_name:
            ground_mask |= rasterize(np.concatenate(tris_by_name[name]), GRID, (rows, cols), origin, is_ground)

    # The fence is the boundary the player can see; the spawn must be inside it with room to
    # spare, so the search region is the fence rectangle inset by 10 m and the probe radius is
    # the car's own half-length plus a margin.
    fence = np.zeros((rows, cols), dtype=bool)
    if "Concrete_fence_v1" in tris_by_name:
        fence |= rasterize(np.concatenate(tris_by_name["Concrete_fence_v1"]), GRID, (rows, cols),
                           origin, lambda y, gy=ground_y: float(y.max()) > gy + 1.0)
    fr = np.nonzero(fence.any(axis=1))[0]
    fc = np.nonzero(fence.any(axis=0))[0]
    if fr.size and fc.size:
        inside = np.zeros_like(fence)
        inside[fr.min() + 10:fr.max() - 9, fc.min() + 10:fc.max() - 9] = True
    else:
        inside = np.ones_like(fence)
    free = ground_mask & ~obstacle_mask & inside
    dist = ndimage.distance_transform_edt(ground_mask & ~obstacle_mask) * GRID
    # prefer road, but never return nothing if the road is walled in
    candidates = free & road_mask if (free & road_mask).any() else free
    spawn_r = spawn_c = 0
    best_score = -1.0
    for r in range(0, rows, 1):
        for c in range(0, cols, 1):
            if not candidates[r, c]:
                continue
            score = float(dist[r, c])
            if score > best_score:
                best_score, spawn_r, spawn_c = score, r, c
    if best_score <= 0.0:
        raise SystemExit("survey: no free road patch found for the spawn")
    spawn_x = origin[0] + (spawn_c + 0.5) * GRID
    spawn_z = origin[1] + (spawn_r + 0.5) * GRID

    # Heading: principal direction of the road cells within 25 m of the spawn, so the car starts
    # pointing down the stretch it is parked on instead of at the fence.
    rad = int(25 / GRID)
    win_r = slice(max(0, spawn_r - rad), min(rows, spawn_r + rad))
    win_c = slice(max(0, spawn_c - rad), min(cols, spawn_c + rad))
    local = np.argwhere(road_mask[win_r, win_c])
    yaw = 0.0
    if local.shape[0] > 20:
        centred = local - local.mean(axis=0)
        cov = centred.T @ centred
        vals, vecs = np.linalg.eigh(cov)
        dr, dc = vecs[:, int(np.argmax(vals))]          # (row, col) of the long axis
        # world: x = col, z = row; the vehicle drives along its own +Z, and yaw is atan2(dx, dz)
        yaw = math.degrees(math.atan2(float(dc), float(dr)))
        if dc < 0:                                       # canonical: never spawn facing -X
            yaw = (yaw + 180.0) % 360.0
    clearance = float(dist[spawn_r, spawn_c])

    obstacles = {
        "source": "MAP V3 (depot_map_v3.glb) occupancy raster, 1 m grid",
        "grid": GRID,
        "yard_y": round(ground_y + MAP_LIFT, 3),
        "count": len(rects),
        "boxes": rects,
    }
    (OUT_DIR / "obstacles.json").write_text(json.dumps(obstacles, indent=0), encoding="utf-8")

    ground = {
        "source": "MAP V3 (depot_map_v3.glb) yard plane + road survey",
        "yard_y": round(ground_y + MAP_LIFT, 3),
        "spawn": {
            "x": round(spawn_x, 2),
            "y": round(ground_y + MAP_LIFT, 3),
            "z": round(spawn_z, 2),
            "yaw": round(yaw, 1),
            "clearance": round(clearance, 2),
        },
        "map_bounds": {
            "min": [round(float(v), 2) for v in bounds_min],
            "max": [round(float(v), 2) for v in bounds_max],
        },
    }
    (OUT_DIR / "ground.json").write_text(json.dumps(ground, indent=2), encoding="utf-8")
    print(f"spawn ({spawn_x:.1f}, {spawn_z:.1f}) yaw {yaw:.0f}° clearance {clearance:.1f} m  "
          f"yard_y {ground['yard_y']}")

    if preview:
        from PIL import Image
        img = np.zeros((rows, cols, 3), dtype=np.uint8)
        img[ground_mask] = (44, 48, 56)
        img[road_mask] = (72, 84, 100)
        img[obstacle_mask] = (150, 60, 40)
        img[free] = (70, 200, 120)
        for b in rects:
            c0 = int((b["x0"] - origin[0]) / GRID); c1 = int((b["x1"] - origin[0]) / GRID) - 1
            r0 = int((b["z0"] - origin[1]) / GRID); r1 = int((b["z1"] - origin[1]) / GRID) - 1
            img[r0, c0:c1 + 1] = (255, 210, 80)
            img[r1, c0:c1 + 1] = (255, 210, 80)
            img[r0:r1 + 1, c0] = (255, 210, 80)
            img[r0:r1 + 1, c1] = (255, 210, 80)
        img[max(0, spawn_r - 3):spawn_r + 4, max(0, spawn_c - 3):spawn_c + 4] = (90, 200, 255)
        # a 12 m heading stub so the spawn yaw is visible in the preview
        for step in range(1, 13):
            rr = spawn_r + int(round(step * math.cos(math.radians(yaw))))
            cc = spawn_c + int(round(step * math.sin(math.radians(yaw))))
            if 0 <= rr < rows and 0 <= cc < cols:
                img[rr, cc] = (90, 200, 255)
        Image.fromarray(img).save("/tmp/map_survey_preview.png")
        print("/tmp/map_survey_preview.png")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
