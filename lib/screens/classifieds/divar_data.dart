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
    case 'real_estate':
      return const [
        DivarSpecField(key: 'deal_type', label: 'نوع معامله', required: true, options: ['فروش', 'رهن و اجاره', 'رهن کامل', 'پیش‌فروش', 'معاوضه']),
        DivarSpecField(key: 'property_type', label: 'نوع ملک', required: true, options: ['آپارتمان', 'ویلایی / خانه', 'زمین و کلنگی', 'مغازه و تجاری', 'اداری و دفتر کار', 'سوله و صنعتی', 'باغ و باغچه']),
        DivarSpecField(key: 'area', label: 'متراژ (متر مربع)', required: true, numeric: true),
        DivarSpecField(key: 'rooms', label: 'تعداد اتاق', options: ['بدون اتاق', 'یک', 'دو', 'سه', 'چهار و بیشتر']),
        DivarSpecField(key: 'year', label: 'سال ساخت', options: ['نوساز (۱۴۰۳-۱۴۰۴)', '۱۴۰۰ تا ۱۴۰۲', '۱۳۹۵ تا ۱۳۹۹', '۱۳۹۰ تا ۱۳۹۴', '۱۳۸۰ تا ۱۳۸۹', 'قدیمی‌تر']),
        DivarSpecField(key: 'floor', label: 'طبقه', options: ['همکف', '۱', '۲', '۳', '۴', '۵ و بالاتر']),
        DivarSpecField(key: 'deed', label: 'نوع سند', options: ['تک‌برگ', 'منگوله‌دار', 'قولنامه‌ای', 'اوقافی', 'تعاونی']),
        DivarSpecField(key: 'direction', label: 'جهت ساختمان', options: ['شمالی', 'جنوبی', 'شرقی', 'غربی', 'دونبش']),
        DivarSpecField(key: 'parking', label: 'پارکینگ', options: ['دارد', 'ندارد']),
        DivarSpecField(key: 'elevator', label: 'آسانسور', options: ['دارد', 'ندارد']),
        DivarSpecField(key: 'storage', label: 'انباری', options: ['دارد', 'ندارد']),
      ];
    case 'vehicles':
      return const [
        DivarSpecField(key: 'vehicle_type', label: 'نوع وسیله', required: true, options: ['سواری', 'شاسی‌بلند', 'وانت', 'موتورسیکلت', 'خودرو سنگین', 'قطعات و لوازم جانبی']),
        DivarSpecField(key: 'brand_model', label: 'برند و مدل', required: true),
        DivarSpecField(key: 'mileage', label: 'کارکرد (کیلومتر)', numeric: true),
        DivarSpecField(key: 'year', label: 'مدل (سال تولید)', options: ['۱۴۰۴', '۱۴۰۳', '۱۴۰۲', '۱۴۰۱', '۱۴۰۰', '۱۳۹۹', '۱۳۹۸', '۱۳۹۷', '۱۳۹۶', '۱۳۹۵ و قبل']),
        DivarSpecField(key: 'fuel', label: 'نوع سوخت', options: ['بنزینی', 'دوگانه‌سوز کارخانه', 'دوگانه‌سوز دستی', 'گازوئیل', 'هیبریدی', 'برقی']),
        DivarSpecField(key: 'gearbox', label: 'گیربکس', options: ['دنده‌ای', 'اتوماتیک', 'نیمه‌اتوماتیک / AMT']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['سفید', 'مشکی', 'نقره‌ای', 'خاکستری', 'نوک‌مدادی', 'آبی', 'قرمز', 'سایر']),
        DivarSpecField(key: 'insurance', label: 'مهلت بیمهٔ شخص ثالث', options: ['۱۲ ماه', '۱۰ تا ۱۱ ماه', '۷ تا ۹ ماه', '۴ تا ۶ ماه', '۱ تا ۳ ماه', 'ندارد']),
        DivarSpecField(key: 'engine', label: 'وضعیت موتور', options: ['سالم و پلمپ', 'نیاز به تعمیر', 'تعمیر اساسی شده', 'تعویض شده']),
        DivarSpecField(key: 'chassis', label: 'وضعیت شاسی‌ها', options: ['سالم و پلمپ', 'ضربه‌خورده جلو', 'ضربه‌خورده عقب', 'رنگ‌شدگی جزئی']),
        DivarSpecField(key: 'body', label: 'وضعیت بدنه', options: ['سالم و بی‌خط و خش', 'خط و خش جزئی', 'یک لکه رنگ', 'دو لکه رنگ', 'دور رنگ', 'تمام رنگ']),
      ];
    case 'digital':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع کالا', required: true, options: ['موبایل', 'لپ‌تاپ', 'تبلت', 'رایانه و قطعات', 'کنسول بازی', 'ساعت و گجت هوشمند', 'صوتی و تصویری', 'لوازم جانبی']),
        DivarSpecField(key: 'brand_model', label: 'برند و مدل', required: true),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو (پلمپ)', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
        DivarSpecField(key: 'registry', label: 'وضعیت رجیستری / اصالت', options: ['رجیسترشده و اصل', 'دارای کد انتقال مالکیت', 'پلمپ با گارانتی', 'غیررجیستر', 'غیراصل / کپی']),
        DivarSpecField(key: 'storage', label: 'حافظهٔ داخلی', options: ['۳۲ گیگابایت', '۶۴ گیگابایت', '۱۲۸ گیگابایت', '۲۵۶ گیگابایت', '۵۱۲ گیگابایت', '۱ ترابایت', 'مطرح نیست']),
        DivarSpecField(key: 'ram', label: 'مقدار رم', options: ['مطرح نیست', '۲ گیگابایت', '۴ گیگابایت', '۶ گیگابایت', '۸ گیگابایت', '۱۲ گیگابایت', '۱۶ گیگابایت', '۳۲ گیگابایت']),
        DivarSpecField(key: 'sim_count', label: 'تعداد سیم‌کارت', options: ['مطرح نیست', 'تک سیم‌کارت', 'دو سیم‌کارت', 'eSIM']),
        DivarSpecField(key: 'warranty', label: 'گارانتی', options: ['دارد', 'تمام شده', 'ندارد']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['مشکی', 'سفید', 'آبی', 'خاکستری', 'طلایی', 'سبز', 'بنفش', 'نقره‌ای']),
      ];
    case 'home':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع کالا', required: true, options: ['لوازم برقی آشپزخانه', 'مبلمان و صندلی', 'فرش و گلیم', 'سرویس خواب', 'ظروف و پذیرایی', 'نور و روشنایی', 'دکوراسیون داخلی', 'لوازم گرمایشی و سرمایشی']),
        DivarSpecField(key: 'brand', label: 'برند / سازنده'),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
        DivarSpecField(key: 'material', label: 'جنس', options: ['چوبی', 'فلزی', 'پارچه‌ای', 'چرمی', 'شیشه‌ای', 'پلاستیکی', 'ترکیبی / سایر']),
        DivarSpecField(key: 'dimensions', label: 'ابعاد یا ظرفیت'),
        DivarSpecField(key: 'warranty', label: 'گارانتی', options: ['دارد', 'ندارد', 'تمام شده']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['سفید', 'مشکی', 'طوسی', 'کرم', 'قهوه‌ای', 'طلایی', 'آبی', 'سبز', 'مطرح نیست']),
      ];
    case 'services':
      return const [
        DivarSpecField(key: 'service_type', label: 'نوع خدمت', required: true, options: ['فنی و تعمیرات منزل', 'ساختمانی و دکوراسیون', 'حمل‌ونقل و اسباب‌کشی', 'رایانه، موبایل و طراحی', 'آموزشی و تدریس', 'آرایشگری و زیبایی', 'مجالس و پذیرایی', 'مالی، حقوقی و اداری', 'نظافت و کارهای منزل']),
        DivarSpecField(key: 'experience', label: 'سابقه فعالیت', options: ['کمتر از ۱ سال', '۱ تا ۳ سال', '۳ تا ۵ سال', '۵ تا ۱۰ سال', 'بیش از ۱۰ سال']),
        DivarSpecField(key: 'coverage', label: 'محدوده ارائه خدمت', options: ['کل شهر', 'مناطق منتخب', 'سراسر استان', 'سراسر کشور / آنلاین']),
        DivarSpecField(key: 'work_hours', label: 'ساعات کاری', options: ['۸ تا ۱۷', '۹ تا ۲۱', 'شبانه‌روزی (۲۴ ساعته)', 'توافقی']),
        DivarSpecField(key: 'pricing_mode', label: 'نحوه محاسبه هزینه', options: ['تعرفه ثابت', 'ساعتی', 'پروژه‌ای / توافقی', 'بازدید و برآورد رایگان']),
        DivarSpecField(key: 'onsite', label: 'ارائه خدمت در محل', options: ['بله، اعزام به محل', 'فقط در دفتر/کارگاه', 'هر دو / آنلاین']),
      ];
    case 'personal':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع کالا', required: true, options: ['پوشاک', 'کیف و کفش', 'ساعت و زیورآلات', 'آرایشی و بهداشتی', 'لوازم کودک و نوزاد', 'عینک و اکسسوری']),
        DivarSpecField(key: 'gender', label: 'مناسب برای', options: ['زنانه', 'مردانه', 'یونیسکس (هر دو)', 'کودک و نوجوان']),
        DivarSpecField(key: 'brand', label: 'برند'),
        DivarSpecField(key: 'size', label: 'سایز'),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو', 'در حد نو', 'کارکرده']),
        DivarSpecField(key: 'authenticity', label: 'اصالت کالا', options: ['اصل (اورجینال)', 'های‌کپی', 'تولید داخل', 'مطرح نیست']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['مشکی', 'سفید', 'خاکستری', 'قهوه‌ای', 'کرم', 'آبی', 'قرمز', 'سبز', 'طلایی', 'نقره‌ای', 'چندرنگ']),
      ];
    case 'entertainment':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع کالا', required: true, options: ['دوچرخه و اسکوتر', 'آلات موسیقی', 'وسایل ورزشی و بدنسازی', 'سفر و کمپینگ', 'کلکسیونی و عتیقه', 'کتاب و مجله', 'اسباب‌بازی', 'حیوانات خانگی']),
        DivarSpecField(key: 'brand_model', label: 'برند و مدل'),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
        DivarSpecField(key: 'age_group', label: 'مناسب برای', options: ['بزرگسال', 'نوجوان', 'کودک', 'همه سنین']),
        DivarSpecField(key: 'color', label: 'رنگ', options: ['مشکی', 'سفید', 'آبی', 'قرمز', 'سبز', 'طلایی', 'چندرنگ', 'مطرح نیست']),
      ];
    case 'social':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع آگهی', required: true, options: ['رویداد و همایش', 'گمشده و پیداشده', 'داوطلبانه و نیکوکاری', 'آموزش و کارگاه', 'اطلاعیه عمومی']),
        DivarSpecField(key: 'event_mode', label: 'نحوه برگزاری', options: ['حضوری', 'آنلاین', 'ترکیبی', 'مطرح نیست']),
        DivarSpecField(key: 'event_date', label: 'تاریخ / بازه زمانی'),
        DivarSpecField(key: 'audience', label: 'مخاطبان', options: ['عموم آزاد', 'دانشجویان و جوانان', 'خانواده‌ها', 'متخصصان و همکاران']),
      ];
    case 'industrial':
      return const [
        DivarSpecField(key: 'sub_type', label: 'نوع تجهیزات', required: true, options: ['ماشین‌آلات صنعتی', 'ابزارآلات فنی', 'تجهیزات فروشگاه و مغازه', 'تجهیزات رستوران و کافه', 'پزشکی و آزمایشگاهی', 'کشاورزی و باغبانی', 'برق و الکترونیک']),
        DivarSpecField(key: 'brand_model', label: 'برند و مدل', required: true),
        DivarSpecField(key: 'condition', label: 'وضعیت', required: true, options: ['نو', 'در حد نو', 'کارکرده سالم', 'نیاز به تعمیر']),
        DivarSpecField(key: 'power_type', label: 'نوع برق / انرژی', options: ['تک‌فاز', 'سه‌فاز', 'بنزینی / دیزلی', 'شارژی / باتری', 'دستی', 'مطرح نیست']),
        DivarSpecField(key: 'year', label: 'سال ساخت'),
        DivarSpecField(key: 'warranty', label: 'گارانتی / خدمات پس از فروش', options: ['دارد', 'ندارد', 'تمام شده']),
      ];
    case 'jobs':
      return const [
        DivarSpecField(key: 'job_title', label: 'عنوان شغلی / تخصص', required: true),
        DivarSpecField(key: 'cooperation_type', label: 'نوع همکاری', required: true, options: ['تمام‌وقت', 'پاره‌وقت', 'پروژه‌ای / فریلنسری', 'کارآموزی', 'توافقی']),
        DivarSpecField(key: 'work_mode', label: 'شیوه حضور', required: true, options: ['حضوری', 'دورکاری', 'ترکیبی (هیبرید)']),
        DivarSpecField(key: 'experience', label: 'سابقه کار مورد نیاز', options: ['بدون نیاز به سابقه', 'کمتر از ۱ سال', '۱ تا ۲ سال', '۳ تا ۵ سال', 'بیش از ۵ سال']),
        DivarSpecField(key: 'education', label: 'حداقل مدرک تحصیلی', options: ['مهم نیست', 'دیپلم', 'کاردانی', 'کارشناسی', 'کارشناسی ارشد', 'دکتری']),
        DivarSpecField(key: 'pay_type', label: 'نحوه پرداخت حقوق', options: ['ماهانه ثابت', 'پورسانتی', 'ثابت + پورسانت', 'ساعتی / روزانه', 'پروژه‌ای', 'توافقی']),
        DivarSpecField(key: 'insurance', label: 'وضعیت بیمه', options: ['بیمه تأمین اجتماعی', 'بیمه تکمیلی + تأمین اجتماعی', 'ندارد', 'توافقی']),
        DivarSpecField(key: 'gender', label: 'جنسیت', options: ['تفاوتی ندارد', 'آقا', 'خانم']),
        DivarSpecField(key: 'work_hours', label: 'ساعت کاری', options: ['۸ تا ۱۷', '۹ تا ۱۸', 'شیفتی', 'توافقی']),
        DivarSpecField(key: 'benefits', label: 'مزایا و تسهیلات', options: ['پاداش عملکرد', 'نهار و ایاب‌وذهاب', 'آموزش رایگان', 'ساعت کاری منعطف', 'ندارد / توافقی']),
      ];
    default:
      return const [
        DivarSpecField(key: 'condition', label: 'وضعیت', options: ['نو', 'در حد نو', 'کارکرده', 'نیاز به تعمیر']),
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
