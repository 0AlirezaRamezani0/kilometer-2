# 📸 رندرهای v0.3.2 — گالری سینمایی

**Kilometer 2 · v0.3.2 (versionCode 16)**

پانزده پلیت صفحهٔ لودینگ، رندرشده در **Blender 4.3.2 · Cycles** — با زاویه‌های دوربین تازه،
انعکاس‌های کلیرکوت استودیویی، نور لبهٔ قرمز برند و فضای تیرهٔ بالای کادر برای نشستن لوگوتایپ سفید
`KILOMETER`. مدل هر شش خودرو با ترنسفورم دقیق `*_showcase.tscn` از گودو به بلندر منتقل شده و
هر پلیت از نظر قطعات جدا، کلیپینگ گلگیر و تماس لاستیک با زمین بازبینی شده است.

---

## 🏁 صحنهٔ معرفی

<img src="v0.3.2/loading/plate_intro.png" alt="Intro — three cars front">

سه نسل از خودروهای ایرانی، روبه‌رو، روی کف مشکی براق با انعکاس کامل — تارا (سفید)، سایپا کوئیک
(قرمز) و پراید (سفید با نوار `PRIDE` روی شیشه). پس‌زمینه کاملاً مشکی تا لوگو در فضای بالای کادر بنشیند.

---

## 🗺️ نقشهٔ پیست — رندر هوایی سینمایی

<img src="v0.3.2/loading/plate_map.png" alt="Desert circuit aerial">

جای پلیت تختِ قبلی، حالا یک **نمای هوایی مورب در ساعت طلایی**: آسفالت مشکی یکپارچه،
حاشیهٔ قرمز/سفید (kerb)، گنتری شروع/پایان و دو خودرو روی خط استارت — با کوهستان بیابانی در افق.
پیست ۹۷۳ متری figure-eight، همان مسیری که در بازی رانندگی می‌کنید.

---

## 🚗 شش خودرو — رندرهای استودیویی

| | |
|---|---|
| <img src="v0.3.2/loading/plate_pride.png" width="420" alt="Sport Pride"> | <img src="v0.3.2/loading/plate_tara.png" width="420" alt="IKCO Tara"> |
| **Sport Pride** — خودروی پیش‌فرض، بدنهٔ سفید، اسپویلر و رینگ تیره | **IKCO Tara** — سفید، نمای سه‌چهارم جلو-راست |
| <img src="v0.3.2/loading/plate_pride132.png" width="420" alt="Saipa Pride 132"> | <img src="v0.3.2/loading/plate_quick.png" width="420" alt="Saipa Quick"> |
| **Saipa Pride 132** — چراغ‌های عقب ترمیم‌شده، رینگ نقره‌ای | **Saipa Quick** — قرمز، جلوپنجرهٔ مشکی |
| <img src="v0.3.2/loading/plate_megan.png" width="420" alt="Renault Megan"> | <img src="v0.3.2/loading/plate_samand.png" width="420" alt="IKCO Samand EF7"> |
| **Renault Megan** — خط سقف منحنی، چراغ‌های باریک | **IKCO Samand EF7** — سدان کلاسیک ایرانی |

> نسخهٔ عمودی (portrait) همین شش رندر برای نمایشگر موبایل در `assets/ui/loading/` موجود است
> (`plate_*_portrait.png`، ۹۰۰×۱۶۰۰ و ۷۲۰×۱۲۸۰ برای intro).

---

## 🎨 هویت بصری

| <img src="v0.3.2/brand/app_icon_512.png" width="120" alt="K2 icon"> | <img src="v0.3.2/brand/k2_mark.png" width="260" alt="K2 mark"> | <img src="v0.3.2/brand/boot_splash.png" width="150" alt="Boot splash"> |
|---|---|---|
| آیکون اپ | نشان K2 | اسپلش بوت |

<img src="v0.3.2/brand/kilometer_logotype_white.png" width="480" alt="KILOMETER logotype">

**پالت برند:** مشکی مات `#050608` · سفید یخی `#F1F3F5` · قرمز برند `#E8412C`

---

## 📌 مشخصات رندرها

| مورد | مقدار |
|---|---|
| موتور رندر | Blender 4.3.2 · **Cycles** |
| ابعاد | منظره ۱۲۸۰×۷۲۰ و ۱۹۲۰×۱۰۸۰ (intro) · عمودی ۹۰۰×۱۶۰۰ و ۷۲۰×۱۲۸۰ |
| تعداد پلیت | **۱۵** (۸ منظره + ۷ عمودی) + لوگوتایپ و آیکون‌ها |
| مسیر در سورس | `assets/ui/loading/` · لوگو: `assets/ui/loading/logo/` |
| مسیر در گیت‌هاب | `docs/renders/v0.3.2/` (همین گالری) |
| پیشرفت v0.3.2 | ۱۵ پلیت Cycles، `LoadingScene` اختصاصی و حذف اسپلش پیش‌فرض گودو |

---

## مجوز

این رندرها بخشی از دارایی‌های پروژهٔ Kilometer 2 هستند: کد و محتوای رویه‌ای **MIT**،
فونت‌ها **OFL-1.1**، دیورامای گاراژ (DevPoly3D) **CC BY-NC 4.0**.
پیش از هر استفادهٔ تجاری `LICENSES.md` و `THIRD_PARTY_ASSETS.md` را بخوانید.
