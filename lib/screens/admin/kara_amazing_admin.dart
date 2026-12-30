import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل هوشمند مدیریت نوار «شگفت‌انگیز کارا پی» (روشن/خاموش، عنوان، تم، تایمر واقعی و انتخاب محصولات).
class KaraAmazingAdminPanel extends StatefulWidget {
  const KaraAmazingAdminPanel({super.key});

  @override
  State<KaraAmazingAdminPanel> createState() => _KaraAmazingAdminPanelState();
}

class _KaraAmazingAdminPanelState extends State<KaraAmazingAdminPanel> {
  static const _themes = <({String key, String label, List<Color> colors})>[
    (key: 'crimson', label: 'آتشین', colors: [Color(0xFFE11D48), Color(0xFFFF6B00)]),
    (key: 'sunset', label: 'غروب', colors: [Color(0xFFF97316), Color(0xFFEC4899)]),
    (key: 'violet', label: 'بنفش', colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
    (key: 'emerald', label: 'زمردی', colors: [Color(0xFF047857), Color(0xFF10B981)]),
    (key: 'ocean', label: 'اقیانوس', colors: [Color(0xFF0284C7), Color(0xFF6366F1)]),
    (key: 'dark_gold', label: 'طلایی شب', colors: [Color(0xFF1E293B), Color(0xFFD97706)]),
  ];

  final _titleCtrl = TextEditingController(text: 'شگفت‌انگیز کارا پی');
  final _subCtrl = TextEditingController(text: 'پیشنهادهای ویژه با زمان محدود');
  final _hoursCtrl = TextEditingController(text: '12');

  bool _enabled = true;
  bool _timerEnabled = true;
  String _theme = 'crimson';
  String _endsAtIso = '';
  Set<int> _selectedIds = {};
  List<Map<String, dynamic>> _allProducts = [];
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _subCtrl.dispose();
    _hoursCtrl.dispose();
    super.dispose();
  }

  List<Color> _themeColors(String key) =>
      _themes.firstWhere((t) => t.key == key, orElse: () => _themes.first).colors;

