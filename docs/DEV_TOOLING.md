# Kilometer 2 — توسعه و دیباگ: ابزارها و اسکیل‌ها

> نسخه مبنا: **v0.3.3** (کد ۱۹) · موتور: **Godot 4.7.2-stable** · رندرر: `gl_compatibility`
> این سند ابزارهای توسعه/دیباگِ اضافه‌شده و روش استفاده از آن‌ها را توضیح می‌دهد.
> برای روش عمومی کار: [`AGENTS.md`](../AGENTS.md) · نقشه فایل‌ها: [`PROJECT_INDEX.md`](../PROJECT_INDEX.md)
> اسکیل اختصاصی عامل‌ها: [`.agents/skills/kilometer2-debugging-and-dev-tooling`](../.agents/skills/kilometer2-debugging-and-dev-tooling/SKILL.md)

---

## ۱. چرا این ابزارها اضافه شدند (نتیجه بررسی v0.3.2)

پروژه از نظر کیفیت پایه وضعیت خوبی دارد: **۲۲ سوییت هدلس / ۱۰۱۴ چک / ۰ خطا** روی Godot 4.7.2
(همین بررسی، بازتولید شد). اما سه شکاف واقعی وجود داشت:

| شکاف | اثر | ابزار جبران |
|---|---|---|
| تست‌ها فقط stdout را grep می‌کنند | موتور می‌تواند صدها `ERROR:` بدهد و همه‌چیز «سبز» بماند | `qa/support/k2_log_capture.gd` + `qa/soak.gd` + `qa/smoke_boot.gd` |
| هیچ تستی مسیر واقعی اجرای بازی را نمی‌راند (منو → گاراژ → حالت بازی → رانندگی → توقف) | خطاهای ترتیب ساخت صحنه فقط روی دستگاه دیده می‌شد | `qa/smoke_boot.gd` |
| CHANGELOG از «two-process live ENet roundtrip» حرف می‌زد اما هیچ هارنسی در مخزن نبود | باگ کلاس SIGSEGV/disconnect قابل بازتولید نبود | `qa/lan_debug.sh` + `qa/lan_probe.gd` |
| `perf_probe.gd` عدد چاپ می‌کرد ولی هیچ‌چیز fail نمی‌شد | افت کارایی/نشتی بی‌صدا | `qa/perf_gate.gd` (+ `qa/perf_baseline.json`) و `qa/soak.gd` |
| `run_tests.sh` تایم‌اوت و شمارش خطای موتور نداشت | یک سوییت معلق کل CI را می‌بلعید | `qa/ci.sh` |
| راه‌اندازی محیط (نسخه موتور، کش ایمپورت، drift نسخه، دو درخت اسکیل) دستی بود | ۲۰ دقیقه حدس‌زدن برای هر عامل | `qa/doctor.sh` |

> با همین ابزارها **دو باگ واقعی** پیدا و رفع شد؛ بخش ۸ را ببینید.

---

## ۲. دستورهای روزمره

```bash
# ۰) محیط سالم است؟ (موتور، feature tag، .godot، اسکیل‌ها، نسخه، ابزارها)
GODOT_BIN=/path/to/godot bash qa/doctor.sh

# ۱) همه تست‌ها — همان رانر قدیمی پروژه (کشف خودکار، اکنون ۲۹ سوییت)
GODOT_BIN=/path/to/godot bash qa/run_tests.sh

# ۲) دروازه کامل CI: تایم‌اوت هر سوییت + شمارش خطای موتور + دلتای تعداد چک + smoke + gates
GODOT_BIN=/path/to/godot bash qa/ci.sh --gates

# ۳) فقط یک حوزه
bash qa/ci.sh -k lan
bash qa/ci.sh -k garage

# ۴) بوت واقعی بازی (منو/گاراژ/حالت بازی/رانندگی/توقف) با ضبط خطاهای موتور
godot --headless --path . --script res://qa/smoke_boot.gd

# ۵) دو فرآیند LAN
bash qa/lan_debug.sh --mode=enet        # ENet (حمل‌ونقل اصلی)
bash qa/lan_debug.sh --mode=ws          # WebSocket/TCP
bash qa/lan_debug.sh --mode=discovery   # فقط beacon
godot --headless --path . --script res://qa/lan_probe.gd -- --selftest   # یک‌فرآیندی

# ۶) نشتی/پایداری
godot --headless --path . --script res://qa/soak.gd -- --seconds=60 --scenario=drive
godot --headless --path . --script res://qa/soak.gd -- --seconds=60 --scenario=menu

# ۷) دروازه کارایی
godot --headless --path . --script res://qa/perf_gate.gd
godot --headless --path . --script res://qa/perf_gate.gd -- --update-baseline   # آگاهانه!
```

