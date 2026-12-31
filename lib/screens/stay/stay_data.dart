import 'package:flutter/material.dart';

class StayCategory {
  final String key;
  final String label;
  final IconData icon;
  final Color color;
  final bool isTag;
  const StayCategory({
    required this.key,
    required this.label,
    required this.icon,
    required this.color,
    this.isTag = false,
  });
}

const kStayCategories = <StayCategory>[
  StayCategory(key: 'cottage', label: 'کلبه', icon: Icons.cabin_rounded, color: Color(0xFFF59E0B)),
  StayCategory(key: 'pool', label: 'ویلا استخردار', icon: Icons.pool_rounded, color: Color(0xFF0EA5E9), isTag: false),
  StayCategory(key: 'swiss', label: 'کلبه سوئیسی', icon: Icons.bungalow_rounded, color: Color(0xFFEC4899)),
  StayCategory(key: 'special', label: 'خوش‌منظره', icon: Icons.landscape_rounded, color: Color(0xFF10B981), isTag: true),
  StayCategory(key: 'beach', label: 'لب آب', icon: Icons.waves_rounded, color: Color(0xFF06B6D4)),
  StayCategory(key: 'instant_book', label: 'رزرو فوری', icon: Icons.bolt_rounded, color: Color(0xFFF97316), isTag: true),
  StayCategory(key: 'ecotourism', label: 'بومگردی', icon: Icons.eco_rounded, color: Color(0xFF84CC16)),
  StayCategory(key: 'apartment', label: 'آپارتمان', icon: Icons.apartment_rounded, color: Color(0xFF8B5CF6)),
];

class StayDestination {
  final String city;
  final String subtitle;
  final Color start;
  final Color end;
  final IconData icon;
  final String assetPath;
  final String imageUrl;
  const StayDestination(
    this.city,
    this.subtitle,
    this.start,
    this.end,
    this.icon, {
    this.assetPath = '',
    this.imageUrl = '',
  });
}

/// 24 rich icons available for admin editing of the Stay Category Strip & Destinations.
const kStayIconOptions = <({String key, String label, IconData icon})>[
  (key: 'cabin', label: 'کلبه', icon: Icons.cabin_rounded),
  (key: 'bungalow', label: 'سوئیسی', icon: Icons.bungalow_rounded),
  (key: 'pool', label: 'استخر', icon: Icons.pool_rounded),
  (key: 'landscape', label: 'خوش‌منظره', icon: Icons.landscape_rounded),
  (key: 'waves', label: 'لب آب', icon: Icons.waves_rounded),
  (key: 'bolt', label: 'فوری', icon: Icons.bolt_rounded),
  (key: 'eco', label: 'بومگردی', icon: Icons.eco_rounded),
  (key: 'apartment', label: 'آپارتمان', icon: Icons.apartment_rounded),
  (key: 'villa', label: 'ویلا', icon: Icons.villa_rounded),
  (key: 'house', label: 'خانه', icon: Icons.house_rounded),
  (key: 'hotel', label: 'هتل', icon: Icons.hotel_rounded),
  (key: 'forest', label: 'جنگلی', icon: Icons.forest_rounded),
  (key: 'beach', label: 'ساحلی', icon: Icons.beach_access_rounded),
  (key: 'terrain', label: 'کوهستان', icon: Icons.terrain_rounded),
  (key: 'hot_tub', label: 'جکوزی', icon: Icons.hot_tub_rounded),
  (key: 'fireplace', label: 'شومینه', icon: Icons.fireplace_rounded),
  (key: 'sailing', label: 'قایق/جزیره', icon: Icons.sailing_rounded),
  (key: 'mosque', label: 'زیارتی', icon: Icons.mosque_rounded),
  (key: 'account_balance', label: 'تاریخی', icon: Icons.account_balance_rounded),
  (key: 'location_city', label: 'شهری', icon: Icons.location_city_rounded),
  (key: 'star', label: 'لوکس', icon: Icons.star_rounded),
  (key: 'pets', label: 'پت‌فرندلی', icon: Icons.pets_rounded),
  (key: 'wb_sunny', label: 'آفتابی', icon: Icons.wb_sunny_rounded),
  (key: 'park', label: 'باغ', icon: Icons.park_rounded),
];

IconData stayIconFromKey(String key) {
  final k = key.trim().toLowerCase();
  for (final opt in kStayIconOptions) {
    if (opt.key == k) return opt.icon;
  }
  return Icons.villa_rounded;
}

Color stayColorFromHex(String hex, [Color fallback = const Color(0xFF0EA5E9)]) {
  final clean = hex.replaceAll('#', '').trim();
  if (clean.length == 6) {
    final v = int.tryParse('FF$clean', radix: 16);
    if (v != null) return Color(v);
  }
  return fallback;
}

String stayColorToHex(Color c) {
  final r = ((c.r * 255).round() & 0xFF).toRadixString(16).padLeft(2, '0');
  final g = ((c.g * 255).round() & 0xFF).toRadixString(16).padLeft(2, '0');
  final b = ((c.b * 255).round() & 0xFF).toRadixString(16).padLeft(2, '0');
  return '#${(r + g + b).toUpperCase()}';
}

