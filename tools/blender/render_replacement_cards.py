"""Kilometer 2 — studio renderer for the replacement cars (Blender 4.5, headless).

Same studio recipe as ``render_car_cards.py`` (gradient cyclorama world, floor,
key/fill/rim/strip area lights, 85 mm lens, AgX, Cycles CPU) with one addition:
the Godot export of the replacement rigs carries the runtime headlight spots and
brake-glow omnis (KHR_lights_punctual). They are deleted after import so only the
studio's own four lights shape the car.

    blender --background --python tools/blender/render_replacement_cards.py -- \
        --glb /tmp/k2cargl/dena_plus.glb --out /tmp/k2cards/dena_plus.png \
        [--yaw 35] [--samples 96] [--width 1600] [--height 1000]
"""

import math
import os
import sys

import bpy
from mathutils import Vector


def _args() -> dict:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = {"glb": "", "out": "", "yaw": 35.0, "samples": 96, "width": 1600,
           "height": 1000, "fill": 0.80}
    i = 0
    while i < len(argv):
        key = argv[i].lstrip("-")
        if key in out and i + 1 < len(argv):
            val = argv[i + 1]
            out[key] = type(out[key])(val) if not isinstance(out[key], str) else val
            i += 2
        else:
            i += 1
    return out


def _clear() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _import_glb(path: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def _drop_runtime_lights(objects: list) -> list:
    """The replacement rigs export their game lights; the studio owns the lighting."""
    keep = []
    lights = []
    for o in objects:
        (lights if o.type == "LIGHT" else keep).append(o)
    for o in lights:
        bpy.data.objects.remove(o, do_unlink=True)
    return keep


def _bounds(objects: list):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objects:
        if o.type != "MESH":
            continue
        for corner in o.bound_box:
            w = o.matrix_world @ Vector(corner)
            lo = Vector((min(lo.x, w.x), min(lo.y, w.y), min(lo.z, w.z)))
            hi = Vector((max(hi.x, w.x), max(hi.y, w.y), max(hi.z, w.z)))
    return lo, hi


def _studio_world() -> None:
    world = bpy.data.worlds.new("Studio")
    bpy.context.scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    nodes.clear()
    coord = nodes.new("ShaderNodeTexCoord")
    sep = nodes.new("ShaderNodeSeparateXYZ")
    ramp = nodes.new("ShaderNodeValToRGB")
    bg = nodes.new("ShaderNodeBackground")
    out = nodes.new("ShaderNodeOutputWorld")
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (0.015, 0.017, 0.021, 1.0)
    ramp.color_ramp.elements[1].position = 1.0
    ramp.color_ramp.elements[1].color = (0.045, 0.052, 0.06, 1.0)
    mid = ramp.color_ramp.elements.new(0.45)
    mid.color = (0.014, 0.016, 0.019, 1.0)
    bg.inputs["Strength"].default_value = 1.0
    links.new(coord.outputs["Generated"], sep.inputs["Vector"])
    links.new(sep.outputs["Z"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bg.inputs["Color"])
    links.new(bg.outputs["Background"], out.inputs["Surface"])


def _floor(z: float, size: float):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0.0, 0.0, z))
    plane = bpy.context.active_object
    plane.name = "Floor"
    mat = bpy.data.materials.new("FloorMat")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.014, 0.016, 0.02, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.3
    bsdf.inputs["Metallic"].default_value = 0.0
    plane.data.materials.append(mat)
    return plane


