# بازطراحی منوی انتخاب خودرو — تحلیل ریشه‌ای و معماری جدید

نسخه: Kilometer 2 `v0.4.0` — تاریخ: ۲۰۲۶-۱۲-۰۱ (دور ششم)
فایل‌های درگیر: `scripts/ui/vehicle_carousel.gd` (جدید)، `scripts/ui/vehicle_rail_progress.gd` (جدید)،
`assets/shaders/ui_edge_fade.gdshader` (جدید)، `scripts/ui/main_menu.gd` (بازنویسی بخش گاراژ)،
`assets/shaders/ui_card_art.gdshader` (پاک‌سازی)، حذف `ui_rail_fade.gdshader` و `ui_rail_fade.gdshaderinc`.

> **یادداشت v0.4.1 (دور هفتم):** این گزارش رفتار رِیلِ نسخهٔ v0.4.0 را شرح می‌دهد؛ در آن نسخه، رهاکردن swipe نزدیک‌ترین خودرو را انتخاب می‌کرد. در تغییر بعدی که همچنان در سورس کنونی حفظ شده، drag / wheel / کلیدهای جهت فقط نوار را جابه‌جا می‌کنند و انتخاب خودرو فقط با فعال‌سازی صریح کارت انجام می‌شود. آزمون‌های جاری: `tests/test_vehicle_rail.gd` و `documentation/TESTING.md`.

---

## ۱) تحلیل ریشه‌ای سه باگی که گزارش شد

### باگ ۱ — «با انگشت نمی‌شود نوار را کشید؛ هر کشیدن یک کلیک حساب می‌شود»

**ریشه:** نوار قدیمی یک `ScrollContainer` بود که کارت‌ها داخلش `Button` بودند. در گودو ۴ هر
`Button` به‌صورت پیش‌فرض `mouse_filter = MOUSE_FILTER_STOP` دارد؛ یعنی رویداد لمس را **می‌بلعد**
و به والد نمی‌رساند. نتیجه:

* `ScrollContainer` هیچ‌وقت `InputEventScreenDrag` نمی‌دید، پس کشیدنِ انگشت هیچ حرکتی ایجاد نمی‌کرد؛
* در لحظهٔ رهاکردن، `Button` همان لمس را به‌عنوان `pressed` تفسیر می‌کرد → «کشیدن = کلیک»؛
* `follow_focus = true` روی `ScrollContainer` و تویین‌های `_scroll_rail_to()` هم هم‌زمان با انگشت
  `scroll_horizontal` را جابه‌جا می‌کردند، پس حتی اگر اسکرول هم راه می‌افتاد، با انگشت می‌جنگید؛
* در `project.godot` هیچ `gui/common/default_scroll_deadzone` تعریف نشده بود، پس آستانهٔ
  تشخیص «تپ» از «کشیدن» عملاً به رفتار پیش‌فرض گودو واگذار شده بود.

**درمان در طراحی جدید:** نوار دیگر `ScrollContainer` نیست. یک کنترل اختصاصی
(`VehicleCarousel`) مالک رویدادهای اشاره‌گر است و کارت‌ها **فقط تصویر** هستند
(`MOUSE_FILTER_IGNORE`). بنابراین:

* هر `InputEventScreenTouch/Drag` اول به خودِ کاریزل می‌رسد؛
* تا وقتی جابه‌جایی کمتر از `DRAG_DEADZONE = 16px` است، حرکت نادیده گرفته می‌شود (لرزش انگشت =
  تپ)؛
* بعد از عبور از آستانه، کشیدن مستقیماً `_scroll` را جابه‌جا می‌کند و کارتِ زیر انگشت دیگر
  `pressed` نمی‌شود؛
* در رهاکردن، اگر جابه‌جایی از آستانه گذشته باشد «تپ» رخ نمی‌دهد؛ فقط نوار با اینرسی می‌لغزد و
  روی نزدیک‌ترین کارت می‌نشیند و همان خودرو انتخاب می‌شود (swipe-to-choose، رفتار طبیعی موبایل).

### باگ ۲ — «کارت‌ها یک‌هو نزدیک لبه غیب می‌شوند»