  Future<void> _load() async {
    final api = context.read<AppProvider>().api;
    try {
      final cfg = await api.get('/api/shop/amazing');
      List<Map<String, dynamic>> prods = [];
      try {
        final pr = await api.get('/api/shop/products', {'category_id': '0'});
        prods = ((pr['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _enabled = cfg['enabled'] != false;
        _timerEnabled = cfg['timer_enabled'] != false;
        _titleCtrl.text = '${cfg['title'] ?? 'شگفت‌انگیز کارا پی'}';
        _subCtrl.text = '${cfg['subtitle'] ?? 'پیشنهادهای ویژه با زمان محدود'}';
        _theme = '${cfg['theme'] ?? 'crimson'}';
        _endsAtIso = '${cfg['ends_at'] ?? ''}';
        _selectedIds = ((cfg['product_ids'] as List?) ?? const [])
            .map((e) => int.tryParse('$e') ?? 0)
            .where((id) => id > 0)
            .toSet();
        _allProducts = prods;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save({int? durationMinutes}) async {
    setState(() => _saving = true);
    try {
      final body = <String, dynamic>{
        'enabled': _enabled,
        'timer_enabled': _timerEnabled,
        'title': _titleCtrl.text.trim().isEmpty ? 'شگفت‌انگیز کارا پی' : _titleCtrl.text.trim(),
        'subtitle': _subCtrl.text.trim(),
        'theme': _theme,
        'product_ids': _selectedIds.toList(),
      };
      if (durationMinutes != null) {
        body['duration_minutes'] = durationMinutes;
      } else if (_endsAtIso.isNotEmpty) {
        body['ends_at'] = _endsAtIso;
      }
      final res = await context.read<AppProvider>().api.post('/api/admin/shop/amazing', body);
      if (!mounted) return;
      setState(() => _endsAtIso = '${res['ends_at'] ?? _endsAtIso}');
      HapticFeedback.mediumImpact();
      karaToast(context, 'تنظیمات نوار شگفت‌انگیز ذخیره و اعمال شد.');
    } catch (_) {
      if (mounted) karaToast(context, 'ذخیره تنظیمات ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _remainingPreview() {
    if (!_timerEnabled) return 'تایمر خاموش';
    final dt = DateTime.tryParse(_endsAtIso);
    if (dt == null) return 'تنظیم نشده';
    final diff = dt.toUtc().difference(DateTime.now().toUtc());
    if (diff.isNegative) return 'منقضی شده';
    final h = diff.inHours;
    final m = diff.inMinutes.remainder(60);
    return '${faFormatInt(h)} ساعت و ${faFormatInt(m)} دقیقه باقی‌مانده';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    if (_loading) return Center(child: CircularProgressIndicator(color: c.primary));
    final grad = _themeColors(_theme);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
      physics: const BouncingScrollPhysics(),
      children: [
        // Live Preview Banner Card
        AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: _enabled ? grad : [const Color(0xFF475569), const Color(0xFF1E293B)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: (_enabled ? grad.first : Colors.black).withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 22),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _titleCtrl.text.trim().isEmpty ? 'شگفت‌انگیز کارا پی' : _titleCtrl.text.trim(),
                          style: const TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: Colors.white),
                        ),
                        if (_subCtrl.text.trim().isNotEmpty)
                          Text(_subCtrl.text.trim(), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: Colors.white.withValues(alpha: 0.85))),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Switch(
                        value: _enabled,
                        activeTrackColor: const Color(0xFF10B981),
                        activeColor: Colors.white,
                        inactiveThumbColor: Colors.white70,
                        inactiveTrackColor: Colors.black38,
                        onChanged: _saving
                            ? null
                            : (v) async {
                                setState(() => _enabled = v);
                                await _save();
                              },
                      ),
                      Text(
                        _enabled ? 'روشن' : 'خاموش',
                        style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w900, color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      _enabled ? 'نمایش فعال در فروشگاه' : 'مخفی در فروشگاه',
                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      _remainingPreview(),
                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),

        const SizedBox(height: 12),

        // Text & Theme Settings
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'عنوان و تم رنگی نوار', icon: Icons.palette_rounded),
              const SizedBox(height: 10),
              TextField(
                controller: _titleCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w700, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'عنوان نوار شگفت‌انگیز',
                  labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                  filled: true,
                  fillColor: c.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _subCtrl,
                onChanged: (_) => setState(() {}),
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
                decoration: InputDecoration(
                  labelText: 'زیرعنوان کوتاه (اختیاری)',
                  labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                  filled: true,
                  fillColor: c.surface,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in _themes)
                    GestureDetector(
                      onTap: () => setState(() => _theme = t.key),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: t.colors, begin: Alignment.topRight, end: Alignment.bottomLeft),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: _theme == t.key ? c.textPrimary : Colors.transparent,
                            width: _theme == t.key ? 2.2 : 0,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_theme == t.key) ...[
                              const Icon(Icons.check_rounded, size: 14, color: Colors.white),
                              const SizedBox(width: 4),
                            ],
                            Text(t.label, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: Colors.white)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Smart Countdown Timer Settings
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const KaraSectionTitle(title: 'تایمر شمارش معکوس هوشمند', icon: Icons.timer_rounded),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _timerEnabled,
                activeTrackColor: grad.first,
                onChanged: (v) => setState(() => _timerEnabled = v),
                title: Text('نمایش تایمر معکوس (ساعت : دقیقه : ثانیه)', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w800, color: c.textPrimary)),
              ),
              if (_timerEnabled) ...[
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    for (final preset in [(m: 60, l: '+۱ ساعت'), (m: 360, l: '+۶ ساعت'), (m: 720, l: '+۱۲ ساعت'), (m: 1440, l: '+۲۴ ساعت'), (m: 2880, l: '+۴۸ ساعت')])
                      ActionChip(
                        label: Text(preset.l, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: grad.first)),
                        backgroundColor: grad.first.withValues(alpha: isDark ? 0.16 : 0.10),
                        side: BorderSide(color: grad.first.withValues(alpha: 0.32)),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          _save(durationMinutes: preset.m);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _hoursCtrl,
                        keyboardType: TextInputType.number,
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(fontFamily: 'Poppins', fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                        decoration: InputDecoration(
                          labelText: 'مدت دلخواه (ساعت)',
                          labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                          filled: true,
                          fillColor: c.surface,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.icon(
                      onPressed: () {
                        final h = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
                        if (h <= 0) return;
                        _save(durationMinutes: h * 60);
                      },
                      icon: const Icon(Icons.play_arrow_rounded, size: 18),
                      label: const Text('شروع تایمر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800)),
                      style: FilledButton.styleFrom(
                        backgroundColor: grad.first,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 12),

        // Product Selection
        KaraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              KaraSectionTitle(title: 'انتخاب محصولات شگفت‌انگیز (${faFormatInt(_selectedIds.length)})', icon: Icons.shopping_bag_rounded),
              const SizedBox(height: 6),
              Text(
                'اگر محصولی انتخاب نکنید، همه محصولات فعال فروشگاه به‌صورت خودکار نمایش داده می‌شوند.',
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary),
              ),
              const SizedBox(height: 10),
              if (_allProducts.isEmpty)
                Text('هنوز محصولی در کارا پی ثبت نشده است.', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary))
              else
                for (final p in _allProducts)
                  Builder(builder: (_) {
                    final id = int.tryParse('${p['id']}') ?? 0;
                    final checked = _selectedIds.contains(id);
                    return CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      value: checked,
                      activeColor: grad.first,
                      title: Text('${p['title'] ?? p['name'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w700, color: c.textPrimary)),
                      subtitle: Text('${faFormatInt(p['price'] ?? 0)} تومان', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                      onChanged: (v) => setState(() {
                        if (v == true) {
                          _selectedIds.add(id);
                        } else {
                          _selectedIds.remove(id);
                        }
                      }),
                    );
                  }),
            ],
          ),
        ),

        const SizedBox(height: 14),
        KaraGlowPayButton(
          loading: _saving,
          icon: Icons.verified_rounded,
          colors: grad,
          label: _saving ? 'در حال ذخیره...' : 'ذخیره و اعمال نوار شگفت‌انگیز',
          onTap: _saving ? null : () => _save(),
        ),
      ],
    );
  }
}
