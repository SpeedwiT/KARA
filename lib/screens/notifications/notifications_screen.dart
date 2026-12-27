import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// اعلان‌های اپ — the in-app feed the bot writes to.
///
/// Every event the operator produces in Telegram (payment confirmed, ticket
/// answered, ad approved, subscription expiring) lands here as a notification,
/// so the user sees the same history in the app as in the chat.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> with WidgetsBindingObserver {
  List<Map<String, dynamic>> _items = [];
  String _category = 'all';
  bool _loading = true;
  String? _error;
  Timer? _poll;

  String _bucketOf(Map<String, dynamic> it) {
    final ev = '${it['event'] ?? ''}'.toLowerCase();
    if (ev.contains('payment') || ev.contains('topup') || ev.contains('refund') || ev.contains('wallet') || ev.contains('deposit')) return 'finance';
    if (ev.contains('purchase') || ev.contains('renew') || ev.contains('vpn') || ev.contains('cancel') || ev.contains('order')) return 'orders';
    return 'other';
  }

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

  /// Poll so a notification created by the bot/operator shows up without a
  /// manual refresh — the same "instant" feel as the ticket thread.
  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(seconds: 8), (_) {
      if (mounted && !_loading) _load(silent: true);
    });
  }

  Future<void> _load({bool silent = false}) async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'برای دیدن اعلان‌ها ابتدا وارد حساب خود شوید.';
        });
      }
      return;
    }
    try {
      final items = await app.api.getNotifications();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
        _loading = false;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = silent ? _error : 'دریافت اعلان‌ها ممکن نشد.';
        _loading = false;
      });
    }
  }

  /// Mark a notification as read on the server, then reflect it locally.
  Future<void> _markRead(Map<String, dynamic> item) async {
    if (item['read'] == true) return;
    final id = item['id'];
    if (id is! int) return;
    final app = context.read<AppProvider>();
    setState(() {
      item['read'] = true;
    });
    try {
      await app.api.markNotificationRead(id);
    } catch (_) {
      // The unread badge is cosmetic — a failed write is not worth an error dialog.
    }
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
        title: const Text('اعلان‌ها', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'به‌روزرسانی',
            onPressed: _load,
            icon: Icon(Icons.refresh_rounded, color: c.primary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _loading
          ? Center(child: CircularProgressIndicator(color: c.primary))
          : _error != null && _items.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    KaraErrorBanner(message: _error!, onRetry: _load),
                    const SizedBox(height: 16),
                    KaraEmpty(
                      icon: Icons.notifications_none_rounded,
                      title: 'اعلانی وجود ندارد',
                      message: 'پس از ورود به حساب، اعلان‌های شما اینجا نمایش داده می‌شود.',
                      action: KaraGhostButton(label: 'تلاش دوباره', icon: Icons.refresh_rounded, onPressed: _load),
                    ),
                  ],
                )
              : _items.isEmpty
                  ? const KaraEmpty(
                      icon: Icons.notifications_active_outlined,
                      title: 'اعلانی وجود ندارد',
                      message: 'اعلان‌های مربوط به پرداخت، تیکت و آگهی‌های شما در این بخش قرار می‌گیرد.',
                    )
                  : Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Container(
                            height: 44,
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: c.card,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: c.cardBorder),
                            ),
                            child: LayoutBuilder(builder: (context, box) {
                              const cats = [
                                (id: 'all', label: 'همه'),
                                (id: 'finance', label: 'مالی'),
                                (id: 'orders', label: 'سفارش‌ها'),
                                (id: 'other', label: 'سایر'),
                              ];
                              final idx = cats.indexWhere((x) => x.id == _category).clamp(0, cats.length - 1);
                              final segW = box.maxWidth / cats.length;
                              return Stack(
                                children: [
                                  AnimatedPositioned(
                                    duration: const Duration(milliseconds: 240),
                                    curve: Curves.easeOutCubic,
                                    top: 0,
                                    bottom: 0,
                                    right: idx * segW,
                                    width: segW,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: c.primaryGradient,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: cats.map((cat) {
                                      final sel = _category == cat.id;
                                      return Expanded(
                                        child: GestureDetector(
                                          behavior: HitTestBehavior.opaque,
                                          onTap: () => setState(() => _category = cat.id),
                                          child: Center(
                                            child: Text(
                                              cat.label,
                                              style: TextStyle(
                                                fontFamily: 'Poppins',
                                                fontFamilyFallback: const ['Shabnam'],
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                color: sel ? Colors.white : c.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ],
                              );
                            }),
                          ),
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: c.primary,
                            onRefresh: _load,
                            child: Builder(builder: (_) {
                              final filtered = _category == 'all'
                                  ? _items
                                  : _items.where((it) => _bucketOf(it) == _category).toList();
                              if (filtered.isEmpty) {
                                return const KaraEmpty(
                                  icon: Icons.notifications_none_rounded,
                                  title: 'اعلانی در این دسته نیست',
                                  message: 'برای مشاهده سایر پیام‌ها، دسته «همه» را انتخاب کنید.',
                                );
                              }
                              return ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 10),
                                itemBuilder: (context, i) => _NotificationTile(
                                  item: filtered[i],
                                  index: i,
                                  onRead: _markRead,
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> item;
  final int index;
  final ValueChanged<Map<String, dynamic>> onRead;
  const _NotificationTile({required this.item, required this.index, required this.onRead});

  static const _icons = <String, IconData>{
    'payment': Icons.payments_rounded,
    'payment_ok': Icons.check_circle_rounded,
    'payment_fail': Icons.error_rounded,
    'refund': Icons.replay_rounded,
    'cancel': Icons.cancel_rounded,
    'wallet_debit': Icons.sentiment_dissatisfied_rounded,
    'deposit': Icons.celebration_rounded,
    'account_banned': Icons.block_rounded,
    'account_active': Icons.verified_user_rounded,
    'service_status': Icons.shield_rounded,
    'purchase': Icons.shopping_bag_rounded,
    'purchase_manual': Icons.hourglass_top_rounded,
    'renewal': Icons.autorenew_rounded,
    'topup': Icons.account_balance_wallet_rounded,
    'ticket': Icons.support_agent_rounded,
    'ticket_new': Icons.mark_email_unread_rounded,
    'ad': Icons.storefront_rounded,
    'ad_new': Icons.campaign_rounded,
    'stay': Icons.hotel_rounded,
    'vpn': Icons.shield_rounded,
  };

  String _titleFor(String event, String rawTitle) {
    final t = rawTitle.trim();
    if (t.isNotEmpty && t != 'اعلان جدید' && t != 'اعلان') return t;
    switch (event) {
      case 'refund':
        return 'بازگشت وجه به کیف‌پول';
      case 'wallet_debit':
        return 'کسر موجودی از کیف‌پول';
      case 'deposit':
        return 'شارژ کیف‌پول';
      case 'account_banned':
        return 'مسدودسازی حساب کاربری';
      case 'account_active':
        return 'فعال‌سازی مجدد حساب';
      case 'service_status':
        return 'تغییر وضعیت سرویس';
      case 'cancel':
        return 'لغو سفارش';
      case 'purchase_manual':
        return 'سفارش ثبت شد (در انتظار تحویل)';
      case 'purchase':
        return 'خرید و فعال‌سازی سرویس';
      case 'topup':
        return 'شارژ کیف‌پول';
      case 'payment_ok':
        return 'پرداخت موفق';
      case 'payment_fail':
        return 'پرداخت ناموفق';
      default:
        return t.isNotEmpty ? t : 'اعلان جدید';
    }
  }

  Color _colorFor(String event, KaraColors c) {
    if (event.contains('fail') || event == 'cancel' || event == 'wallet_debit' || event == 'account_banned') return c.danger;
    if (event == 'refund') return const Color(0xFF0EA5E9);
    if (event == 'deposit' || event == 'account_active') return c.success;
    if (event == 'purchase_manual' || event == 'service_status') return const Color(0xFFF59E0B);
    if (event.startsWith('payment') || event.contains('ok')) return c.success;
    return c.primary;
  }

  void _openDetail(BuildContext context, KaraColors c, String title, String body, String date, IconData icon, Color color) {
    if (item['read'] != true) onRead(item);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'notif_detail',
      barrierColor: Colors.black.withValues(alpha: 0.55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, __) {
        final cc = KaraColors.of(ctx);
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: 340,
              margin: const EdgeInsets.symmetric(horizontal: 18),
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cc.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: color.withValues(alpha: 0.4)),
                boxShadow: [
                  BoxShadow(color: color.withValues(alpha: 0.2), blurRadius: 28, offset: const Offset(0, 8)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [color, color.withValues(alpha: 0.68)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(15),
                          boxShadow: [
                            BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 12, offset: const Offset(0, 4)),
                          ],
                        ),
                        child: Icon(icon, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              faDigits(title),
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: cc.textPrimary),
                            ),
                            if (date.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Row(
                                children: [
                                  Icon(Icons.schedule_rounded, size: 12.5, color: cc.textSecondary),
                                  const SizedBox(width: 4),
                                  Text(faDigits(date), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: cc.textSecondary)),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.pop(ctx),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(Icons.close_rounded, color: cc.textSecondary, size: 20),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: cc.surface,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: cc.cardBorder),
                    ),
                    child: Text(
                      body.isNotEmpty ? faDigits(body) : 'جزئیات بیشتری برای این اعلان ثبت نشده است.',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, height: 1.8, color: cc.textPrimary),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                    ),
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('متوجه شدم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800)),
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

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final event = '${item['event'] ?? ''}'.toLowerCase();
    final unread = item['read'] != true;
    final icon = _icons[event] ?? Icons.notifications_rounded;
    final color = _colorFor(event, c);
    final displayTitle = _titleFor(event, '${item['title'] ?? ''}');
    final bodyText = '${item['body'] ?? ''}'.trim();
    final dateText = '${item['created_jalali'] ?? ''}'.trim();

    return KaraCard(
      padding: const EdgeInsets.all(14),
      borderColor: unread ? color.withValues(alpha: 0.45) : c.cardBorder,
      onTap: () => _openDetail(context, c, displayTitle, bodyText, dateText, icon, color),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        faDigits(displayTitle),
                        style: TextStyle(
                          fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'],
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                          color: c.textPrimary,
                        ),
                      ),
                    ),
                    if (unread)
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  faDigits('${item['body'] ?? ''}'.trim()),
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.65, color: c.textSecondary),
                ),
                if ('${item['created_jalali'] ?? ''}'.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.schedule_rounded, size: 12.5, color: c.textSecondary.withValues(alpha: 0.75)),
                      const SizedBox(width: 4),
                      Text(
                        faDigits('${item['created_jalali']}'),
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary.withValues(alpha: 0.85)),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 300.ms, delay: (35 * index).ms)
        .slideY(begin: 0.06, end: 0, duration: 300.ms, curve: Curves.easeOutCubic);
  }
}