همه‌ی فایل‌های `qa/` در هیچ preset اکسپورتی عرضه نمی‌شوند (`export_presets.cfg → exclude_filter`).

---

## ۳. ضبط خطای موتور — `qa/support/k2_log_capture.gd`

Godot 4.4+ کلاس `Logger` و `OS.add_logger()` را دارد (روی 4.7.2 تست شد). این هارنس آن را
نصب می‌کند و هر `push_error`, `push_warning` و خطای موتور را با **مسیر و شماره خط GDScript**
نگه می‌دارد:

```gdscript
const LogCapture := preload("res://qa/support/k2_log_capture.gd")
var log := LogCapture.new()
log.install()                 # نصب
… کد یا صحنه‌ای که تست می‌شود …
log.uninstall()
print(log.summary_line())     # "errors=0 warnings=2"
print(log.first_error_location())   # "res://scripts/multiplayer/lan_game.gd:50 (_ready)"
print(log.report())           # فهرست خوانا
log.save_json("reports/x.json")
```

نکته‌ی مهم: خطاهای خروجی هنگام `quit()` (`ObjectDB instances were leaked` و
`resources still in use at exit`) در ابزارها نادیده گرفته می‌شوند — این‌ها artifact خاموشی
یک `--script` هستند، نه باگ بازی (در `documentation/TESTING.md` هم همین‌طور مستند شده).

## ۴. چک‌های تست با ضبط خطا — `qa/support/test_kit.gd`

API سازگار با `check()` فعلی سوییت‌هاست، پس مهاجرت تدریجی است:

```gdscript
const TestKit := preload("res://qa/support/test_kit.gd")
var kit: TestKit

func _run_suite() -> void:
    kit = TestKit.new("test_my_area"); kit.start()
    kit.check(cond, "name", "detail")             # همان [PASS]/[FAIL] قدیمی + انتساب خطا
    kit.check_no_engine_errors("section_clean")   # اگر موتور خطا داد، تست قرمز می‌شود
    kit.check_no_error_matching("is_inside_tree") # رگرسیون یک باگ خاص
    kit.expect(guess, "soft_probe")               # اطلاعاتی، بدون شمارش
    quit(kit.finish())                            # خلاصه ماشین‌خوان + کد خروج
```

`tests/test_qa_toolkit.gd` خودِ هارنس را تست می‌کند (۱۸ چک) تا مطمئن شویم ضبط خطا
بی‌صدا از کار نمی‌افتد.

---

## ۵. آزمون دودِ بوت — `qa/smoke_boot.gd`

مسیر واقعی اجرای بازی را می‌راند و هر مرحله را با «آیا موتور خطا داد؟» می‌سنجد:
`main_menu` → خودروی نمایشگاه → گاراژ → انتخاب حالت → رانندگی → گاز دادن (باید واقعاً حرکت
کند) → تله‌متری/دور → توقف و ادامه → پاک‌سازی.

> نکته: برای گاز دادن از `hud.btn_throttle.set_simulated_press(true)` استفاده می‌کند، چون
> `VehicleHud` هر تیک ورودی لمسی خودش را روی کنترلر می‌نویسد و `set_control_inputs` را
> بازنویسی می‌کند.

