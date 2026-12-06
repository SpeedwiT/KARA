#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Builds the KARA quick-start PDF: short app summary + full server commands."""
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FA = str.maketrans("0123456789", "۰۱۲۳۴۵۶۷۸۹")


def fa(n):
    return str(n).translate(FA)


PAGES = []

# ── 1 · خلاصه‌ی اپ ──────────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">خلاصه‌ی محصول</div>
      <div class="sec-num">۰۱</div>
      <h2 class="sec-title">اپلیکیشن کارا در یک نگاه</h2>
      <p class="sec-desc">
        کارا یک سوپر‌اپ فارسی است که همه‌ی سرویس‌های دیجیتال یک کسب‌وکار را در یک
        اپلیکیشن گرد هم می‌آورد. تمام بخش‌ها روی یک حساب کاربری کار می‌کنند و با
        ربات SpeedVipBot و وب‌سایت کاملاً همگام هستند.
      </p>
    </div>

    <div class="grid3">
      <div class="card">
        <h4><span class="ic">۱</span>VPN و سرویس‌ها</h4>
        <p>موتور VPN داخل خود اپ؛ پروتکل‌های WireGuard، OpenVPN و V2Ray با اتصال
        یک‌ضربه‌ای، کد QR برای چند دستگاه و تمدید از داخل اپ.</p>
      </div>
      <div class="card">
        <h4><span class="ic">۲</span>کیف‌پول و پرداخت</h4>
        <p>چهار درگاه مستقل — زرین‌پال، کوبی‌پال، کارت‌به‌کارت با بارگذاری رسید و
        ارز دیجیتال — همه با تأیید لحظه‌ای و صدور آنی سرویس.</p>
      </div>
      <div class="card">
        <h4><span class="ic">۳</span>آگهی و اقامت</h4>
        <p>بازارگاه دست‌دوم با فیلدهای پویا بر پایه‌ی دسته، فیلتر شهر و محله،
        گالری چندعکسی و رزرو اقامتگاه با تقویم شمسی.</p>
      </div>
      <div class="card">
        <h4><span class="ic">۴</span>تیکت و هوش مصنوعی</h4>
        <p>گفت‌وگوی کامل با مدیر با وضعیت‌های روشن، به‌همراه دستیار هوش مصنوعی
        که با API قابل تنظیم پاسخ‌گویی خودکار می‌کند.</p>
      </div>
      <div class="card">
        <h4><span class="ic">۵</span>پنل مدیریت</h4>
        <p>دوازده تب مستقل داخل خود اپ: داشبورد، کاربران، پلن‌ها، تیکت، آگهی،
        پرداخت، رزرو، تنظیمات، سرور، سلامت، پشتیبان‌گیری و امنیت.</p>
      </div>
      <div class="card">
        <h4><span class="ic">۶</span>اعلان بی‌درنگ</h4>
        <p>هر رویداد یک اعلان درون‌برنامه‌ای می‌سازد و در صورت فعال بودن، یک پیامک
        هم ارسال می‌شود. صفحه‌ی اعلان‌ها هر هشت ثانیه تازه می‌شود.</p>
      </div>
    </div>

    <h3 class="blk"><span class="dot"></span>ورود و حساب کاربری</h3>
    <table>
      <thead>
        <tr><th style="width:30%">قابلیت</th><th>توضیح</th></tr>
      </thead>
      <tbody>
        <tr><td>کد یک‌بارمصرف پیامکی</td><td>روش پیش‌فرض؛ کد با نمک و هش ذخیره می‌شود، تاریخ انقضا دارد و محدودیت تلاش برای جلوگیری از حدس زدن دارد</td></tr>
        <tr><td>ورود با گوگل</td><td>پیش‌فرض خاموش و از پنل مدیریت قابل فعال‌سازی؛ در صورت غیرفعال بودن، بقیه‌ی روش‌های ورود کار می‌کنند</td></tr>
        <tr><td>اتصال خودکار به تلگرام</td><td>شماره‌ی ثبت‌شده در تلگرام، موجودی و سرویس‌های همان حساب را بدون هیچ انتقالی به اپ می‌آورد</td></tr>
        <tr><td>نشست و امنیت</td><td>توکن امضاشده با HMAC-SHA256، انقضای زمانی، خروج امن و سطوح دسترسی تفکیک‌شده</td></tr>
      </tbody>
    </table>

    <div class="callout">
      <h5>یک حساب، سه کانال</h5>
      <p>
        اپ، ربات و وب‌سایت روی یک پایگاه داده کار می‌کنند. هر کاری که در یکی از
        این کانال‌ها انجام شود، بی‌درنگ در بقیه دیده می‌شود — موجودی کیف‌پول،
        سرویس‌های خریداری‌شده و تاریخچه‌ی تراکنش‌ها همگی یکسان‌اند.
      </p>
    </div>

    <div class="strip">
      <div class="s"><div class="n">۴</div><div class="l">درگاه پرداخت</div></div>
      <div class="s"><div class="n">۱۲</div><div class="l">تب پنل مدیریت</div></div>
      <div class="s"><div class="n">۵۸</div><div class="l">مسیر API</div></div>
      <div class="s"><div class="n">۳</div><div class="l">پروتکل VPN</div></div>
    </div>
