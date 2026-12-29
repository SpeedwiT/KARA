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
  String _userFilter = 'all'; // all | enabled | disabled
  String _userQ = '';
  final _searchCtrl = TextEditingController();
  final _userSearchCtrl = TextEditingController();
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
    _userSearchCtrl.dispose();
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

                  // Status Selector (with quick Approve / Reject decision buttons!)
                  _detailCard(c, 'تصمیم نهایی، تغییر وضعیت و پاسخ مدیریت', [
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              setS(() {
                                selStatus = 'approved';
                                closed = true;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: selStatus == 'approved'
                                    ? const LinearGradient(colors: [Color(0xFF059669), Color(0xFF10B981)])
                                    : null,
                                color: selStatus == 'approved' ? null : const Color(0xFF059669).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: const Color(0xFF059669),
                                  width: selStatus == 'approved' ? 1.6 : 1.1,
                                ),
                                boxShadow: selStatus == 'approved'
                                    ? [BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))]
                                    : const [],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.verified_rounded, size: 18, color: selStatus == 'approved' ? Colors.white : const Color(0xFF059669)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'تأیید گزارش',
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: selStatus == 'approved' ? Colors.white : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(13),
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              setS(() {
                                selStatus = 'rejected';
                                closed = true;
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: selStatus == 'rejected'
                                    ? const LinearGradient(colors: [Color(0xFFDC2626), Color(0xFFEF4444)])
                                    : null,
                                color: selStatus == 'rejected' ? null : const Color(0xFFEF4444).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(13),
                                border: Border.all(
                                  color: const Color(0xFFEF4444),
                                  width: selStatus == 'rejected' ? 1.6 : 1.1,
                                ),
                                boxShadow: selStatus == 'rejected'
                                    ? [BoxShadow(color: const Color(0xFFEF4444).withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 4))]
                                    : const [],
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.gpp_bad_rounded, size: 18, color: selStatus == 'rejected' ? Colors.white : const Color(0xFFEF4444)),
                                  const SizedBox(width: 6),
                                  Text(
                                    'رد گزارش',
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      color: selStatus == 'rejected' ? Colors.white : const Color(0xFFEF4444),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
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
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.11),
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
          ),
          child: Column(
            children: [
              Container(
                width: 18,
                height: 3,
                margin: const EdgeInsets.only(bottom: 5),
                decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(99)),
              ),
              Text(faFormatInt(val), style: const TextStyle(fontFamily: 'Shabnam', fontSize: 15, height: 1.05, fontWeight: FontWeight.w900, color: Colors.white)),
              const SizedBox(height: 2),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9, color: Colors.white70, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      );

  Future<void> _openPdfForReport(Map<String, dynamic> r) async {
    final app = context.read<AppProvider>();
    final tok = app.api.adminToken ?? app.api.token ?? '';
    final base = app.api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    final url = Uri.parse('$base/api/intel-reports/${r['id']}/pdf?token=${Uri.encodeComponent(tok)}&auto=1');
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final totalAll = int.tryParse('${_counts['all'] ?? 0}') ?? 0;
    final enabledUsersCount = _users.where((u) => u['intel_report_enabled'] == true).length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 40),
        children: [
          // Executive Hero Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF312E81), Color(0xFF4F46E5)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.30), blurRadius: 20, offset: const Offset(0, 8))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
                      ),
                      child: const Icon(Icons.fact_check_rounded, color: Colors.white, size: 25),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('مرکز مدیریت گزارش اطلاعاتی', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                          SizedBox(height: 2),
                          Text('پایش هوشمند • پاسخ‌گویی • خروجی رسمی PDF', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white70, fontSize: 10)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'تازه‌سازی',
                      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.14)),
                      icon: const Icon(Icons.refresh_rounded, color: Colors.white, size: 20),
                      onPressed: _load,
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    _kpiBox('کل', totalAll, Colors.white),
                    const SizedBox(width: 6),
                    _kpiBox('در صف', int.tryParse('${_counts['queued'] ?? 0}') ?? 0, const Color(0xFFFBBF24)),
                    const SizedBox(width: 6),
                    _kpiBox('بررسی', int.tryParse('${_counts['reviewing'] ?? 0}') ?? 0, const Color(0xFF38BDF8)),
                    const SizedBox(width: 6),
                    _kpiBox('پیگیری', int.tryParse('${_counts['following'] ?? 0}') ?? 0, const Color(0xFFA78BFA)),
                    const SizedBox(width: 6),
                    _kpiBox('تکمیل', int.tryParse('${_counts['done'] ?? 0}') ?? 0, const Color(0xFF34D399)),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 13),

          // Sliding Animated Segmented Tab Bar
          Container(
            height: 54,
            padding: const EdgeInsets.all(4.5),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: c.cardBorder),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.045), blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: LayoutBuilder(builder: (context, box) {
              final w = box.maxWidth / 2;
              return Stack(
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 260),
                    curve: Curves.easeOutCubic,
                    top: 0,
                    bottom: 0,
                    right: _tab * w,
                    width: w,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: [Color(0xFF4338CA), Color(0xFF6366F1)]),
                        borderRadius: BorderRadius.circular(13),
                        boxShadow: [BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.34), blurRadius: 8, offset: const Offset(0, 3))],
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final t in [
                        (0, 'گزارش‌های دریافتی', Icons.inbox_rounded, totalAll),
                        (1, 'دسترسی کاربران', Icons.verified_user_rounded, enabledUsersCount),
                      ])
                        Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _tab = t.$1),
                            child: Center(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(t.$3, size: 15.5, color: _tab == t.$1 ? Colors.white : c.textSecondary),
                                  const SizedBox(width: 5),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(t.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w900, color: _tab == t.$1 ? Colors.white : c.textPrimary)),
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                                    decoration: BoxDecoration(
                                      color: _tab == t.$1 ? Colors.white.withValues(alpha: 0.24) : const Color(0xFF4F46E5).withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(99),
                                    ),
                                    child: Text(
                                      faFormatInt(t.$4),
                                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, height: 1.1, fontWeight: FontWeight.w900, color: _tab == t.$1 ? Colors.white : const Color(0xFF4F46E5)),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            }),
          ),
          const SizedBox(height: 12),

          if (_loading)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_tab == 0) ...[
            // Smart Search Bar
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      onChanged: (_) => setState(() {}),
                      onSubmitted: (v) {
                        _q = v.trim();
                        _load();
                      },
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'جستجو در کد، عنوان، موضوع، استان یا کاربر...',
                        hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.2, color: c.textSecondary),
                        prefixIcon: const Icon(Icons.search_rounded, color: Color(0xFF4F46E5), size: 20),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close_rounded, size: 18, color: c.textSecondary),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  _q = '';
                                  _load();
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () {
                    _q = _searchCtrl.text.trim();
                    _load();
                  },
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(colors: [Color(0xFF4338CA), Color(0xFF6366F1)]),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.manage_search_rounded, color: Colors.white, size: 22),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Refined Status Filter Strip with Icons & Live Counts
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  ('all', 'همه', Icons.grid_view_rounded),
                  ('queued', 'در صف بررسی', Icons.hourglass_top_rounded),
                  ('reviewing', 'در حال بررسی', Icons.manage_search_rounded),
                  ('following', 'در حال پیگیری', Icons.track_changes_rounded),
                  ('approved', 'تأیید شده', Icons.verified_rounded),
                  ('rejected', 'رد شده', Icons.gpp_bad_rounded),
                  ('done', 'انجام شد', Icons.check_circle_rounded),
                ].map((f) {
                  final sel = _statusFilter == f.$1;
                  final col = f.$1 == 'all' ? const Color(0xFF4F46E5) : intelStatusMeta(f.$1).color;
                  final cnt = int.tryParse('${_counts[f.$1] ?? 0}') ?? 0;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _statusFilter = f.$1);
                      _load();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.only(left: 7),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                      decoration: BoxDecoration(
                        color: sel ? col : c.card,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: sel ? col : c.cardBorder, width: sel ? 1.3 : 1),
                        boxShadow: sel ? [BoxShadow(color: col.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 3))] : const [],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(f.$3, size: 14, color: sel ? Colors.white : col),
                          const SizedBox(width: 5),
                          Text(f.$2, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: sel ? Colors.white : c.textPrimary)),
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                            decoration: BoxDecoration(
                              color: sel ? Colors.white.withValues(alpha: 0.24) : col.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              faFormatInt(cnt),
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 9, fontWeight: FontWeight.w900, color: sel ? Colors.white : col),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 12),

            if (_reports.isEmpty)
              const KaraEmpty(icon: Icons.inbox_outlined, title: 'گزارشی در این بخش وجود ندارد', message: 'گزارش‌های اطلاعاتی ارسال‌شده توسط کاربران مجاز اینجا نمایش داده می‌شوند.')
            else
              ..._reports.map((r) {
                final sm = intelStatusMeta('${r['status'] ?? 'queued'}');
                final pr = '${r['priority'] ?? 'عادی'}';
                final prCol = pr == 'فوری' ? const Color(0xFFEF4444) : (pr == 'مهم' ? const Color(0xFFF59E0B) : const Color(0xFF10B981));
                final imgsCount = (r['images'] is List) ? (r['images'] as List).where((e) => '$e'.trim().isNotEmpty).length : 0;
                final hasCoords = r['lat'] != null && r['lng'] != null;
                final desc = '${r['description'] ?? ''}'.trim();
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: c.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: sm.color.withValues(alpha: 0.34), width: 1.15),
                    boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.24 : 0.045), blurRadius: 12, offset: const Offset(0, 5))],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Colored top accent bar
                      Container(height: 3.5, decoration: BoxDecoration(gradient: LinearGradient(colors: [sm.color, sm.color.withValues(alpha: 0.3)]))),
                      Padding(
                        padding: const EdgeInsets.all(13),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Code + Priority + Status header
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(8), border: Border.all(color: c.cardBorder)),
                                  child: Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text('${r['code'] ?? ''}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 10.2, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5))),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                  decoration: BoxDecoration(color: prCol.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                                  child: Text('اولویت: $pr', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.2, fontWeight: FontWeight.w800, color: prCol)),
                                ),
                                const Spacer(),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
                                  decoration: BoxDecoration(
                                    color: sm.color.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(99),
                                    border: Border.all(color: sm.color.withValues(alpha: 0.42)),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(sm.icon, size: 12, color: sm.color),
                                      const SizedBox(width: 4),
                                      Text(sm.label, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w900, color: sm.color)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            // Reporter + Title
                            Row(
                              children: [
                                KaraAvatarView(
                                  avatarUrl: '${r['user_avatar'] ?? ''}',
                                  fallbackText: '${r['user_name'] ?? ''}',
                                  size: 44,
                                  accentColor: sm.color,
                                  borderColor: sm.color.withValues(alpha: 0.4),
                                  borderWidth: 1.5,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('${r['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${r['user_name'] ?? ''} • ${r['created_jalali'] ?? ''}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (desc.isNotEmpty) ...[
                              const SizedBox(height: 9),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(11), border: Border.all(color: c.cardBorder)),
                                child: Text(desc, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary, height: 1.45)),
                              ),
                            ],
                            const SizedBox(height: 9),
                            // Structured Meta Tags
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: [
                                _tag(c, '${r['topic_type'] ?? ''}', const Color(0xFF4F46E5), Icons.category_rounded),
                                _tag(c, '${r['target_type'] ?? ''}', const Color(0xFF0EA5E9), Icons.gps_fixed_rounded),
                                if ('${r['province'] ?? ''}'.isNotEmpty)
                                  _tag(c, '${r['province']} - ${r['city'] ?? ''}', const Color(0xFF10B981), Icons.location_on_rounded),
                                if (imgsCount > 0)
                                  _tag(c, '${faFormatInt(imgsCount)} تصویر', const Color(0xFFF59E0B), Icons.photo_library_rounded),
                                if (hasCoords)
                                  _tag(c, 'نقشه GPS', const Color(0xFF8B5CF6), Icons.pin_drop_rounded),
                              ],
                            ),
                            const SizedBox(height: 11),
                            // Bottom Smart Action Footer
                            Row(
                              children: [
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _openReportDetail(r),
                                    child: Container(
                                      height: 40,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(colors: [sm.color, Color.lerp(sm.color, const Color(0xFF0F172A), 0.2) ?? sm.color]),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.rate_review_rounded, color: Colors.white, size: 16),
                                          SizedBox(width: 6),
                                          Text('بررسی کامل و پاسخ مدیریت', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 11.4, fontWeight: FontWeight.w900)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => _openPdfForReport(r),
                                  child: Container(
                                    height: 40,
                                    padding: const EdgeInsets.symmetric(horizontal: 12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: const Color(0xFF4F46E5).withValues(alpha: 0.4)),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.picture_as_pdf_rounded, color: Color(0xFF4F46E5), size: 17),
                                        SizedBox(width: 4),
                                        Text('PDF', style: TextStyle(fontFamily: 'Poppins', color: Color(0xFF4F46E5), fontSize: 11, fontWeight: FontWeight.w900)),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ] else ...[
            Builder(builder: (_) {
              final enabledCnt = _users.where((u) => u['intel_report_enabled'] == true).length;
              final disabledCnt = _users.length - enabledCnt;
              final uq = _userQ.trim().toLowerCase();
              final shownUsers = _users.where((u) {
                final en = u['intel_report_enabled'] == true;
                if (_userFilter == 'enabled' && !en) return false;
                if (_userFilter == 'disabled' && en) return false;
                if (uq.isEmpty) return true;
                final hay = '${u['full_name'] ?? ''} ${u['kara_id'] ?? ''} ${u['phone'] ?? ''} ${u['email'] ?? ''} ${u['username'] ?? ''}'.toLowerCase();
                return hay.contains(uq);
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Search Bar
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: TextField(
                      controller: _userSearchCtrl,
                      onChanged: (v) => setState(() => _userQ = v),
                      style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'جستجوی کاربر (نام، شناسه K-...، موبایل یا ایمیل)...',
                        hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, color: c.textSecondary),
                        prefixIcon: const Icon(Icons.person_search_rounded, color: Color(0xFF4F46E5), size: 20),
                        suffixIcon: _userSearchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.close_rounded, size: 18, color: c.textSecondary),
                                onPressed: () => setState(() {
                                  _userSearchCtrl.clear();
                                  _userQ = '';
                                }),
                              )
                            : null,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Filter Chips with Live Counts
                  Row(
                    children: [
                      for (final f in [
                        ('all', 'همه کاربران', _users.length, const Color(0xFF4F46E5), Icons.groups_rounded),
                        ('enabled', 'فعال', enabledCnt, const Color(0xFF10B981), Icons.verified_user_rounded),
                        ('disabled', 'غیرفعال', disabledCnt, const Color(0xFF64748B), Icons.lock_outline_rounded),
                      ])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _userFilter = f.$1),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
                              decoration: BoxDecoration(
                                color: _userFilter == f.$1 ? f.$4 : c.card,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _userFilter == f.$1 ? f.$4 : c.cardBorder),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(f.$5, size: 13, color: _userFilter == f.$1 ? Colors.white : f.$4),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        '${f.$2} (${faFormatInt(f.$3)})',
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: _userFilter == f.$1 ? Colors.white : c.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (shownUsers.isEmpty)
                    const KaraEmpty(
                      icon: Icons.people_outline_rounded,
                      title: 'کاربری با این مشخصات یافت نشد',
                      message: 'فیلتر یا عبارت جستجو را تغییر دهید.',
                    )
                  else
                    ...shownUsers.map((u) {
                      final uid = int.tryParse('${u['id'] ?? 0}') ?? 0;
                      final enabled = u['intel_report_enabled'] == true;
                      final nameRaw = '${u['full_name'] ?? ''}'.trim();
                      final phone = '${u['phone'] ?? ''}'.trim();
                      final email = '${u['email'] ?? ''}'.trim();
                      final displayName = nameRaw.isNotEmpty
                          ? nameRaw
                          : (phone.isNotEmpty ? phone : (email.isNotEmpty ? email : 'کاربر کارا'));
                      final karaId = '${u['kara_id'] ?? 'K-$uid'}'.toUpperCase();
                      final contact = phone.isNotEmpty ? phone : (email.isNotEmpty ? email : 'بدون اطلاعات تماس');
                      final createdJ = '${u['created_jalali'] ?? ''}'.trim();
                      final userReportsCount = _reports.where((r) => (int.tryParse('${r['user_id'] ?? 0}') ?? 0) == uid).length;
                      final accent = enabled ? const Color(0xFF10B981) : const Color(0xFF64748B);

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: enabled ? const Color(0xFF10B981).withValues(alpha: 0.45) : c.cardBorder,
                            width: enabled ? 1.3 : 1,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              height: 3,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [accent, accent.withValues(alpha: 0.2)],
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          KaraAvatarView(
                                            avatarUrl: '${u['avatar_url'] ?? ''}',
                                            fallbackText: displayName,
                                            size: 48,
                                            accentColor: enabled ? const Color(0xFF10B981) : const Color(0xFF4F46E5),
                                            borderColor: accent.withValues(alpha: 0.45),
                                            borderWidth: 1.8,
                                          ),
                                          Positioned(
                                            bottom: -1,
                                            left: -1,
                                            child: Container(
                                              width: 14,
                                              height: 14,
                                              decoration: BoxDecoration(
                                                color: enabled ? const Color(0xFF10B981) : const Color(0xFF94A3B8),
                                                shape: BoxShape.circle,
                                                border: Border.all(color: c.card, width: 2),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(width: 11),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    displayName,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.4, fontWeight: FontWeight.w900, color: c.textPrimary),
                                                  ),
                                                ),
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF4F46E5).withValues(alpha: 0.12),
                                                    borderRadius: BorderRadius.circular(7),
                                                  ),
                                                  child: Directionality(
                                                    textDirection: TextDirection.ltr,
                                                    child: Text(
                                                      karaId,
                                                      style: const TextStyle(fontFamily: 'Poppins', fontSize: 9.2, fontWeight: FontWeight.w900, color: Color(0xFF4F46E5)),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Text(
                                              contact,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                                            ),
                                          ],
                                        ),
                                      ),
                                      GestureDetector(
                                        onTap: () => _toggleUserAccess(u, !enabled),
                                        child: AnimatedContainer(
                                          duration: const Duration(milliseconds: 220),
                                          width: 50,
                                          height: 28,
                                          padding: const EdgeInsets.all(3),
                                          decoration: BoxDecoration(
                                            color: enabled ? const Color(0xFF10B981) : (c.isDark ? Colors.white12 : const Color(0xFFCBD5E1)),
                                            borderRadius: BorderRadius.circular(99),
                                          ),
                                          child: AnimatedAlign(
                                            duration: const Duration(milliseconds: 220),
                                            curve: Curves.easeOutBack,
                                            alignment: enabled ? Alignment.centerLeft : Alignment.centerRight,
                                            child: Container(
                                              width: 22,
                                              height: 22,
                                              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                                              child: Icon(
                                                enabled ? Icons.check_rounded : Icons.close_rounded,
                                                size: 13,
                                                color: enabled ? const Color(0xFF10B981) : const Color(0xFF64748B),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 9),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 5,
                                    children: [
                                      _tag(
                                        c,
                                        enabled ? 'دسترسی فعال در پروفایل' : 'دسترسی غیرفعال',
                                        accent,
                                        enabled ? Icons.verified_user_rounded : Icons.lock_outline_rounded,
                                      ),
                                      _tag(
                                        c,
                                        '${faFormatInt(userReportsCount)} گزارش ثبت‌شده',
                                        const Color(0xFF4F46E5),
                                        Icons.assignment_rounded,
                                      ),
                                      if (createdJ.isNotEmpty)
                                        _tag(
                                          c,
                                          'عضویت: $createdJ',
                                          const Color(0xFF0EA5E9),
                                          Icons.calendar_today_rounded,
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _tag(KaraColors c, String text, Color col, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
        decoration: BoxDecoration(color: col.withValues(alpha: 0.11), borderRadius: BorderRadius.circular(8), border: Border.all(color: col.withValues(alpha: 0.25))),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11.5, color: col),
            const SizedBox(width: 4),
            Text(text, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, fontWeight: FontWeight.w800, color: col)),
          ],
        ),
      );
}
