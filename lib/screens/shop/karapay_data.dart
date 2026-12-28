import 'package:flutter/material.dart';

class KaraPayCartItem {
  final int id;
  final String title;
  final int price;
  final int originalPrice;
  final String image;
  final String variant;
  final String category;
  int qty;

  KaraPayCartItem({
    required this.id,
    required this.title,
    required this.price,
    this.originalPrice = 0,
    this.image = '',
    this.variant = '',
    this.category = '',
    this.qty = 1,
  });

  int get lineTotal => price * qty;
  int get lineDiscount => originalPrice > price ? (originalPrice - price) * qty : 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'price': price,
        'qty': qty,
        'variant': variant,
        'image': image,
      };
}

class KaraPayShippingOption {
  final String id;
  final String title;
  final String subtitle;
  final String eta;
  final int price;
  final IconData icon;
  final Color color;
  final String? badge;

  const KaraPayShippingOption({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.eta,
    required this.price,
    required this.icon,
    required this.color,
    this.badge,
  });
}

const kKaraPayShippingOptions = <KaraPayShippingOption>[
  KaraPayShippingOption(
    id: 'pishtaz',
    title: 'پست پیشتاز جمهوری اسلامی',
    subtitle: 'ارسال سراسری با کد رهگیری رسمی ۲۴ رقمی',
    eta: 'تحویل ۲ تا ۴ روز کاری',
    price: 69000,
    icon: Icons.local_post_office_rounded,
    color: Color(0xFF0EA5E9),
    badge: 'رایگان بالای ۲.۵ م.ت',
  ),
  KaraPayShippingOption(
    id: 'tipax_prepaid',
    title: 'تیپاکس اکسپرس (پیش‌پرداخت)',
    subtitle: 'تحویل سریع درب منزل با بیمه مرسوله',
    eta: 'تحویل ۱ تا ۲ روز کاری',
    price: 98000,
    icon: Icons.local_shipping_rounded,
    color: Color(0xFFFF6B00),
    badge: 'سریع‌ترین',
  ),
  KaraPayShippingOption(
    id: 'tipax_cod',
    title: 'تیپاکس (پس‌کرایه)',
    subtitle: 'هزینه ارسال هنگام تحویل به پیک تیپاکس پرداخت می‌شود',
    eta: 'تحویل ۱ تا ۳ روز کاری',
    price: 0,
    icon: Icons.delivery_dining_rounded,
    color: Color(0xFF8B5CF6),
  ),
  KaraPayShippingOption(
    id: 'courier',
    title: 'پیک سریع شهری',
    subtitle: 'ارسال همان‌روز برای سفارش‌های داخل شهر',
    eta: 'تحویل ۲ تا ۴ ساعت',
    price: 85000,
    icon: Icons.two_wheeler_rounded,
    color: Color(0xFF10B981),
  ),
];

class KaraPayCategoryNode {
  final String key;
  final String label;
  final IconData icon;
  final Color color;
  final List<Map<String, dynamic>> groups;

  const KaraPayCategoryNode({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.groups,
  });
}