""")

# ── 2 · Docker گام ۱ و ۲ ───────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">شروع سریع</div>
      <div class="sec-num">۰۲</div>
      <h2 class="sec-title">نصب در یک نگاه — روش Docker Compose</h2>
      <p class="sec-desc">
        این روش پیشنهادی اصلی است: PostgreSQL، Redis، ربات و وب‌سایت/API همگی با یک
        دستور بالا می‌آیند و با یک دستور پایین می‌آیند. کل مراحل روی Ubuntu
        ۲۲.۰۴ یا ۲۴.۰۴ تست شده است.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۱ — دریافت کد</h3>
    <div class="code">sudo mkdir -p /opt/SpeedVipBot
sudo chown -R "$USER":"$USER" /opt/SpeedVipBot
git clone https://github.com/SpeedwiT/SpeedVipBot.git /opt/SpeedVipBot
cd /opt/SpeedVipBot</div>

    <h3 class="blk"><span class="dot"></span>گام ۲ — نصب Docker</h3>
    <div class="code">curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker "$USER"
newgrp docker</div>
    <p class="body" style="margin-top:2mm">
      دستور <span dir="ltr">newgrp docker</span> عضویت گروهی را در همین نشست فعال
      می‌کند؛ اگر آن را نزدید، از ترمینال خارج و دوباره وارد شوید.
    </p>

    <h3 class="blk"><span class="dot"></span>سرویس‌هایی که بالا می‌آیند</h3>
    <table>
      <thead>
        <tr><th style="width:26%">سرویس</th><th>نقش</th></tr>
      </thead>
      <tbody>
        <tr><td>postgres</td><td>پایگاه داده‌ی اصلی؛ کاربران، سرویس‌ها، تراکنش‌ها، آگهی‌ها و تیکت‌ها</td></tr>
        <tr><td>redis</td><td>صف پرداخت، وضعیت همگام‌سازی و نشست‌های فعال</td></tr>
        <tr><td>app</td><td>ربات تلگرام، پردازش پس‌زمینه و اجرای مهاجرت‌های دیتابیس</td></tr>
        <tr><td>web</td><td>وب‌سایت و REST API که اپلیکیشن اندروید با آن حرف می‌زند</td></tr>
      </tbody>
    </table>

    <div class="callout">
      <h5>چرا Docker؟</h5>
      <p>
        همه‌ی وابستگی‌ها در یک لایه‌ی ایزوله اجرا می‌شوند؛ نصب و ارتقا روی هر سرور
        لینوکسی یکسان و بدون درگیری با نسخه‌ی پایتون و پکیج‌های سیستم انجام می‌شود.
      </p>
    </div>
""")

# ── 3 · Docker گام ۳ ─────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">شروع سریع</div>
      <div class="sec-num">۰۲</div>
      <h2 class="sec-title">گام ۳ — ساخت فایل تنظیمات</h2>
      <p class="sec-desc">
        همه‌ی تنظیمات در یک فایل به نام <span dir="ltr">.env</span> کنار ریشه‌ی پروژه
        قرار می‌گیرد. این فایل نباید هرگز در گیت commit شود.
      </p>
    </div>

    <div class="code">cp .env.example .env

<span class="c"># کلید Fernet را بسازید و در SECRET_KEY بگذارید</span>
python3 -c "from cryptography.fernet import Fernet; print(Fernet.generate_key().decode())"

cat &gt; .env &lt;&lt;'EOF'
BOT_TOKEN=1234567890:AAExxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx
ADMIN_IDS=111111111,222222222
POSTGRES_DB=vipbot
POSTGRES_USER=vipbot
POSTGRES_PASSWORD=CHANGE_ME_RANDOM
REDIS_PASSWORD=CHANGE_ME_RANDOM
SECRET_KEY=CHANGE_ME_FERNET_KEY
TIMEZONE=Asia/Tehran
LOG_LEVEL=INFO
EOF

chmod 600 .env</div>

    <h3 class="blk"><span class="dot"></span>متغیرهای کلیدی</h3>
    <table>
      <thead>
        <tr><th style="width:34%">متغیر</th><th>توضیح</th></tr>
      </thead>
      <tbody>
        <tr><td>BOT_TOKEN</td><td>توکن ربات تلگرام از BotFather</td></tr>
        <tr><td>ADMIN_IDS</td><td>شناسه‌ی عددی مدیران، جدا شده با کاما</td></tr>
        <tr><td>SECRET_KEY</td><td>کلید Fernet؛ امضای توکن‌ها و رمزگذاری اسرار مدیر</td></tr>
        <tr><td>POSTGRES_PASSWORD</td><td>رمز دیتابیس؛ با <span dir="ltr">openssl rand -base64 32</span> بسازید</td></tr>
        <tr><td>TIMEZONE</td><td>منطقه‌ی زمانی؛ برای تاریخ شمسی و گزارش‌ها <span dir="ltr">Asia/Tehran</span></td></tr>
        <tr><td>SITE_URL</td><td>آدرس عمومی سایت با <span dir="ltr">https://</span></td></tr>
      </tbody>
    </table>

    <div class="callout warn">
      <h5>نکته‌ی حیاتی</h5>
      <p>
        مقدار <span dir="ltr">SECRET_KEY</span> باید یک کلید Fernet معتبر باشد؛ همه‌ی
        رمزهای مدیریت با آن رمزگذاری می‌شوند. آن را هرگز عوض نکنید و هرگز در گیت
        قرار ندهید. همچنین هرگز فایل <span dir="ltr">.env</span> را commit نکنید.
      </p>
    </div>