**ریشه:** شیدر `ui_rail_fade.gdshaderinc` روی **هر کارت** یک رمپ آلفا بر اساس موقعیت جهانی کارت
اعمال می‌کرد (`fade_left` / `fade_right` / `fade_w = 40`). پارامترها هر بار در `_update_rail_fades()`
روی اسکرول و روی تغییر انتخاب از نو حساب می‌شدند. چون آلفای خودِ کارت به صفر می‌رسید:

* کارتی که از لبه بیرون می‌زد، در فاصلهٔ کوتاهی کاملاً ناپدید می‌شد (پاپ‌ینگ)؛
* همان کارت با اولین پیکسل اسکرول دوباره ظاهر می‌شد، پس با هر حرکت انگشت «چشمک» می‌زد؛
* `_layout_vehicle_rail()` در هر تغییر اندازه، با `_scroll_rail_to()` مرکز را دوباره حساب می‌کرد و
  یک تویین جدید روی اسکرول می‌انداخت؛ روی گوشیِ چرخیده (resize هنگام چرخش) این تویین‌ها روی هم
  می‌افتادند و نوار می‌پرید.

**درمان:** آلفای کارت‌ها **هرگز** دست نمی‌خورد. به‌جای آن دو نوار گرادیانی
(`ui_edge_fade.gdshader`) *روی* نوار کشیده می‌شود که از **رنگ سَلب** (سطحی که کارت‌ها رویش
نشسته‌اند) تا شفاف محو می‌شود. یعنی کارت زیر لبه «در رنگ سَلب حل می‌شود»، دقیقاً همان‌جوری که خودِ
سَلب کشیده شده؛ هیچ‌وقت به آلفای صفر نمی‌رسد، پس هیچ‌وقت نمی‌پرد. چون رنگ پوشش با رنگ سَلب یکی است،
این کار در هر سرعت اسکرول و در هر اندازهٔ صفحه یکسان دیده می‌شود.

### باگ ۳ — «فلش‌های گوشه را بردار»

**ریشه:** دو `Button` با گلیف `‹` و `›` (`RAIL_ARROW_W = 40`) در دو گوشهٔ ردیف، که علاوه بر
زشتی، ۸۰ پیکسل از عرض نوار را می‌خوردند و روی گوشی هم هدف لمس کوچکی بودند.

**درمان:** کامل حذف شدند (`_make_rail_arrow`, `_rail_prev`, `_rail_next`, `RAIL_ARROW_W`).
کارکردشان به سه راه طبیعی منتقل شد: کشیدن با انگشت، چرخ ماوس/تاچ‌پد، و کلیدهای جهت‌دار. برای
اینکه بازیکن بفهمد خودروی دیگری هم هست، یک **نوار پیشرفت باریک و بخش‌بخش**
(`VehicleRailProgress`: یک قطعه برای هر خودرو، قطعهٔ خودروی انتخابی نارنجی) زیر نوار نشسته است.

---

## ۲) معماری جدید

```
VehiclePager (Control)                      ← سلولِ داک، همان نام قبلی برای سازگاری
└─ VehicleRailPanel (Panel)                 ← سَلب مات با گوشهٔ گرد و حاشیهٔ موی‌باریک
   ├─ VehicleCarousel (VehicleCarousel)     ← مالک لمس/چرخ/کیبورد، clip_contents
   │  ├─ VehicleThumb0 … 6 (Button)         ← فقط تصویر + متن؛ MOUSE_FILTER_IGNORE
   │  ├─ VehicleEdgeFadeLeft  (ColorRect + ui_edge_fade)
   │  └─ VehicleEdgeFadeRight (ColorRect + ui_edge_fade, flip=true)
   └─ VehicleRailProgress (VehicleRailProgress)
```

### API کاریزل

| عضو | کار |
| --- | --- |
| `add_card(node)` / `cards()` / `card_at(i)` | مدیریت کارت‌ها |
| `set_card_size(w, h)` | اندازهٔ کارت و بازچینش کامل |
| `scroll_to_index(i, animate)` | بردن خودروی `i` به وسط (با احترام به `UiTheme.reduce_motion`) |
| `scroll_for_index(i)` / `current_index()` / `max_scroll()` | هندسهٔ اسکرول |
| `feed_event(ev)` | همان مسیر `_gui_input`، برای تست و ضبط ویدیو |
| سیگنال `card_tapped(i)` | تپ روی یک کارت |
| سیگنال `card_centered(i)` | بعد از رهاکردن، نوار روی کارت `i` نشست |
| سیگنال `step_requested(dir)` | چرخ ماوس / کلید چپ-راست / گیم‌پد |
| سیگنال `card_hovered(i)` | بازخورد هاور دسکتاپ (چون کارت‌ها خودشان رویداد نمی‌گیرند) |

