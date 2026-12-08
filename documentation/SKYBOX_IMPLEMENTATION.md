# Skybox Integration Report — Kilometer 2 (build 0.3.4.25)

## Asset

- **Pack:** Cloudy Skyboxes — Screaming Brain Studios
  (<https://screamingbrainstudios.itch.io/cloudy-skyboxes-pack>)
- **License:** CC0 1.0 Universal / Public Domain (copy kept at
  `assets/environment/sky/SBS_Cloudy_Skyboxes_LICENSE.txt`).
- **Archive used:** `SBS - Cloudy Skyboxes - Panorama.rar` (27 MB, 25 equirectangular
  panoramas at 2048×1024). The Cubemap archive was **not** downloaded, per the
  task's constraint — the panorama path needs only one texture and one native
  material.

## Selection

All 25 panoramas were measured (zenith/horizon colour, cloud coverage, dark
fraction, wrap-around seam continuity). `Panorama_Sky_06` was selected (v0.3.4.26; the initial pick `Panorama_Sky_04` was replaced after in-game review showed a washed-out 71% cloud deck in the visible band):

- Zenith RGB (68,92,143) — a deep natural daytime blue, in the same family as the
  previous ProceduralSky's `sky_top_color (0.267,0.443,0.678)`, so the sky-sampled
  ambient keeps a natural palette while reading far more saturated than the washed
  Sky 04 deck.
- 59% blue / 41% soft white cloud in the gameplay-visible band with a visible sun
  disc near the horizon — lively "partly cloudy day" (rejected candidates included
  violet/lavender tinges, pink horizons, overcast decks and near-black skies).
- Seamless wrap (mean column delta ≈ 0.1), 51.4 dB PSNR when round-tripped
  through 1024×512 → visually lossless.

## Integration

- Scene: `scenes/map/depot_map.tscn` (the gameplay track scene instanced by
  `scenes/main/main_driving_template.tscn`). The **existing** `WorldEnvironment`
  and `Environment` were reused; only the `Sky`'s material was swapped from
  `ProceduralSkyMaterial` to Godot's native `PanoramaSkyMaterial`
  (`background_mode` stays `SKY`, `radiance_size` stays 1).
- Preserved unchanged: ambient source/contribution, fog colour/density/`fog_sky_affect`,
  tonemapping, the `SunLight` DirectionalLight, track geometry, vehicles, camera,
  UI. No camera environment overrides exist in the project. No plugins, shaders,
  particles, weather or runtime switching were added — exactly one panorama
  texture, statically referenced.
- Orientation: the default equirect mapping was kept (the cloud deck is
  symmetric around the horizon; the panorama's sun disc sits low near the
  horizon and was accepted as-is rather than baked-rotated).

## Mobile optimisation

- Texture downscaled to **1024×512** (51.2 dB PSNR vs the 2048×1024 source —
  visually lossless for a smooth sky; 4× less memory).
- Import: **VRAM Compressed** (`compress/mode=2`) with **mipmaps** enabled. The
  project already sets `import_etc2_astc=true`, so Godot baked both an
  **ETC2** variant (mobile GLES3) and an **S3TC/DXT** variant (desktop GL):
  341 KB each instead of 2 MB raw RGBA.
- Runtime GPU memory for the sky: ~0.34 MB (desktop) — no uncompressed
  high-memory textures loaded.

## Tuning (v0.3.4.26)

- Exposure: the environment's ACES `tonemap_exposure` was trimmed 0.94 → 0.88 to
  keep the brighter cloud deck of the new sky from washing the frame out.

## Verification

- `godot --headless --path . --import`: 0 errors; the panorama and the tail-lens
  mask imported cleanly (`CompressedTexture2D`, etc2+s3tc).
- In-game captures (Xvfb + llvmpipe, real renderer): `sky_gameplay_heading_a.png`
  and `sky_gameplay_heading_b.png` (two different car headings) plus the full
  fix-evidence set — see `kilometer2/screenshots/`. The sky renders as a
  continuous blue-with-clouds dome (no seam column, no horizon banding
  detected in the captured gradient), and the track/vehicles/HUD are unchanged.
- Full CI (`qa/ci.sh --gates --import`): 42 entrypoints, 24,344 checks, 0 failures.