""")

# ── 4 · Docker گام ۴ تا ۶ ───────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">شروع سریع</div>
      <div class="sec-num">۰۲</div>
      <h2 class="sec-title">بالا آوردن سرویس و لایه‌ی وب</h2>
      <p class="sec-desc">
        پس از ساخت فایل تنظیمات، ابتدا پایگاه داده و Redis بالا می‌آیند، مهاجرت‌ها
        یک‌بار اجرا می‌شوند و سپس کل سرویس‌ها راه می‌افتند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۴ — راه‌اندازی</h3>
    <div class="code">docker compose up -d postgres redis
docker compose up -d</div>
    <p class="body" style="margin-top:2mm">
      سرویس <span dir="ltr">migrate</span> پیش از ربات و <span dir="ltr">worker</span>
      بالا می‌آید و جدول‌های لازم را می‌سازد؛ نیازی به دستور جداگانه نیست. برای اجرای
      دستیِ مهاجرت:
    </p>

    <div class="code">docker compose run --rm migrate</div>

    <div class="code">docker compose ps
docker compose logs -f --tail=50 bot</div>

    <h3 class="blk"><span class="dot"></span>گام ۶ — دیواره‌ی آتش</h3>
    <div class="code">sudo ufw allow OpenSSH
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp
sudo ufw --force enable</div>

    <div class="callout">
      <h5>اگر فقط از طریق SSH تونل دسترسی دارید</h5>
      <p>
        باز کردن پورت‌های ۸۰ و ۴۴۳ لازم نیست؛ اما برای اپلیکیشن اندروید و گواهی
        SSL معتبر، دامنه‌ی عمومی و پورت ۸۰ الزامی است.
      </p>
    </div>
""")

# ── 4b · وب‌سایت / API ──────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">شروع سریع</div>
      <div class="sec-num">۰۲ · ۲</div>
      <h2 class="sec-title">بالا آوردن وب‌سایت و API</h2>
      <p class="sec-desc">
        لایه‌ی وب، همان REST API است که اپلیکیشن کارا با آن کار می‌کند. بدون آن،
        اپ نمی‌تواند به سرور وصل شود.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۵ — بالا آوردن وب‌سایت / API</h3>
    <div class="code"><span class="c"># ساده: روی پورت 8080</span>
docker compose -f docker-compose.web.yml -f docker-compose.web.ports.yml up -d web

<span class="c"># یا با HTTPS خودکار (Caddy + ACME)</span>
docker compose -f docker-compose.web.yml -f docker-compose.web.caddy80.yml --profile tls up -d web caddy</div>
    <p class="body" style="margin-top:2mm">بررسی سلامت:</p>
    <div class="code">curl -fsS http://127.0.0.1:8080/healthz &amp;&amp; echo " OK"</div>

    <div class="callout">
      <h5>آدرس API را به اپ بدهید</h5>
      <p>
        آدرس نهایی (برای مثال <span dir="ltr">https://your-domain.com</span>) را در
        اپ ثبت کنید، یا با فرمان
        <span dir="ltr">kara setup --api-base</span> در سرور بنویسید. اگر از HTTPS
        خودکار استفاده می‌کنید، گواهی SSL ممکن است چند دقیقه طول بکشد.
      </p>
    </div>
""")

# ── 5 · systemd گام ۱ تا ۴ ─────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">روش جایگزین</div>
      <div class="sec-num">۰۳</div>
      <h2 class="sec-title">نصب دستی — systemd و Python</h2>
      <p class="sec-desc">
        اگر نمی‌خواهید Docker استفاده کنید، این روش کنترل بیشتری می‌دهد و
        معمولاً کم‌مصرف‌تر است. همه‌ی دستورها کپی‌شدنی هستند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۱ — کد و محیط مجازی</h3>
    <div class="code">sudo mkdir -p /opt/SpeedVipBot &amp;&amp; cd /opt/SpeedVipBot
git clone https://github.com/SpeedwiT/SpeedVipBot.git .
python3.13 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt -r web/requirements.txt</div>
    <p class="body" style="margin-top:2mm">
      اگر خطای <span dir="ltr">ModuleNotFoundError: fastapi</span> گرفتید، بخش
      دوم نصب کامل نشده است؛ بسته‌ی
      <span dir="ltr">python-multipart</span> هم برای فرم‌های وب لازم است.
    </p>

    <h3 class="blk"><span class="dot"></span>گام ۲ — PostgreSQL و Redis</h3>
    <div class="code">sudo apt install -y postgresql redis-server
sudo systemctl enable --now postgresql redis-server

sudo -u postgres psql &lt;&lt;'SQL'
CREATE USER vipbot WITH PASSWORD 'CHANGE_ME_RANDOM';
CREATE DATABASE vipbot OWNER vipbot;
SQL</div>

    <h3 class="blk"><span class="dot"></span>گام ۳ — فایل تنظیمات</h3>
    <p class="body">
      همان محتوای بخش قبل، ولی این‌بار با این دو خط اضافه:
    </p>
    <div class="code">POSTGRES_HOST=127.0.0.1
REDIS_HOST=127.0.0.1</div>

    <h3 class="blk"><span class="dot"></span>گام ۴ — مهاجرت دیتابیس</h3>
    <div class="code">source .venv/bin/activate
alembic upgrade head</div>

""")