## ۶. دیباگ LAN دوفرآیندی — `qa/lan_debug.sh` + `qa/lan_probe.gd`

```
qa/lan_probe.gd        نقش host / client / listener / beacon-host با متغیرهای محیطی
qa/lan_debug.sh        دو فرآیند واقعی + تایم‌اوت + جمع‌بندی هر طرف
reports/lan_probe_host.json, lan_probe_client.json   خطاهای هر طرف با file:line
```

سه حالت:

| حالت | چه چیزی را می‌سنجد |
|---|---|
| `--mode=enet` | اتصال ENet، RPC reliable دوطرفه، قطع ناگهانی بدون خطای موتور، بازگشت به IDLE |
| `--mode=ws` | همان مسیر روی WebSocket/TCP (تشخیص اینکه مشکل UDP است یا منطق سشن) |
| `--mode=discovery` | پاسخ beacon بین دو فرآیند (`K2LAN1!…`) |

متغیرهای قابل تنظیم: `K2_LAN_PORT`، `K2_LAN_DISCOVERY_PORT`، `K2_LAN_TARGET`،
`K2_LAN_TRANSPORT=ws`. جزئیات دام‌ها: بخش ۳ سند اسکیل.

## ۷. نشتی و کارایی

`qa/soak.gd` هر ثانیه `MEMORY_STATIC`, `OBJECT_NODE_COUNT`, `OBJECT_COUNT`,
`TIME_PROCESS`, `TIME_PHYSICS_PROCESS` و سرعت را نمونه‌برداری می‌کند، بودجه می‌گذارد
(±۸MB، ±۲۵۰ نود، ±۴۰۰ آبجکت) و JSON می‌نویسد: `reports/soak_<scenario>.json`.

`qa/perf_gate.gd` همان چهار صحنه‌ای را که پروژه قبلاً بنچمارک کرده اندازه می‌گیرد
(menu، driving idle، driving with throttle، paused) و با `qa/perf_baseline.json` مقایسه می‌کند:

- معیار مقایسه‌ای: `process_min_ms` (بهترین فریم) — میانگین روی ماشین مشترک ۰.۹۸ تا ۲.۷۵ms
  نوسان داشت و گیت را کاذب قرمز می‌کرد.
- سقف مطلق: `physics_ms ≤ 8`، `process_p95_ms ≤ 16` (نصف بودجه فریم ۶۰Hz).
- `draw_calls` فقط با رندر واقعی معنا دارد:
  `xvfb-run -a godot --path . --rendering-driver opengl3 --script res://qa/perf_gate.gd -- --rendered`
- `--update-baseline` فقط در همان کامیتی که دلیل هزینه جدید را توضیح می‌دهد.

## ۸. باگ‌هایی که همین ابزارها پیدا کردند (v0.3.2 → این برنچ)

1. **خواندن `multiplayer.multiplayer_peer` وقتی null است**
   (`scripts/multiplayer/lan_game.gd:75`) → موتور در هر قطع اتصال
   `ERROR: Condition "multiplayer_peer.is_null()" is true` می‌داد. رفع: `LanSession.has_peer()`
   که از `MultiplayerAPI.has_multiplayer_peer()` استفاده می‌کند (بدون خطا).
2. **`multiplayer.get_unique_id()` در `_ready()` لان‌گیم بدون سشن**
   (`lan_game.gd:50`) → هنگام ساخت صحنه بدون اتصال:
   `ERROR: No multiplayer peer is assigned. Unable to get unique ID.` رفع: fallback به id=1
   وقتی پیری وجود ندارد + گارد در `_is_partner`.

هر دو با `bash qa/lan_debug.sh --mode=enet` (کد خروج client) نگهبانی می‌شوند.

## ۹. اسکیل‌های عامل‌ها

- **جدید:** `.agents/skills/kilometer2-debugging-and-dev-tooling/` (و آینه در `.claude/skills/`)
  — دستورها، کلاس‌های شکست، دام‌های headless، رسپی LAN و کارایی، انضباط رفع باگ.
