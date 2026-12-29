import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_avatar.dart';
import '../../widgets/kara_kit.dart';
import '../reports/intel_report_screen.dart';

/// Admin panel for managing Intel Reports (گزارش اطلاعاتی) & per-user access control.
class KaraIntelReportsAdminPanel extends StatefulWidget {
  const KaraIntelReportsAdminPanel({super.key});

  @override
  State<KaraIntelReportsAdminPanel> createState() => _KaraIntelReportsAdminPanelState();
}

class _KaraIntelReportsAdminPanelState extends State<KaraIntelReportsAdminPanel> {
  int _tab = 0; // 0: Reports, 1: User Access
  bool _loading = true;
  String _statusFilter = 'all';
  String _q = '';
  final _searchCtrl = TextEditingController();
  List<Map<String, dynamic>> _reports = [];
  List<Map<String, dynamic>> _users = [];
  Map<String, dynamic> _counts = const {'all': 0, 'queued': 0, 'reviewing': 0, 'following': 0, 'done': 0};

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

  Future<void> _load() async {
    setState(() => _loading = true);
    final api = context.read<AppProvider>().api;
    try {
      final res = await api.get('/api/admin/intel-reports?status=$_statusFilter&q=${Uri.encodeComponent(_q)}');
      final uRes = await api.adminUsers(page: 1, source: 'app');
      if (!mounted) return;
      setState(() {
        _reports = ((res['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _counts = Map<String, dynamic>.from((res['counts'] as Map?) ?? const {});
        _users = ((uRes['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در دریافت گزارش‌های اطلاعاتی', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleUserAccess(Map<String, dynamic> u, bool value) async {
    final uid = int.tryParse('${u['id'] ?? 0}') ?? 0;
    if (uid <= 0) return;
    setState(() => u['intel_report_enabled'] = value);
    try {
      await context.read<AppProvider>().api.post('/api/admin/users/$uid/intel-access', {'enabled': value});
      if (!mounted) return;
      karaToast(context, value ? 'بخش گزارش اطلاعاتی برای کاربر فعال شد.' : 'دسترسی گزارش اطلاعاتی غیرفعال شد.');
    } catch (_) {
      if (!mounted) return;
      setState(() => u['intel_report_enabled'] = !value);
      karaToast(context, 'تغییر دسترسی ناموفق بود.', error: true);
    }
  }

  Future<void> _openReportDetail(Map<String, dynamic> r) async {
    final c = KaraColors.of(context);
    final replyCtrl = TextEditingController(text: '${r['admin_reply'] ?? ''}');
    String selStatus = '${r['status'] ?? 'queued'}';
    bool closed = r['closed'] == true;
    bool saving = false;

    final person = r['person'] is Map ? Map<String, dynamic>.from(r['person'] as Map) : <String, dynamic>{};
    final vehicle = r['vehicle'] is Map ? Map<String, dynamic>.from(r['vehicle'] as Map) : <String, dynamic>{};
    final images = (r['images'] is List) ? (r['images'] as List).map((e) => '$e').where((e) => e.trim().isNotEmpty).toList() : <String>[];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(26))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final sm = intelStatusMeta(selStatus);
          return Container(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.92),
            padding: EdgeInsets.fromLTRB(16, 12, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      KaraAvatarView(avatarUrl: '${r['user_avatar'] ?? ''}', fallbackText: '${r['user_name'] ?? ''}', size: 46),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${r['title'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            Text('${r['code'] ?? ''} • ${r['user_name'] ?? ''} (${r['kara_id'] ?? ''})', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary)),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'خروجی PDF رسمی',
                        icon: const Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF4F46E5)),
                        onPressed: () async {
                          final app = context.read<AppProvider>();
                          final tok = app.api.adminToken ?? app.api.token ?? '';
                          final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
                          final url = Uri.parse('$base/api/intel-reports/${r['id']}/pdf?token=${Uri.encodeComponent(tok)}&auto=1');
                          await launchUrl(url, mode: LaunchMode.externalApplication);
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, color: Color(0xFFEF4444)),
                        onPressed: () async {
                          await context.read<AppProvider>().api.delete('/api/admin/intel-reports/${r['id']}');
                          if (!mounted) return;
                          Navigator.pop(ctx);
                          karaToast(context, 'گزارش حذف شد.');
                          await _load();
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Details Card
                  _detailCard(c, 'اطلاعات پایه گزارش', [
                    _kv(c, 'زمان گزارش', '${r['report_time'] ?? '—'}'),
                    _kv(c, 'تاریخ ثبت', '${r['created_jalali'] ?? '—'}'),
                    _kv(c, 'نوع هدف', '${r['target_type'] ?? '—'}'),
                    _kv(c, 'نوع موضوع', '${r['topic_type'] ?? '—'}'),
                    _kv(c, 'نوع گزارش', '${r['report_type'] ?? '—'}'),
                    _kv(c, 'اولویت', '${r['priority'] ?? 'عادی'}'),
                    _kv(c, 'استان / شهر', '${r['province'] ?? ''} — ${r['city'] ?? ''}'),
                    if ('${r['address'] ?? ''}'.trim().isNotEmpty) _kv(c, 'آدرس', '${r['address']}'),
                    if (r['lat'] != null && r['lng'] != null) _kv(c, 'مختصات نقشه', '${r['lat']}, ${r['lng']}'),
                  ]),

                  if (r['has_person'] == true && person.isNotEmpty)
                    _detailCard(c, 'مشخصات فرد هدف', [
                      if ('${person['full_name'] ?? ''}'.isNotEmpty) _kv(c, 'نام و نام خانوادگی', '${person['full_name']}'),
                      if ('${person['gender'] ?? ''}'.isNotEmpty) _kv(c, 'جنسیت', '${person['gender']}'),
                      if ('${person['age_range'] ?? ''}'.isNotEmpty) _kv(c, 'حدود سنی', '${person['age_range']}'),
                      if ('${person['national_code'] ?? ''}'.isNotEmpty) _kv(c, 'کد ملی', '${person['national_code']}'),
                      if ('${person['phone'] ?? ''}'.isNotEmpty) _kv(c, 'شماره تماس', '${person['phone']}'),
                      if ('${person['photo_url'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(context.read<AppProvider>().resolveMediaUrl('${person['photo_url']}'), height: 150, fit: BoxFit.cover),
                        ),
                      ],
                    ]),

                  if (r['has_vehicle'] == true && vehicle.isNotEmpty)
                    _detailCard(c, 'مشخصات وسیله نقلیه', [
                      if ('${vehicle['model'] ?? ''}'.isNotEmpty) _kv(c, 'مدل خودرو', '${vehicle['model']}'),
                      if ('${vehicle['color'] ?? ''}'.isNotEmpty) _kv(c, 'رنگ', '${vehicle['color']}'),
                      if ('${vehicle['plate'] ?? ''}'.isNotEmpty) _kv(c, 'پلاک', '${vehicle['plate']}'),
                      if ('${vehicle['photo_url'] ?? ''}'.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(context.read<AppProvider>().resolveMediaUrl('${vehicle['photo_url']}'), height: 150, fit: BoxFit.cover),
                        ),
                      ],
                    ]),

                  if (images.isNotEmpty)
                    _detailCard(c, 'تصاویر پیوست‌شده (${faFormatInt(images.length)})', [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: images.map((img) => ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Image.network(context.read<AppProvider>().resolveMediaUrl(img), width: 96, height: 96, fit: BoxFit.cover),
                        )).toList(),
                      ),
                    ]),

                  _detailCard(c, 'توضیحات کامل گزارش', [
                    Text('${r['description'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, height: 1.55, color: c.textPrimary)),
                  ]),

                  // Status Selector (4 exact required states!)
                  _detailCard(c, 'تغییر وضعیت و پاسخ مدیریت', [
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: ['queued', 'reviewing', 'following', 'done'].map((k) {
                        final m = intelStatusMeta(k);
                        final sel = selStatus == k;
                        return GestureDetector(
                          onTap: () => setS(() {
                            selStatus = k;
                            if (k == 'done') closed = true;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                            decoration: BoxDecoration(
                              color: sel ? m.color : c.surface,
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: sel ? m.color : c.cardBorder),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(m.icon, size: 15, color: sel ? Colors.white : m.color),
                                const SizedBox(width: 5),
                                Text(m.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w900, color: sel ? Colors.white : c.textPrimary)),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: replyCtrl,
                      maxLines: 3,
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
                      decoration: InputDecoration(
                        labelText: 'پاسخ مدیریت برای کاربر',
                        labelStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: c.textSecondary),
                        filled: true,
                        fillColor: c.surface,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('بستن گزارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      value: closed,
                      activeColor: const Color(0xFF10B981),
                      onChanged: (v) => setS(() => closed = v),
                    ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: sm.color,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                      ),
                      icon: saving
                          ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Icon(sm.icon, size: 18),
                      label: Text(saving ? 'در حال ثبت...' : 'ثبت وضعیت «${sm.label}» و ارسال به کاربر', style: const TextStyle(fontFamily: 'Shabnam', fontWeight: FontWeight.w900)),
                      onPressed: saving
                          ? null
                          : () async {
                              setS(() => saving = true);
                              try {
                                await context.read<AppProvider>().api.post('/api/admin/intel-reports/${r['id']}/update', {
                                  'status': selStatus,
                                  'admin_reply': replyCtrl.text.trim(),
                                  'closed': closed,
                                });
                                if (!mounted) return;
                                Navigator.pop(ctx);
                                HapticFeedback.mediumImpact();
                                karaToast(context, 'وضعیت گزارش و پاسخ با موفقیت اعمال شد.');
                                await _load();
                              } catch (_) {
                                setS(() => saving = false);
                                if (mounted) karaToast(context, 'خطا در ثبت تغییرات گزارش', error: true);
                              }
                            },
                    ),
                  ]),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _detailCard(KaraColors c, String title, List<Widget> children) => Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900, color: const Color(0xFF4F46E5))),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      );

  Widget _kv(KaraColors c, String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$k: ', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary)),
            Expanded(child: Text(v, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.textPrimary))),
          ],
        ),
      );

  Widget _kpiBox(String label, int val, Color col) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(12)),
          child: Column(
            children: [
              Text(faFormatInt(val), style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: col)),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 8.8, color: Colors.white70)),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 36),
        children: [
          // Hero header
          Container(
            padding: const EdgeInsets.all(15),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF1E1B4B), Color(0xFF4338CA), Color(0xFF6366F1)], begin: Alignment.topRight, end: Alignment.bottomLeft),
              borderRadius: BorderRadius.circular(22),
              boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 7))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.fact_check_rounded, color: Colors.white, size: 28),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مرکز مدیریت گزارش اطلاعاتی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                          Text('بررسی، پاسخ‌گویی، پیگیری و کنترل دسترسی کاربران', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _kpiBox('کل', int.tryParse('${_counts['all'] ?? 0}') ?? 0, Colors.white),
                    const SizedBox(width: 5),
                    _kpiBox('در صف', int.tryParse('${_counts['queued'] ?? 0}') ?? 0, const Color(0xFFFCD34D)),
                    const SizedBox(width: 5),
                    _kpiBox('بررسی', int.tryParse('${_counts['reviewing'] ?? 0}') ?? 0, const Color(0xFF7DD3FC)),
                    const SizedBox(width: 5),
                    _kpiBox('پیگیری', int.tryParse('${_counts['following'] ?? 0}') ?? 0, const Color(0xFFC4B5FD)),
                    const SizedBox(width: 5),
                    _kpiBox('انجام‌شده', int.tryParse('${_counts['done'] ?? 0}') ?? 0, const Color(0xFF6EE7B7)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Tab switcher
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
            child: Row(
              children: [
                for (final t in [(0, 'گزارش‌های دریافتی', Icons.inbox_rounded), (1, 'دسترسی کاربران', Icons.admin_panel_settings_rounded)])
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _tab = t.$1),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _tab == t.$1 ? const Color(0xFF4F46E5) : Colors.transparent,
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(t.$3, size: 15.5, color: _tab == t.$1 ? Colors.white : c.textSecondary),
                            const SizedBox(width: 5),
                            Text(t.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: _tab == t.$1 ? Colors.white : c.textPrimary)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_tab == 0) ...[
            // Search & status filters
            TextField(
              controller: _searchCtrl,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                _q = v.trim();
                _load();
              },
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
              decoration: InputDecoration(
                hintText: 'جستجو در کد، عنوان، موضوع، استان یا نام کاربر...',
                hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: c.textSecondary),
                prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF4F46E5)),
                filled: true,
                fillColor: c.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
              ),
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ('all', 'همه'),
                  ('queued', 'در صف بررسی'),
                  ('reviewing', 'در حال بررسی'),
                  ('following', 'در حال پیگیری'),
                  ('done', 'انجام شد'),
                ].map((f) {
                  final sel = _statusFilter == f.$1;
                  final col = f.$1 == 'all' ? const Color(0xFF4F46E5) : intelStatusMeta(f.$1).color;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _statusFilter = f.$1);
                      _load();
                    },
                    child: Container(
                      margin: const EdgeInsets.only(left: 7),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: sel ? col : c.card,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: sel ? col : c.cardBorder),
                      ),
                      child: Text(f.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            if (_reports.isEmpty)
              const KaraEmpty(icon: Icons.inbox_outlined, title: 'گزارشی وجود ندارد', message: 'گزارش‌های اطلاعاتی ارسال‌شده توسط کاربران مجاز اینجا نمایش داده می‌شوند.')
            else
              ..._reports.map((r) {
                final sm = intelStatusMeta('${r['status'] ?? 'queued'}');
                return GestureDetector(
                  onTap: () => _openReportDetail(r),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: sm.color.withValues(alpha: 0.36), width: 1.15),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            KaraAvatarView(avatarUrl: '${r['user_avatar'] ?? ''}', fallbackText: '${r['user_name'] ?? ''}', size: 40),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('${r['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                  Text('${r['user_name'] ?? ''} • ${r['code'] ?? ''}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: c.textSecondary)),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(color: sm.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                              child: Text(sm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w900, color: sm.color)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 5,
                          children: [
                            _tag(c, '${r['topic_type'] ?? ''}', const Color(0xFF4F46E5)),
                            _tag(c, '${r['target_type'] ?? ''}', const Color(0xFF0EA5E9)),
                            if ('${r['province'] ?? ''}'.isNotEmpty) _tag(c, '${r['province']} - ${r['city'] ?? ''}', const Color(0xFF10B981)),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ] else ...[
            if (_users.isEmpty)
              const KaraEmpty(icon: Icons.people_outline_rounded, title: 'کاربری یافت نشد', message: 'ابتدا باید کاربرانی در اپلیکیشن ثبت‌نام کرده باشند.')
            else
              ..._users.map((u) {
                final enabled = u['intel_report_enabled'] == true;
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: enabled ? const Color(0xFF10B981).withValues(alpha: 0.45) : c.cardBorder),
                  ),
                  child: Row(
                    children: [
                      KaraAvatarView(avatarUrl: '${u['avatar_url'] ?? ''}', fallbackText: '${u['full_name'] ?? ''}', size: 42),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${u['full_name'] ?? u['phone'] ?? u['email'] ?? 'کاربر کارا'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.6, fontWeight: FontWeight.w800, color: c.textPrimary)),
                            Text('${u['kara_id'] ?? 'K-${u['id']}'} • ${enabled ? 'دسترسی فعال' : 'غیرفعال'}', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: enabled ? const Color(0xFF10B981) : c.textSecondary)),
                          ],
                        ),
                      ),
                      Switch(
                        value: enabled,
                        activeColor: const Color(0xFF10B981),
                        onChanged: (v) => _toggleUserAccess(u, v),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ],
      ),
    );
  }

  Widget _tag(KaraColors c, String text, Color col) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: col.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
        child: Text(text, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: col)),
      );
}