# ── 6 · systemd گام ۵ + فعال‌سازی ──────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">روش جایگزین</div>
      <div class="sec-num">۰۳</div>
      <h2 class="sec-title">سرویس دائمی systemd</h2>
      <p class="sec-desc">
        با تعریف یک واحد systemd، وب‌سایت با هر بار روشن شدن سرور بالا می‌آید و
        در صورت کرش کردن، خودکار دوباره اجرا می‌شود.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۵ — فایل سرویس</h3>
    <div class="code">[Unit]
Description=KARA web API (FastAPI)
After=network.target postgresql.service redis-server.service
Requires=postgresql.service redis-server.service

[Service]
Type=simple
User=kara
Group=kara
WorkingDirectory=/opt/SpeedVipBot
EnvironmentFile=/opt/SpeedVipBot/.env
ExecStart=/opt/SpeedVipBot/.venv/bin/uvicorn web.main:app \\
  --host 127.0.0.1 --port 8080 --proxy-headers --forwarded-allow-ips='*'
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target</div>

    <h3 class="blk"><span class="dot"></span>فعال‌سازی و پیگیری</h3>
    <div class="code">sudo useradd -r -m -d /opt/SpeedVipBot -s /usr/sbin/nologin kara
sudo chown -R kara:kara /opt/SpeedVipBot
sudo systemctl daemon-reload
sudo systemctl enable --now kara-web
sudo systemctl status kara-web
sudo journalctl -u kara-web -f --tail=100</div>

    <div class="callout warn">
      <h5>دسترسی فایل .env</h5>
      <p>
        چون سرویس با کاربر <span dir="ltr">kara</span> اجرا می‌شود، فایل
        <span dir="ltr">.env</span> باید قابل خواندن برای همان کاربر باشد؛ دسترسی
        <span dir="ltr">600</span> کافی است، ولی مالک فایل باید
        <span dir="ltr">kara</span> باشد.
      </p>
    </div>
""")

# ── 7 · nginx + DNS ─────────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">روش جایگزین</div>
      <div class="sec-num">۰۳</div>
      <h2 class="sec-title">Nginx، دامنه و گواهی TLS</h2>
      <p class="sec-desc">
        سرویس روی پورت ۱۲۷.۰.۰.۱:۸۰۸۰ گوش می‌دهد و Nginx آن را روی دامنه‌ی
        عمومی با گواهی SSL منتشر می‌کند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۶ — پیکربندی Nginx</h3>
    <p class="body">فایل <span dir="ltr">/etc/nginx/sites-available/kara</span>:</p>
    <div class="code">server {
    listen 80;
    server_name kara.example.com;
    location / {
        proxy_pass http://127.0.0.1:8080;
        proxy_set_header Host              $host;
        proxy_set_header X-Real-IP         $remote_addr;
        proxy_set_header X-Forwarded-For   $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        proxy_read_timeout 120s;
    }
}</div>

    <h3 class="blk"><span class="dot"></span>فعال‌سازی و صدور گواهی</h3>
    <div class="code">sudo apt install -y nginx certbot python3-certbot-nginx
sudo ln -s /etc/nginx/sites-available/kara /etc/nginx/sites-enabled/kara
sudo nginx -t &amp;&amp; sudo systemctl reload nginx
sudo certbot --nginx -d kara.example.com
sudo certbot renew --dry-run</div>

    <div class="callout warn">
      <h5>چرا X-Forwarded-For حیاتی است؟</h5>
      <p>
        قفل موقت حساب مدیر بر پایه‌ی IP کار می‌کند؛ بدون این هدر همه‌ی درخواست‌ها
        از IP خودِ سرور دیده می‌شوند و سیاست قفل درست کار نمی‌کند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۷ — دامنه و DNS</h3>
    <ul class="check">
      <li>رکورد <span dir="ltr">A</span> دامنه را به آی‌پی سرور اشاره کنید</li>
      <li>پس از انتشار DNS، <span dir="ltr">certbot --nginx</span> را اجرا کنید</li>
      <li><span dir="ltr">SITE_URL</span> را در <span dir="ltr">.env</span> با آدرس <span dir="ltr">https://</span> تنظیم کنید</li>
      <li>پس از تغییر <span dir="ltr">.env</span> سرویس را ری‌استارت کنید</li>
    </ul>
    <div class="code">sudo systemctl restart kara-web   <span class="c"># یا: docker compose restart</span></div>
""")