- موجود و مرتبط: `debugging-and-error-recovery` (روش عمومی)، `godot-gdscript-headless-testing`،
  `godot-multiplayer-networking`، `performance-optimization`، `godot-gdscript-hotpath-optimization`،
  `using-agent-skills`.
- `qa/doctor.sh` بخش «Skill trees» را چک می‌کند: هر دو درخت باید هم‌تعداد و هر اسکیل باید
  front matter معتبر داشته باشد.

## ۱۰. گزارش این بررسی

- محیط: Godot 4.7.2-stable (لینوکس، هدلس، ۲ vCPU، بدون GPU)
- مبنا: **۲۲ سوییت / ۱۰۱۴ چک / ۰ خطا** (پیش از تغییرات)
- پس از تغییرات: `qa/ci.sh` (۲۴ سوییت + smoke) + `qa/lan_debug.sh` (۳ حالت) +
  `qa/soak.gd` (۳ سناریو) + `qa/perf_gate.gd` — همه سبز. جزئیات در `reports/ci_summary.json`.

---

## ۱۱. ابزارها و اسکیل‌های افزوده‌شده در بازبینی ۲۰۲۶-۱۲-۰۱

این بخش در جریان بازبینی مستقل هدلس (Godot 4.7.2-stable) اضافه شد. فایل‌های گزارش نسخه‌های قدیمی به درخواست مالک از بسته حذف شده‌اند؛ خلاصهٔ نتایج تاریخی دور قبلی در `CHANGELOG.md` ثبت شده است؛ گزارش ماشین قدیمی در بستهٔ جدید نیست.

### ۱۱.۱ سه ابزار جدید

| ابزار | چه چیزی را می‌گیرد که دروازهٔ فعلی نمی‌بیند |
|---|---|
| `tools/audit_project.py` | مسیر `res://` شکسته، اسکریپت یتیم، `.gd.uid` گمشده، اتولود ناموجود، `.import` نبود، اختلاف دو درخت اسکیل، drift قفل اسکیل، `$NodePath` ناموجود در صحنه. خروجی JSON با `--json reports/static_audit.json`. |
| `tools/skills_sync.py` | زنجیرهٔ تأمین اسکیل‌ها با قاعدهٔ صریح `sha256(SKILL.md)`; دستورها: `check` / `lock` / `mirror` / `list` / `install <owner/repo> <skillPath>` / `update [--dry-run]`. |
| `tools/dev/bootstrap_toolchain.sh` | نصب یک‌مرحله‌ای Godot 4.7.2 + gdtoolkit + shellcheck + pyflakes + jq، سپس `qa/doctor.sh --fix` و اجرای هر دو ابزار بالا. |

```bash
bash tools/dev/bootstrap_toolchain.sh           # یک‌بار برای هر ماشین
python3 tools/audit_project.py --json reports/static_audit.json
python3 tools/skills_sync.py check               # دروازهٔ زنجیرهٔ تأمین اسکیل
```

### ۱۱.۲ لینت GDScript

ریشهٔ مخزن حالا `.gdlintrc` دارد: `max-line-length: 128` (p99 درخت) و `max-file-lines` خاموش.
با این تنظیم، نویز از ۱٬۵۴۵ به ۳۱۷ مورد واقعی کاهش می‌یابد:

```bash
gdlint $(find . -name '*.gd' -not -path './.godot/*' -not -path './.agents/*' -not -path './.claude/*')
```

### ۱۱.۳ اسکیل‌های بازبینی

شش اسکیل از منابع بالادست + یک اسکیل اختصاصی در بازبینی پیشین نصب شدند (آن زمان ۳۹ اسکیل؛ اکنون با چهار اسکیل AntiSlop، ۴۳ اسکیل در هر دو درخت و در `skills-lock.json` ثبت شده‌اند):