const kStayDestinations = <StayDestination>[
  StayDestination('رامسر', 'اجاره ویلا در', Color(0xFF0EA5E9), Color(0xFF0369A1), Icons.beach_access_rounded, assetPath: 'assets/stays/ramsar.jpg'),
  StayDestination('رشت', 'اجاره ویلا در', Color(0xFF10B981), Color(0xFF047857), Icons.forest_rounded, assetPath: 'assets/stays/rasht.jpg'),
  StayDestination('تهران', 'اجاره سوئیت در', Color(0xFF6366F1), Color(0xFF4338CA), Icons.location_city_rounded, assetPath: 'assets/stays/tehran.jpg'),
  StayDestination('مشهد', 'اجاره سوئیت در', Color(0xFFF59E0B), Color(0xFFB45309), Icons.mosque_rounded, assetPath: 'assets/stays/mashhad.jpg'),
  StayDestination('ماسال', 'کلبه جنگلی در', Color(0xFF22C55E), Color(0xFF15803D), Icons.cabin_rounded, assetPath: 'assets/stays/masal.jpg'),
  StayDestination('شیراز', 'بومگردی در', Color(0xFFEC4899), Color(0xFFBE185D), Icons.account_balance_rounded, assetPath: 'assets/stays/shiraz.jpg'),
  StayDestination('کیش', 'ویلای ساحلی در', Color(0xFF06B6D4), Color(0xFF0E7490), Icons.sailing_rounded, assetPath: 'assets/stays/kish.jpg'),
];

const kStaySpaceTypes = <String>['دربست', 'نیمه دربست', 'اتاق خصوصی', 'اتاق مشترک'];

const kStayKinds = <Map<String, String>>[
  {'key': 'villa', 'label': 'ویلایی'},
  {'key': 'apartment', 'label': 'آپارتمان'},
  {'key': 'suite', 'label': 'سوئیت'},
  {'key': 'rural', 'label': 'خانه روستایی'},
  {'key': 'cottage', 'label': 'کلبه'},
  {'key': 'ecotourism', 'label': 'اقامتگاه بومگردی'},
  {'key': 'hotel_apt', 'label': 'هتل آپارتمان'},
  {'key': 'guesthouse', 'label': 'مهمان‌خانه'},
  {'key': 'tent', 'label': 'چادر / خیمه'},
  {'key': 'hostel', 'label': 'هاستل'},
  {'key': 'caravanserai', 'label': 'کاروانسرا'},
  {'key': 'boutique', 'label': 'بوتیک هتل'},
  {'key': 'boat', 'label': 'قایق'},
];

const kStayRegions = <String>[
  'ساحلی',
  'جنگلی',
  'ییلاقی',
  'بیابانی',
  'شهری',
  'حومه شهر',
  'روستایی',
];

const kStayAmenities = <Map<String, dynamic>>[
  {'key': 'furniture', 'label': 'مبلمان', 'icon': Icons.chair_rounded},
  {'key': 'fridge', 'label': 'یخچال', 'icon': Icons.kitchen_rounded},
  {'key': 'tv', 'label': 'تلویزیون', 'icon': Icons.tv_rounded},
  {'key': 'dining', 'label': 'میز ناهارخوری', 'icon': Icons.dining_rounded},
  {'key': 'heating', 'label': 'سیستم گرمایشی', 'icon': Icons.thermostat_rounded},
  {'key': 'cooling', 'label': 'سیستم سرمایش', 'icon': Icons.ac_unit_rounded},
  {'key': 'parking', 'label': 'پارکینگ', 'icon': Icons.local_parking_rounded},
  {'key': 'elevator', 'label': 'آسانسور', 'icon': Icons.elevator_rounded},
  {'key': 'wifi', 'label': 'اینترنت WiFi', 'icon': Icons.wifi_rounded},
  {'key': 'toilet_western', 'label': 'توالت فرنگی', 'icon': Icons.wc_rounded},
  {'key': 'toilet_iranian', 'label': 'توالت ایرانی', 'icon': Icons.wash_rounded},
  {'key': 'pool', 'label': 'استخر', 'icon': Icons.pool_rounded},
  {'key': 'sauna', 'label': 'سونا', 'icon': Icons.hot_tub_rounded},
  {'key': 'jacuzzi', 'label': 'جکوزی', 'icon': Icons.bathtub_rounded},
  {'key': 'foosball', 'label': 'فوتبال دستی', 'icon': Icons.sports_soccer_rounded},
  {'key': 'billiard', 'label': 'میز بیلیارد', 'icon': Icons.sports_rounded},
  {'key': 'shower', 'label': 'حمام / دوش', 'icon': Icons.shower_rounded},
  {'key': 'closet', 'label': 'کمد / دراور', 'icon': Icons.checkroom_rounded},
  {'key': 'stove', 'label': 'اجاق گاز', 'icon': Icons.local_fire_department_rounded},
  {'key': 'kitchenware', 'label': 'وسایل آشپزخانه', 'icon': Icons.soup_kitchen_rounded},
  {'key': 'bbq', 'label': 'کباب‌پز', 'icon': Icons.outdoor_grill_rounded},
  {'key': 'vacuum', 'label': 'جاروبرقی', 'icon': Icons.cleaning_services_rounded},
  {'key': 'washer', 'label': 'ماشین لباسشویی', 'icon': Icons.local_laundry_service_rounded},
  {'key': 'iron', 'label': 'اتو', 'icon': Icons.iron_rounded},
  {'key': 'microwave', 'label': 'مایکروفر', 'icon': Icons.microwave_rounded},
  {'key': 'hairdryer', 'label': 'سشوار', 'icon': Icons.air_rounded},
  {'key': 'phone', 'label': 'تلفن ثابت', 'icon': Icons.call_rounded},
  {'key': 'water', 'label': 'آب لوله‌کشی', 'icon': Icons.water_drop_rounded},
  {'key': 'power', 'label': 'برق و روشنایی', 'icon': Icons.lightbulb_rounded},
  {'key': 'food', 'label': 'سرو غذا', 'icon': Icons.restaurant_rounded},
  {'key': 'breakfast', 'label': 'صبحانه رایگان', 'icon': Icons.free_breakfast_rounded},
  {'key': 'guard', 'label': 'سرایدار / نگهبان', 'icon': Icons.security_rounded},
];