# ── 8 · پنل مدیریت ──────────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">پس از نصب</div>
      <div class="sec-num">۰۴</div>
      <h2 class="sec-title">راه‌اندازی پنل مدیریت</h2>
      <p class="sec-desc">
        پنل مدیریت داخل خود اپلیکیشن قرار دارد و همه‌ی تنظیمات حساس از همان‌جا و
        با رمزگذاری مدیریت می‌شوند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>گام ۸ — کلید مالکیت</h3>
    <div class="code"><span class="c"># تعیین کلید مالکیت مدیر</span>
python3 -c "import secrets; print(secrets.token_urlsafe(32))"</div>
    <p class="body" style="margin-top:2mm">
      مقدار را در تنظیمات سرور به‌عنوان <span dir="ltr">kara_admin_key</span> بگذارید
      و با آن به‌همراه نام کاربری و رمز عبور وارد پنل شوید.
    </p>

    <h3 class="blk"><span class="dot"></span>سه لایه‌ی امنیتی ورود مدیر</h3>
    <table>
      <thead>
        <tr><th style="width:30%">لایه</th><th>توضیح</th></tr>
      </thead>
      <tbody>
        <tr><td>عامل اول</td><td><span dir="ltr">kara_admin_users</span> — فقط شناسه‌های عددی مجاز به ورود هستند</td></tr>
        <tr><td>عامل دوم</td><td><span dir="ltr">kara_admin_key</span> — کلید مالکیت؛ بدون آن ورود ممکن نیست</td></tr>
        <tr><td>عامل سوم</td><td>رمز عبور کاربر با bcrypt هش می‌شود و در متن ساده نگه‌داری نمی‌شود</td></tr>
      </tbody>
    </table>

    <div class="callout">
      <h5>قفل و نشست</h5>
      <p>
        هشت تلاش ناموفق پیاپی حساب را پانزده دقیقه قفل می‌کند؛ دستگاه‌های مورد
        اعتماد سی روز و نشست مدیر دوازده ساعت اعتبار دارند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>تب‌های پنل مدیریت</h3>
    <table>
      <thead>
        <tr><th style="width:26%">گروه</th><th>تب‌ها</th></tr>
      </thead>
      <tbody>
        <tr><td>عملیات</td><td>داشبورد، کاربران، پلن‌ها، تیکت، آگهی، رزرو</td></tr>
        <tr><td>مالی</td><td>پرداخت، کیف‌پول، درگاه‌های پرداخت</td></tr>
        <tr><td>سیستم</td><td>تنظیمات، سرورها، سلامت، پشتیبان‌گیری، امنیت</td></tr>
      </tbody>
    </table>

    <div class="callout">
      <h5>تنظیمات از داخل پنل</h5>
      <p>
        همه‌ی این کلیدها را می‌توانید مستقیم از پنل مدیریت ← تنظیمات هم تغییر
        دهید. مقادیر محرمانه فقط رمزگذاری‌شده ذخیره می‌شوند و هرگز به‌صورت متن
        ساده برگردانده نمی‌شوند.
      </p>
    </div>
""")

# ── 9 · ساخت اپلیکیشن ───────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">ساخت اپلیکیشن</div>
      <div class="sec-num">۰۵</div>
      <h2 class="sec-title">ساخت APK و انتشار</h2>
      <p class="sec-desc">
        APK آماده‌ی تحویل در پوشه‌ی Downloads کنار این سند قرار دارد. برای ساخت
        نسخه‌ی جدید یا انتشار در کافه‌بازار، مراحل زیر را دنبال کنید.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>ساخت نسخه‌ی انتشار</h3>
    <div class="code"><span class="c"># ۱. ساخت اسکلت اندروید (فقط یک‌بار)</span>
flutter create --platforms=android --org app.kara --project-name kara .

<span class="c"># ۲. اعمال پیکربندی مخصوص کارا</span>
bash tool/apply_overlay.sh

<span class="c"># ۳. ساخت نسخه‌ی انتشار</span>
flutter build apk --release \\
  --dart-define=KARA_API_BASE=https://your-domain.com \\
  --dart-define=GOOGLE_SERVER_CLIENT_ID=&lt;web-client-id&gt;</div>
    <p class="body" style="margin-top:2mm">
      خروجی در مسیر
      <span dir="ltr">build/app/outputs/flutter-apk/app-release.apk</span> ساخته
      می‌شود. نسخه‌ی تحویل‌شده با آدرس
      <span dir="ltr">https://kara.speedvip.ir</span> ساخته شده است.
    </p>

    <h3 class="blk"><span class="dot"></span>نکته‌های مهم پیکربندی اندروید</h3>
    <ul class="check">
      <li><span dir="ltr">targetSdk</span> باید ۳۳ بماند تا VPN روی اندروید ۱۴ کار کند</li>
      <li><span dir="ltr">minSdk</span> برابر ۲۴ و <span dir="ltr">useLegacyPackaging</span> باید فعال باشد</li>
      <li>پلاگین <span dir="ltr">flutter_v2ray</span> برای استخراج tun2socks به بسته‌بندی قدیمی نیاز دارد</li>
    </ul>

    <h3 class="blk"><span class="dot"></span>امضای کلید رسمی</h3>
    <div class="code">keytool -genkey -v -keystore ~/kara-release.jks \\
  -keyalg RSA -keysize 2048 -validity 10000 -alias kara

cat &gt; android/key.properties &lt;&lt;'EOF'
storePassword=CHANGE_ME
keyPassword=CHANGE_ME
keyAlias=kara
storeFile=/home/you/kara-release.jks
EOF</div>
    <p class="body" style="margin-top:2mm">
      سپس بخش <span dir="ltr">signingConfigs</span> را در
      <span dir="ltr">android/app/build.gradle.kts</span> تعریف و آن را به
      <span dir="ltr">buildTypes.release</span> وصل کنید.
      <b>کلید امضا را گم نکنید</b> — بدون آن انتشار نسخه‌ی به‌روزرسانی ممکن نیست.
    </p>
""")