- `security-and-hardening`، `accessibility-engineering`، `ci-cd-and-automation`،
  `code-simplification`، `observability-and-instrumentation` (addyosmani/agent-skills)
- `save-systems` (gamedev-skills/awesome-gamedev-agent-skills)
- **`kilometer2-code-review-and-audit`** — پلی‌بوک بازبینی این مخزن: پنج پاس (ساختاری، رفتار موتور،
  سختی‌سازی LAN، RTL/دسترس‌پذیری، بهداشت انتشار)، رتبه‌بندی شدت S1–S4، و آنچه دروازهٔ سبز نمی‌بیند.

### ۱۱.۴ باگ‌های ابزاری که همین بازبینی پیدا و رفع کرد

1. `qa/doctor.sh` روی درختی که مخزن گیت نیست «git tree clean» چاپ می‌کرد (‏`git status` خطا می‌داد و
   `wc -l` صفر می‌شمرد). حالا با `git rev-parse --is-inside-work-tree` تفکیک می‌شود.
2. همان اسکریپت در حالت `--fix` ایمپورت را «ok» اعلام می‌کرد بدون شمردن `ERROR:`های لاگ؛ حالا تعداد
   خطاهای بیش از چهار خط شناخته‌شدهٔ فونتِ کش سرد را هشدار می‌دهد.
3. `skills-lock.json` قابل‌راستی‌آزمایی نبود (۲۶ هش ناهمخوان، ۶ اسکیل ردیابی‌نشده) — با
   `tools/skills_sync.py lock` بازتولید شد.

---

## ۱۲. ابزارهای بازبینی دوم (۲۰۲۶-۱۲-۰۱، دور دوم) — رِیل گاراژ، ریگ خودرو و نقشه

این ابزارها برای ممیزی ناوگان شش‌خودرویی و رگرسیون‌های بازی استفاده می‌شوند؛ گزارش‌های فعلی انتشار در `documentation/TESTING.md` ثبت شده‌اند.

### ۱۲.۱ `qa/vehicle_rig_audit.gd` — بازرسی ریگ ناوگان شش‌خودرویی

```bash
godot --headless --path . --script res://qa/vehicle_rig_audit.gd -- --veh=sport_pride
godot --headless --path . --script res://qa/vehicle_rig_audit.gd -- --all   # ممیزی هر ۶ خودرو
```

برای هر خودرو می‌سنجد: پوز استراحت، ۴/۴ تماس چرخ، هم‌راستایی هاب بصری و فیزیکی، عدم فرورفتن در
آسفالت، غلتش رو به جلو برای هر چهار چرخ، چرخش فقط چرخ‌های جلو، کالینگ LOD سطح ۰، سایهٔ تماس،
چراغ‌ها و خطاهای موتور. خروجی: `reports/vehicle_rig_audit.json`.

دو دام طراحی که همین ابزار روی خودش پیدا کرد (و در کد مستند شده‌اند):

1. **یاو مطلق چرخ بصری بی‌معناست** — مش چرخ‌های سمت راست در GLB یک `rot_y = 180` پخته دارند، پس
   مقایسهٔ زاویهٔ مطلق «فرمان دادن چرخ عقب» را کاذب نشان می‌دهد؛ باید **دلتا** نسبت به حالت خلاص
   سنجیده شود.
2. **محور Z چرخ، چرخش را فرمان نشان می‌دهد** — باید محور **X** (محور اکسل) سنجیده شود.

### ۱۲.۲ `qa/drive_feel_probe.gd` — رفتار واقعی رانندگی

```bash
godot --headless --path . --script res://qa/drive_feel_probe.gd -- --all   # ~۸ دقیقه
```

برای هر خودرو: صفر تا ۶۰ و صفر تا ۱۰۰، سرعت نهایی بعد از ۲۰ ثانیه گاز کامل، مسافت ترمز ۱۰۰→۰،
انحراف جانبی با فرمان ثابت، و واژگونی. خروجی: `reports/drive_feel.json`.

