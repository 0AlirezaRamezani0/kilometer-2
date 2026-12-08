# اسکله — نقشهٔ «MAP V3»

> v0.3.3 — نقشهٔ پیست بیابانی (Desert Circuit) بازنشسته شد و **حالت مسابقه** («پیست») کامل حذف شد.
> بازی از این نسخه یک نقشهٔ رانندگی آزاد دارد: محوطهٔ صنعتی/اسکلهٔ «MAP V3».

## ۱) چه چیزی حذف شد و چه چیزی ماند

| موضوع | v0.3.2 (پیست بیابانی) | v0.3.3 (اسکله) |
|---|---|---|
| خط فرضی مسابقه | `assets/track/centerline.json` (۳۵۶ نمونه) | حذف — نقشه آزاد |
| برخورد نوار آسفالت و دیوارها | `collision.json` (۷۱۲ منشور) | حذف |
| چراغ‌های شروع (۵ لامپ) | `StartLamp0..4` + گنتری | حذف |
| بخش‌های مسیر (sector) | ۱۲ دروازه + زمان دور | حذف |
| هشدار مسیر اشتباه / خارج از مسیر | `DesertCircuit` telemetry | حذف |
| چیپ زمان دور در HUD | `LapTimeChip` | حذف |
| رفتارهای عمومی نقشه | `get_spawn_transform()`، `set_shadow_quality()`، `race_ready()` (no-op) | **ماند** |
| API نگه‌داشته‌شده | — | `get_spawn_transform()`، `get_spawn_point_node()`، `set_shadow_quality(tier)`، `get_track_length()` (۰٫۰)، `get_lap_state()` (حالت بی‌کار، `sectors_total == 0`) |

`main_driving_template.gd` دیگر هر فریم `update_telemetry()` را صدا نمی‌زند و `race_ready()` یک no-op
عمدی است (فراخوانیٔ `SceneTransition` و سوییت `test_loading_scene_flow` آن را می‌خواهند ولی چیزی
برای مسلح‌کردن وجود ندارد). کلاس `DesertCircuit` و فایل‌های `scripts/track/`، `assets/track/` و
`tools/track_survey/` حذف شده‌اند.

## ۲) هنر نقشه — «MAP V3»

فایل: `assets/map/depot_map_v3.glb` (یک GLB تک‌فایله، تکسچرها داخل فایل).

| مورد | قبل (FBX اصلی) | نسخهٔ وارد‌شده (Merged) |
|---|---|---|
| آبجکت / MeshInstance | ۱٬۹۸۳ / ۱٬۸۴۲ | ۱ / **۱** |
| Draw call | ~۱٬۸۶۳ | **۶۱** (یک سطح به ازای هر متریال) |
| مثلث | ۲۵۵٬۳۰۶ | ۲۵۵٬۳۰۶ (هیچ دِسیمیشنی انجام نشد) |
| تکسچر یکتا | ۱۱۳ لودشده (۵۵ یکتا) | ۵۵ (JPEG q90، دو PNG با آلفای واقعی) |
| حالت متریال | بیشتر BLEND (اشتباه) | OPAQUE، جز `Lattice_v1`/`Atlas` با alpha CLIP |
| اکستنشن‌ها | — | هیچ (بدون Draco / meshopt / quantization / KTX2) → ایمپورتر Godot 4 سالم |
| ابعاد محوطه | — | **۴۴۶٫۰ × ۳۹۸٫۰ متر**، حصار بتنی دور تا دور |
| سطح زمین | — | آسفالت یک‌دست (متریال `Seamless_asphalt_v1`) در ارتفاع `y ≈ 0.06` |

تکسچرها هنگام ایمپورت با `gltf/embedded_image_handling=2` (Embed as Uncompressed — Godot
خودش VRAM-compress می‌کند) داخل فایل می‌مانند: **۵۵ فایل تکسچر جدا در مخزن ساخته نمی‌شود** و
پوشهٔ `assets/map/` فقط دو فایل دارد (`depot_map_v3.glb` و `asphalt_ground.jpg`). با
`Project Settings → VRAM Compression → ETC2/ASTC` (که در این پروژه روشن است) خود موتور روی
اندروید فشرده‌سازی می‌کند.

