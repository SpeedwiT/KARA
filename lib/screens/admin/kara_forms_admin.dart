import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_banner_fx.dart';
import '../../widgets/kara_kit.dart';

/// پنل حرفه‌ای و کاملاً فارسی فرم‌ساز پویا برای «رزرو اقامتگاه» و «بازار آگهی‌ها / دیوار».
class KaraFormsAdminPanel extends StatefulWidget {
  const KaraFormsAdminPanel({super.key});

  @override
  State<KaraFormsAdminPanel> createState() => _KaraFormsAdminPanelState();
}

class _KaraFormsAdminPanelState extends State<KaraFormsAdminPanel> {
  static const _scopes = <({String id, String label, String shortLabel, IconData icon, Color color})>[
    (id: 'stay', label: 'رزرو اقامتگاه', shortLabel: 'اقامتگاه', icon: Icons.villa_rounded, color: Color(0xFFEC4899)),
    (id: 'classifieds:default', label: 'آگهی‌ها (پیش‌فرض همه دسته‌ها)', shortLabel: 'پیش‌فرض آگهی', icon: Icons.storefront_rounded, color: Color(0xFFF59E0B)),
    (id: 'classifieds:real_estate', label: 'آگهی املاک', shortLabel: 'املاک', icon: Icons.home_work_rounded, color: Color(0xFF0EA5E9)),
    (id: 'classifieds:vehicles', label: 'آگهی وسایل نقلیه', shortLabel: 'وسایل نقلیه', icon: Icons.directions_car_rounded, color: Color(0xFF6366F1)),
    (id: 'classifieds:digital', label: 'آگهی کالای دیجیتال', shortLabel: 'دیجیتال', icon: Icons.devices_rounded, color: Color(0xFF8B5CF6)),
    (id: 'classifieds:home', label: 'آگهی خانه و آشپزخانه', shortLabel: 'خانه و آشپزخانه', icon: Icons.kitchen_rounded, color: Color(0xFF14B8A6)),
    (id: 'classifieds:services', label: 'آگهی خدمات', shortLabel: 'خدمات', icon: Icons.handyman_rounded, color: Color(0xFF10B981)),
  ];

  static const _types = <({String id, String label, IconData icon, Color color})>[
    (id: 'text', label: 'متن کوتاه', icon: Icons.short_text_rounded, color: Color(0xFF0EA5E9)),
    (id: 'textarea', label: 'متن چندخطی', icon: Icons.notes_rounded, color: Color(0xFF3B82F6)),
    (id: 'number', label: 'عددی', icon: Icons.pin_rounded, color: Color(0xFF10B981)),
    (id: 'select', label: 'لیست کشویی', icon: Icons.arrow_drop_down_circle_rounded, color: Color(0xFF8B5CF6)),
    (id: 'multiselect', label: 'انتخاب چندتایی', icon: Icons.checklist_rounded, color: Color(0xFFA855F7)),
    (id: 'cascade', label: 'آبشاری (استان/شهر)', icon: Icons.account_tree_rounded, color: Color(0xFFEC4899)),
    (id: 'toggle', label: 'بله / خیر', icon: Icons.toggle_on_rounded, color: Color(0xFF14B8A6)),
    (id: 'date', label: 'تاریخ', icon: Icons.calendar_today_rounded, color: Color(0xFFF59E0B)),
    (id: 'photo', label: 'آپلود تصویر', icon: Icons.add_photo_alternate_rounded, color: Color(0xFFF43F5E)),
    (id: 'file', label: 'آپلود فایل', icon: Icons.upload_file_rounded, color: Color(0xFF6366F1)),
  ];

  String _scope = 'stay';
  List<Map<String, dynamic>> _fields = [];
  bool _loading = true;
  bool _saving = false;
  bool _dirty = false;
  String _search = '';
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  ({String id, String label, String shortLabel, IconData icon, Color color}) _scopeMeta(String id) {
    return _scopes.firstWhere((s) => s.id == id, orElse: () => _scopes.first);
  }

