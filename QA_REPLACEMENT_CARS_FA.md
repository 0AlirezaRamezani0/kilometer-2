# گزارش QA — جایگزینی خودروها در Kilometer 2

**تاریخ:** 2026-12-06 · **Godot:** 4.7.2.stable.official.ed1daf0bf · **وضعیت:** تأییدشده در آزمون‌های sandbox

## نتیجه

| مورد | نتیجه |
|---|---:|
| مجموعهٔ CI (`qa/ci.sh --no-smoke`) | **۳۸ entrypoint، ۲۴٬۲۷۹ check، صفر failure، صفر script/engine error** |
| Boot smoke | **۲۰/۲۰ passed، صفر engine error** |
| کاتالوگ و فایل‌های preview | **۶۸/۶۸ passed** |
| سفارشی‌سازی گاراژ | **۶۵/۶۵ passed** |
| صدای موتور و mapping | **۲۷/۲۷ passed** |
| جایگزینی نمایشگاه/فیزیک | **۱۲۴/۱۲۴ passed** |
| loading flow | **۲۳/۲۳ passed** |
| صحنه‌های GLB | import موفق در Godot 4.7.2؛ صحنه‌های Showcase/Vehicle در آزمون‌ها بارگذاری شدند |

آزمون فیزیک بررسی کرد هر سه خودرو روی زمین با چهار چرخ تماسی قرار می‌گیرند، درجا creep ندارند، با گاز شتاب می‌گیرند، مستقیم حرکت می‌کنند، ترمز می‌کنند و فرمان می‌پذیرند. آزمون منو نیز وجود چرخ‌های نمایشگاه، کارت‌ها و loading art جدید را بررسی کرد.

## خودروها و مدل‌های انتخابی

| خودرو | GLB انتخابی | SHA-256 GLB | فاصلهٔ محوری | شعاع تایر |
|---|---|---|---:|---:|
| IKCO Dena Plus Turbo | `assets/vehicle/replacements/dena_plus/dena_plus.glb` | `fc1331504add7a6bde18af56f90c687e3c02ba754201dbac7ca93e1c4b4f61d4` | 2.6691 m | 0.3210 m |
| IKCO Peugeot Pars TU5 | `assets/vehicle/replacements/pars_tu5/pars_tu5.glb` | `ee1257a5b5fe38fc3bbb4931630af9685db1728424425527645d0e3203bc8720` | 2.5657 m | 0.3027 m |
| Peugeot 206 SD | `assets/vehicle/replacements/206_sd/206_sd.glb` | `2781619d71b263631f7a679dc9d0f5e76616cff67f6a178b1afbd6f7ebdece2d` | 2.4430 m | 0.3027 m |

هش SHA-256 هر سه GLB با عضو متناظر در ZIP کامل همان خودرو برابر شد؛ SHA-256 خود ZIPها نیز در `REPLACEMENT_ASSET_MANIFEST.json` ثبت شده است.

## دامنهٔ یکپارچه‌سازی

- جایگزینی سه slot قبلی، بدون تغییر تعداد شش خودرو.
- صحنه‌های Vehicle، Showcase و Visual جدید با کنترلر فیزیک موجود.
- چرخش مدل‌های با جلو در `-Z` به جلو قراردادی بازی (`+Z`)؛ چهار پیوت wheel از مدل‌ها حفظ شده و با تعلیق فیزیکی متصل است.
- رنگ بدنه، finish، tint شیشهٔ کابین، رنگ رینگ با نام متریال‌های تاییدشده، ارتفاع خودرو و tuning فیزیک به سیستم مشترک وصل‌اند.
- SpotLight runtime برای چراغ جلو و telemetry چراغ ترمز اضافه شده است.
- کارت‌های انتخاب خودرو، fallback thumbnails، loading plates افقی/عمودی و تصویر intro چندخودرویی از رندرهای موجود در بسته‌های Drive آماده شده‌اند.
- دارایی‌های بدنه و UI منسوخ سه خودرو از کپی کاری پروژه پاک شده‌اند.

## محدودیت‌ها و کارهای خارج از این بسته

- Android SDK/build-tools در محیط موجود نیست؛ **APK/Android export نساختیم و روی دستگاه واقعی آزمایش نشد**.
- فایل‌های بستهٔ خودرو، مجوز تجاری صریح برای بازتوزیع مدل‌های GTA SA را اثبات نمی‌کنند؛ پیش از انتشار تجاری/عمومی، مجوز صاحب حق باید جداگانه تایید شود.
- صدای موتور اختصاصی این مدل‌ها در ZIPها نبود؛ loopهای قبلی پروژه برای سه slot جدید به‌صورت موقت نگه داشته شده‌اند. این صداها ضبط اختصاصی مدل جدید نیستند.
- telemetry عقربه‌های کابین مدل‌های جدید به‌صورت کامل به HUD متصل نشده است.
- GLBهای Dena/Pars و Peugeot 206 (Godot-ready) وارد و داخل پروژه بارگذاری شده‌اند؛ ویرایش source `.blend` انجام نشد.

## فایل‌ها

- `REPLACEMENT_INTEGRATION_FA.md` — یادداشت فنی یکپارچه‌سازی
- `REPLACEMENT_ASSET_MANIFEST.json` — شناسه‌ها، مسیرها و هش‌های منبع
- `reports/ci_summary.json` — خلاصهٔ آخرین CI موفق
- `assets/ui/vehicle_cards/` و `assets/ui/loading/` — previewهای منو و loading