## ۳) بهینه‌سازی‌هایی که در همین مخزن انجام می‌شود

1. **یک MeshInstance3D = ۶۱ دراوکال.** سوییت `test_depot_map.gd` عدد را قفل می‌کند
   (`map_surface_count() == 61`) تا اگر روزی کسی فایل ماژولار ۱٬۸۶۳-دراوکالی را جای این فایل
   بگذارد، تست قرمز شود.
2. **حذف کامل نقشه از پاس سایه.** `_prune_shadow_casters()` روی همهٔ MeshInstance3Dهای هنر
   `SHADOW_CASTING_SETTING_OFF` می‌گذارد: ۲۵۵ هزار مثلث در پاس سایهٔ جهت‌دار روی موبایل یعنی
   دوباره‌رندر شدن کل محوطه به ازای هر split. خورشید ظهرگاهی و محوطهٔ تخت چیزی از این حذف
   نمی‌بازد.
3. **کالیژن جعبه‌ای، نه trimesh — و در یک شکل، نه ۸۳۲ نود.** `tools/map_survey/survey.py` هنر را
   یک‌بار آفلاین اسکن می‌کند (شبکهٔ اشغال ۱ متری از نمای XZ مثلث‌ها + پوشش مستطیلی حریصانه + ادغام
   مستطیل‌های هم‌راستا) و `assets/map/obstacles.json` با **۸۳۲ جعبه** می‌سازد. این ۸۳۲ جعبه
   در یک `ConcavePolygonShape3D` پخته می‌شوند (۱۲ مثلث برای هر جعبه ≈ ۱۰٬۰۰۰ مثلث، یک
   `CollisionShape3D`): همان سطح برخورد، بدون ۸۳۲ نود اضافه. نسخهٔ اولِ این فایل برای هر جعبه یک
   `BoxShape3D` جدا می‌ساخت و `qa/perf_gate.gd` همان‌جا گرفت — صحنهٔ رانندگی از ۵۷۲ به **۱٬۳۴۵
   نود** و از ۳٬۲۱۲ به **۴٬۹۳۳ آبجکت** رسیده بود. الان همان صحنه **۵۱۴ نود** و **۳٬۲۷۱
   آبجکت** است، یعنی حتی از قبل از ورود نقشه هم کمتر.
   دادن ۲۵۵٬۳۰۶ مثلث به یک body استاتیک روی گوشی هم گزینه نبود.
4. **یک صفحهٔ زمین، یک دراوکال، یک شکل برخورد.** `PlaneMesh` ۱٬۲۰۰ × ۱٬۲۰۰ متری با آسفالت
   tileable (UV جهانی، tile ۸ متری) به‌عنوان کف بیرون محوطه؛ بدون subdivide، بدون shadow.
5. **بیرون از محوطه هم زمین هست.** ماشین اگر از دروازه بیرون برود روی همان صفحه می‌ماند
   (سوییت `test_depot_drive.gd`: ۱۵۰ متر بیرون از حصار، خودرو روی زمین و ساکن).
6. **بدون LOD دستی، بدون HUD جدید، بدون شیدر سنگین.** همه‌چیز با `StandardMaterial3D` خودِ
   ایمپورتر.
7. **تکسچرها برای بودجهٔ موبایل کوچک می‌شوند.** بستهٔ تحویلی ۴۱ شیت ۱۰۲۴² یا بزرگ‌تر داشت (یک شیت
   ۲۰۴۸ × ۱۰۲۴)، یعنی حدود **۱۸۰ مگابایت تکسچر دیکود‌شده** در RAM؛ همین کار باعث شد `perf_gate`
   حافظهٔ صحنهٔ رانندگی را از ۱۱۸ به ۱۴۵ مگابایت ببرد. `tools/map_survey/optimize_textures.py`
   همه را (از جمله شیت خیابان) نصف می‌کند: **۵۵ شیت، ۵۰٫۹ مگابایت دیکود‌شده**، GLB از ۲۹٫۵ به
   **۱۹٫۰ مگابایت**. تکسچرهای نرمال و roughness در این نقشه وجود ندارند (همه albedo هستند)، پس
   `meshes/ensure_tangents=false` در `.import` تانژنت ۱۶ بایتی هر رأس را هم حذف می‌کند.
   اسکریپت idempotent است؛ نسخهٔ اصلی با `KEEP_LARGE` قابل بازگردانی است.