نتیجهٔ مهم: هر شش خودرو عملاً **یک حس رانندگی** دارند (انحراف جانبی ۱۷٫۹–۱۸٫۳ متر برای همه،
صفر-تا-۶۰ در ۳٫۷۵–۳٫۹۷ ثانیه با جرم ۹۳۵ تا ۱۳۱۵ کیلوگرم). یعنی مشخصات کاتالوگ فقط روی سرعت
نهایی و شتاب طولی اثر می‌گذارد، نه روی فرمان‌پذیری — یک بدهی طراحی، و این یک بدهی طراحی مشترک است، نه باگ یک مدل خاص.

### ۱۲.۳ `tools/map_survey.gd` + `qa/map_collider_audit.gd` — کالیژن نقشه از دل هنر

```bash
godot --headless --path . --script res://tools/map_survey.gd        # → assets/map/obstacles_v2.json
godot --headless --path . --script res://qa/map_collider_audit.gd   # → reports/map_collider_audit.json
```

پیش از این، `assets/map/obstacles.json` (سروی دستی) هر ۸۳۲ ردِ پا را با **ارتفاع ثابت ۴ متر** اکسترود
می‌کرد. سه پیامد داشت که هر سه در بازی دیده می‌شد: جدول ۲۰ سانتی به دیوار نامرئی ۴ متری تبدیل می‌شد،
ردِ پای بدون هندسهٔ بالای محوطه (لولهٔ هوایی، لبهٔ سقف) دیوار نامرئی در فضای باز می‌ساخت، و هر چیزی که
سروی جا انداخته بود قابل عبور بود. اندازه‌گیری: مساحت کالیژن نقشه ۳۷٬۲۶۱ m² بود در حالی که مساحت
واقعی هندسهٔ دیوارگونه ۱۷٬۳۹۲ m² است — یعنی **بیش از نیمی از کالیژن نقشه به دیوار نامرئی تعلق داشت**.

اسکریپت سروی جدید از خود هنر می‌سازد: هر سلول ۱ متری، مثلث‌های **عمودی** (`|n.y| < 0.45`) را
می‌بیند؛ سلول فقط وقتی کالیژن می‌شود که بالای دیوارش ≥ ۳۵ سانتی‌متر بالای محوطه باشد و دیوارش تا
نزدیک زمین بیاید (که کنتینر را از لولهٔ آویزان جدا می‌کند). سپس سلول‌ها در مستطیل‌های بیشینه ادغام
می‌شوند: ۱۷٬۳۹۲ سلول → ۳٬۶۸۷ جعبه → ۴۴٬۲۴۴ مثلث، در **یک** `ConcavePolygonShape3D` (همان مدل
هزینه‌ای قبلی، بدون گرهٔ اضافه).

### ۱۲.۴ دو ابزار رندر برای اثبات چشمی

```bash
xvfb-run -a godot --path . --script res://qa/capture_rail.gd              # رِیل انتخاب خودرو، ۴ ابعاد
xvfb-run -a godot --path . --script res://qa/capture_map.gd               # نمای بالا/چشمی نقشه
xvfb-run -a godot --path . --script res://qa/capture_collider_overlay.gd  # کالیژن v1 در برابر v2
```

خروجی‌ها در `reports/screenshots/`. این‌ها همان چیزی هستند که «کد سبز» نمی‌بیند: چیدمان، بریدگی،
و هم‌خوانی کالیژن با هنر.

### ۱۲.۴.۰ کارت‌های رِیل خودرو — بلندر (اصلی) و ضبط درون‌موتوری (جایگزین)

```bash
# مسیر اصلی: رندر استودیویی در بلندر (کیفیت کارت)
bash tools/render_car_cards.sh                # هر ۶ خودرو، زمان وابسته به CPU
bash tools/render_car_cards.sh pride          # فقط یک خودرو
K2_SAMPLES=256 bash tools/render_car_cards.sh pride    # نویز کمتر، کندتر

# مسیر جایگزین: همان گاراژِ خود بازی، بدون بلندر (وقتی بلندر نصب نیست)
xvfb-run -a godot --path . --script res://tools/capture_vehicle_cards.gd
```