# ── 9b · دستورهای کارا ──────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">دستورهای کارا</div>
      <div class="sec-num">۰۵ · ۲</div>
      <h2 class="sec-title">مدیریت سرور با فرمان‌های <span dir="ltr">kara</span></h2>
      <p class="sec-desc">
        پس از نصب، همه‌ی کارهای روزمره‌ی سرور با یک فرمان انجام می‌شود. این فرمان‌ها
        روی همان سروری اجرا می‌شوند که ربات روی آن نصب است.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>دیدن و دانلود نسخه‌ی جدید اپ</h3>
    <div class="code">kara app
kara app download</div>
    <p class="body" style="margin-top:2mm">
      فرمان اول آخرین نسخه‌ی منتشرشده و لینک دانلودش را نشان می‌دهد. فرمان دوم فایل
      <span dir="ltr">APK</span> را مستقیم روی سرور دانلود می‌کند تا روی گوشی نصب شود.
      اپ خودش هم هنگام اجرا سرور را می‌پرسد و اگر نسخه‌ی جدیدی باشد، به کاربر اطلاع
      می‌دهد.
    </p>

    <h3 class="blk"><span class="dot"></span>تنظیم آدرس API، پنل پیامکی و لایسنس</h3>
    <div class="code">kara setup --api-base https://your-domain.com \
  --sms-provider kavenegar --sms-api-key &lt;key&gt; --sms-sender 10008000 \
  --admin-password &lt;password&gt;</div>
    <p class="body" style="margin-top:2mm">
      اپلیکیشن‌های پیامک پشتیبانی‌شده:
      <span dir="ltr">kavenegar</span>،
      <span dir="ltr">niazpak</span>،
      <span dir="ltr">melipayamak</span>،
      <span dir="ltr">smsir</span> و
      <span dir="ltr">console</span>
      (که فقط پیام را در لاگ سرور می‌نویسد و برای آزمایش است).
    </p>

    <h3 class="blk"><span class="dot"></span>حذف کامل نصب</h3>
    <div class="code">kara uninstall --yes --keep-data
kara uninstall --yes --delete-data</div>
    <p class="body" style="margin-top:2mm">
      <span dir="ltr">--keep-data</span> پایگاه داده و پشتیبان‌ها را نگه می‌دارد و
      <span dir="ltr">--delete-data</span> آن‌ها را هم پاک می‌کند. پیش از حذف، یک
      پشتیبان کامل گرفته می‌شود.
    </p>

    <h3 class="blk"><span class="dot"></span>فرمان‌های پرکاربرد دیگر</h3>
    <div class="code">kara status
kara logs
kara logs bot
kara restart
kara update --yes
kara backup
kara web up
kara help</div>
""")

# ── 10 · ورود با گوگل + بهره‌برداری ────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">پس از نصب</div>
      <div class="sec-num">۰۶</div>
      <h2 class="sec-title">ورود با گوگل، بهره‌برداری و پشتیبان‌گیری</h2>
      <p class="sec-desc">
        این کارها را به‌صورت دوره‌ای انجام دهید تا سرویس پایدار بماند.
      </p>
    </div>

    <h3 class="blk"><span class="dot"></span>ورود با گوگل (اختیاری)</h3>
    <div class="code"><span class="c">// در پنل مدیریت ← تنظیمات</span>
kara_google_enabled       = true
kara_google_client_id     = <span class="p"># Web Client ID</span>
kara_google_client_secret = <span class="p"># Client Secret</span></div>
    <p class="body" style="margin-top:2mm">
      فایل <span dir="ltr">google-services.json</span> را در ریشه‌ی پروژه بگذارید؛
      اسکریپت آن را خودکار کپی و پلاگین لازم را اضافه می‌کند. اثر انگشت SHA-1 کلید
      امضا را هم در Google Cloud Console ثبت کنید. بدون
      <span dir="ltr">GOOGLE_SERVER_CLIENT_ID</span>، دکمه‌ی ورود با گوگل پیام
      «پیکربندی نشده است» نشان می‌دهد و بقیه‌ی روش‌های ورود کار می‌کنند.
    </p>

    <h3 class="blk"><span class="dot"></span>پشتیبان‌گیری روزانه</h3>
    <div class="code">docker compose exec postgres pg_dump -U postgres vipbot \\
  | gzip &gt; backup_$(date +%Y%m%d_%H%M).sql.gz</div>
    <p class="body" style="margin-top:2mm">
      این دستور را در یک cron روزانه بگذارید. نسخه‌ی پشتیبان را روی فضای دیگری هم
      نگه دارید، چون خرابی خودِ سرور، پشتیبانِ روی همان سرور را هم از بین می‌برد.
    </p>

    <h3 class="blk"><span class="dot"></span>پایش سلامت و به‌روزرسانی</h3>
    <div class="code">curl -fsS https://your-domain.com/healthz
docker compose logs -f --tail=100 bot

cd /opt/SpeedVipBot
git pull
docker compose up -d --build</div>
    <p class="body" style="margin-top:2mm">
      تب «سلامت» در پنل مدیریت یک <span dir="ltr">SELECT 1</span> روی پایگاه داده و
      یک <span dir="ltr">PING</span> روی Redis می‌زند. اگر یکی پاسخ ندهد، وضعیت کلی
      <b>degraded</b> می‌شود و خطای دقیق نمایش داده می‌شود.
    </p>

    <h3 class="blk"><span class="dot"></span>پیامک رویدادها</h3>
    <p class="body">
      در پنل مدیریت ← تنظیمات پیامک مشخص کنید کدام رویدادها پیامک بفرستند. برای
      تست بدون هزینه، درگاه پیامک را روی حالت کنسول بگذارید تا پیام‌ها فقط در
      لاگ سرور چاپ شوند.
    </p>
""")

