import 'package:flutter/material.dart';
import '../../utils/fa_digits.dart';

class DivarCategory {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  const DivarCategory({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
  });
}

class DivarSpecField {
  final String key;
  final String label;
  final List<String> options; // empty => free text input
  final bool required;
  final bool numeric;
  const DivarSpecField({
    required this.key,
    required this.label,
    this.options = const [],
    this.required = false,
    this.numeric = false,
  });
}

class DivarCity {
  final String name;
  final String province;
  final double lat;
  final double lng;
  final List<String> neighborhoods;
  const DivarCity({
    required this.name,
    required this.province,
    required this.lat,
    required this.lng,
    required this.neighborhoods,
  });
}

const kDivarCategories = <DivarCategory>[
  DivarCategory(id: 'real_estate', label: 'املاک', icon: Icons.home_work_rounded, color: Color(0xFFEC4899)),
  DivarCategory(id: 'vehicles', label: 'وسایل نقلیه', icon: Icons.directions_car_rounded, color: Color(0xFF10B981)),
  DivarCategory(id: 'digital', label: 'کالای دیجیتال', icon: Icons.smartphone_rounded, color: Color(0xFF0EA5E9)),
  DivarCategory(id: 'home', label: 'خانه و آشپزخانه', icon: Icons.chair_rounded, color: Color(0xFFF43F5E)),
  DivarCategory(id: 'services', label: 'خدمات', icon: Icons.handyman_rounded, color: Color(0xFF06B6D4)),
  DivarCategory(id: 'personal', label: 'وسایل شخصی', icon: Icons.watch_rounded, color: Color(0xFFF59E0B)),
  DivarCategory(id: 'entertainment', label: 'سرگرمی و فراغت', icon: Icons.casino_rounded, color: Color(0xFF8B5CF6)),
  DivarCategory(id: 'social', label: 'اجتماعی', icon: Icons.groups_rounded, color: Color(0xFFA855F7)),
  DivarCategory(id: 'industrial', label: 'تجهیزات و صنعتی', icon: Icons.precision_manufacturing_rounded, color: Color(0xFFF97316)),
  DivarCategory(id: 'jobs', label: 'استخدام و کاریابی', icon: Icons.work_rounded, color: Color(0xFF6366F1)),
];

DivarCategory divarCategoryById(String id) {
  final norm = id.trim().toLowerCase();
  return kDivarCategories.firstWhere(
    (c) => c.id == norm,
    orElse: () => const DivarCategory(
      id: 'general',
      label: 'عمومی',
      icon: Icons.storefront_rounded,
      color: Color(0xFFFF6B00),
    ),
  );
}

const kDivarCities = <DivarCity>[
  DivarCity(name: 'تهران', province: 'تهران', lat: 35.6892, lng: 51.3890, neighborhoods: ['سعادت‌آباد', 'پونک', 'ونک', 'تهرانپارس', 'تجریش', 'صادقیه', 'جنت‌آباد', 'نارمک']),
  DivarCity(name: 'گرگان', province: 'گلستان', lat: 36.8427, lng: 54.4439, neighborhoods: ['ناهارخوران', 'عدالت', 'گلشهر', 'صیاد شیرازی', 'پاسارگاد', 'شالیکوبی', 'ویلاشهر']),
  DivarCity(name: 'مشهد', province: 'خراسان رضوی', lat: 36.2605, lng: 59.6168, neighborhoods: ['وکیل‌آباد', 'احمدآباد', 'سجاد', 'الهیه', 'هاشمیه', 'قاسم‌آباد']),
  DivarCity(name: 'اصفهان', province: 'اصفهان', lat: 32.6546, lng: 51.6680, neighborhoods: ['چهارباغ', 'مرداویج', 'سپاهان‌شهر', 'جلفا', 'نظر شرقی', 'ملک‌شهر']),
  DivarCity(name: 'شیراز', province: 'فارس', lat: 29.5918, lng: 52.5837, neighborhoods: ['معالی‌آباد', 'عفیف‌آباد', 'صدرا', 'قدوسی', 'زرهی', 'فرهنگ‌شهر']),
  DivarCity(name: 'تبریز', province: 'آذربایجان شرقی', lat: 38.0962, lng: 46.2738, neighborhoods: ['ولیعصر', 'ائل‌گلی', 'رشدیه', 'آبرسان', 'نصف‌راه']),
  DivarCity(name: 'کرج', province: 'البرز', lat: 35.8400, lng: 50.9391, neighborhoods: ['گوهردشت', 'مهرشهر', 'عظیمیه', 'جهان‌شهر', 'گلشهر']),
  DivarCity(name: 'بندرعباس', province: 'هرمزگان', lat: 27.1865, lng: 56.2808, neighborhoods: ['گلشهر', 'رسالت', 'داماهی', 'آزادشهر', 'نخل ناخدا']),
  DivarCity(name: 'رشت', province: 'گیلان', lat: 37.2808, lng: 49.5832, neighborhoods: ['گلسار', 'منظریه', 'رشتیان', 'دیلمان', 'معلم']),
  DivarCity(name: 'ساری', province: 'مازندران', lat: 36.5633, lng: 53.0601, neighborhoods: ['فرهنگ', 'پیوندی', 'بلوار خزر', 'شهبند']),
  DivarCity(name: 'اهواز', province: 'خوزستان', lat: 31.3183, lng: 48.6706, neighborhoods: ['کیانپارس', 'زیتون کارمندی', 'گلستان', 'پادادشهر']),
  DivarCity(name: 'قم', province: 'قم', lat: 34.6401, lng: 50.8764, neighborhoods: ['سالاریه', 'زنبیل‌آباد', 'پردیسان', 'باجک']),
];

