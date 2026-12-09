<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/logo.svg">
    <source media="(prefers-color-scheme: light)" srcset="docs/logo-light.svg">
    <img src="docs/logo.png" width="360" alt="KARA">
  </picture>
</p>

<div dir="rtl" style="text-align:center">

**کارا** — اپ سوپر خرید VPN، کیف پول و خدمات دیجیتال، با سرور اختصاصی خودتان.

</div>

<p align="center">
  <em>KARA SuperApp — a self-hosted VPN, wallet and services super-app for Persian users.</em>
</p>

---

# KARA SuperApp

<div dir="rtl">

**اپلیکیشن کارا** — یک اپ سوپر برای خرید VPN، کیف پول، آگهی‌های دست‌دوم، اقامتگاه و پشتیبانی هوشمند.

اپ کارا به **ربات SpeedVipBot** وصل می‌شود: همان دیتابیس، همان کیف پول، همان سرویس‌ها. هر چیزی که در تلگرام می‌خرید، در اپ هم هست و برعکس.

</div>

---

## نصب در یک دستور

<div dir="rtl">

اگر تازه‌کار هستید، فقط همین یک خط را روی سرور (با دسترسی root) اجرا کنید. همه‌چیز — پیش‌نیازها، داکر، ربات، دیتابیس، API و HTTPS — خودکار نصب می‌شود:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)
```

نصب‌کننده از شما فقط دو چیز می‌پرسد:

1. **توکن ربات** (از [@BotFather](https://t.me/BotFather))
2. **آیدی عددی تلگرام** خودتان (از [@userinfobot](https://t.me/userinfobot))

بقیه‌چیز (پیش‌نیازها، دیتابیس، رمزها، گواهی HTTPS) خودکار ساخته می‌شود.

</div>

## چه چیزی نصب می‌شود

| بخش | توضیح |
|---|---|
| **Docker Engine + Compose** | خودکار نصب و پیکربندی می‌شود (با mirror برای شبکه‌هایی که Docker Hub را بسته‌اند) |
| **SpeedVipBot** | ربات تلگرام + worker + وب‌سایت فروشگاهی، روی پورت داخلی |
| **PostgreSQL 16 + Redis 7** | دیتابیس مشترک بین ربات، وب‌سایت و اپ کارا |
| **KARA API** | همان API که اپ کارا با آن حرف می‌زند (مسیر `/api`) |
| **HTTPS** | گواهی خودکار Let's Encrypt برای دامنهٔ شما (یا بدون دامنه، روی IP و پورت) |
| **دستور `kara`** | مدیریت سرور: وضعیت، لاگ، بکاپ، آپدیت، تنظیمات |

<div dir="rtl">

> **مهم:** نصب‌کننده هیچ‌چیز موجودی را پاک نمی‌کند. اگر ربات از قبل روی این سرور نصب است، کد به‌روزرسانی می‌شود و **دیتابیس و تنظیمات شما دست‌نخورده می‌ماند** — فقط جدول‌های جدید اپ کارا به آن اضافه می‌شود.

</div>

## راهنماها

<div dir="rtl">

| سند | برای چه کسی |
|---|---|
| [نصب روی سرور](docs/INSTALL-FA.md) | مشتری — نصب سرور، دیتابیس، پنل پیامک |
| [نصب روی گوشی](docs/APP-INSTALL-FA.md) | مشتری — نصب اپ و تنظیم نشانی سرور |
| [عیب‌یابی](docs/TROUBLESHOOTING-FA.md) | هر دو — مشکلات رایج و راه‌حل |

</div>

## گزینه‌های نصب

```bash
# نصب معمولی (پیشنهادی)
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)

# نصب با دامنه و گواهی HTTPS
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh) \
  --domain app.example.com --email you@example.com

# نصب روی پورت دلخواه، بدون گواهی
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh) \
  --no-https --port 8080

# سرور از قبل نصب است: فقط API و اپ را راه‌اندازی کن
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh) --app-only
```

| گزینه | کار |
|---|---|
| `--dir PATH` | مسیر نصب (پیش‌فرض `/opt/SpeedVipBot`) |
| `--domain NAME` | دامنهٔ اپ؛ گواهی SSL خودکار صادر می‌شود |
| `--email ADDRESS` | ایمیل برای گواهی |
| `--port NUMBER` | پورت API وقتی دامنه ندارید (پیش‌فرض `8080`) |
| `--no-https` | بدون گواهی؛ روی `http://IP:PORT` |
| `--app-only` | سرور نصب است؛ فقط API و اپ |
| `--non-interactive` | بدون سؤال (مقادیر از متغیرهای محیطی) |

## نصب اپ روی گوشی

<div dir="rtl">