### ریاضیات اسکرول (RTL)

* `_card_offset(i) = i · (w + separation)`
* `_card_left(i) = size.x − w − (_card_offset(i) − scroll)`  ← کارت ۰ سمت راست
* `scroll_for_index(i) = clamp(i·step − (size.x − w)/2, 0, content_width − size.x)`
* `max_scroll() = content_width − size.x`

یعنی دو انتهای نوار «چسبیده» است (سَلب هیچ‌وقت نیمه‌خالی نمی‌ماند) و خودروهای میانی وسط
می‌نشینند. `_index_nearest()` معکوسِ همین تابع است (نه «نزدیک‌ترین به مرکز»)، وگرنه در انتهای
محدودشده چند مقدار اسکرول به یک کارت نگاشت می‌شد و رهاکردن، خودروی اشتباه را انتخاب می‌کرد.

حرکت: `_scroll = lerp(_scroll, _target, 1 − exp(−13·dt))` — بدون تویین و بدون `Tween` جدید در هر
فریم، پس resize و چرخش گوشی هیچ‌وقت روی انیمیشن قبلی سوار نمی‌شود.

### چیدمان

همهٔ هندسه در یک نقطه حساب می‌شود (`_resize_rail_cards`):
عرض سَلب = عرض داک، `card_w = clamp(inner / 3.4, 148/164, 268)`، `card_h = 0.72·card_w` محدود به
بودجهٔ ارتفاع صفحه. چون `canvas_items + keep_height` ممکن است روی گوشی ۸۴۴×۳۹۰ یک viewport منطقی
۱۵۵۸×۷۲۰ بسازد، اندازهٔ متن در پیکسلِ خروجی محاسبه و دوباره به واحد منطقی تبدیل می‌شود:
`scale_y = window_height / logical_viewport_height`، `card_px = card_h·scale_y`، و اگر
`card_px < 124` خط مشخصات پنهان می‌شود؛ نام خودرو با اندازهٔ حداقل ۱۲ پیکسل باقی می‌ماند.

---

## ۳) آزمون‌ها

`tests/test_vehicle_rail.gd` از ۳۳ به **۶۱** بررسی رسید و مستقیماً همان سه باگ را می‌سنجد (شامل رگرسیون واقعیِ مقیاس پیکسلی گوشی افقی):

* `no_previous_arrow` / `no_next_arrow` / `no_arrow_glyph_button_left_in_the_menu`
* `no_scroll_container_behind_the_cards`
* `no_card_is_made_transparent_at_the_edges` / `no_per_card_fade_left_in_the_art_shader`
* `the_strip_has_two_edge_dissolves` / `dissolve_matches_the_slab_colour` / `right_dissolve_is_mirrored`
* **`finger_drag_scrolls_the_strip`** — یک کشیدن واقعیِ ۵ مرحله‌ای لمس (`ScreenTouch` + `ScreenDrag`)
* **`a_swipe_ends_on_another_car`** و **`the_selected_car_is_the_one_under_the_middle`**
* `tapping_a_card_picks_that_car`
* `a_wobble_inside_the_deadzone_keeps_the_car` / `the_wobble_does_not_scroll_the_strip`
* `mouse_wheel_steps_to_the_next_car` / `left_key_walks_to_the_next_car_in_rtl`
* `first_car_starts_at_the_start_edge` / `last_car_ends_at_the_far_edge` / `a_middle_car_rests_in_the_middle`
* `layout_390x844` / `844x390` / `1280x720` — هر کارت جای معتبر و ارتفاع در بودجه
* `short_phone_uses_rendered_pixel_scale` / `844x390_hides_unreadable_spec_line` / `desktop_keeps_the_spec_line`

`tests/test_layout_modes.gd` هم از `_rail`/`_rail_row` به `_carousel` منتقل شد (۱۸ بررسی).