  ({String id, String label, IconData icon, Color color}) _typeMeta(String id) {
    return _types.firstWhere((t) => t.id == id, orElse: () => _types.first);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/forms/$_scope');
      final list = ((res['fields'] as List?) ?? [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      if (!mounted) return;
      setState(() {
        _fields = list;
        _dirty = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      karaToast(context, 'دریافت فیلدهای فرم ناموفق بود.', error: true);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await context.read<AppProvider>().api.post('/api/admin/forms/$_scope', {
        'fields': _fields,
      });
      if (!mounted) return;
      setState(() => _dirty = false);
      HapticFeedback.mediumImpact();
      karaToast(context, 'تغییرات فرم با موفقیت ذخیره و اعمال شد ✅');
    } catch (e) {
      if (!mounted) return;
      karaToast(context, 'خطا در ذخیره فرم: $e', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _moveField(int index, int delta) async {
    final target = index + delta;
    if (target < 0 || target >= _fields.length) return;
    HapticFeedback.selectionClick();
    setState(() {
      final item = _fields.removeAt(index);
      _fields.insert(target, item);
      _dirty = true;
    });
    await _save();
  }

  Future<void> _duplicateField(int index) async {
    final orig = Map<String, dynamic>.from(_fields[index]);
    orig['label'] = '${orig['label']} (کپی)';
    orig['key'] = '${orig['key'] ?? 'f'}_copy_${DateTime.now().millisecondsSinceEpoch % 10000}';
    setState(() {
      _fields.insert(index + 1, orig);
      _dirty = true;
    });
    await _save();
  }

  Future<void> _deleteField(int index) async {
    final c = KaraColors.of(context);
    final label = '${_fields[index]['label'] ?? ''}';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text('حذف فیلد', style: TextStyle(fontFamily: 'Shabnam', color: c.textPrimary, fontWeight: FontWeight.w800)),
        content: Text('آیا از حذف فیلد «$label» مطمئن هستید؟', style: TextStyle(fontFamily: 'Shabnam', color: c.textSecondary, fontSize: 12.2)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف', style: TextStyle(fontFamily: 'Shabnam'))),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEF4444)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _fields.removeAt(index);
      _dirty = true;
    });
    await _save();
  }

  Future<void> _openFieldSheet({Map<String, dynamic>? existing, int? index}) async {
    final c = KaraColors.of(context);
    final labelCtrl = TextEditingController(text: '${existing?['label'] ?? ''}');
    final keyCtrl = TextEditingController(text: '${existing?['key'] ?? ''}');
    final hintCtrl = TextEditingController(text: '${existing?['hint'] ?? ''}');
    final unitCtrl = TextEditingController(text: '${existing?['unit'] ?? ''}');
    final optInputCtrl = TextEditingController();
    final options = ((existing?['options'] as List?) ?? [])
        .map((e) => '$e'.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    String type = '${existing?['type'] ?? 'text'}';
    bool required = existing?['required'] == true;
    bool showAdvanced = false;

    final saved = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final isDark = c.isDark;
          final ink = c.textPrimary;
          final subInk = c.textSecondary;
          final tMeta = _typeMeta(type);
          return Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
            child: Container(
              constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.90),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: tMeta.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(tMeta.icon, color: tMeta.color, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                existing == null ? 'افزودن فیلد جدید' : 'ویرایش فیلد',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 15, fontWeight: FontWeight.w900, color: ink),
                              ),
                              Text(
                                'بخش: ${_scopeMeta(_scope).label}',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: subInk),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(Icons.close_rounded, color: subInk),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: c.cardBorder),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: labelCtrl,
                            style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 13, fontWeight: FontWeight.w700),
                            decoration: _inp(c, 'عنوان نمایشی فیلد *', 'مثلاً: تعداد پارکینگ یا نوع سند', Icons.title_rounded, tMeta.color),
                          ),
                          const SizedBox(height: 14),
                          Text('نوع فیلد را انتخاب کنید:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: ink)),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 7,
                            runSpacing: 7,
                            children: [
                              for (final tp in _types)
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    setS(() => type = tp.id);
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 190),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                    decoration: BoxDecoration(
                                      color: type == tp.id
                                          ? tp.color
                                          : (isDark ? c.surface : const Color(0xFFF8FAFC)),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(
                                        color: type == tp.id ? tp.color : c.cardBorder,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(tp.icon, size: 15, color: type == tp.id ? Colors.white : tp.color),
                                        const SizedBox(width: 5),
                                        Text(
                                          tp.label,
                                          style: TextStyle(
                                            fontFamily: 'Shabnam',
                                            fontSize: 10.6,
                                            fontWeight: FontWeight.w800,
                                            color: type == tp.id ? Colors.white : ink,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          TextField(
                            controller: hintCtrl,
                            style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6),
                            decoration: _inp(c, 'متن راهنمای داخل کادر (اختیاری)', 'مثلاً: لطفاً ساعت دقیق تحویل را وارد کنید', Icons.help_outline_rounded, const Color(0xFF0EA5E9)),
                          ),
                          if (type == 'number') ...[
                            const SizedBox(height: 10),
                            TextField(
                              controller: unitCtrl,
                              style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.6),
                              decoration: _inp(c, 'واحد اندازه‌گیری (اختیاری)', 'مثلاً: متر، نفر، شب', Icons.straighten_rounded, const Color(0xFF10B981)),
                            ),
                          ],
                          if (type == 'select' || type == 'multiselect') ...[
                            const SizedBox(height: 14),
                            Text('گزینه‌های قابل انتخاب (${faFormatInt(options.length)}):', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, fontWeight: FontWeight.w800, color: ink)),
                            const SizedBox(height: 7),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: optInputCtrl,
                                    style: TextStyle(fontFamily: 'Shabnam', color: ink, fontSize: 12.4),
                                    onSubmitted: (val) {
                                      final clean = val.trim();
                                      if (clean.isEmpty || options.contains(clean)) return;
                                      setS(() {
                                        options.add(clean);
                                        optInputCtrl.clear();
                                      });
                                    },
                                    decoration: _inp(c, 'افزودن گزینه جدید', 'مثلاً: پارکینگ مسقف', Icons.add_box_outlined, const Color(0xFF8B5CF6)),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: const Color(0xFF8B5CF6),
                                    minimumSize: const Size(48, 48),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                                  ),
                                  onPressed: () {
                                    final clean = optInputCtrl.text.trim();
                                    if (clean.isEmpty || options.contains(clean)) return;
                                    setS(() {
                                      options.add(clean);
                                      optInputCtrl.clear();
                                    });
                                  },
                                  child: const Icon(Icons.add_rounded, color: Colors.white),
                                ),
                              ],
                            ),
                            if (options.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  for (int k = 0; k < options.length; k++)
                                    Chip(
                                      backgroundColor: const Color(0xFF8B5CF6).withValues(alpha: isDark ? 0.22 : 0.10),
                                      side: BorderSide(color: const Color(0xFF8B5CF6).withValues(alpha: 0.30)),
                                      label: Text(options[k], style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w700, color: ink)),
                                      deleteIconColor: const Color(0xFFEF4444),
                                      onDeleted: () => setS(() => options.removeAt(k)),
                                    ),
                                ],
                              ),
                            ],
                          ],
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              activeTrackColor: const Color(0xFFEF4444),
                              value: required,
                              onChanged: (v) => setS(() => required = v),
                              title: Text('پاسخ به این فیلد اجباری باشد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: ink)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          GestureDetector(
                            onTap: () => setS(() => showAdvanced = !showAdvanced),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(showAdvanced ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 17, color: subInk),
                                const SizedBox(width: 4),
                                Text('تنظیمات فنی پیشرفته', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: subInk, fontWeight: FontWeight.w700)),
                              ],
                            ),
                          ),
                          if (showAdvanced) ...[
                            const SizedBox(height: 8),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: TextField(
                                controller: keyCtrl,
                                style: TextStyle(fontFamily: 'Poppins', color: ink, fontSize: 12.2),
                                decoration: _inp(c, 'کلید فنی انگلیسی (اختیاری)', 'bedrooms', Icons.code_rounded, const Color(0xFF64748B)),
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          KaraGlowPayButton(
                            icon: Icons.check_circle_rounded,
                            colors: const [Color(0xFFFF6B00), Color(0xFFEA580C)],
                            label: existing == null ? 'افزودن و ذخیره فیلد' : 'ذخیره تغییرات فیلد',
                            onTap: () {
                              final label = labelCtrl.text.trim();
                              if (label.isEmpty) {
                                karaToast(ctx, 'عنوان نمایشی فیلد را وارد کنید.', error: true);
                                return;
                              }
                              final key = keyCtrl.text.trim().isNotEmpty
                                  ? keyCtrl.text.trim()
                                  : 'f_${DateTime.now().millisecondsSinceEpoch}';
                              Navigator.pop(ctx, {
                                'key': key,
                                'label': label,
                                'type': type,
                                'required': required,
                                'hint': hintCtrl.text.trim(),
                                'unit': unitCtrl.text.trim(),
                                'options': options,
                                'cascade_options': existing?['cascade_options'] ?? <String, dynamic>{},
                              });
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );

    labelCtrl.dispose();
    keyCtrl.dispose();
    hintCtrl.dispose();
    unitCtrl.dispose();
    optInputCtrl.dispose();

    if (saved == null || !mounted) return;
    setState(() {
      if (index != null) {
        _fields[index] = saved;
      } else {
        _fields.add(saved);
      }
      _dirty = true;
    });
    await _save();
  }

  InputDecoration _inp(KaraColors c, String label, String hint, IconData icon, Color color) => InputDecoration(
        labelText: label,
        labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary),
        hintText: hint,
        hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary.withValues(alpha: 0.65)),
        filled: true,
        fillColor: c.isDark ? c.surface : const Color(0xFFF8FAFC),
        prefixIcon: Icon(icon, size: 19, color: color),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: color, width: 1.4)),
      );

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final isDark = c.isDark;
    final meta = _scopeMeta(_scope);
    final reqCount = _fields.where((f) => f['required'] == true).length;
    final q = _search.trim().toLowerCase();
    final visible = <({int index, Map<String, dynamic> field})>[
      for (int i = 0; i < _fields.length; i++)
        if (q.isEmpty ||
            '${_fields[i]['label'] ?? ''}'.toLowerCase().contains(q) ||
            _typeMeta('${_fields[i]['type'] ?? ''}').label.toLowerCase().contains(q))
          (index: i, field: _fields[i]),
    ];

    return RefreshIndicator(
      onRefresh: _load,
      color: c.primary,
      backgroundColor: c.card,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          // 1) Horizontal Scope Selector Strip
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _scopes.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final sc = _scopes[idx];
                final active = _scope == sc.id;
                return GestureDetector(
                  onTap: () {
                    if (_scope == sc.id) return;
                    HapticFeedback.selectionClick();
                    setState(() => _scope = sc.id);
                    _load();
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: active
                          ? LinearGradient(colors: [sc.color, sc.color.withValues(alpha: 0.82)])
                          : null,
                      color: active ? null : c.card,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: active ? sc.color : c.cardBorder),
                      boxShadow: active
                          ? [BoxShadow(color: sc.color.withValues(alpha: 0.28), blurRadius: 9, offset: const Offset(0, 3))]
                          : null,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(sc.icon, size: 16, color: active ? Colors.white : sc.color),
                        const SizedBox(width: 6),
                        Text(
                          sc.shortLabel,
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            color: active ? Colors.white : c.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 12),

          // 2) Hero Summary Card
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: isDark
                    ? [meta.color.withValues(alpha: 0.22), c.card]
                    : [meta.color.withValues(alpha: 0.10), Colors.white],
              ),
              border: Border.all(color: meta.color.withValues(alpha: 0.30), width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [meta.color, meta.color.withValues(alpha: 0.80)]),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(meta.icon, color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            meta.label,
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'کل: ${faFormatInt(_fields.length)} فیلد  •  اجباری: ${faFormatInt(reqCount)}  •  اختیاری: ${faFormatInt(_fields.length - reqCount)}',
                            style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: (_dirty ? const Color(0xFFF59E0B) : const Color(0xFF10B981)).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _dirty ? 'ذخیره نشده' : 'ذخیره ✓',
                        style: TextStyle(
                          fontFamily: 'Shabnam',
                          fontSize: 9.8,
                          fontWeight: FontWeight.w800,
                          color: _dirty ? const Color(0xFFD97706) : const Color(0xFF10B981),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: KaraGlowPayButton(
                        icon: Icons.add_circle_rounded,
                        colors: const [Color(0xFFFF6B00), Color(0xFFEA580C)],
                        label: 'افزودن فیلد جدید',
                        onTap: () => _openFieldSheet(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF10B981),
                          side: const BorderSide(color: Color(0xFF10B981)),
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: _saving ? null : _save,
                        icon: _saving
                            ? const SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF10B981)))
                            : const Icon(Icons.save_rounded, size: 18),
                        label: const Text('ذخیره', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ).animate().fadeIn(duration: 280.ms).slideY(begin: -0.04, end: 0),

          if (_fields.length >= 4) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v),
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: 'جستجو در فیلدهای این بخش...',
                hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, color: c.textSecondary),
                prefixIcon: Icon(Icons.search_rounded, color: meta.color, size: 19),
                filled: true,
                fillColor: c.card,
                contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
              ),
            ),
          ],

          const SizedBox(height: 12),

          if (_loading)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visible.isEmpty)
            const KaraEmpty(
              icon: Icons.dynamic_form_rounded,
              title: 'هنوز فیلدی ثبت نشده است',
              message: 'با دکمه «افزودن فیلد جدید» می‌توانید اطلاعات دلخواه این بخش را طراحی کنید.',
            )
          else
            for (int k = 0; k < visible.length; k++)
              _buildFieldCard(visible[k].index, visible[k].field, k, c, isDark),
        ],
      ),
    );
  }

  Widget _buildFieldCard(int i, Map<String, dynamic> f, int animIdx, KaraColors c, bool isDark) {
    final tMeta = _typeMeta('${f['type'] ?? 'text'}');
    final isReq = f['required'] == true;
    final hint = '${f['hint'] ?? ''}'.trim();
    final unit = '${f['unit'] ?? ''}'.trim();
    final opts = ((f['options'] as List?) ?? []).map((e) => '$e'.trim()).where((e) => e.isNotEmpty).toList();

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.035), blurRadius: 8, offset: const Offset(0, 3)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: tMeta.color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(tMeta.icon, color: tMeta.color, size: 19),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${f['label'] ?? ''}',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w800, color: c.textPrimary),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                            decoration: BoxDecoration(
                              color: (isReq ? const Color(0xFFEF4444) : const Color(0xFF64748B)).withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              isReq ? 'اجباری' : 'اختیاری',
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 9.4,
                                fontWeight: FontWeight.w800,
                                color: isReq ? const Color(0xFFEF4444) : c.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _chip(tMeta.label, tMeta.color),
                          if (unit.isNotEmpty) _chip('واحد: $unit', const Color(0xFF10B981)),
                          if (opts.isNotEmpty) _chip('${faFormatInt(opts.length)} گزینه', const Color(0xFF8B5CF6)),
                        ],
                      ),
                      if (hint.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text('راهنما: $hint', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary)),
                      ],
                      if (opts.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 5,
                          runSpacing: 4,
                          children: [
                            for (final o in opts.take(4))
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Text(o, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, color: c.textSecondary)),
                              ),
                            if (opts.length > 4)
                              Text('+${faFormatInt(opts.length - 4)} مورد دیگر', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, color: c.textSecondary)),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Container(
              padding: const EdgeInsets.only(top: 7),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: c.cardBorder.withValues(alpha: 0.7), width: 0.7)),
              ),
              child: Row(
                children: [
                  _tinyIconBtn(Icons.arrow_upward_rounded, 'بالا', i > 0 ? () => _moveField(i, -1) : null, c.textSecondary),
                  const SizedBox(width: 4),
                  _tinyIconBtn(Icons.arrow_downward_rounded, 'پایین', i < _fields.length - 1 ? () => _moveField(i, 1) : null, c.textSecondary),
                  const SizedBox(width: 4),
                  _tinyIconBtn(Icons.copy_rounded, 'کپی', () => _duplicateField(i), const Color(0xFF0EA5E9)),
                  const Spacer(),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: c.primary,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                    ),
                    onPressed: () => _openFieldSheet(existing: f, index: i),
                    icon: const Icon(Icons.edit_rounded, size: 15),
                    label: const Text('ویرایش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800)),
                  ),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFFEF4444),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                    ),
                    onPressed: () => _deleteField(i),
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ).animate(delay: (animIdx * 32).ms).fadeIn(duration: 220.ms).slideY(begin: 0.03, end: 0);
  }

  Widget _chip(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(text, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _tinyIconBtn(IconData icon, String tip, VoidCallback? onTap, Color color) => IconButton(
        tooltip: tip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        onPressed: onTap,
        icon: Icon(icon, size: 17, color: onTap == null ? color.withValues(alpha: 0.3) : color),
      );
}