**چرا بلندر.** ضبط درون‌موتوری صادق است ولی تخت: یک کلید‌نور، سایهٔ سخت، لنز ۵۵ درجه و هیچ
بازتابی روی رنگ بدنه؛ روی کارت ۲۴۰ پیکسلی «بی‌کیفیت» دیده می‌شود. رندر بلندر همان **مش خود بازی**
است، ولی با نورپردازی استودیویی: چهار نوری نرم (کلید، فیل، ریم، استریپ سقفی)، محیط گرادیانی برای
بازتاب رنگ، سایهٔ تماس روی کف، لنز ۸۵ میلی‌متر و ۱۲۸ نمونهٔ Cycles در ۱۶۰۰×۱۰۰۰ که با Lanczos به
۸۰۰×۵۰۰ کاهش می‌یابد.

**زنجیرهٔ چهار مرحله‌ای** (`tools/render_car_cards.sh`):

| مرحله | ابزار | خروجی |
|---|---|---|
| ۱ | `tools/export_car_glb.gd` — صحنهٔ `*_showcase.tscn` هر خودرو را نمونه‌سازی می‌کند تا `_ready()` چرخ‌ها و LOD را بچیند، بعد کل خودرو را با `GLTFDocument` به یک GLB می‌نویسد | `tools/_car_glb/<slug>.glb` (artifact) |
| ۲ | `tools/blender/strip_glb_ext.py` — حذف `KHR_node_visibility` | `/tmp/k2cargl/<slug>.glb` |
| ۳ | `tools/blender/render_car_cards.py` — استودیو + Cycles | `/tmp/k2cards/<slug>.png` |
| ۴ | اسکریپت شل، با Pillow → WebP q90 | `assets/ui/vehicle_cards/card_<slug>.webp` |

نکته‌هایی که وقت گرفت و باید یادتان بماند:
- **بدون مرحلهٔ ۲ بلندر کل فایل را رد می‌کند**: `Extension KHR_node_visibility is not available
  on this addon version`. گودو این افزونه را برای هر نودی که پرچم `visible` دارد می‌نویسد و ریگ
  LOD خودروها دارد؛ برای رندر ساکن بی‌اهمیت است، پس حذف می‌شود.
- **نسخهٔ بلندرِ دبیان OpenImageDenoise ندارد** (`build has no OpenImageDenoise support`)، پس
  denoise خاموش است و کیفیت از دو جا می‌آید: نمونهٔ بالا و ۴ برابر پیکسل (۱۶۰۰×۱۰۰۰ → ۸۰۰×۵۰۰).
- **جهت خودرو بعد از ایمپورت** به سمت `-Y` است؛ `--yaw 35` یعنی سه‌چهارمِ جلو. `--yaw 0` نمای
  کاملاً روبه‌رو و `--yaw 90` نمای کامل از پهلو می‌دهد.
- قاب‌بندی دستی نیست: کرهٔ محیطی مش، فاصله را می‌دهد و قاب برای هر ۶ خودرو یکسان درمی‌آید.
- خروجی WebP است نه PNG: کارت ۸۰۰×۵۰۰ PNG حدود ۵۰۰ کیلوبایت می‌شود، WebP حدود ۶۰ کیلوبایت، و کل
  ست باید داخل APK جا شود. Godot 4 خودش `.webp` را ایمپورت می‌کند.
- بعد از ساخت کارت‌ها `godot --headless --import` لازم است، وگرنه `ResourceLoader.exists()` برای
  فایل تازه `false` برمی‌گرداند و رِیل بی‌سروصدا به کراپ‌های قدیمی `vehicle_thumbs` سقوط می‌کند.
- در مسیر درون‌موتوری، UI در `MenuLayer` (CanvasLayer) است نه `MenuRoot`؛ و خودرو را با **نام**
  پیدا نکنید چون `_show_vehicle()` نمونهٔ قبلی را `queue_free()` می‌کند: فرزندِ `ShowroomCar` را بگردید.

