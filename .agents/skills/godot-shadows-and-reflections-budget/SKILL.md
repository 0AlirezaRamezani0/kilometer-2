---
name: godot-shadows-and-reflections-budget
description: Adds realistic shadows and reflections in Godot 4 GL Compatibility racing games without dropping FPS. Covers baked-once Sky IBL reflections, automotive clearcoat, 2-triangle vehicle contact shadows, and tight directional shadow cascades.
---

# Godot Shadows & Reflections Without FPS Drop

## Design Principle

Real-time reflections (`SSR`, real-time `ReflectionProbe` updates, planar reflection cameras) multiply GPU cost by 1.5–3× on mobile GLES3. Instead, combine **four near-zero-cost techniques** that deliver crisp automotive sheen and grounded shadows at constant 60 FPS.

## 1. Baked-Once Sky IBL Reflections (`0.00 ms/frame`)
- Configure `WorldEnvironment.environment`:
  - `background_mode = BG_SKY`
  - `ambient_light_source = AMBIENT_SOURCE_SKY` (`ambient_light_sky_contribution = 0.72`)
  - `reflected_light_source = REFLECTION_SOURCE_SKY`
- Configure `Sky`:
  - `radiance_size = Sky.RADIANCE_SIZE_128` (fast one-time cubemap radiance bake, crisp enough for glossy car bodywork and tarmac sheen).
  - Use a high-contrast `ProceduralSkyMaterial` (rich zenith blue, warm desert horizon, bright sun disc) so curved car panels show a natural horizon reflection band.

## 2. Automotive Clearcoat & Glass Fresnel (`0 extra draw calls`)
- On glossy and metallic vehicle paint (`paint_roughness < 0.45`):
  - `clearcoat_enabled = true`
  - `clearcoat = 0.70` (gloss/metallic) or `0.35` (chrome); disable (`false`) on matte finishes (`paint_roughness >= 0.45`).
  - `clearcoat_roughness = 0.12`
  - `metallic_specular = 0.85`
- On cabin glass and clear polycarbonate lamp covers:
  - `roughness = 0.03`, `metallic_specular = 0.94` so sky highlights glide across windshields and headlamp lenses naturally.

## 3. Zero-Cost Vehicle Contact Shadow (`2 triangles, ~0.01 ms`)
- Attach a single `QuadMesh` (`ContactShadow`) beneath every `SaipaVisualModel` at `y = 0.035` facing `+Y`, sized to the vehicle's footprint (~`2.25 m × 4.65 m`), with:
  - Procedurally generated `64×64` radial elliptical soft-falloff alpha texture (cached statically across all cars).
  - `shading_mode = SHADING_MODE_UNSHADED`, `transparency = TRANSPARENCY_ALPHA`, `no_depth_test = false`, `depth_draw_mode = DEPTH_DRAW_DISABLED`, `cast_shadow = SHADOW_CASTING_SETTING_OFF`.
- Result: Even on **Tier 0 (Mobile Fast)** with directional shadows off, cars stay firmly grounded on the asphalt; on **Tier 1/2**, it adds realistic underbody ambient occlusion beneath the bumpers and sills.

## 4. Tight Directional Sun Shadows (Higher Crispness, Lower Cost)
- Prune terrain shadow casters first so shadow budget goes purely to vehicles, overpasses, and trackside structures.
- Tune `DirectionalLight3D`:
  - `shadow_bias = 0.025`, `shadow_normal_bias = 1.0`, `directional_shadow_fade_start = 0.80`, `directional_shadow_pancake_size = 20.0`.
  - Tier 1 (Balanced): `SHADOW_ORTHOGONAL`, `max_distance = 85.0`, `shadow_blur = 1.2`.
  - Tier 2 (High): `SHADOW_PARALLEL_2_SPLITS`, `split_1 = 0.22`, `max_distance = 140.0`, `shadow_blur = 1.4` (concentrates cascade 0 texels tightly around the player vehicle!).