1. فایل **KARA.apk** را از [صفحهٔ انتشار‌ها](https://github.com/SpeedwiT/KARA/releases/latest) بگیرید
2. آن را روی گوشی باز کنید (اولین بار، اندروید اجازهٔ نصب از این منبع را می‌پرسد)
3. اولین بار که اپ را باز می‌کنید، **آدرس سرور** را می‌پرسد — همان آدرسی که نصب‌کننده در انتها چاپ کرد:

```text
https://app.example.com
```

یا بدون دامنه:

```text
http://203.0.113.5:8080
```

4. بعد با **شمارهٔ موبایل** (کد پیامکی) یا **گوگل** وارد شوید

> شمارهٔ موبایلی که در اپ وارد می‌کنید به همان حساب تلگرام شما وصل می‌شود؛ کیف پول و سرویس‌ها یکی هستند.

</div>

## مدیریت سرور

```bash
kara                 # منوی کامل (وضعیت، بکاپ، آپدیت، لاگ، تنظیمات)
kara status          # وضعیت سرور، کانتینرها و دیتابیس
kara logs bot        # لاگ زندهٔ ربات
kara update          # آپدیت به آخرین نسخه (با بکاپ خودکار)
kara backup send     # بکاپ کامل + ارسال به تلگرام
kara web status      # وضعیت وب‌سایت و گواهی
kara web logs web    # لاگ وب‌سایت
kara restart         # ری‌استارت ربات و worker (بعد از تغییر .env)
kara app             # آخرین نسخهٔ اپ کارا و لینک دانلود آن
kara app download    # دانلود مستقیم آخرین APK روی سرور
kara setup           # تنظیم آدرس API، پنل پیامکی، لایسنس و کلید مدیریت
kara uninstall       # حذف کامل نصب (با --yes و بدون --keep-data)
```

<details>
<summary>پنل پیامکی (SMS)</summary>

<div dir="rtl">

موقع نصب، یا بعداً با `kara setup --sms-provider <name>`:

| پنل | نام |
|---|---|
| کاوه‌نگار | `kavenegar` |
| نیازپک | `niazpak` |
| ملی‌پیامک | `melipayamak` |
| اس‌ام‌اس‌ایر | `smsir` |
| بدون ارسال (فقط لاگ) | `console` |

برای `smsir` کلید API و شمارهٔ خط پنل را وارد کنید. هر پیامک ارسال‌شده در پنل کارا (بخش پیامک‌ها) ثبت می‌شود.

</div>

</details>

## ساختار نصب

```text
/opt/SpeedVipBot/
├── .env                 # تنظیمات و رمزها (هرگز commit نشود)
├── docker-compose.yml   # ربات، worker، دیتابیس، Redis
├── docker-compose.web.yml
├── app/  web/  migrations/
├── backups/             # بکاپ‌ها
└── scripts/kara       # دستور مدیریت
```

## مستندات

- [راهنمای نصب کامل (فارسی)](docs/INSTALL-FA.md)
- [نصب اپ روی گوشی](docs/APP-INSTALL-FA.md)
- [عیب‌یابی](docs/TROUBLESHOOTING-FA.md)

### راهنماهای PDF

<div dir="rtl">

دو راهنمای PDF آمادهٔ چاپ و ارسال به مشتری:

</div>

- [راهنمای کامل — ۲۲ صفحه](docs/pdf/KARA-SpeediT-Guide.pdf)
- [شروع سریع — ۱۵ صفحه](docs/pdf/KARA-SpeediT-Quickstart.pdf)

<div dir="rtl">

هر دو با [ساختِ PDF در همین ریپازیتوری](docs/pdf/README.md) دوباره ساخته می‌شوند.

</div>

## لایسنس ربات (دسترسی پنل مدیریت)

<div dir="rtl">

اپ کارا و ربات SpeedVipBot یک محصول جدا هستند: **اپ بدون لایسنس سایت هم کار می‌کند**. اگر ربات شما لایسنس ندارد، پنل مدیریت اپ با این اطلاعات باز می‌شود:

- **نام کاربری**: آیدی عددی تلگرام شما (همان `ADMIN_IDS`)
- **رمز عبور**: با `kara` → Settings → رمز پنل کارا تنظیم می‌شود
- **کلید مالکیت**: `kara_admin_key` در جدول `settings`

</div>

## لایسنس

<div dir="rtl">

این پروژه تحت **لایسنس MIT** منتشر شده است — متن کامل در [LICENSE](LICENSE) و توضیح حق استفاده (از جمله امکان fork کردن، تغییر نام برند و رنگ‌ها، و انتشار نسخهٔ اختصاصی) در [NOTICE.md](NOTICE.md).

</div>

## فورک کردن و برند اختصاصی

<div dir="rtl">

اگر اپ را خریده‌اید و می‌خواهید نسخهٔ خودتان را با نام و رنگ خودتان منتشر کنید،
این کار عمداً ساده نگه داشته شده. لایسنس MIT اجازهٔ کامل می‌دهد.

</div>

### گام ۱ — فورک کنید

دکمهٔ **Fork** بالای صفحهٔ ریپازیتوری را بزنید. بعد یک کلون بگیرید:

```bash
git clone https://github.com/<نام-کاربری-شما>/KARA.git
cd KARA
```

### گام ۲ — رنگ برند را عوض کنید

<div dir="rtl">

همهٔ رنگ‌های برند در **یک فایل** جمع شده‌اند. فقط همین فایل را باز کنید و چهار
مقدار را عوض کنید:

</div>

```dart
// lib/theme/kara/kara_brand.dart
static const Color primary      = Color(0xFFFF6B00);  // رنگ اصلی
static const Color primaryLight = Color(0xFFFF8833);  // رنگ روشن‌تر
static const Color secondary    = Color(0xFFFFB800);  // رنگ مکمل
static const Color primaryDeep  = Color(0xFFD94E04);  // رنگ سایه‌دار
```

### گام ۳ — لوگو و آیکون را عوض کنید

<div dir="rtl">

لوگو یک نقاشی ساده است که در `lib/theme/kara/kara_logo.dart` کشیده می‌شود
(سه چندضلعی، بدون تصویر). آیکون گوشی هم با یک اسکریپت پایتون ساخته می‌شود.

</div>

```bash
# رنگ‌های آیکون را در همین فایل عوض کنید:
#   tools/make_launcher_icons.py → ORANGE_TOP, ORANGE_BOTTOM, ICON_BACKGROUND_HEX
python3 tools/make_launcher_icons.py
```

<div dir="rtl">

اگر لوگوی دلخواه خودتان را دارید، جایگزینی‌اش ساده است: همان سه چندضلعی را با
شکل خودتان عوض کنید، یا فایل `lib/theme/kara/kara_logo.dart` را کامل با نسخهٔ
خودتان عوض کنید.

</div>

### گام ۴ — نام اپ

<div dir="rtl">

نام «کارا» در متن‌های روی گوشی، در `lib/l10n/strings.dart` و چند صفحهٔ دیگر آمده
است. پرکاربردترین‌ها:

</div>

```bash
grep -rn "کارا\|KARA" lib/l10n/strings.dart lib/screens/about_screen.dart \
  lib/screens/server_setup_screen.dart lib/screens/wallet/wallet_screen.dart
```

<div dir="rtl">

نام بستهٔ اندروید (applicationId) و برچسب اپ روی صفحهٔ گوشی اینجاست:
`applicationId` در `tool/apply_overlay.sh` و برچسب در
`tool/overlay/android/AndroidManifest.xml`.

</div>

### گام ۵ — نسخهٔ خودتان را منتشر کنید

<div dir="rtl">

تا وقتی خودتان نسخه‌ای منتشر نکنید، سرور مشتری شما همچنان آخرین نسخهٔ رسمی را
نشان می‌دهد. برای اینکه سرور به ریپازیتوری خودتان نگاه کند:

</div>

```bash
# در فایل .env سرور:
KARA_APP_RELEASE_REPO=<نام-کاربری-شما>/KARA
```

<div dir="rtl">

بعد در ریپازیتوری خودتان یک ریلیز بسازید و فایل `KARA.apk` را به آن اضافه کنید
(همان نامی که سرور دنبالش می‌گردد). اگر ترجیح می‌دهید ریپازیتوری اصلی دست‌نخورده
بماند، نام فایل را در `app/services/kara/app_release.py` (`APK_ASSET`) عوض کنید.

</div>

### گام ۶ — لینک‌ها را عوض کنید

<div dir="rtl">

در `install.sh` و `docs/` آدرس‌های `SpeedwiT/KARA` و `SpeedwiT/SpeedVipBot` به
ریپازیتوری خودتان اشاره می‌کنند.

</div>

```bash
# در لینوکس:
grep -rl "SpeedwiT" . --exclude-dir=.git | xargs sed -i 's/SpeedwiT/<نام-کاربری-شما>/g'
# در macOS:
grep -rl "SpeedwiT" . --exclude-dir=.git | xargs sed -i '' 's/SpeedwiT/<نام-کاربری-شما>/g'
```

---

<div dir="rtl">

**نکته:** اگر فقط می‌خواهید اپ را با نام و رنگ خودتان روی سرور خودتان اجرا کنید
و لازم نیست نسخهٔ عمومی منتشر کنید، گام‌های ۱، ۲ و ۴ کافی است.

</div>