# ── 11 · عیب‌یابی ────────────────────────────────────────────────────────
PAGES.append("""
    <div class="sec-head">
      <div class="sec-kicker">پس از نصب</div>
      <div class="sec-num">۰۶</div>
      <h2 class="sec-title">عیب‌یابی پرتکرار</h2>
      <p class="sec-desc">
        این جدول، رایج‌ترین خطاهایی را پوشش می‌دهد که هنگام نصب و بهره‌برداری
        ممکن است با آن‌ها روبه‌رو شوید.
      </p>
    </div>

    <table>
      <thead>
        <tr><th style="width:38%">نشانه</th><th>راه‌حل</th></tr>
      </thead>
      <tbody>
        <tr><td>اپ به سرور وصل نمی‌شود</td><td>آدرس API را با <span dir="ltr">https://</span> وارد کنید و گواهی SSL را بررسی کنید</td></tr>
        <tr><td>ورود مدیر: «حساب مدیر پیکربندی نشده»</td><td><span dir="ltr">kara_admin_users</span> و <span dir="ltr">kara_admin_key</span> را تنظیم کنید</td></tr>
        <tr><td>کد تأیید پیامک نمی‌رسد</td><td>ابتدا درگاه پیامک را روی حالت کنسول تست کنید، سپس کلید واقعی بگذارید</td></tr>
        <tr><td>پرداخت تأیید نمی‌شود</td><td>آدرس بازگشت درگاه باید با دامنه‌ی شما یکی باشد</td></tr>
        <tr><td>VPN روی اندروید ۱۴ کار نمی‌کند</td><td><span dir="ltr">targetSdk</span> باید ۳۳ بماند</td></tr>
        <tr><td>مهاجرت دیتابیس خطا می‌دهد</td><td>مهاجرت‌ها را آنلاین اجرا کنید، نه با پارامتر <span dir="ltr">--sql</span></td></tr>
        <tr><td>سرویس وب بالا نمی‌آید</td><td><span dir="ltr">journalctl -u kara-web -n 100</span> را ببینید؛ معمولاً خطای اتصال به دیتابیس است</td></tr>
        <tr><td>قفل مدیر بی‌دلیل فعال می‌شود</td><td>هدر <span dir="ltr">X-Forwarded-For</span> در Nginx ناقص است</td></tr>
        <tr><td>قرارداد جدید روی نسخه‌ی قدیمی گوش داده نمی‌شود</td><td><span dir="ltr">flutter clean</span> و سپس دوباره بسازید</td></tr>
        <tr><td>۴۰۳ از پنل مدیریت</td><td>نشست منقضی شده؛ دوباره وارد شوید</td></tr>
      </tbody>
    </table>

    <h3 class="blk"><span class="dot"></span>درگاه‌های پرداخت</h3>
    <table>
      <thead>
        <tr><th style="width:26%">درگاه</th><th>کلید تنظیم</th></tr>
      </thead>
      <tbody>
        <tr><td>زرین‌پال</td><td><span dir="ltr">ZARINPAL_MERCHANT</span> · <span dir="ltr">ZARINPAL_SANDBOX</span></td></tr>
        <tr><td>کوبی‌پی</td><td><span dir="ltr">CUBEPAY_TOKEN</span></td></tr>
        <tr><td>ارز دیجیتال</td><td><span dir="ltr">NOWPAYMENTS_API_KEY</span></td></tr>
        <tr><td>کارت‌به‌کارت</td><td><span dir="ltr">CARD_ENABLED</span> — بارگذاری رسید برای تأیید دستی</td></tr>
      </tbody>
    </table>

    <div class="callout">
      <h5>بررسی دستی پیامک‌ها</h5>
      <p>
        <span dir="ltr">docker compose exec postgres psql -U postgres -d speedvipbot
        -c "SELECT event, status, phone, sent_at FROM sms_messages ORDER BY id DESC LIMIT 20;"</span>
        وضعیت ارسال پیامک‌های اخیر را نشان می‌دهد.
      </p>
    </div>
""")