## ۴) ابزار بازساخت نقشه

```bash
python3 tools/map_survey/survey.py                # → assets/map/{obstacles,ground}.json
python3 tools/map_survey/survey.py --preview      # + /tmp/map_survey_preview.png
python3 tools/map_survey/optimize_textures.py     # کوچک‌کردن تکسچرهای GLB (idempotent)
python3 tools/map_survey/optimize_textures.py --dry-run   # فقط گزارش صرفه‌جویی
```

خروجی `ground.json` هم ارتفاع سطح محوطه (`yard_y`) و هم نقطهٔ تولد را می‌دهد: مرکز
«جادارترین» قطعهٔ خیابان (`Road_with_pavements_v1`) داخل حصار، با جهت محور اصلی همان قطعه.
نقطهٔ فعلی: `(45.50, 0.06, -85.45)` با **۲۳ متر فضای آزاد** و یاو ۹۰ درجه.

## ۵) آنچه تست‌ها قفل می‌کنند

`tests/test_depot_map.gd` (۴۱ بررسی):

| بررسی | چرا |
|---|---|
| `depot_costs_61_draw_calls` | بودجهٔ موبایل همان چیزی است که این نسخه تحویل داده |
| `merged_glb_is_a_single_mesh_instance` | اگر کسی فایل ماژولار را جایگزین کند، ۱٬۸۶۳ دراوکال برمی‌گردد |
| `map_glb_has_no_loose_textures` | ایمپورت تک‌فایله بماند |
| `no_shadow_casters_in_the_yard` | پاس سایه تمیز بماند |
| `obstacle_plan_is_coarse_boxes` / `obstacle_shape_is_box_budgeted` | کالیژن از جعبه‌های surveyed، پخته در یک شکل با بودجهٔ مثلث |
| `obstacles_are_one_collision_shape` | ۸۳۲ نود `CollisionShape3D` برنگردد (رگرسیون perf_gate) |
| `no_sector_gates_left`, `start_gantry_lamps_removed`, `race_ready_is_a_no_op`, `hud_has_no_lap_chip` | حالت مسابقه واقعاً حذف شده باشد |
| `spawn_sits_on_the_surveyed_road`, `spawn_faces_down_the_road` | تولد روی خیابان و هم‌جهت با آن |
| `depot_footprint_is_446_by_398_m` | مقیاس نقشه حفظ شود |

`tests/test_depot_drive.gd` (۱۰ بررسی): خودرو روی زمین می‌ایستد، گاز می‌خورد و راه می‌افتد،
گریپ سطح همان `DepotMap.YARD_GRIP` است، بیرون از حصار از دنیا نمی‌افتد، و حصار محوطه جلوی
ماشین را می‌گیرد (عبور از هنر ممکن نیست).

## ۶) نکات مهندسی

- **نام گرهٔ نقشه هنوز `EngineeredTestTrack` است.** صحنهٔ LAN، سوییت `test_loading_scene_flow`
  و ابزارهای QA با همین نام به آن می‌رسند؛ تغییر نام فقط برای زیبایی، سه فایل دیگر را می‌شکست.
- **`track_ref` در HUD نوعش `DepotMap` است** ولی قراردادش همان یک متد `set_shadow_quality()`
  است؛ HUD هیچ دانش دیگری از نقشه ندارد.
- **مقیاس:** ماشین ۴٫۶۵ متر است، محوطه ۴۴۶ متر — نسبت همان است که در پکیج اصلی تحویل داده شد؛
  هیچ scale‌ای روی `MapModel` اعمال نشده، فقط `+11.5 m` بالا آمده تا سطح زمین روی `y = 0` بیفتد.
