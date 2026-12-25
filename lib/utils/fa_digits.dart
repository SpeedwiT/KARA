/// تبدیل اعداد انگلیسی به فارسی با فرمت خوانا برای کل اپلیکیشن کارا.
const _enToFa = <String, String>{
  '0': '۰',
  '1': '۱',
  '2': '۲',
  '3': '۳',
  '4': '۴',
  '5': '۵',
  '6': '۶',
  '7': '۷',
  '8': '۸',
  '9': '۹',
};

String faDigits(Object? input) {
  final s = '${input ?? ''}';
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    final ch = s[i];
    buf.write(_enToFa[ch] ?? ch);
  }
  return buf.toString();
}

String faFormatInt(num value) {
  final raw = value.round().toString();
  final neg = raw.startsWith('-');
  final digits = neg ? raw.substring(1) : raw;
  final out = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final pos = digits.length - i;
    out.write(digits[i]);
    if (pos > 1 && pos % 3 == 1) out.write('٬');
  }
  return faDigits(neg ? '-$out' : out.toString());
}

/// حذف ایموجی‌ها از عنوان پلن‌ها و متن‌های نمایشی برای ظاهر حرفه‌ای و یکدست.
String stripEmojis(String input) {
  final cleaned = input
      .replaceAll(
        RegExp(
          r'[\u{1F1E6}-\u{1F1FF}\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]+',
          unicode: true,
        ),
        '',
      )
      .replaceAll(RegExp(r'\s{2,}'), ' ')
      .trim();
  return cleaned.isEmpty ? input.trim() : cleaned;
}
