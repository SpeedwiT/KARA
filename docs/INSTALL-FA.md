# نصب اپلیکیشن کارا روی سرور مشتری




این راهنما برای خود مشتری است. اگر سرور از قبل ربات SpeedVipBot روی آن نصب است، **فقط بخش «به‌روزرسانی»** را بخوانید.




## ۱. پیش‌نیازها




تنها چیزی که لازم دارید یک سرور لینوکسی با دسترسی root است:




| سیستم‌عامل | حداقل نسخه | معماری |
|---|---|---|
| Ubuntu Server | 22.04 / 24.04 / 26.04 | x86_64 یا arm64 |
| Debian | 12 یا بالاتر | x86_64 یا arm64 |




بقیه‌چیز (Docker، دیتابیس، پروکسی، گواهی SSL) خودکار نصب می‌شود.




```bash
cat /etc/os-release && uname -m
```

## ۲. نصب




**یک خط.** این را روی سرور (با دسترسی root) اجرا کنید:




```bash
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)
```




نصب‌کننده از شما فقط دو چیز می‌پرسد:

1. **توکن ربات** — از [@BotFather](https://t.me/BotFather) بگیرید
2. **آیدی عددی تلگرام** خودتان — از [@userinfobot](https://t.me/userinfobot) بگیرید

بقیه‌چیز خودکار است: رمزهای دیتابیس، کلید رمزنگاری، گواهی HTTPS و تنظیمات پنل پیامک.




## ۳. گزینه‌های نصب

```bash
# نصب با دامنه و گواهی HTTPS (پیشنهادی)
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)) \
  --domain app.example.com --email you@example.com

# نصب روی پورت دلخواه، بدون دامنه
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)) \
  --no-https --port 8080

# نصب غیرمتعاملی (برای اسکریپت)
BOT_TOKEN=... ADMIN_IDS=... VIPBOT_NONINTERACTIVE=1 \
  bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh))
```

## ۴. به‌روزرسانی (سرور از قبل نصب است)




نصب‌کننده **هیچ‌چیز موجودی را پاک نمی‌کند**. اجرای دوباره همان دستور:

- کد را به‌روز می‌کند
- دیتابیس و تنظیمات شما **دست‌نخورده** می‌ماند
- فقط جدول‌های جدید به دیتابیس اضافه می‌شود
- رمزهای موجود بازنویسی نمی‌شوند




```bash
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh))
```

## ۵. تنظیم پنل پیامک




می‌توانید در نصب انجام دهید یا بعداً از داخل اپ:




| پنل | پشتیبانی |
|---|---|
| کاوه‌نگار (Kavenegar) | ✅ |
| نیازپک (NiazPak) | ✅ |
| ملی‌پیامک (MeliPayamak) | ✅ |
| اس‌ام‌اس‌ایر (sms.ir) | ✅ |
| فقط در لاگ سرور (آزمایشی) | ✅ بدون هزینه |

```bash
# موقع نصب
KARA_SMS_PROVIDER=kavenegar KARA_SMS_API_KEY=YOUR_KEY KARA_SMS_SENDER=10008566 \
  bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh))

# بعداً، دستی
kara setup --sms-provider kavenegar --sms-api-key YOUR_KEY --sms-sender 10008566
```




کلید API شما هرگز در گیت‌هاب یا روی فایل‌سیستم ذخیره نمی‌شود — داخل دیتابیس رمزنگاری‌شده ذخیره می‌گردد.




## ۶. دستور `kara`




بعد از نصب، این دستور روی سرور در دسترس است:




```bash
kara              # منوی تعاملی
kara status       # گزارش سلامت
kara backup       # بکاپ
kara restore      # بازگردانی
kara update       # به‌روزرسانی
kara logs bot     # لاگ زندهٔ ربات
kara web status   # وضعیت وب‌سایت
kara agent setup  # نصب دستیار به‌روزرسانی
kara app          # آخرین نسخهٔ اپ کارا و لینک دانلودش
kara app download # دانلود مستقیم آخرین APK روی سرور
kara setup        # نوشتن آدرس API، پنل پیامکی، لایسنس و کلید مدیریت
kara uninstall    # حذف کامل نصب
```




> دستور قدیمی `vipbot` هم به‌عنوان别名 کار می‌کند، پس اسکریپت‌های قبلی‌تان خراب نمی‌شود.




## ۷. نصب اپ روی گوشی




بعد از نصب سرور، آدرس API چاپ می‌شود. دو راه دارید:




**الف) با لینک مستقیم (روی خود سرور):**

```bash
kara app download
```

این فرمان فایل را در `/tmp/KARA.apk` دانلود می‌کند. اگر می‌خواهید خودتان لینک را داشته باشید:

```bash
curl -fsSL -o KARA.apk https://github.com/SpeedwiT/KARA/releases/latest/download/KARA.apk
```




فایل را به گوشی بفرستید و باز کنید. (این روش فقط آدرس سرور را داخل اپ نمی‌نویسد.)




**ب) با یک خط (کل کار انجام می‌شود):**

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)) --app-only
```




این دستور اپ را دانلود می‌کند، آدرس سرور شما را داخلش می‌نویسد و فایل را برای انتقال به گوشی آماده می‌کند.




## ۸. اولین ورود به اپ




1. اپ را باز کنید — آدرس سرور از قبل تنظیم است
2. با **شمارهٔ موبایل** وارد شوید (کد پیامک می‌آید)
3. یا با **ایمیل و رمز عبور** ثبت‌نام کنید
4. در پنل مدیریت، **پنل پیامک** و **آدرس API** را تنظیم کنید




## ۹. مشکلات رایج

| مشکل | راه‌حل |
|---|---|
| `docker: command not found` | نصب‌کننده باید دسترسی root داشته باشد |
| `BOT_TOKEN is required` | توکن را از [@BotFather](https://t.me/BotFather) بگیرید و دوباره اجرا کنید |
| گواهی SSL صادر نشد | `kara web status` را ببینید؛ پورت ۸۰/۴۴۳ باید باز باشد |
| اپ «سرور یافت نشد» | آدرس API را در اپ بررسی کنید؛ `kara status` باید API را نشان دهد |
| ربات جواب نمی‌دهد | `kara logs bot` — معمولاً توکن اشتباه است |
| `Multiple head revisions` | `docker compose run --rm migrate alembic upgrade heads` |




راهنمای کامل عیب‌یابی: [TROUBLESHOOTING-FA.md](TROUBLESHOOTING-FA.md)