const kKaraPayCategoryTree = <KaraPayCategoryNode>[
  KaraPayCategoryNode(
    key: 'mobile',
    label: 'موبایل',
    icon: Icons.smartphone_rounded,
    color: Color(0xFFEF4444),
    groups: [
      {
        'title': 'برندهای برتر گوشی موبایل',
        'items': ['اپل (آیفون)', 'سامسونگ', 'شیائومی', 'پوکو', 'آنر', 'نوکیا'],
      },
      {
        'title': 'گوشی بر اساس عملکرد',
        'items': ['گوشی گیمینگ', 'گوشی 5G', 'مناسب عکاسی', 'میان‌رده', 'اقتصادی', 'پرچمدار'],
      },
      {
        'title': 'گوشی بر اساس حافظه داخلی',
        'items': ['۶۴ گیگابایت', '۱۲۸ گیگابایت', '۲۵۶ گیگابایت', '۵۱۲ گیگابایت', '۱ ترابایت'],
      },
      {
        'title': 'لوازم جانبی موبایل',
        'items': ['قاب گوشی', 'گلس صفحه', 'شارژر و کابل', 'پاوربانک', 'هندزفری', 'هولدر'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'laptop',
    label: 'لپ‌تاپ',
    icon: Icons.laptop_mac_rounded,
    color: Color(0xFF0EA5E9),
    groups: [
      {
        'title': 'برندهای لپ‌تاپ',
        'items': ['مک‌بوک اپل', 'ایسوس', 'لنوو', 'اچ‌پی', 'دل', 'ام‌اس‌آی'],
      },
      {
        'title': 'بر اساس کاربری',
        'items': ['اداری و دانشجویی', 'برنامه‌نویسی', 'گیمینگ حرفه‌ای', 'طراحی و رندر', 'سبک و اولترابوک'],
      },
      {
        'title': 'لوازم جانبی',
        'items': ['کیف و کوله‌پشتی', 'موس و کیبورد', 'کول‌پد', 'هارد اکسترنال', 'هاب تایپ‌سی'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'digital',
    label: 'کالای دیجیتال',
    icon: Icons.devices_other_rounded,
    color: Color(0xFF6366F1),
    groups: [
      {
        'title': 'گجت و پوشیدنی',
        'items': ['ساعت هوشمند', 'مچ‌بند هوشمند', 'ایرپاد و هدفون', 'اسپیکر بلوتوث'],
      },
      {
        'title': 'کنسول و بازی',
        'items': ['پلی‌استیشن ۵', 'ایکس‌باکس', 'نینتندو', 'دسته بازی', 'هدست گیمینگ'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'home_appliances',
    label: 'لوازم خانگی برقی',
    icon: Icons.kitchen_rounded,
    color: Color(0xFFF59E0B),
    groups: [
      {
        'title': 'صوتی و تصویری',
        'items': ['تلویزیون', 'ساندبار', 'گیرنده دیجیتال', 'ویدئو پروژکتور'],
      },
      {
        'title': 'آشپزخانه',
        'items': ['اسپرسوساز', 'سرخ‌کن', 'مایکروویو', 'یخچال', 'ماشین لباسشویی'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'home',
    label: 'خانه و آشپزخانه',
    icon: Icons.chair_rounded,
    color: Color(0xFFEC4899),
    groups: [
      {
        'title': 'دکوراسیون و مبلمان',
        'items': ['سرویس خواب', 'مبل و صندلی', 'آباژور و چراغ', 'فرش و تابلو'],
      },
      {
        'title': 'ظروف و پذیرایی',
        'items': ['سرویس غذاخوری', 'سرویس قابلمه', 'لیوان و ماگ', 'لوازم سرو'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'beauty',
    label: 'آرایشی بهداشتی',
    icon: Icons.spa_rounded,
    color: Color(0xFF14B8A6),
    groups: [
      {
        'title': 'مراقبت پوست و مو',
        'items': ['کرم ضدآفتاب', 'شوینده صورت', 'شامپو و ماسک مو', 'عطر و ادکلن'],
      },
      {
        'title': 'ابزار برقی شخصی',
        'items': ['سشوار', 'اتو مو', 'ماشین اصلاح', 'اپیلاتور'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'fashion',
    label: 'مد و پوشاک',
    icon: Icons.checkroom_rounded,
    color: Color(0xFF8B5CF6),
    groups: [
      {
        'title': 'پوشاک و اکسسوری',
        'items': ['مردانه', 'زنانه', 'بچگانه', 'کیف و کفش', 'ساعت مچی', 'عینک آفتابی'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'sports',
    label: 'ورزش و سفر',
    icon: Icons.hiking_rounded,
    color: Color(0xFF10B981),
    groups: [
      {
        'title': 'ورزش و کمپینگ',
        'items': ['کفش ورزشی', 'تجهیزات بدنسازی', 'چادر و کیسه خواب', 'قمقمه و فلاسک'],
      },
    ],
  ),
  KaraPayCategoryNode(
    key: 'tools',
    label: 'ابزار و خودرو',
    icon: Icons.build_rounded,
    color: Color(0xFFF97316),
    groups: [
      {
        'title': 'ابزار و لوازم خودرو',
        'items': ['دریل و فرز', 'جعبه‌ابزار', 'لوازم مصرفی خودرو', 'روغن و فیلتر'],
      },
    ],
  ),
];

const kKaraPayFaqs = <Map<String, String>>[
  {
    'q': 'چطور از کد تخفیف کارا پی استفاده کنم؟',
    'a': 'در صفحه سبد خرید یا مرحله پرداخت می‌توانید کد تخفیف خود را وارد کرده و روی «اعمال» بزنید تا مبلغ تخفیف فوراً از جمع سفارش کسر شود.',
  },
  {
    'q': 'زمان ارسال با پست پیشتاز و تیپاکس چقدر است؟',
    'a': 'پست پیشتاز معمولاً بین ۲ تا ۴ روز کاری و تیپاکس اکسپرس بین ۱ تا ۲ روز کاری به سراسر کشور تحویل می‌شود. پس از ارسال، کد رهگیری رسمی در بخش «سفارش‌های من» ثبت و برای شما اعلان ارسال می‌شود.',
  },
  {
    'q': 'آیا امکان پرداخت ترکیبی با کیف پول و کارت به کارت وجود دارد؟',
    'a': 'بله! در مرحله پرداخت می‌توانید ابتدا از موجودی کیف پول کارا کسر کنید و فقط مابقی مبلغ را با کارت به کارت یا درگاه آنلاین پرداخت نمایید.',
  },
  {
    'q': 'شرایط مرجوعی و پیگیری سفارش چیست؟',
    'a': 'تا ۷ روز پس از تحویل کالا می‌توانید از طریق بخش پشتیبانی سفارش‌ها، مرسوله خود را انتخاب و درخواست بررسی یا مرجوعی ثبت کنید.',
  },
];