### ۱۲.۴.۱ ویدیوهای بازبینی — `qa/capture_videos.gd` + `qa/make_videos.sh`

```bash
sudo apt-get install -y xvfb ffmpeg     # یک‌بار
bash qa/make_videos.sh                  # سه کلیپ در reports/videos/
bash qa/make_videos.sh rail             # فقط یک کلیپ: rail | map | colliders
```

سه کلیپ: رِیل گاراژ (`01`)، نقشه + رانندگی (`02`)، و مقایسهٔ کالیژن قدیم/جدید کنار هم (`03`). فریم‌ها در `/tmp` نوشته می‌شوند؛ توضیح هر کلیپ در `reports/videos/README.md`.

### ۱۲.۴.۲ شیدرهای کارت رِیل — `assets/shaders/`

کارت خودرو دیگر «عکس + نوار متن» نیست؛ یک تصویر تمام‌قد است و نام و مشخصات روی خودش چاپ
می‌شوند. سه فایل این کار را می‌کنند:

| فایل | کار |
|---|---|
| `ui_card_art.gdshader` | برش cover رندر ۸۰۰×۵۰۰ روی نسبت کارت (`art_zoom`/`art_offset`)، ماسک گوشهٔ گرد با SDF، گرادیان پایین کارت برای خوانایی متن. دیگر هیچ محوشدگی لبه ندارد |
| `ui_edge_fade.gdshader` | حل‌شدن نوار خودرو در رنگ سَلب (لبهٔ رِیل)؛ روی تصویر کشیده می‌شود، پس آلفای کارت‌ها هیچ‌وقت صفر نمی‌شود |

**نکتهٔ مهم برای کار بعدی:** در رندرر Compatibility این پروژه، `VERTEX` در مرحلهٔ fragment در فضای
**کانواس** است نه فضای محلی گره. پس کارهای موقعیت‌محور باید با خود `VERTEX` نوشته شوند و کارهای
شکل‌محور با `UV * rect_size`؛ مخلوط کردن این دو، کارت را کامل ناپدید می‌کند (همین اتفاق یک‌بار
افتاد: با `TextureRect` + `STRETCH_KEEP_ASPECT_COVERED` هم `UV` دیگر ۰..۱ نبود و تصویر خالی شد،
به همین دلیل گرهٔ هنر حالا یک `ColorRect` با `sampler2D` است).

اندازه‌ها با ارتفاع کارت مقیاس می‌شوند (`_resize_rail_cards`): نام ۱۷/۱۹ و مشخصات ۱۲ پیکسل روی
دسکتاپ، تا ۱۲/۱۴ و ۹ پیکسل روی صفحهٔ ۳۹۰ پیکسلی. پیل شماره و پیل «انتخاب‌شده» با مختصات مطلق
از عرض کارت جا می‌گیرند، چون آفست‌های anchor در درخت RTL آینه می‌شوند و پیل را از کارت بیرون می‌زدند.

### ۱۲.۵ QA فعلی — دور هفتم (۱ دسامبر ۲۰۲۶)

| ابزار | نتیجه |
|---|---|
| `qa/ci.sh --gates` | ۳۰ entrypoint / ۱۴۱۸ چک / ۰ شکست / ۰ خطای موتور |
| `qa/vehicle_rig_audit.gd --all` | ۶ خودرو، ۰ finding، ۰ خطای موتور |
| `qa/drive_feel_probe.gd --all` | ۶ خودرو، ۰ خطای موتور، `reports/drive_feel.json` |
| `qa/map_collider_audit.gd` | ۸۳۲ footprint نقشهٔ موجود در `obstacles.json`؛ گزارش در `reports/map_collider_audit.json` |
| `tests/test_vehicle_rail.gd` | ۶۸ چک؛ scroll و انتخاب صریح جدا هستند |
