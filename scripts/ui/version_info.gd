class_name VersionInfo
extends RefCounted

## Single source of truth for the build version.
## Before this file the version string was duplicated in three places
## (export_presets.cfg, the main-menu pill and the README), and they had
## already drifted apart: the menu said 4.2.0-b7 while the docs said 4.0.0.
## Change `BUILD` here, then run `python3 tools/sync_version.py` from the
## project root to push the value into export_presets.cfg and the docs.

const BASE := "v0.3.4"
const TRACK := "stable"
## Android/Play versionCode — must only ever increase.
## v0.1-b2 was an undelivered redesign branch (session 1); b3 skips to code 3
## so the versionCode stays monotonic even if a b2 build was ever installed.
## v0.1-b4 (desert-garage showroom stage) used code 4; v0.1-b5 (optimised
## garage asset, wheel-seating fix) used code 5; v0.2-b1 (desert circuit map
## replaces the proving ground, identity-v2 loading screen mounted) uses code 6.
## v0.2-b2 (map + collision rework: barrier-aware plan, real overpass elevation, invisible
## walls removed, 3 s simulated loading dwell) uses code 7.
## v0.2-b2-racetrack-obj (the delivered desert circuit replaced by racetrack.obj; centreline,
## collision and surface regenerated from that mesh) uses code 8.
## v0.2-b4-brand-lan (brand loading lockup, K2 app icon and boot splash, LAN host discovery)
## used code 10. v0.2-b5-logo-shoulders (loading screen back to the studio car render with the
## KILOMETER logotype only, pale shoulder ribbons dropped from the drawn deck, start gantry
## rebuilt so the countdown lamps no longer float) uses code 11.
## v0.2-b6-clean-road (guard rails no longer drawn — the invisible walls stay — and an opaque
## brand-black launcher icon so the Android launch splash can never show a white card) uses code 12.
## v0.3-b1-android-lan (Android LAN multiplayer fixes: Wi-Fi/multicast permissions, interface-aware
## LAN IP selection, port 42425 discovery/advertise fix, periodic beacons & hotspot subnet/gateway
## targets, Persian-numeral IP normalization, SceneTransition queuing, and LAN sync freeze fix)
## used code 13.
## v0.3-b2-android-lan (Build 2 Android LAN fixes: standard boolean manifest permissions for
## non-Gradle export, ENet explicit IPv4 0.0.0.0 bind & reconnect slots, /24 unicast discovery
## sweep bypassing Wi-Fi broadcast filters, reliable _ack_vehicle handshake eliminating async
## scene-load sync deadlock, Basis orthonormalization, and live lobby IP refresh) uses code 14.
## v0.3.1 (Unified Garage submenu + per-vehicle visual/Jolt tuning & LAN sync, 6-car engine
## audio/UV/glass-lamp/collision polish, two-card Solo/LAN Mode Selection modal, seamless black
## asphalt road PBR pipeline, zero-FPS-drop sky IBL/clearcoat/contact-shadow & shadow-caster
## pruning, SoA telemetry optimization, 42.6% lossless asset size reduction, AI-friendly source
## index & 4 Godot 4.7 optimization skills) used code 15.
## v0.3.2 (15 new Blender Cycles loading-screen renders with verified zero-clipping wheel/body
## alignment across all 6 cars, 3-car V-formation intro & golden-hour desert circuit map plate;
## LAN ENet reliability upgrade: deferred peer teardown eliminating SIGSEGV on disconnect,
## 15s/30s ENet timeouts for Android scene loading, gated _sync_state RPCs, Wi-Fi Direct p2p
## & virtual-adapter filtering, Android 12+ hotspot IP merge, dual-stack bind fallback) uses code 16.
## v0.3.3 (7th car «سایپا شاهین» added to the catalog with its own visual rig, engine audio slot
## and garage customisation; the desert circuit wholesale-replaced by «MAP V3» — the industrial
## depot free-drive map; LAN disconnect-during-load guard added to lan_game so a session torn
## down while the loading screen is up can no longer raise an engine error) uses code 17.
## v0.4.0 (the garage car picker rebuilt from scratch: the ScrollContainer-behind-Buttons rail
## replaced by `VehicleCarousel`, which owns the pointer so a finger drag scrolls and a tap picks;
## the corner arrow buttons deleted; the per-card alpha fade replaced by one edge-dissolve overlay
## in the slab colour, so cards can no longer pop out at the edges; segmented progress bar added)
## used code 18.
## v0.4.1 (six-vehicle fleet cleanup; landscape-only menu; dragging, wheel and arrow keys scroll
## the vehicle rail without selecting; explicit card activation changes the chosen vehicle; showroom
## camera bounds and regression coverage refreshed) uses code 19.
## v0.3.4 hardens settings, customization and LAN state; code 20 follows the
## retained v0.3.3 source at code 19 (and the historical v0.4.1 code 19).
## v0.3.5 keeps the card Studio, corrects clipped focus rings and makes
## option groups reflow with measured spacing; Android code increased to 21.
## v0.3.4 stable is the requested label for the source-only camera correction,
## based on v0.3.5. Reserve code 22 so a future Android export stays monotonic.
## v0.3.4.24 (replacement-car polish: authored Blender studio cards/loading plates,
## wheel rest-basis fix, body-only ride height, energetic brake lights) uses code 24.
## v0.3.4.25 (segment-precise brake lenses, cloudy panorama skybox) uses code 25.
## v0.3.4.26 (lens-glass material, livelier sky, tonemap trim, Linux+Android exports) uses code 26.
const CODE := 26
const BUILD := BASE if TRACK == "" else (BASE + " " + TRACK)
const DISPLAY := "K2 · " + BUILD