# ── 12 · closing ─────────────────────────────────────────────────────────
PAGES.append("""
    <h1>همه چیز <span class="hl">آماده</span> است</h1>
    <p>
      با اجرای دستورهای این سند، سرور شما پایگاه داده، Redis، ربات تلگرام و
      وب‌سایت/API را بالا می‌آورد و اپلیکیشن کارا به همان سرویس متصل می‌شود.
      APK آماده‌ی نصب در کنار همین فایل قرار دارد.
    </p>

    <div class="cgrid">
      <div class="ccard">
        <h4><span class="ic">۱</span>قبل از رفتن به سرور</h4>
        <p>
          فایل <span dir="ltr">.env</span> را با کلیدهای تصادفی خودتان بسازید،
          <span dir="ltr">SECRET_KEY</span> را حتماً با Fernet تولید کنید و فایل را
          هرگز در گیت قرار ندهید.
        </p>
      </div>
      <div class="ccard">
        <h4><span class="ic">۲</span>بعد از نصب</h4>
        <p>
          <span dir="ltr">/healthz</span> را بررسی کنید، در پنل مدیریت کلید مالکیت را
          ثبت کنید، درگاه‌های پرداخت را تنظیم کنید و پشتیبان‌گیری روزانه را در cron
          بگذارید.
        </p>
      </div>
      <div class="ccard">
        <h4><span class="ic">۳</span>اپلیکیشن</h4>
        <p>
          فایل <span dir="ltr">KARA-SpeediT.apk</span> را روی گوشی نصب کنید، در
          تنظیمات اپ آدرس سرور را وارد کنید و با همان حساب تلگرام وارد شوید.
        </p>
      </div>
      <div class="ccard">
        <h4><span class="ic">۴</span>پشتیبانی</h4>
        <p>
          برای هر تغییر در سرور، ابتدا از پایگاه داده نسخه بگیرید و بعد تغییر را
          اعمال کنید؛ اگر چیزی خراب شد، بازگرداندن از نسخه‌ی پشتیبان سریع‌ترین راه
          است.
        </p>
      </div>
    </div>
""")

COVER = """
<section class="page cover">
  <div class="cover-inner">
    <div class="brand-row">
      <div class="brand-mark">S</div>
      <div class="brand-text">
        <div class="brand-name">SPEEDiT</div>
        <div class="brand-sub">توسعه و پشتیبانی نرم‌افزار</div>
      </div>
    </div>

    <div class="cover-badge">● نسخه‌ی ۲.۰ — راهنمای شروع سریع</div>

    <h1 class="cover-title">اپلیکیشن <span class="hl">کارا</span><br>خلاصه‌ی اپ و دستورات نصب</h1>

    <p class="cover-lede">
      این سند دو چیز را در خود دارد: توضیح خلاصه‌ی همه‌ی بخش‌های اپلیکیشن کارا،
      و دستورات کامل و کپی‌شدنی نصب آن روی سرور اینترنتی — به‌همراه بیلد اپلیکیشن
      اندروید. سند بلندتر و تفصیلی‌تر در فایل راهنمای کامل موجود است.
    </p>

    <div class="cover-rule"></div>

    <div class="cover-facts">
      <div class="fact"><div class="fact-num">۶</div><div class="fact-lbl">بخش<br>اپلیکیشن</div></div>
      <div class="fact"><div class="fact-num">۸</div><div class="fact-lbl">گام<br>نصب</div></div>
      <div class="fact"><div class="fact-num">۴</div><div class="fact-lbl">درگاه<br>پرداخت</div></div>
      <div class="fact"><div class="fact-num">۵۸</div><div class="fact-lbl">مسیر API<br>بک‌اند</div></div>
    </div>

    <div class="cover-foot">
      <div>
        ساخته‌شده توسط <b>SpeediT</b><br>
        بک‌اند: FastAPI · دیتابیس: PostgreSQL · اپ: Flutter
      </div>
      <div style="text-align:left">
        <b>راهنمای شروع سریع</b><br>
        نسخه‌ی ۲.۰.۰ · ۵ اوت ۲۰۲۶
      </div>
    </div>
  </div>
</section>
"""

TOTAL = len(PAGES) + 1

parts = [COVER]
for i, pb in enumerate(PAGES, start=2):
    cls = "page closing" if i == TOTAL else "page"
    foot = ""
    if i != TOTAL:
        foot = f"""
  <div class="pfoot">
    <div class="fbrand"><i></i> SPEEDiT — کارا</div>
    <div class="pgno">{fa(i)} / {fa(TOTAL)}</div>
  </div>"""
    parts.append(f"""
<section class="{cls}">
  <div class="pad">
{pb}
  </div>{foot}
</section>
""")

HTML = """<!DOCTYPE html>
<html lang="fa" dir="rtl">
<head>
<meta charset="utf-8">
<title>کارا — خلاصه‌ی اپ و دستورات نصب | SpeediT</title>
<link rel="stylesheet" href="style.css">
</head>
<body>
""" + "\n".join(parts) + """
</body>
</html>
"""

(ROOT / "quickstart.html").write_text(HTML, encoding="utf-8")
print(f"quickstart.html written — {TOTAL} pages")
