import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// سیستم تیکت پشتیبانی — the same tickets the Telegram bot's operator sees.
///
/// A ticket is created here, answered by the operator (in Telegram or in the
/// app's admin panel), and the answer appears in this thread. The list polls
/// every few seconds while the screen is open, so a reply shows up without the
/// user having to pull to refresh.
class TicketsScreen extends StatefulWidget {
  const TicketsScreen({super.key});

  @override
  State<TicketsScreen> createState() => _TicketsScreenState();
}

class _TicketsScreenState extends State<TicketsScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _tickets = [];
  Map<String, int> _counts = {};
  bool _loading = true;
  String? _error;
  String _filter = 'all';
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    _startPolling();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startPolling();
      _load(silent: true);
    } else if (state == AppLifecycleState.paused) {
      _poll?.cancel();
    }
  }

  /// A light poll so a new reply arrives "instantly", the way the bot does it.
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      if (mounted) setState(() { _loading = false; _error = 'برای دیدن و ثبت تیکت‌ها ابتدا وارد حساب خود شوید.'; });
      return;
    }
    try {
      final data = await app.api.getTickets(status: _filter == 'all' ? null : _filter);
      if (!mounted) return;
      setState(() {
        _tickets = _list(data['items']);
        final raw = data['counts'];
        _counts = raw is Map
            ? raw.map((k, v) => MapEntry('$k', v is int ? v : int.tryParse('$v') ?? 0))
            : <String, int>{};
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : 'دریافت تیکت‌ها ممکن نشد.';
        _loading = false;
      });
    }
  }

  Future<void> _openCreate() async {
    final created = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _NewTicketSheet(),
    );
    if (created == true) _load();
  }

  void _openTicket(Map<String, dynamic> ticket) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _TicketThread(ticket: ticket, onChanged: () => _load(silent: true))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        surfaceTintColor: Colors.transparent,
        centerTitle: true,
        title: const Text('تیکت‌های پشتیبانی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: () => _load(),
            icon: Icon(Icons.refresh_rounded, color: c.primary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openCreate,
        backgroundColor: c.primary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('تیکت جدید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
      ).animate().scaleXY(begin: 0.85, end: 1, duration: 380.ms, curve: Curves.easeOutBack),
      body: Column(
        children: [
          Builder(builder: (context) {
            final isDark = c.isDark;
            final items = <(String key, String label, IconData icon, Color accent, int count)>[
              (
                'all',
                'همه',
                Icons.grid_view_rounded,
                const Color(0xFFFF6B00),
                _counts['all'] ?? ((_counts['open'] ?? 0) + (_counts['answered'] ?? 0) + (_counts['closed'] ?? 0)),
              ),
              ('open', 'باز', Icons.mark_chat_unread_rounded, const Color(0xFF10B981), _counts['open'] ?? 0),
              ('answered', 'پاسخ‌داده', Icons.support_agent_rounded, const Color(0xFF0EA5E9), _counts['answered'] ?? 0),
              ('closed', 'بسته', Icons.lock_rounded, const Color(0xFF64748B), _counts['closed'] ?? 0),
            ];
            final activeIdx = items.indexWhere((x) => x.$1 == _filter).clamp(0, items.length - 1);
            final activeColor = items[activeIdx].$4;
            return Container(
              margin: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: isDark ? c.surface : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isDark ? c.cardBorder : const Color(0xFFE2E8F0),
                  width: 1.0,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: LayoutBuilder(builder: (context, box) {
                final segW = box.maxWidth / items.length;
                return SizedBox(
                  height: 54,
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                        top: 0,
                        bottom: 0,
                        right: activeIdx * segW,
                        width: segW,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topRight,
                              end: Alignment.bottomLeft,
                              colors: [
                                activeColor,
                                activeColor.withValues(alpha: 0.84),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: activeColor.withValues(alpha: 0.34),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          for (final it in items)
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    if (_filter == it.$1) return;
                                    setState(() => _filter = it.$1);
                                    _load();
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              it.$3,
                                              size: 14,
                                              color: _filter == it.$1 ? Colors.white : it.$4,
                                            ),
                                            if (it.$5 > 0) ...[
                                              const SizedBox(width: 4),
                                              AnimatedContainer(
                                                duration: const Duration(milliseconds: 220),
                                                padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: _filter == it.$1
                                                      ? Colors.white.withValues(alpha: 0.26)
                                                      : it.$4.withValues(alpha: isDark ? 0.22 : 0.13),
                                                  borderRadius: BorderRadius.circular(99),
                                                ),
                                                child: Text(
                                                  faFormatInt(it.$5),
                                                  style: TextStyle(
                                                    fontFamily: 'Poppins',
                                                    fontFamilyFallback: const ['Shabnam'],
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w900,
                                                    color: _filter == it.$1 ? Colors.white : it.$4,
                                                    height: 1.2,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            it.$2,
                                            maxLines: 1,
                                            style: TextStyle(
                                              fontFamily: 'Poppins',
                                              fontFamilyFallback: const ['Shabnam'],
                                              fontSize: 10.6,
                                              fontWeight: _filter == it.$1 ? FontWeight.w900 : FontWeight.w700,
                                              color: _filter == it.$1 ? Colors.white : c.textPrimary,
                                              height: 1.15,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ).animate().fadeIn(duration: 280.ms).slideY(begin: -0.05, end: 0, curve: Curves.easeOutCubic);
          }),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : _error != null && _tickets.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          KaraErrorBanner(message: _error!, onRetry: _load),
                          const SizedBox(height: 16),
                          KaraEmpty(
                            icon: Icons.support_agent_rounded,
                            title: 'تیکتی در دسترس نیست',
                            message: 'پس از ورود به حساب، می‌توانید درخواست خود را ثبت کنید.',
                            action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                          ),
                        ],
                      )
                    : _tickets.isEmpty
                        ? KaraEmpty(
                            icon: Icons.inbox_rounded,
                            title: 'هنوز تیکتی ثبت نکرده‌اید',
                            message: 'سوال یا مشکل خود را بنویسید؛ کارشناسان پشتیبانی در کوتاه‌ترین زمان پاسخ می‌دهند.',
                            action: KaraPrimaryButton(
                              label: 'ثبت تیکت جدید',
                              icon: Icons.add_rounded,
                              onPressed: _openCreate,
                              expand: false,
                            ),
                          )
                        : RefreshIndicator(
                            onRefresh: _load,
                            color: c.primary,
                            backgroundColor: c.card,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                              itemCount: _tickets.length,
                              itemBuilder: (context, i) => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _TicketCard(
                                  ticket: _tickets[i],
                                  onTap: () => _openTicket(_tickets[i]),
                                )
                                    .animate(delay: (i * 55).ms)
                                    .fadeIn(duration: 360.ms)
                                    .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}

/// One row in the ticket list.
class _TicketCard extends StatelessWidget {
  final Map<String, dynamic> ticket;
  final VoidCallback onTap;
  const _TicketCard({required this.ticket, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${ticket['status'] ?? 'open'}';
    final priority = '${ticket['priority'] ?? 'medium'}';
    final unread = ticket['unread'] == true;
    final fromAdmin = ticket['from_admin'] == true;
    final isSupportMsg = fromAdmin && status != 'closed';
    final statusColor = isSupportMsg ? const Color(0xFF0EA5E9) : _statusColor(status, c);
    final priorityColor = _priorityColor(priority, c);
    final rawSubj = '${ticket['subject'] ?? ''}'.trim();
    String category = '';
    String cleanSubj = rawSubj;
    final catMatch = RegExp(r'^\[([^\]]+)\]\s*(.*)$').firstMatch(rawSubj);
    if (catMatch != null) {
      category = catMatch.group(1)?.trim() ?? '';
      cleanSubj = catMatch.group(2)?.trim() ?? rawSubj;
    }
    final lastMsg = '${ticket['last_message'] ?? ''}'.trim();
    final lastSender = '${ticket['last_sender'] ?? ''}'.toLowerCase();
    final statusIcon = status == 'closed'
        ? Icons.lock_rounded
        : (isSupportMsg
            ? Icons.support_agent_rounded
            : (status == 'answered'
                ? Icons.check_circle_rounded
                : (unread ? Icons.mark_email_unread_rounded : Icons.forum_rounded)));

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: unread ? c.primary.withValues(alpha: 0.55) : c.cardBorder,
              width: unread ? 1.4 : 1,
            ),
            boxShadow: c.shadow,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [statusColor.withValues(alpha: 0.24), statusColor.withValues(alpha: 0.08)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                    ),
                    child: Icon(statusIcon, size: 19, color: statusColor),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: c.surface,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: c.cardBorder),
                              ),
                              child: Text(
                                faDigits('${ticket['code'] ?? ''}'),
                                textDirection: TextDirection.ltr,
                                style: TextStyle(color: c.primary, fontSize: 10.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                            ),
                            if (category.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                decoration: BoxDecoration(
                                  color: c.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  category,
                                  style: TextStyle(color: c.primary, fontSize: 9.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          faDigits(cleanSubj.isNotEmpty ? cleanSubj : 'تیکت پشتیبانی'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      KaraChip(label: isSupportMsg ? 'پیام پشتیبانی' : _statusLabel(status), color: statusColor, filled: true),
                      if (unread) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(color: isSupportMsg ? const Color(0xFF0EA5E9) : c.primary, borderRadius: BorderRadius.circular(999)),
                          child: Text(
                            isSupportMsg ? 'پیام جدید' : 'پاسخ جدید',
                            style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam']),
                          ),
                        ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).fade(begin: 0.65, end: 1.0, duration: 750.ms),
                      ],
                    ],
                  ),
                ],
              ),
              if (lastMsg.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: c.cardBorder),
                  ),
                  child: Text(
                    '${lastSender == 'admin' ? 'پشتیبانی: ' : (lastSender == 'user' ? 'شما: ' : '')}${faDigits(lastMsg)}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textSecondary, fontSize: 11.5, height: 1.55, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: priorityColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: priorityColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.flag_rounded, size: 12, color: priorityColor),
                        const SizedBox(width: 4),
                        Text(
                          _priorityLabel(priority),
                          style: TextStyle(color: priorityColor, fontSize: 10.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(Icons.schedule_rounded, size: 12.5, color: c.textSecondary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      faDigits('${ticket['created_jalali'] ?? ''}'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                    ),
                  ),
                  Text(
                    'مشاهده',
                    style: TextStyle(color: c.primary, fontSize: 11, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                  Icon(Icons.chevron_left_rounded, size: 16, color: c.primary),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The conversation thread of one ticket.
class _TicketThread extends StatefulWidget {
  final Map<String, dynamic> ticket;
  final VoidCallback onChanged;
  const _TicketThread({required this.ticket, required this.onChanged});

  @override
  State<_TicketThread> createState() => _TicketThreadState();
}

class _TicketThreadState extends State<_TicketThread> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _uploading = false;
  String? _attachmentUrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  String _resolveMediaUrl(String raw) {
    final r = raw.trim();
    if (r.isEmpty) return '';
    if (r.startsWith('http://') || r.startsWith('https://')) return r;
    if (!r.startsWith('/')) return '';
    final base = context.read<AppProvider>().api.baseUrl;
    return '$base$r';
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    try {
      final data = await app.api.getTicket(int.tryParse('${widget.ticket['id']}') ?? 0);
      if (!mounted) return;
      setState(() {
        _messages = _list(data['messages']);
        _loading = false;
        _error = null;
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'دریافت پیام‌ها ممکن نشد.'; });
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 340), curve: Curves.easeOutCubic);
      }
    });
  }

  Future<void> _pickAttachment() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null || !mounted) return;
      setState(() => _uploading = true);
      final res = await context.read<AppProvider>().api.uploadFile('/api/forms/upload', 'file', x.path);
      if (!mounted) return;
      final url = '${res['url'] ?? ''}'.trim();
      setState(() {
        _attachmentUrl = url.isEmpty ? null : url;
        _uploading = false;
      });
      if (url.isNotEmpty) {
        karaToast(context, 'فایل پیوست آماده ارسال است.');
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploading = false);
      karaToast(context, 'آپلود فایل پیوست ناموفق بود.', error: true);
    }
  }

  void _openImageViewer(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.5,
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 28,
              left: 16,
              child: IconButton(
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _reply() async {
    final text = _controller.text.trim();
    final att = _attachmentUrl;
    if ((text.isEmpty && att == null) || _sending || _uploading) return;
    setState(() { _sending = true; });
    final app = context.read<AppProvider>();
    try {
      final tid = int.tryParse('${widget.ticket['id']}') ?? 0;
      if (att != null && att.isNotEmpty) {
        await app.api.post('/api/tickets/$tid/reply', {
          'message': text.isEmpty ? 'پیوست ارسال شد.' : text,
          'attachment_url': att,
        });
      } else {
        await app.api.replyTicket(tid, text);
      }
      _controller.clear();
      setState(() => _attachmentUrl = null);
      widget.onChanged();
      await _load();
    } catch (e) {
      if (mounted) karaToast(context, 'ارسال پیام ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() { _sending = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${widget.ticket['status'] ?? 'open'}';
    final fromAdminTicket = widget.ticket['from_admin'] == true;
    final closed = status == 'closed';
    final badgeLabel = closed ? 'بسته' : (fromAdminTicket ? 'پیام پشتیبانی' : _statusLabel(status));
    final badgeColor = closed ? c.textSecondary : (fromAdminTicket ? const Color(0xFF0EA5E9) : _statusColor(status, c));

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: c.cardBorder),
        ),
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [badgeColor.withValues(alpha: 0.22), badgeColor.withValues(alpha: 0.08)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: badgeColor.withValues(alpha: 0.35)),
              ),
              child: Icon(Icons.support_agent_rounded, color: badgeColor, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    faDigits('${widget.ticket['subject'] ?? 'گفتگو با پشتیبانی'}'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textPrimary, fontSize: 14, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text(
                          '${widget.ticket['code'] ?? ''}',
                          style: TextStyle(color: c.textSecondary, fontSize: 10.5, fontWeight: FontWeight.w600, fontFamily: 'Poppins'),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(color: badgeColor, fontSize: 9.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : _error != null
                    ? KaraErrorBanner(message: _error!, onRetry: _load)
                    : ListView.builder(
                        controller: _scroll,
                        physics: const BouncingScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final fromAdmin = '${m['sender']}' == 'admin';
                          final attUrl = _resolveMediaUrl('${m['file_id'] ?? m['attachment_url'] ?? ''}');
                          final hasAtt = attUrl.isNotEmpty;
                          final msgText = '${m['text'] ?? ''}'.trim();
                          final supportAccent = const Color(0xFF0EA5E9);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Row(
                              mainAxisAlignment: fromAdmin ? MainAxisAlignment.start : MainAxisAlignment.end,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (fromAdmin) ...[
                                  Container(
                                    width: 32,
                                    height: 32,
                                    margin: const EdgeInsets.only(left: 8),
                                    decoration: BoxDecoration(
                                      color: supportAccent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                      border: Border.all(color: supportAccent.withValues(alpha: 0.35)),
                                    ),
                                    child: Icon(Icons.support_agent_rounded, color: supportAccent, size: 17),
                                  ),
                                ],
                                Flexible(
                                  child: Container(
                                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                                    padding: const EdgeInsets.fromLTRB(13, 10, 13, 9),
                                    decoration: BoxDecoration(
                                      gradient: fromAdmin ? null : c.primaryGradient,
                                      color: fromAdmin ? c.card : null,
                                      borderRadius: BorderRadius.only(
                                        topLeft: const Radius.circular(18),
                                        topRight: const Radius.circular(18),
                                        bottomRight: Radius.circular(fromAdmin ? 4 : 18),
                                        bottomLeft: Radius.circular(fromAdmin ? 18 : 4),
                                      ),
                                      border: fromAdmin ? Border.all(color: supportAccent.withValues(alpha: 0.28), width: 1.1) : null,
                                      boxShadow: [
                                        BoxShadow(
                                          color: (fromAdmin ? Colors.black : c.primary).withValues(alpha: fromAdmin ? 0.06 : 0.22),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          fromAdmin ? 'پشتیبانی کارا' : 'شما',
                                          style: TextStyle(
                                            color: fromAdmin ? supportAccent : Colors.white.withValues(alpha: 0.88),
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            fontFamily: 'Poppins',
                                            fontFamilyFallback: const ['Shabnam'],
                                          ),
                                        ),
                                        if (hasAtt) ...[
                                          const SizedBox(height: 7),
                                          GestureDetector(
                                            onTap: () => _openImageViewer(attUrl),
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(12),
                                              child: ConstrainedBox(
                                                constraints: const BoxConstraints(maxHeight: 200),
                                                child: Image.network(
                                                  attUrl,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) => Container(
                                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                                    decoration: BoxDecoration(
                                                      color: Colors.black.withValues(alpha: 0.12),
                                                      borderRadius: BorderRadius.circular(10),
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        Icon(Icons.attach_file_rounded, size: 16, color: fromAdmin ? c.textPrimary : Colors.white),
                                                        const SizedBox(width: 6),
                                                        Text(
                                                          'فایل پیوست',
                                                          style: TextStyle(fontSize: 11, color: fromAdmin ? c.textPrimary : Colors.white, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                        if (msgText.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          SelectableText(
                                            msgText,
                                            style: TextStyle(
                                              color: fromAdmin ? c.textPrimary : Colors.white,
                                              fontSize: 13.5,
                                              height: 1.65,
                                              fontFamily: 'Poppins',
                                              fontFamilyFallback: const ['Shabnam'],
                                            ),
                                          ),
                                        ],
                                        const SizedBox(height: 5),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              faDigits('${m['created_jalali'] ?? ''}'),
                                              style: TextStyle(
                                                color: (fromAdmin ? c.textSecondary : Colors.white).withValues(alpha: 0.75),
                                                fontSize: 9.5,
                                                fontFamily: 'Poppins',
                                                fontFamilyFallback: const ['Shabnam'],
                                              ),
                                            ),
                                            if (!fromAdmin) ...[
                                              const SizedBox(width: 4),
                                              Icon(
                                                m['seen'] == true ? Icons.done_all_rounded : Icons.done_rounded,
                                                size: 13.5,
                                                color: m['seen'] == true
                                                    ? const Color(0xFFBAE6FD)
                                                    : Colors.white.withValues(alpha: 0.72),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ).animate().fadeIn(delay: (i.clamp(0, 6) * 28).ms, duration: 240.ms).slideY(begin: 0.06, end: 0);
                        },
                      ),
          ),
          if (closed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.lock_outline_rounded, size: 16, color: c.textSecondary),
                  const SizedBox(width: 8),
                  Text(
                    'این گفتگو بسته شده است.',
                    style: TextStyle(color: c.textSecondary, fontSize: 12.5, fontWeight: FontWeight.w600, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, -3)),
                ],
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_attachmentUrl != null) ...[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        decoration: BoxDecoration(
                          color: c.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                        ),
                        child: Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.network(
                                _resolveMediaUrl(_attachmentUrl!),
                                width: 34,
                                height: 34,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Icon(Icons.image_rounded, color: c.primary, size: 22),
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'تصویر پیوست آماده ارسال است',
                                style: TextStyle(color: c.textPrimary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              ),
                            ),
                            IconButton(
                              onPressed: () => setState(() => _attachmentUrl = null),
                              icon: Icon(Icons.close_rounded, color: c.danger, size: 18),
                              constraints: const BoxConstraints(),
                              padding: const EdgeInsets.all(4),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 180.ms).slideY(begin: 0.1, end: 0),
                    ],
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // Attachment button
                        SizedBox(
                          width: 46,
                          height: 46,
                          child: Material(
                            color: c.card,
                            borderRadius: BorderRadius.circular(15),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(15),
                              onTap: _uploading ? null : _pickAttachment,
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  border: Border.all(color: _attachmentUrl != null ? c.primary : c.cardBorder),
                                ),
                                child: _uploading
                                    ? Padding(
                                        padding: const EdgeInsets.all(13),
                                        child: CircularProgressIndicator(strokeWidth: 2, color: c.primary),
                                      )
                                    : Icon(Icons.attach_file_rounded, color: _attachmentUrl != null ? c.primary : c.textSecondary, size: 21),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: TextField(
                              controller: _controller,
                              minLines: 1,
                              maxLines: 4,
                              style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                              decoration: InputDecoration(
                                hintText: 'پیام خود را بنویسید…',
                                hintStyle: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                                border: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 46,
                          height: 46,
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(15),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: _sending ? null : _reply,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  gradient: c.primaryGradient,
                                  borderRadius: BorderRadius.circular(15),
                                  boxShadow: [
                                    BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 10, offset: const Offset(0, 3)),
                                  ],
                                ),
                                child: _sending
                                    ? const SizedBox(
                                        width: 19,
                                        height: 19,
                                        child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                                      )
                                    : const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The sheet that creates a new ticket.
class _NewTicketSheet extends StatefulWidget {
  const _NewTicketSheet();

  @override
  State<_NewTicketSheet> createState() => _NewTicketSheetState();
}

class _NewTicketSheetState extends State<_NewTicketSheet> {
  final _subject = TextEditingController();
  final _message = TextEditingController();
  String _priority = 'medium';
  String _category = 'پشتیبانی';
  String? _attachmentUrl;
  bool _uploading = false;
  bool _sending = false;

  static const _categories = <String>['سرویس', 'کیف‌پول', 'آگهی', 'اقامتگاه', 'پشتیبانی'];
  static const _priorities = <({String id, String label, Color color})>[
    (id: 'low', label: 'کم', color: Color(0xFF64748B)),
    (id: 'medium', label: 'متوسط', color: Color(0xFF3B82F6)),
    (id: 'high', label: 'زیاد', color: Color(0xFFF59E0B)),
    (id: 'urgent', label: 'فوری', color: Color(0xFFEF4444)),
  ];

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment() async {
    try {
      final x = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 85);
      if (x == null || !mounted) return;
      setState(() => _uploading = true);
      final res = await context.read<AppProvider>().api.uploadFile('/api/forms/upload', 'file', x.path);
      if (!mounted) return;
      setState(() {
        _attachmentUrl = '${res['url'] ?? ''}';
        _uploading = false;
      });
      karaToast(context, 'فایل پیوست با موفقیت آپلود شد.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploading = false);
      karaToast(context, 'آپلود فایل پیوست ناموفق بود.', error: true);
    }
  }

  Future<void> _showSuccessPopup(String subject) async {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'ticket_created',
      barrierColor: Colors.black.withValues(alpha: 0.6),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, _, __) {
        final cc = KaraColors.of(ctx);
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 318,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: cc.card,
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: cc.success.withValues(alpha: 0.45), width: 1.4),
                boxShadow: [
                  BoxShadow(color: cc.success.withValues(alpha: 0.22), blurRadius: 28, offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 68,
                    height: 68,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF10B981), Color(0xFF059669)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: const Color(0xFF10B981).withValues(alpha: 0.4), blurRadius: 16, offset: const Offset(0, 5)),
                      ],
                    ),
                    child: const Icon(Icons.mark_email_read_rounded, color: Colors.white, size: 34),
                  ).animate().scaleXY(begin: 0.45, end: 1, duration: 480.ms, curve: Curves.elasticOut),
                  const SizedBox(height: 14),
                  Text(
                    'تیکت شما ثبت شد!',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16.5, fontWeight: FontWeight.w800, color: cc.textPrimary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'درخواست «$subject» در بخش $_category ثبت گردید. کارشناسان کارا در سریع‌ترین زمان پاسخ می‌دهند.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.7, color: cc.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: cc.success,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      ),
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('عالیه، متوجه شدم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, anim, __, child) {
        final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutBack);
        return ScaleTransition(scale: curved, child: FadeTransition(opacity: anim, child: child));
      },
    );
  }

  Future<void> _submit() async {
    final subj = _subject.text.trim();
    final msg = _message.text.trim();
    if (subj.length < 3 || msg.isEmpty) {
      karaToast(context, 'موضوع و متن پیام را کامل بنویسید.', error: true);
      return;
    }
    setState(() => _sending = true);
    final app = context.read<AppProvider>();
    try {
      await app.api.post('/api/tickets', {
        'subject': '[$_category] $subj',
        'message': msg,
        'priority': _priority,
        if (_attachmentUrl != null && _attachmentUrl!.isNotEmpty) 'attachment_url': _attachmentUrl,
      });
      if (!mounted) return;
      await _showSuccessPopup(subj);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _sending = false);
      karaToast(context, 'ثبت تیکت ناموفق بود. دوباره تلاش کنید.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.90),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: c.cardBorder),
          boxShadow: [
            BoxShadow(color: Colors.black.withValues(alpha: 0.35), blurRadius: 28, offset: const Offset(0, -6)),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      gradient: c.primaryGradient,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                      ],
                    ),
                    child: const Icon(Icons.support_agent_rounded, color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ثبت تیکت جدید',
                          style: TextStyle(color: c.textPrimary, fontSize: 15.5, fontWeight: FontWeight.w800, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                        Text(
                          'درخواست خود را دقیق بنویسید تا سریع‌تر پاسخ بگیرید',
                          style: TextStyle(color: c.textSecondary, fontSize: 11, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                        ),
                      ],
                    ),
                  ),
                  IconButton(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close_rounded, color: c.textSecondary)),
                ],
              ),
              const SizedBox(height: 14),

              Text('بخش مرتبط', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _categories.map((cat) {
                  final sel = _category == cat;
                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => setState(() => _category = cat),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                      decoration: BoxDecoration(
                        color: sel ? c.primary.withValues(alpha: 0.16) : c.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: sel ? c.primary : c.cardBorder, width: sel ? 1.4 : 1),
                      ),
                      child: Text(cat, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: sel ? c.primary : c.textSecondary)),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),

              Text('موضوع *', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 5),
              TextField(
                controller: _subject,
                maxLength: 128,
                style: TextStyle(color: c.textPrimary, fontSize: 13, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: InputDecoration(
                  hintText: 'مثلاً مشکل در اتصال کانفیگ یا شارژ کیف‌پول',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  counterText: '',
                  filled: true,
                  fillColor: c.card,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.primary, width: 1.4)),
                ),
              ),
              const SizedBox(height: 12),

              Text('متن پیام *', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 5),
              TextField(
                controller: _message,
                minLines: 4,
                maxLines: 7,
                maxLength: 3500,
                onChanged: (_) => setState(() {}),
                style: TextStyle(color: c.textPrimary, fontSize: 13, height: 1.7, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: InputDecoration(
                  hintText: 'جزئیات مشکل یا درخواست خود را توضیح دهید…',
                  hintStyle: TextStyle(color: c.textSecondary.withValues(alpha: 0.55), fontSize: 11.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  counterText: '',
                  filled: true,
                  fillColor: c.card,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.cardBorder)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide(color: c.primary, width: 1.4)),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    '${faFormatInt(_message.text.length)} / ۳,۵۰۰',
                    style: TextStyle(color: c.textSecondary, fontSize: 10, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // Attachment button
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _uploading ? null : _pickAttachment,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: (_attachmentUrl != null ? c.success : c.primary).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: (_attachmentUrl != null ? c.success : c.primary).withValues(alpha: 0.35)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_uploading)
                        SizedBox(width: 15, height: 15, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                      else
                        Icon(_attachmentUrl != null ? Icons.check_circle_rounded : Icons.attach_file_rounded, size: 17, color: _attachmentUrl != null ? c.success : c.primary),
                      const SizedBox(width: 6),
                      Text(
                        _uploading ? 'در حال آپلود پیوست...' : (_attachmentUrl != null ? 'فایل پیوست شد (تغییر)' : 'افزودن تصویر یا فایل پیوست'),
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: _attachmentUrl != null ? c.success : c.primary),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),

              Text('اولویت', style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontWeight: FontWeight.w700, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'])),
              const SizedBox(height: 6),
              Row(
                children: _priorities.map((p) {
                  final sel = _priority == p.id;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: p.id == 'urgent' ? 0 : 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () => setState(() => _priority = p.id),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          decoration: BoxDecoration(
                            color: sel ? p.color.withValues(alpha: 0.16) : c.card,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: sel ? p.color : c.cardBorder, width: sel ? 1.4 : 1),
                          ),
                          child: Text(
                            p.label,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: sel ? p.color : c.textSecondary),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              KaraPrimaryButton(
                label: 'ثبت و ارسال تیکت',
                icon: Icons.send_rounded,
                loading: _sending,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Color _statusColor(String status, KaraColors c) {
  switch (status) {
    case 'closed':
      return c.textSecondary;
    case 'answered':
      return c.success;
    case 'waiting':
      return c.warning;
    default:
      return c.primary;
  }
}

String _statusLabel(String status) {
  switch (status) {
    case 'closed':
      return 'بسته';
    case 'answered':
      return 'پاسخ داده شده';
    case 'waiting':
      return 'در انتظار';
    default:
      return 'باز';
  }
}

Color _priorityColor(String priority, KaraColors c) {
  switch (priority) {
    case 'urgent':
      return c.danger;
    case 'high':
      return c.warning;
    case 'low':
      return c.textSecondary;
    default:
      return c.primary;
  }
}

String _priorityLabel(String priority) {
  switch (priority) {
    case 'urgent':
      return 'فوری';
    case 'high':
      return 'اولویت زیاد';
    case 'low':
      return 'اولویت کم';
    default:
      return 'اولویت متوسط';
  }
}

List<Map<String, dynamic>> _list(Object? raw) {
  if (raw is! List) return const [];
  return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
}
