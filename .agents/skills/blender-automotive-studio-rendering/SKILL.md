---
name: blender-automotive-studio-rendering
description: Production Blender Cycles automotive studio rendering workflow for Kilometer 2 loading plates and vehicle hero shots. Covers per-car glTF lamp/glass polygon splitting, thin-walled polycarbonate lens shaders, chrome reflectors, multi-layer clearcoat car paint, hybrid HDRI + softbox light-former studio rigs, OpenImageDenoise (OIDN), AgX color management, compositor glare, and full 24-bit RGB output.
---

# Blender Automotive Studio Rendering (`Kilometer 2`)

Use this skill whenever rendering or regenerating Kilometer 2 vehicle loading screens (`assets/ui/loading/plate_*.png`), garage hero previews, or promotional renders of the current map (the «MAP V3» depot) in Blender Cycles.

## 1. Mandatory Pre-Render Material & Geometry Audit

Never apply blind global material overrides to imported glTF/GLB vehicle assets. Before rendering, inspect every mesh slot and polygon bounding box (`Y` front/rear, `Z` height):

- **Mixed Cabin-Window + Lamp-Lens Meshes (CRITICAL):**
  - `veh_01_ikco_tara` (`Body` → `glass`) and `veh_04_quick` (`Body` → `glass`) share a **single material slot** for BOTH cabin windows (`Z >= 0.96`) AND front headlight polycarbonate lenses (`Z < 0.96`).
  - You MUST split polygons by world height (`Z >= 0.96` → dark tinted cabin glass; `Z < 0.96` → clear optical headlight lens). Never tint `glass` globally.
- **Per-Car Lamp & Glass Map (`-Y` = Front, `+Y` = Rear in Blender):**
  - **Saipa Pride:** `glass_cccccc_a102` (front clear lens), `glass_333333_a102` (rear ruby/smoked lens), `lamp_headlamp_front_*` (chrome reflector + warm LED glow on `Y < 0`, reverse/taillight on `Y > 0`), `lamp_taillamp_rear_left` & `tex_vehiclelights` (ruby emissive taillights), `glass_000000_a181` (tinted cabin glass).
  - **IKCO Tara:** `Body` `glass` split at `Z = 0.96` (clear front lens below, tinted cabin above), `glass.001` (`Rear_Light`) ruby taillight lens, `right front light` (`Y < 0` headlamp glow, `Y > 0` rear reflector), `right rear light` & `int.7` ruby taillights, `indicator lf` amber/signal accents.
  - **Renault Megan:** `glass` (`GlassW`) clear front headlight cover (must override glTF `Alpha = 1.0` to thin-walled clear optical glass!), `glass.004` (`bumper_f_ok`, `Z < 0.50`) clear front foglight lens, `glass.003` (`GlassR`) ruby rear taillight cover, `glass.002` clear/smoked rear reverse lens, `glass.001` tinted cabin glass, `3d-lights.0/3/4/5` & `3d_L` (`breaklight r`, `right front light`) split by `Y < 0` (headlight + chrome reflector) vs `Y > 0` (ruby taillight).
  - **Saipa Pride 132:** `obj=glass` (`mat=glass.002`, `Z < 0.95`) is the outer front & rear lamp cover (glTF ships it dark `(0.04,0.05,0.05)` — split by `Y < 0` clear front polycarbonate lens vs `Y > 0` ruby taillight lens!), `lightlod` `glass.001` clear inner lens, `Bodyshell.11` (on `lightlod`) mirror chrome reflector + headlamp glow, `right/left front light` & `right rear light` split by `Y < 0` / `Y > 0`, `Bodyshell`/`door_*` `glass` (`Z >= 1.0`) tinted cabin glass.
  - **Saipa Quick:** `Body` `glass` split at `Z = 0.96` (clear front lens below, tinted cabin above), `Body` `glass.001` ruby taillight lens, `Body` `glass.002` clear reverse lens, `3D light` `Dashbord.2` mirror chrome headlight reflector (`Metallic = 1.0, Roughness = 0.04`), `3D light` `3D light.1` ruby taillight housing, `obj=1`/`obj=2` front/rear/fog/rev/indicator lamp mats split by `Y < 0` / `Y > 0`.
  - **IKCO Samand EF7:** `clear_light_glass` split by `Y < 0` (clear front lens) vs `Y > 0` (clear/ruby rear lens), `3d-light.1` mirror chrome reflector, `right front light` split by `Y < 0` (headlight glow) vs `Y > 0` (taillight glow), `boot.2` (`red`) & `boot.4` ruby taillights, `glass` (`Z >= 0.92`) tinted cabin glass.

## 2. Physically Accurate Automotive Shaders (Blender 4.3+ Principled BSDF)

