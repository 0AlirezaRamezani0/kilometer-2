---
name: godot-road-and-environment-materials
description: Pipeline for turning raw road/asphalt photography into seamless, mobile-fast PBR materials in Godot 4 GL Compatibility (lighting-gradient removal, seamless tiling, Sobel normal and roughness map synthesis, and planar XZ world UVs).
---

# Godot Road & Environment Material Pipeline

## Why Raw Road Photos Fail In-Engine
A raw asphalt photo almost always has:
1. **Uneven lighting gradient** (bright corner vs dark corner) → causes obvious dark/bright tiling stripes every few meters.
2. **Non-seamless borders** → creates sharp visible grid seams along the road.
3. **Missing normal/roughness response** → tarmac looks like flat matte paper instead of sun-glinting mineral asphalt.

## Processing Pipeline (Offline Python / Pillow / NumPy)
1. **Flatten illumination:** Subtract a large Gaussian low-pass luminance blur (`radius ≈ 12%` of width) and re-center around target asphalt luminance (`mean ≈ 0.24–0.30` in sRGB) so dark tarmac remains legible under sunlit ACES tonemapping without crushing to black.
2. **Make 100% seamless:** Use offset-and-feathered cross-blend (or mirrored 2×2 synthesis with subtle phase jitter) at power-of-two resolution **`1024×1024`** (`road_asphalt_albedo.jpg`).
3. **Derive matching PBR maps (`512×512`):**
   - **Normal map (`road_asphalt_normal.png`):** Sobel X/Y gradients of fine-grain luminance packed into tangent-space RGB (`(0.5 + gx, 0.5 + gy, 1.0)` normalized).
   - **Roughness map (`road_asphalt_roughness.png`):** Invert micro-aggregate peaks subtly (`range 0.56–0.86`) so stone aggregate facets catch realistic sky/sun reflections while pores stay dark and matte.

## Fast World-Scale UVs on UV-less Road Meshes
When an imported map/road mesh lacks `ARRAY_TEX_UV` (v0.3.3 example: the depot's `assets/map/depot_map_v3.glb`):
- Generate planar world-scale UVs **once at load time** when building/trimming the road `ArrayMesh`:
  - `uv = Vector2(vertex.x, vertex.z) / TILE_SIZE_METERS` (recommended `TILE_SIZE_METERS = 5.5` for asphalt grain).
  - Generate unit tangents `(1.0, 0.0, 0.0, 1.0)` (or `SurfaceTool.generate_tangents()`) so tangent-space normal maps shade cleanly across flat straights and ramps.
- Set `vertex_color_use_as_albedo = false` on the road `StandardMaterial3D` so legacy dark vertex colors do not crush the new asphalt albedo to black.
- Enable `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` and `normal_scale = 0.55`, `metallic_specular = 0.62` for crisp road reflections at zero extra draw calls.