List<DivarSpecField> divarSpecsForCategory(String categoryId) {
  switch (categoryId) {
    case 'digital':
      return const [
        DivarSpecField(key: 'brand_model', label: 'برند و مدل', required: true),
        DivarSpecField(key: 'sim_count', label: 'تعداد سیم‌کارت', options: ['تک سیم‌کارت', 'دو سیم‌کارت', 'eSIM']),
        DivarSpecField(key: 'authenticity', label: 'اصالت برند', options: ['اصل', 'غیراصل / کپی']),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
        DivarSpecField(key: 'storage', label: 'حافظهٔ داخلی', options: ['۳۲ گیگابایت', '۶۴ گیگابایت', '۱۲۸ گیگابایت', '۲۵۶ گیگابایت', '۵۱۲ گیگابایت', '۱ ترابایت']),
        DivarSpecField(key: 'ram', label: 'مقدار رم', options: ['مطرح نیست', '۲ گیگابایت', '۳ گیگابایت', '۴ گیگابایت', '۶ گیگابایت', '۸ گیگابایت', '۱۲ گیگابایت', '۱۶ گیگابایت']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['مشکی', 'سفید', 'آبی', 'خاکستری', 'طلایی', 'سبز', 'بنفش', 'نقره‌ای']),
      ];
    case 'vehicles':
      return const [
        DivarSpecField(key: 'brand_model', label: 'برند و مدل', required: true),
        DivarSpecField(key: 'mileage', label: 'کارکرد (کیلومتر)', numeric: true),
        DivarSpecField(key: 'year', label: 'مدل (سال تولید)', options: ['۱۴۰۴', '۱۴۰۳', '۱۴۰۲', '۱۴۰۱', '۱۴۰۰', '۱۳۹۹', '۱۳۹۸', '۱۳۹۷', '۱۳۹۶', '۱۳۹۵ و قبل']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['سفید', 'مشکی', 'نقره‌ای', 'خاکستری', 'نوک‌مدادی', 'آبی', 'قرمز']),
        DivarSpecField(key: 'insurance', label: 'مهلت بیمهٔ شخص ثالث', options: ['۱۲ ماه', '۱۰ تا ۱۱ ماه', '۷ تا ۹ ماه', '۴ تا ۶ ماه', '۱ تا ۳ ماه', 'ندارد']),
        DivarSpecField(key: 'engine', label: 'وضعیت موتور', options: ['سالم', 'نیاز به تعمیر', 'تعویض شده']),
        DivarSpecField(key: 'chassis', label: 'وضعیت شاسی‌ها', options: ['سالم و پلمپ', 'ضربه‌خورده جلو', 'ضربه‌خورده عقب', 'رنگ‌شدگی جزئی']),
        DivarSpecField(key: 'body', label: 'بدنه', options: ['سالم و بی‌خط و خش', 'خط و خش جزئی', 'یک لکه رنگ', 'دور رنگ', 'تمام رنگ']),
        DivarSpecField(key: 'gearbox', label: 'گیربکس', options: ['سالم و پلمپ', 'دنده‌ای', 'اتوماتیک', 'نیاز به سرویس']),
      ];
    case 'real_estate':
      return const [
        DivarSpecField(key: 'area', label: 'متراژ (متر مربع)', required: true, numeric: true),
        DivarSpecField(key: 'rooms', label: 'تعداد اتاق', options: ['بدون اتاق', 'یک', 'دو', 'سه', 'چهار و بیشتر']),
        DivarSpecField(key: 'year', label: 'سال ساخت', options: ['نوساز (۱۴۰۳-۱۴۰۴)', '۱۴۰۰ تا ۱۴۰۲', '۱۳۹۵ تا ۱۳۹۹', '۱۳۹۰ تا ۱۳۹۴', '۱۳۸۰ تا ۱۳۸۹', 'قدیمی‌تر']),
        DivarSpecField(key: 'floor', label: 'طبقه', options: ['همکف', '۱', '۲', '۳', '۴', '۵ و بالاتر']),
        DivarSpecField(key: 'parking', label: 'پارکینگ', options: ['دارد', 'ندارد']),
        DivarSpecField(key: 'elevator', label: 'آسانسور', options: ['دارد', 'ندارد']),
        DivarSpecField(key: 'storage', label: 'انباری', options: ['دارد', 'ندارد']),
      ];
    default:
      return const [
        DivarSpecField(key: 'condition', label: 'وضعیت', options: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['مطرح نیست', 'مشکی', 'سفید', 'خاکستری', 'قهوه‌ای', 'آبی', 'سبز']),
      ];
  }
}

String resolveAdImageUrl(String baseUrl, String raw) {
  final r = raw.trim();
  if (r.isEmpty) return '';
  if (r.startsWith('http://') || r.startsWith('https://')) return r;
  return r.startsWith('/') ? '$baseUrl$r' : '$baseUrl/$r';
}

String formatAdPriceFa(num price) {
  if (price <= 0) return 'توافقی';
  return '${faFormatInt(price)} تومان';
}

String relativeAdTime(String iso, String fallbackJalali) {
  if (iso.trim().isEmpty) return faDigits(fallbackJalali);
  final dt = DateTime.tryParse(iso.trim());
  if (dt == null) return faDigits(fallbackJalali);
  final diff = DateTime.now().toUtc().difference(dt.toUtc());
  if (diff.inMinutes < 2) return 'لحظاتی پیش';
  if (diff.inMinutes < 60) return '${faFormatInt(diff.inMinutes)} دقیقه پیش';
  if (diff.inHours < 24) return '${faFormatInt(diff.inHours)} ساعت پیش';
  if (diff.inDays < 7) return '${faFormatInt(diff.inDays)} روز پیش';
  return faDigits(fallbackJalali.isNotEmpty ? fallbackJalali : '${diff.inDays} روز پیش');
}
