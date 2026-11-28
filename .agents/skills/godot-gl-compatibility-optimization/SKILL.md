---
name: godot-gl-compatibility-optimization
description: Optimizes 3D performance in Godot 4.x using the GL Compatibility (OpenGL3 / GLES3) renderer for desktop and Android mobile targets. Covers draw-call batching, shadow-caster pruning, VRAM texture budgets, mipmaps, and quality-tier scaling.
---

# Godot 4 GL Compatibility Optimization

## Core Rule: Measure Draw Calls, Shadow Tris, and Fill Rate First

On `gl_compatibility` (GLES3 / OpenGL3), mobile GPUs (Mali, Adreno, PowerVR) are bottlenecked in this order:
1. **Fragment fill rate & MSAA** (viewport resolution × overdraw × MSAA samples).
2. **Shadow-map vertex transforms** (every mesh with `cast_shadow = ON` is re-transformed once per shadow cascade split!).
3. **Draw calls & shader state switches** (unique materials and unbatched sub-meshes).
4. **VRAM bandwidth** (uncompressed textures or missing mipmaps).

## High-Impact Wins (Zero Visual Degradation)

### 1. Shadow-Caster Pruning
- **Terrain & flat ground meshes (`cast_shadow = SHADOW_CASTING_SETTING_OFF`):** A 24k-triangle desert floor rendered into a 2-split shadow cascade costs ~48,400 wasted vertex transforms every frame. Only elevated structures (overpasses, gantries, pillars) and dynamic vehicles should cast directional shadows.
- **Vehicle interiors, undercarriages, transparent glass, decals, and UI quads:** Always `SHADOW_CASTING_SETTING_OFF`. Keep `SHADOW_CASTING_SETTING_ON` strictly on outer opaque chassis panels and wheels.

### 2. Quality-Tier Budgets (`SettingsManager.graphics_tier`)
| Tier | Name | `scaling_3d_scale` | MSAA | Sun Shadow | Contact Shadow |
|---|---|---|---|---|---|
| `0` | Mobile Fast | `0.80` | Disabled | Off | On (2 tris) |
| `1` | Balanced | `1.00` | 2× | `SHADOW_ORTHOGONAL` (85 m) | On (2 tris) |
| `2` | High | `1.00` | 4× | `SHADOW_PARALLEL_2_SPLITS` (140 m, `split_1 = 0.22`) | On (2 tris) |

### 3. Material & Texture Budgets
- Prefer **power-of-two** textures (`1024×1024` albedo, `512×512` normal/roughness) with mipmaps enabled (`mipmaps/generate=true`) and `ETC2/ASTC` VRAM compression (`textures/vram_compression/import_etc2_astc=true`).
- Use `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` on shallow-angle ground/road surfaces so tarmac stays crisp ahead of the car without shimmering.
- Avoid `uv1_triplanar = true` on road meshes when planar XZ world UVs can be baked onto `ArrayMesh` once at load time (saves 3× texture taps per road pixel).
- Never enable `sdfgi`, `ssr`, `ssao`, or `volumetric_fog` on `gl_compatibility` mobile builds.

### 4. Verification Checklist
- Confirm `Desert_Visual` / flat terrain has `cast_shadow = SHADOW_CASTING_SETTING_OFF`.
- Confirm every vehicle interior/glass mesh has `cast_shadow = SHADOW_CASTING_SETTING_OFF`.
- Confirm all road/terrain textures are power-of-two with mipmaps generated.
- Verify headless automated tests + OpenGL3 visual capture after every optimization.