const kStayHygieneItems = <String>[
  'تعویض روبالشتی و روتختی (برای هر مهمان جدید)',
  'تعویض ملحفه (برای هر مهمان جدید)',
  'شارژ کاغذ توالت',
  'مایع ظرفشویی',
  'شارژ مایع دستشویی یا صابون',
  'مواد ضدعفونی‌کننده',
];

const kStaySafetyItems = <String>[
  'کپسول آتش‌نشانی',
  'جعبه کمک‌های اولیه',
  'حفاظ پله و بالکن',
  'دوربین مداربسته در ورودی (خارج از فضا)',
  'سنسور دود / مونوکسید کربن',
  'قفل ایمن درب ورودی',
];

const kStayCancelPolicies = <Map<String, String>>[
  {
    'key': 'flexible',
    'label': 'سهلگیرانه',
    'desc': 'لغو تا ۲۴ ساعت قبل از ورود: بازگشت ۹۰٪ مبلغ پرداختی.',
  },
  {
    'key': 'balanced',
    'label': 'متعادل',
    'desc': 'لغو تا ۷۲ ساعت قبل از ورود: بازگشت ۷۵٪ مبلغ پرداختی.',
  },
  {
    'key': 'strict',
    'label': 'سختگیرانه',
    'desc': 'لغو تا ۷ روز قبل از ورود: بازگشت ۵۰٪ مبلغ پرداختی.',
  },
];

const kStayCheckInTimes = <String>[
  'نامحدود',
  '۱۲ ظهر',
  '۱۳:۰۰',
  '۱۴:۰۰',
  '۱۵:۰۰',
  '۱۶:۰۰',
  '۱۷:۰۰',
  '۱۸:۰۰',
  '۱۹:۰۰',
  '۲۰:۰۰',
  '۲۲:۰۰',
];

const kStayCheckOutTimes = <String>['۸ صبح', '۹ صبح', '۱۰ صبح', '۱۱ صبح', '۱۲ ظهر', '۱۳:۰۰'];

const kStaySeasons = <String>['بهار', 'تابستان', 'پاییز', 'زمستان'];

String stayKindLabel(String key) {
  for (final k in kStayKinds) {
    if (k['key'] == key) return k['label'] ?? key;
  }
  return key.isEmpty ? 'اقامتگاه' : key;
}

String stayCancelLabel(String key) {
  for (final p in kStayCancelPolicies) {
    if (p['key'] == key) return p['label'] ?? key;
  }
  return 'متعادل';
}

String stayCancelDesc(String key) {
  for (final p in kStayCancelPolicies) {
    if (p['key'] == key) return p['desc'] ?? '';
  }
  return kStayCancelPolicies[1]['desc']!;
}

IconData stayAmenityIcon(String key) {
  for (final a in kStayAmenities) {
    if (a['key'] == key) return a['icon'] as IconData;
  }
  return Icons.check_circle_outline_rounded;
}

String stayAmenityLabel(String key, [Map<String, dynamic>? labels]) {
  final raw = labels?[key];
  if (raw != null) {
    final s = '$raw'.trim();
    if (s.isNotEmpty && s.toLowerCase() != key.trim().toLowerCase()) {
      return s;
    }
  }
  for (final a in kStayAmenities) {
    if (a['key'] == key) return a['label'] as String;
  }
  if (raw != null && '$raw'.trim().isNotEmpty) return '$raw'.trim();
  return key;
}

String stayToman(num v) {
  final n = v.round();
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '$buf تومان';
}

String stayFaNum(Object v) {
  const en = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];
  const fa = ['۰', '۱', '۲', '۳', '۴', '۵', '۶', '۷', '۸', '۹'];
  var s = '$v';
  for (var i = 0; i < 10; i++) {
    s = s.replaceAll(en[i], fa[i]);
  }
  return s;
}