def _area(name: str, loc, rot, size, size_y, energy, color=(1, 1, 1)):
    light = bpy.data.lights.new(name, type="AREA")
    light.shape = "RECTANGLE"
    light.size = size
    light.size_y = size_y
    light.energy = energy
    light.color = color
    obj = bpy.data.objects.new(name, light)
    obj.location = loc
    obj.rotation_euler = rot
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _look_at(obj, target):
    direction = target - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def render(cfg: dict) -> None:
    _clear()
    objs = _drop_runtime_lights(_import_glb(cfg["glb"]))
    lo, hi = _bounds(objs)
    size = hi - lo
    center = (lo + hi) * 0.5
    length_axis = 0 if size.x >= size.y else 1
    car_center = Vector((center.x, center.y, lo.z + size.z * 0.42))
    radius = max(size.x, size.y, size.z) * 0.5

    _studio_world()
    _floor(lo.z, radius * 30.0)

    yaw = math.radians(cfg["yaw"])
    # The cars face -Y after the glTF import (Godot authors them nose-first along
    # +Z, which the importer maps to -Y). `yaw` swings the camera around that axis.
    front = Vector((-math.sin(yaw), -math.cos(yaw), 0.0))
    if length_axis == 0:
        front = Vector((-math.cos(yaw), -math.sin(yaw), 0.0))
    d = radius * 3.1
    key = _area("Key", car_center + front * d * 0.55 + Vector((-d * 0.75, 0, d * 0.95)),
                (0, 0, 0), radius * 2.6, radius * 1.8, 380.0 * (radius ** 1.15), (1.0, 0.97, 0.93))
    _look_at(key, car_center)
    fill = _area("Fill", car_center + front * d * 0.6 + Vector((d * 0.9, 0, d * 0.35)),
                 (0, 0, 0), radius * 3.0, radius * 2.0, 120.0 * (radius ** 1.15), (0.85, 0.9, 1.0))
    _look_at(fill, car_center)
    rim = _area("Rim", car_center - front * d * 0.95 + Vector((0, 0, d * 0.8)),
                (0, 0, 0), radius * 2.4, radius * 1.2, 260.0 * (radius ** 1.15), (0.9, 0.95, 1.0))
    _look_at(rim, car_center)
    strip = _area("Strip", car_center + Vector((0, 0, d * 1.0)), (0, 0, 0),
                  radius * 0.6, radius * 4.0, 200.0 * (radius ** 1.15), (1.0, 1.0, 1.0))
    _look_at(strip, car_center)

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 85.0
    cam_data.sensor_width = 36.0
    cam = bpy.data.objects.new("Cam", cam_data)
    bpy.context.scene.collection.objects.link(cam)
    half_fov = math.atan(cam_data.sensor_width * 0.5 / cam_data.lens)
    fit = (radius * 1.10) / math.sin(half_fov * 0.92)
    target = cfg["fill"]

    def _place(dist: float) -> None:
        cam.location = car_center + front * dist + Vector((0.0, 0.0, radius * 0.55))
        _look_at(cam, car_center + Vector((0, 0, radius * 0.02)))
        bpy.context.view_layer.update()

    def _fill_frac() -> float:
        # Fraction of the frame the car's projected bounds currently occupy.
        sx, sy = [], []
        view = cam.matrix_world.inverted()
        half_sensor = cam_data.sensor_width * 0.5 / cam_data.lens
        for corner in (lo, hi, Vector((lo.x, lo.y, hi.z)), Vector((lo.x, hi.y, lo.z)),
                       Vector((hi.x, lo.y, hi.z)), Vector((hi.x, hi.y, lo.z)),
                       Vector((lo.x, hi.y, hi.z)), Vector((hi.x, lo.y, hi.z))):
            pnt = view @ corner
            depth = max(-pnt.z, 0.05)
            ndc_x = (pnt.x / depth) / half_sensor
            ndc_y = (pnt.y / depth) / half_sensor
            sx.append((ndc_x * 0.5 + 0.5) * cfg["width"])
            sy.append((0.5 - ndc_y * 0.5) * cfg["height"])
        return max((max(sx) - min(sx)) / cfg["width"], (max(sy) - min(sy)) / cfg["height"])

    # The sphere fit is loose for long cars and wrong for head-on views; a few
    # Newton-style passes scale the camera distance until the car fills the
    # target fraction (perspective makes a single correction overshoot).
    for _ in range(3):
        _place(fit)
        frac = _fill_frac()
        if frac < 0.01:
            break
        fit *= frac / target
    eye = cam.location.copy()
    bpy.context.scene.camera = cam

    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = cfg["samples"]
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 6
    scene.cycles.caustics_reflective = False
    scene.render.resolution_x = cfg["width"]
    scene.render.resolution_y = cfg["height"]
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.filepath = cfg["out"]
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    # Project the car bounds through the camera: the gradient world defeats
    # corner-difference detection, so the exact pixel bbox is computed here and
    # written next to the still for the card/plate composer.
    import json as _json
    region = bpy.context.scene.render
    w_px, h_px = region.resolution_x, region.resolution_y
    bpy.context.view_layer.update()  # matrix_world is stale until the graph runs
    sx, sy = [], []
    for corner in (lo, hi, Vector((lo.x, lo.y, hi.z)), Vector((lo.x, hi.y, lo.z)),
                   Vector((hi.x, lo.y, hi.z)), Vector((hi.x, hi.y, lo.z)),
                   Vector((lo.x, hi.y, hi.z)), Vector((hi.x, lo.y, hi.z))):
        p = cam.matrix_world.inverted() @ corner
        depth = max(-p.z, 0.05)  # bounds sit at z=0; clamp instead of dividing by 0
        ndc_x = (p.x / depth) / (cam_data.sensor_width * 0.5 / cam_data.lens)
        ndc_y = (p.y / depth) / (cam_data.sensor_width * 0.5 / cam_data.lens)
        sx.append((ndc_x * 0.5 + 0.5) * w_px)
        sy.append((0.5 - ndc_y * 0.5) * h_px)
    bbox = [min(sx), min(sy), max(sx), max(sy)]
    sidecar = os.path.splitext(cfg["out"])[0] + ".bbox.json"
    with open(sidecar, "w") as f:
        _json.dump({"car": bbox, "size": [w_px, h_px]}, f)
    bpy.ops.render.render(write_still=True)
    print("rendered %s -> %s (car bbox %s)" % (os.path.basename(cfg["glb"]), cfg["out"], bbox))


if __name__ == "__main__":
    render(_args())
