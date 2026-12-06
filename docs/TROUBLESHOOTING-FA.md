# عیب‌یابی کارا




این سند مشکلات رایج هنگام نصب یا اجرای اپ کارا و سرور آن را پوشش می‌دهد.




## اول: وضعیت کلی




قبل از هر کاری، این را اجرا کنید:




```bash
kara status
```




این دستور وضعیت دیتابیس، Redis، ربات، worker و وب‌سایت را یکجا نشان می‌دهد. بیشتر مشکلات از همین خروجی معلوم می‌شوند.




## مشکلات نصب

### `bash: 4 or newer is required`




سرور شما لینوکس با `bash` نسخهٔ ۲ یا ۳ دارد (معمولاً CentOS 7 یا Ubuntu 18.04). این نسخه‌ها پشتیبانی نمی‌شوند.




```bash
bash --version
```




اگر نسخه زیر ۴ است، سیستم‌عامل را به Ubuntu 22.04 یا بالاتر ارتقا دهید.




### `docker: command not found`




نصب‌کننده باید دسترسی root داشته باشد:




```bash
sudo -i
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh))
```

### `BOT_TOKEN is required` یا `Invalid bot token`




توکن از [@BotFather](https://t.me/BotFather) می‌آید. باید **کامل** کپی شود، شامل بخش `:AAAA…`. اگر توکن را عوض کردید، در تلگرام `/revoke` بزنید و توکن جدید بگیرید.




### `ADMIN_IDS is required`




آیدی عددی تلگرام خودتان. از [@userinfobot](https://t.me/userinfobot) بگیرید — عدد است، نه یوزرنیم.




### گواهی SSL صادر نشد

```bash
kara web status
journalctl -u caddy -n 50 --no-pager
```




رایج‌ترین دلیل: پورت ۸۰ یا ۴۴۳ روی سرور بسته است، یا دامنه به این سرور اشاره نمی‌کند. بررسی کنید:




```bash
dig +short app.example.com
```




اگر خروجی IP سرور شما نیست، مشکل از DNS است. اگر می‌خواهید بدون گواهی نصب کنید:




```bash
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh)) --no-https --port 8080
```

### Docker Hub مسدود است




در ایران معمولاً لازم است. نصب‌کننده خودش میرور تنظیم می‌کند. اگر دستی نصب می‌کنید:




```bash
sudo tee /etc/docker/daemon.json >/dev/null <<'JSON'
{"registry-mirrors": ["https://docker.1panel.live", "https://hub.rat.dev"]}
JSON
sudo systemctl restart docker
```

## مشکلات اجرا

### ربات جواب نمی‌دهد

```bash
kara logs bot
```




دنبال این بگردید:




| پیام | مشکل |
|---|---|
| `Unauthorized` | توکن اشتباه است |
| `Conflict: terminated by other getUpdates` | ربات جای دیگری هم فعال است (یک‌بار دیگر اجرا شده) |
| `Can't reach database` | دیتابیس بالا نیامده — `kara status` را ببینید |

### `Multiple head revisions are present`




تاریخچهٔ Alembic دو شاخه دارد:




```bash
docker compose run --rm migrate alembic upgrade heads
```

### خطای اتصال دیتابیس

```bash
docker compose ps
docker compose logs --tail=50 postgres
```

### رمز دیتابیس اشتباه است




اگر `.env` را دستی ویرایش کرده‌اید:




```bash
cd /opt/SpeedVipBot
grep POSTGRES_PASSWORD .env
docker compose up -d postgres
```




اگر رمز را اشتباه وارد کرده‌اید و دیتابیس بالا نمی‌آید، **حذف و بازسازی** لازم است — اما این کار **همهٔ داده‌ها را پاک می‌کند**:




```bash
cd /opt/SpeedVipBot
docker compose down
docker volume rm speedvipbot_pgdata
bash <(curl -fsSL https://raw.githubusercontent.com/SpeedwiT/KARA/main/install.sh))
```

> ⚠️ اول از دیتابیس بکاپ بگیرید: `kara backup`

## مشکلات اپ

### «سرور یافت نشد»

```bash
# روی گوشی، نشانی را در مرورگر تست کنید
https://app.example.com/api/status
```




اگر این صفحه باز می‌شود ولی اپ نه، نشانی را دوباره داخل اپ وارد کنید (با `https://` و بدون `/` انتهایی). اگر بدون دامنه نصب کرده‌اید، نشانی باید پورت داشته باشد: `http://IP:8080`.




### کد پیامک نمی‌رسد

```bash
kara setup --sms-provider console --sms-enabled yes
```




با `console` کدها در لاگ سرور چاپ می‌شوند و هزینه‌ای ندارند. اگر کار کرد، مشکل از تنظیمات پنل پیامک است — در پنل مدیریت اپ، بخش «پیامک و API»، کلید و فرستنده را بررسی کنید.




### ورود با ایمیل «اطلاعات نادرست»




اگر قبلاً با شمارهٔ موبایل ثبت‌نام کرده‌اید، آن حساب با ایمیل جدید یکی نیست. با همان شماره وارد شوید، یا از پنل مدیریت سرور ایمیل را به حساب وصل کنید.




### لایسنس ربات منقضی شده




در اپ، بخش **لایسنس** را ببینید. اگر منقضی شده:

1. کد لایسنس جدید را از فروشنده بگیرید (شروع با `SVL-`)
2. در همان بخش، «فعال‌سازی» را بزنید و کد را وارد کنید

یا در سرور:




```bash
kara setup --seller-telegram @yourchannel --seller-phone 09120000000 --license-price 500000 --license-days 30
```




تا وقتی لایسنس ندارید، **فروشگاه خودتان** (محصولات و سفارش‌ها) کار می‌کند؛ فقط بخش‌هایی که به ربات وصل‌اند نیاز به لایسنس دارند.




### «بیلد با نسخهٔ قدیمی»




نسخهٔ جدید را از ریلیز دانلود کنید. اگر از قبل نصب است و باز هم پیام قدیمی می‌دهد:




```bash
adb uninstall com.speedwit.speeditvpn   # نصب تازه
```




### نوار «نسخه جدید کارا منتشر شد» ظاهر نمی‌شود




اپ هنگام اجرا از سرور می‌پرسد آیا نسخه‌ی تازه‌ای منتشر شده است. اگر نوار ظاهر
نمی‌شود، اول ببینید سرور چه می‌گوید:

```bash
kara app              # آخرین نسخهٔ منتشرشده و لینک دانلود
```




اگر این فرمان خطا داد، یعنی سرور به گیت‌هاب دسترسی ندارد. بعد از آن، اپ در
/home screen خود نوار را نشان می‌دهد و با زدن دکمهٔ دانلود، مرورگر باز می‌شود و
فایل را دانلود می‌کند.

اگر نسخه‌ی تازه منتشر شده ولی نوار نمی‌آید، مطمئن شوید نسخه‌ی نصب‌شده روی گوشی
همان نسخه‌ی قدیمی است:

```bash
adb shell dumpsys package com.speedwit.speeditvpn | grep versionName
```




اگر نسخه‌ی نصب‌شده از نسخه‌ی سرور بالاتر است، شمارهٔ نسخه در
<span dir="ltr">pubspec.yaml</span> باید بزرگ‌تر شود تا اپ خودش را از قبل به‌روز
بداند.

## بکاپ و بازگردانی

```bash
kara backup                 # بکاپ می‌سازد
kara backup send            # بکاپ را در تلگرام می‌فرستد
kara restore <file>         # بازگردانی
```




بکاپ‌ها در `/opt/SpeedVipBot/backups` ذخیره می‌شوند. هر بکاپ شامل همه‌چیز است — از جمله کلید رمزنگاری — پس **محرمانه** است.




## تماس با پشتیبانی




اگر مشکل حل نشد، این خروجی‌ها را جمع کنید و بفرستید:




```bash
kara status > /tmp/status.txt
kara logs bot --tail 200 > /tmp/bot.log
docker compose logs --tail=200 > /tmp/compose.log
```



