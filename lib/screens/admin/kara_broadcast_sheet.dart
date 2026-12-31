import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

Future<void> showKaraBroadcastSheet(
  BuildContext context, {
  required int totalUsers,
  required int activeUsers,
  required int bannedUsers,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _KaraBroadcastSheet(
      totalUsers: totalUsers,
      activeUsers: activeUsers,
      bannedUsers: bannedUsers,
    ),
  );
}

class _KaraBroadcastSheet extends StatefulWidget {
  final int totalUsers;
  final int activeUsers;
  final int bannedUsers;

  const _KaraBroadcastSheet({
    required this.totalUsers,
    required this.activeUsers,
    required this.bannedUsers,
  });

  @override
  State<_KaraBroadcastSheet> createState() => _KaraBroadcastSheetState();
}

class _KaraBroadcastSheetState extends State<_KaraBroadcastSheet> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();

  int _tab = 0; // 0 = compose, 1 = history
  String _audience = 'all';
  String _priority = 'normal';
  bool _sending = false;
  bool _loadingHistory = false;
  List<Map<String, dynamic>> _history = const [];

  static const _audiences = <({String key, String label, IconData icon})>[
    (key: 'all', label: 'همه کاربران', icon: Icons.groups_rounded),
    (key: 'active', label: 'فقط فعال', icon: Icons.verified_user_rounded),
    (key: 'banned', label: 'مسدودشده', icon: Icons.block_rounded),
    (key: 'with_balance', label: 'دارای موجودی', icon: Icons.account_balance_wallet_rounded),
    (key: 'with_services', label: 'دارای سرویس', icon: Icons.inventory_2_rounded),
  ];

  static const _priorities = <({String key, String label, Color color, IconData icon})>[
    (key: 'normal', label: 'عادی', color: Color(0xFF0EA5E9), icon: Icons.notifications_outlined),
    (key: 'important', label: 'مهم', color: Color(0xFFF59E0B), icon: Icons.priority_high_rounded),
    (key: 'urgent', label: 'فوری', color: Color(0xFFEF4444), icon: Icons.campaign_rounded),
  ];

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  String _audienceLabel(String key) {
    for (final a in _audiences) {
      if (a.key == key) return a.label;
    }
    return 'همه کاربران';
  }

  int _audienceEstimate() {
    switch (_audience) {
      case 'active':
        return widget.activeUsers;
      case 'banned':
        return widget.bannedUsers;
      case 'all':
        return widget.totalUsers;
      default:
        return widget.totalUsers;
    }
  }

  Color _priorityColor(String key) {
    for (final p in _priorities) {
      if (p.key == key) return p.color;
    }
    return const Color(0xFF0EA5E9);
  }

  String _priorityLabel(String key) {
    for (final p in _priorities) {
      if (p.key == key) return p.label;
    }
    return 'عادی';
  }

  Future<void> _loadHistory() async {
    setState(() => _loadingHistory = true);
    try {
      final res = await context.read<AppProvider>().api.get('/api/admin/users/broadcast/history');
      if (!mounted) return;
      final items = (res['items'] is List)
          ? (res['items'] as List).whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _history = items;
        _loadingHistory = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  Future<void> _send() async {
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text.trim();
    if (title.isEmpty) {
      karaToast(context, 'عنوان پیام همگانی را وارد کنید.', error: true);
      return;
    }
    if (body.isEmpty) {
      karaToast(context, 'متن پیام همگانی را وارد کنید.', error: true);
      return;
    }

    final est = _audienceEstimate();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.campaign_rounded, color: Color(0xFFFF6B00)),
            SizedBox(width: 8),
            Text('تأیید ارسال همگانی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900)),
          ],
        ),
        content: Text(
          'پیام «$title» هم‌اکنون به گروه «${_audienceLabel(_audience)}»${_audience == 'all' || _audience == 'active' || _audience == 'banned' ? ' (${faFormatInt(est)} کاربر)' : ''} ارسال شود؟',
          style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, height: 1.6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('انصراف')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFFF6B00)),
            child: const Text('تأیید و ارسال آنی'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() => _sending = true);
    HapticFeedback.mediumImpact();
    try {
      final res = await context.read<AppProvider>().api.post('/api/admin/users/broadcast', {
        'title': title,
        'body': body,
        'audience': _audience,
        'priority': _priority,
        'action_url': _urlCtrl.text.trim(),
      });
      if (!mounted) return;
      final sent = int.tryParse('${res['sent_count'] ?? 0}') ?? 0;
      _titleCtrl.clear();
      _bodyCtrl.clear();
      _urlCtrl.clear();
      setState(() {
        _sending = false;
        _tab = 1;
      });
      karaToast(context, 'پیام همگانی با موفقیت برای ${faFormatInt(sent)} کاربر ارسال شد.');
      await _loadHistory();
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      karaToast(context, e is KaraApiException ? e.message : 'ارسال پیام همگانی ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final pCol = _priorityColor(_priority);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(16, 12, 16, bottomInset + 18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
          ),
          const SizedBox(height: 12),
          // Header
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xFFFF6B00), Color(0xFFEC4899)]),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(Icons.campaign_rounded, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ارسال پیام همگانی هوشمند',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                    Text(
                      'اعلان آنی درون‌برنامه‌ای به کاربران منتخب',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: Icon(Icons.close_rounded, color: c.textSecondary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Tabs: Compose / History
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = 0),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _tab == 0 ? const Color(0xFFFF6B00) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.edit_notifications_rounded, size: 16, color: _tab == 0 ? Colors.white : c.textSecondary),
                          const SizedBox(width: 6),
                          Text('ارسال جدید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: _tab == 0 ? Colors.white : c.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      setState(() => _tab = 1);
                      _loadHistory();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: _tab == 1 ? const Color(0xFFFF6B00) : Colors.transparent,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.history_rounded, size: 16, color: _tab == 1 ? Colors.white : c.textSecondary),
                          const SizedBox(width: 6),
                          Text('تاریخچه (${faFormatInt(_history.length)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: _tab == 1 ? Colors.white : c.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: _tab == 0 ? _buildCompose(c, pCol) : _buildHistory(c),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompose(KaraColors c, Color pCol) {
    final est = _audienceEstimate();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Audience selector
        Text('گروه مخاطبان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: _audiences.map((a) {
            final sel = _audience == a.key;
            return GestureDetector(
              onTap: () => setState(() => _audience = a.key),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: sel ? c.primary.withValues(alpha: 0.14) : c.card,
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: sel ? c.primary : c.cardBorder, width: sel ? 1.4 : 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(a.icon, size: 15, color: sel ? c.primary : c.textSecondary),
                    const SizedBox(width: 5),
                    Text(a.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.2, fontWeight: FontWeight.w800, color: sel ? c.primary : c.textPrimary)),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        // Priority selector
        Text('سطح اهمیت اعلان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
        const SizedBox(height: 8),
        Row(
          children: _priorities.map((p) {
            final sel = _priority == p.key;
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: GestureDetector(
                  onTap: () => setState(() => _priority = p.key),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: sel ? p.color.withValues(alpha: 0.15) : c.card,
                      borderRadius: BorderRadius.circular(11),
                      border: Border.all(color: sel ? p.color : c.cardBorder, width: sel ? 1.4 : 1),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(p.icon, size: 15, color: sel ? p.color : c.textSecondary),
                        const SizedBox(width: 4),
                        Text(p.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? p.color : c.textPrimary)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 14),
        // Title input
        _fieldBox(
          c,
          controller: _titleCtrl,
          label: 'عنوان پیام',
          hint: 'مثلاً: جشنواره تخفیف ویژه کارا',
          icon: Icons.title_rounded,
          maxLength: 100,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        // Body input
        _fieldBox(
          c,
          controller: _bodyCtrl,
          label: 'متن کامل پیام',
          hint: 'متن اعلان را با جزئیات کامل بنویسید...',
          icon: Icons.message_outlined,
          maxLines: 4,
          maxLength: 1500,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 10),
        // Optional link
        _fieldBox(
          c,
          controller: _urlCtrl,
          label: 'لینک یا بخش مقصد (اختیاری)',
          hint: 'مثلاً: /shop یا https://t.me/...',
          icon: Icons.link_rounded,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        // Live preview card
        if (_titleCtrl.text.trim().isNotEmpty || _bodyCtrl.text.trim().isNotEmpty) ...[
          Text('پیش‌نمایش اعلان کاربر', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: pCol.withValues(alpha: 0.45)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: pCol.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Icon(Icons.notifications_active_rounded, size: 18, color: pCol),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _titleCtrl.text.trim().isEmpty ? 'عنوان پیام' : _titleCtrl.text.trim(),
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        _bodyCtrl.text.trim().isEmpty ? 'متن پیام در اینجا نمایش داده می‌شود...' : _bodyCtrl.text.trim(),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
        // Submit button
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: _sending ? null : _send,
            icon: _sending
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_rounded, size: 18),
            label: Text(
              _sending
                  ? 'در حال ارسال آنی...'
                  : 'ارسال آنی به ${_audienceLabel(_audience)}${_audience == 'all' || _audience == 'active' || _audience == 'banned' ? ' (${faFormatInt(est)})' : ''}',
              style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B00),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHistory(KaraColors c) {
    if (_loadingHistory && _history.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 40),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(
          children: [
            Icon(Icons.mark_email_read_outlined, size: 42, color: c.textSecondary),
            const SizedBox(height: 8),
            Text('هنوز پیام همگانی ارسال نشده است.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary)),
          ],
        ),
      );
    }
    return Column(
      children: _history.map((item) {
        final prio = '${item['priority'] ?? 'normal'}';
        final col = _priorityColor(prio);
        final sent = int.tryParse('${item['sent_count'] ?? 0}') ?? 0;
        final created = '${item['created_at'] ?? ''}';
        final shortTime = created.length >= 16 ? created.substring(0, 16).replaceFirst('T', ' ') : created;
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: col.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(7)),
                    child: Text(_priorityLabel(prio), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: col)),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${item['title'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xFF10B981).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(7)),
                    child: Text('${faFormatInt(sent)} کاربر', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 10, fontWeight: FontWeight.w800, color: Color(0xFF10B981))),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${item['body'] ?? ''}',
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary, height: 1.5),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(_audienceLabel('${item['audience'] ?? 'all'}'), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                  const Spacer(),
                  Text(faDigits(shortTime), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _fieldBox(
    KaraColors c, {
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    int? maxLength,
    ValueChanged<String>? onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.cardBorder),
      ),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        maxLength: maxLength,
        onChanged: onChanged,
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary),
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary),
          hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary.withValues(alpha: 0.7)),
          prefixIcon: Icon(icon, size: 19, color: c.primary),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          counterStyle: TextStyle(fontSize: 10, color: c.textSecondary),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        ),
      ),
    );
  }
}