| Surface | Shader Recipe |
| :--- | :--- |
| **Car Paint (`primary`, `paint_primary*`)** | Principled BSDF: calibrated albedo (avoid pure `1.0` white — cap luminance at `0.78–0.85` under AgX), `Metallic = 0.28–0.65`, `Roughness = 0.16–0.22`, `Coat Weight = 1.0`, `Coat Roughness = 0.025`, `Coat IOR = 1.55`. |
| **Clear Headlight / Fog Lens** | Thin-walled polycarbonate: `Mix Shader(Transparent BSDF(0.97, 0.99, 1.0), Glossy BSDF(Roughness=0.015))` driven by `Fresnel(IOR=1.49)` scaled `× 0.55` + `0.06` base specular. Zero dark thick-glass refraction artifacts; reveals internal chrome & bulbs clearly while catching sharp studio reflections. |
| **Ruby Taillight Lens** | `Mix Shader(Transparent BSDF(0.82, 0.04, 0.03), Glossy BSDF(Roughness=0.02))` driven by `Fresnel(IOR=1.49)` scaled `× 0.65` + `0.10`. |
| **Chrome Reflector Bowl** | Principled BSDF: `Base Color = (0.94, 0.96, 0.98)`, `Metallic = 1.0`, `Roughness = 0.035`. |
| **Active Headlight / DRL Core** | Textured or pure emitter mixed with bright reflector: warm xenon `(1.0, 0.96, 0.90)`, `Emission Strength = 2.6–3.8` (front `Y < 0` only). |
| **Active Taillight Core** | Deep crimson `(1.0, 0.035, 0.018)`, `Emission Strength = 2.2–3.2` (rear `Y > 0` only). |
| **Tinted Cabin Glass** | `Mix Shader(Principled(Base=(0.012,0.015,0.02), Roughness=0.02, Alpha=0.88), Glossy BSDF(Roughness=0.01))` via `Fresnel(IOR=1.52)` — crisp studio reflections without opaque clay look. |
| **Alloy Rims vs Tire Rubber** | Rims: `Metallic = 0.92, Roughness = 0.18`; Tires: `Metallic = 0.0, Roughness = 0.72–0.78`, `Specular IOR Level = 0.25`. |

## 3. Studio Lighting & Reflection Rig (Zero Broken Reflections)

Never light cars in an empty pitch-black world with tiny hard rectangles. Use a **Hybrid Automotive Cyclorama Rig**:

1. **World Environment (`studio.exr` HDRI + Light Path Split):**
   - Feed Blender's built-in `studio.exr` (`4.3/datafiles/studiolights/world/studio.exr`) with controlled strength (`0.55–0.75`) into **Glossy / Diffuse / Transmission** rays so every chrome reflector, lens, and clearcoat panel reflects a smooth 360° studio environment.
   - Switch **Camera Rays (`Light Path → Is Camera Ray`)** to a clean dark studio obsidian-charcoal vertical gradient (`(0.012, 0.014, 0.018)` → `(0.004, 0.005, 0.007)`) so the top third remains dark and clean for the white `KILOMETER` logotype.
2. **Sculpted Automotive Light-Formers (Area Lights with Soft Spread):**
   - **Overhead Strip Softbox (`LGT_Overhead_Strip`):** Long sleek rectangle (`6.5m × 1.3m`) running directly along the car's centerline at `Z = 3.6m`, creating a continuous luxury specular highlight ribbon across the hood, roof, and trunk.
   - **Key Softbox (`LGT_Key_Hero`):** Large `4.0m × 2.2m` softbox on the camera-3/4 side (`5500K`), angled to sculpt body shoulder lines.
   - **Rim / Silhouette Edge Light (`LGT_Rim_Back`):** Cool-white (`6500K`) back-edge kicker separating the car silhouette from the dark backdrop.
   - **Brand Accent Reflection (`LGT_Brand_Vermilion`):** Low subtle Kilometer vermilion strip (`#E63B2E`) grazing the lower rocker panel and floor reflection for consistent brand identity across all plates.
3. **Reflective Dark Studio Floor + Seamless Cyclorama:**
   - Smooth dark slate studio floor (`Base=(0.018, 0.020, 0.025)`, `Roughness=0.14`, `Coat Weight=0.6`, `Coat Roughness=0.06`) curving seamlessly up behind the car so there is never a harsh horizon cut.

## 4. Cycles Quality, Denoising, Compositor & Output

- **Renderer:** Official Blender 4.3+ Cycles with **OpenImageDenoise (`OPENIMAGEDENOISE`, `RGB_ALBEDO_NORMAL`)** — never ship un-denoised noisy renders.
- **Samples & Bounces:** `96` samples (adaptive threshold `0.01`), `max_bounces = 8`, `glossy_bounces = 6`, `transmission_bounces = 8`, `transparent_max_bounces = 12`, `sample_clamp_indirect = 8.0`, `filter_glossy = 0.5`.
- **Color Management:** `View Transform = AgX`, `Look = AgX - Medium High Contrast`, calibrated `Exposure = 0.0` (consistent across ALL 6 vehicle renders!).
- **Compositor:** Subtle `CompositorNodeGlare` (`glare_type='FOG_GLOW'`, `quality='HIGH'`, `threshold=2.2`, `size=7`, `mix=-0.82`) for realistic optical bloom on active headlights and taillights.
- **Image Output (NO 8-BIT PALETTE BANDING!):** Save **true 24-bit RGB PNG** (`color_mode='RGB'`, `color_depth='8'`, `compression=15`). **NEVER run `pngquant` (256-color palette quantization)** on dark studio gradient renders — it destroys smooth dark clearcoat/cyclorama gradients with visible color banding.

## 5. Visual Verification Gate

Before installing any render into `assets/ui/loading/`:
1. Render and visually inspect **close-up crops of headlights & taillights** on every car to verify crystal-clear lenses, visible chrome reflectors, balanced LED glow, and zero unmaterialed/black/clay lamp faces.
2. Inspect all 15 final plates side-by-side at full resolution for consistent exposure, smooth studio clearcoat reflections, grounded tires (`Z = 0.000`), zero wheel/fender clipping, and unobstructed dark headroom for `KILOMETER`.
