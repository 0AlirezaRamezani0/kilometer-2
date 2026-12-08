# 🎬 رندرهای v0.3.4.26 — Kilometer 2

این پوشه، **گزیدهٔ رندرهای واقعی** نسخهٔ `v0.3.4.26` است. هیچ تصویری بازسازی، رتوش یا ساختگی نیست؛
همهٔ آن‌ها از فایل‌های همان درخت منبع استخراج شده و فقط برای نمایش سریع‌تر در GitHub به JPEG بهینه تبدیل شده‌اند
(کیفیت ۸۲–۸۵٪، باریک‌ترین حجم ممکن بدون افت دیداری).

| پوشه | چه چیزی | منبع اصلی در پروژه |
|---|---|---|
| `hero/` | پلیت معرفی (افقی + عمودی) و نمای هوایی «MAP V3» | `assets/ui/loading/plate_intro*.png`، `plate_map.png` |
| `cars/` | شش خودرو، افقی + سه پلیت عمودی خودروهای جایگزین | `assets/ui/loading/plate_*.png` |
| `env/` | پانوراما **Sky 06** (آسمان این نسخه) | `assets/environment/sky/sky_cloudy_day_panorama.png` |
| `brand/` | آیکون، لانچر اندروید، نشان K2 و اسپلش بوت | `docs/gallery/brand/` |
| `thumbs/` | کارت‌های وب‌پی همان شش خودرو (همان فایل‌های داخل بازی) | `assets/ui/vehicle_cards/card_*.webp` |

---

## ۱. پلیت معرفی — تنها یک خودرو

<img src="hero/intro-dena-plus.jpg" width="100%" alt="پلیت معرفی — دنا پلاس">

`hero/intro-dena-plus.jpg` · ۱۵۰۰×۸۴۴ · منبع: `assets/ui/loading/plate_intro.png` (۱۶۰۰×۹۰۰)

پلیت معرفی این نسخه کاملاً عوض شده است: پیش‌تر یک ترکیب سه‌خودرویی بود، حالا **یک دنا پلاس سفید**
با نمای سه‌چهارم جلو، روی کف مشکی استودیو و با لنزهای شیشه‌ای جدید چراغ‌ها ایستاده است.
نسخهٔ عمودی همین پلیت هم برای گوشی‌های عمودی در بازی وجود دارد:

<p align="center"><img src="hero/intro-dena-plus-portrait.jpg" width="38%" alt="پلیت معرفی — عمودی"></p>

---

## ۲. سه خودروی جایگزین (جدید در ۰.۳.۴.۲۶)

<table>
<tr>
<td width="33%" align="center"><img src="cars/dena-plus.jpg" alt="دنا پلاس"><br><b>IKCO Dena Plus</b></td>
<td width="33%" align="center"><img src="cars/pars-tu5.jpg" alt="پارس TU5"><br><b>Peugeot Pars TU5</b></td>
<td width="33%" align="center"><img src="cars/206-sd.jpg" alt="206 SD"><br><b>Peugeot 206 SD</b></td>
</tr>
</table>

- **دنا پلاس** — مش دنده‌ها و چراغ‌ها یکی شده‌اند (`Headlights_And_Taillights`) تا هیچ قطعهٔ شناوری در رندر نماند.
- **پارس TU5** — ماسک قرمزِ بخش عقب چراغ با ابزار `tools/make_tail_lens_masks.gd` ساخته شده است.
- **۲۰۶ SD** — چرخ‌های معکوس و ارتفاع بدنه اصلاح شده‌اند؛ بدنهٔ صندوق‌دار، بدون برخورد گلگیر.

پلیت‌های عمودی (۹۰۰×۱۶۰۰) همین سه خودرو:

<p align="center">
  <img src="cars/dena-plus-portrait.jpg" width="24%" alt="دنا پلاس عمودی">
  <img src="cars/pars-tu5-portrait.jpg" width="24%" alt="پارس TU5 عمودی">
  <img src="cars/206-sd-portrait.jpg" width="24%" alt="۲۰۶ SD عمودی">
</p>

---

## ۳. سه خودروی دیگر مجموعه

<table>
<tr>
<td width="33%" align="center"><img src="cars/pride.jpg" alt="Sport Pride"><br><b>Sport Pride</b></td>
<td width="33%" align="center"><img src="cars/tara.jpg" alt="IKCO Tara"><br><b>IKCO Tara</b></td>
<td width="33%" align="center"><img src="cars/megan.jpg" alt="Renault Megan"><br><b>Renault Megan</b></td>
</tr>
</table>

همراه با کارت‌های داخل بازی (`thumbs/`):

<p align="center">
  <img src="thumbs/card-dena-plus.webp" width="30%" alt="کارت دنا پلاس">
  <img src="thumbs/card-pars-tu5.webp" width="30%" alt="کارت پارس TU5">
  <img src="thumbs/card-206-sd.webp" width="30%" alt="کارت ۲۰۶ SD">
</p>

---

## ۴. محیط

<table>
<tr>
<td width="62%"><img src="hero/map-v3-depot.jpg" width="100%" alt="MAP V3 — نمای هوایی"></td>
<td width="38%"><img src="env/sky-06-panorama.jpg" width="100%" alt="پانوراما Sky 06"></td>
</tr>
<tr>
<td><sub><b>«MAP V3»</b> — انبار صنعتی ۴۴۶×۳۹۸ متر؛ یک GLB موبایلی ادغام‌شده (۶۱ draw call به‌جای ۱۸۶۳) و ۸۳۲ جعبهٔ برخورد.</sub></td>
<td><sub><b>Sky 06</b> — آسمان جدید این نسخه (Screaming Brain Studios، CC0، ۱۰۲۴×۵۱۲)، همراه با کاهش نوردهی tonemap به ۰٫۸۸.</sub></td>
</tr>
</table>

---

## ۵. هویت بصری

<table>
<tr>
<td width="25%" align="center"><img src="brand/app-icon-512.png" width="96" alt="آیکون"><br><sub>آیکون برنامه</sub></td>
<td width="25%" align="center"><img src="brand/android-launcher-512.png" width="96" alt="لانچر اندروید"><br><sub>لانچر اندروید</sub></td>
<td width="25%" align="center"><img src="brand/k2-mark.png" width="96" alt="نشان K2"><br><sub>نشان K2</sub></td>
<td width="25%" align="center"><img src="brand/boot-splash.png" width="96" alt="اسپلش بوت"><br><sub>اسپلش بوت</sub></td>
</tr>
</table>

---

<p align="center">
  <a href="../../../README.md">← صفحهٔ اصلی</a> ·
  <a href="../../gallery/README.md">گالری کامل</a> ·
  <a href="https://github.com/0AlirezaRamezani0/kilometer-2/releases/tag/v0.3.4.26">دریافت نسخهٔ v0.3.4.26</a>
</p>
