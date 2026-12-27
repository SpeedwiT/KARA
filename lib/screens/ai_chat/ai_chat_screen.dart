import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../widgets/kara_kit.dart';

/// چت هوشمند کارا — the in-app AI support assistant.
///
/// The conversation is kept on the device (so it survives navigation) and every
/// turn is sent to `/api/ai/chat`, which uses the bot's own OpenRouter client
/// with a KARA-specific system prompt and the shop's live knowledge base.
class AiChatScreen extends StatefulWidget {
  const AiChatScreen({super.key});

  @override
  State<AiChatScreen> createState() => _AiChatScreenState();
}

class _AiChatScreenState extends State<AiChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  final List<_Msg> _messages = [];
  bool _sending = false;
  bool _loading = true;
  bool _uploading = false;
  String? _attachmentUrl;
  String? _error;

  static const _suggestions = [
    'چطور سرویس VPN جدید بخرم؟',
    'موجودی کیف‌پول من چقدر است؟',
    'روش‌های شارژ کیف‌پول کدام‌اند؟',
    'سرویس من چه زمانی تمدید می‌شود؟',
    'چطور یک آگهی ثبت کنم؟',
  ];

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

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      setState(() {
        _loading = false;
        _messages.add(const _Msg(
          role: _Role.assistant,
          text: 'برای شروع گفتگو ابتدا وارد حساب کاربری خود شوید؛ پس از ورود، دستیار هوشمند کارا در خدمت شماست.',
        ));
      });
      return;
    }
    try {
      final data = await app.api.getDashboard();
      if (!mounted) return;
      final name = (data['full_name'] ?? '').toString().trim();
      setState(() {
        _loading = false;
        _messages.add(_Msg(
          role: _Role.assistant,
          text: name.isEmpty
              ? 'سلام دوست عزیز! من دستیار هوشمند کارا هستم. هر سوالی درباره سرویس‌ها، کیف‌پول، آگهی‌ها، اقامتگاه‌ها یا فروشگاه داری ازم بپرس؛ اگه پاسخ رو ندونستم، خیلی راحت به تیم پشتیبانی وصلت می‌کنم!'
              : 'سلام $name عزیز! من دستیار هوشمند کارا هستم. هر سوالی درباره سرویس‌ها، کیف‌پول، آگهی‌ها، اقامتگاه‌ها یا فروشگاه داری ازم بپرس؛ اگه پاسخ رو ندونستم، خیلی راحت به تیم پشتیبانی وصلت می‌کنم!',
        ));
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _messages.add(const _Msg(
          role: _Role.assistant,
          text: 'سلام دوست عزیز! من دستیار هوشمند کارا هستم. چه کمکی از دستم برمیاد؟',
        ));
      });
    }
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _controller.text).trim();
    if (text.isEmpty || _sending) return;
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn) {
      karaToast(context, 'ابتدا وارد حساب خود شوید.', error: true);
      return;
    }
    final att = _attachmentUrl;
    final composed = (att != null && att.isNotEmpty) ? '$text\n[پیوست: $att]' : text;
    setState(() {
      _messages.add(_Msg(role: _Role.user, text: composed));
      _controller.clear();
      _attachmentUrl = null;
      _sending = true;
      _error = null;
    });
    _scrollToEnd();

    // The API takes the previous turns so the assistant keeps the context.
    final history = _messages
        .take(_messages.length - 1)
        .map((m) => {'role': m.role == _Role.user ? 'user' : 'assistant', 'content': m.text})
        .toList();

    try {
      final data = await app.api.sendAiMessage(text, history);
      if (!mounted) return;
      final reply = (data['reply'] ?? '').toString().trim();
      final escalate = data['escalate'] == true;
      setState(() {
        _messages.add(_Msg(
          role: _Role.assistant,
          text: reply.isEmpty ? 'پاسخی برای شما ثبت نشد. لطفاً پیام را کمی کامل‌تر بنویسید.' : reply,
          escalate: escalate,
        ));
        _sending = false;
      });
      _scrollToEnd();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = 'ارتباط با دستیار هوشمند برقرار نشد. لطفاً دوباره تلاش کنید.';
      });
      _scrollToEnd();
    }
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
      karaToast(context, 'فایل پیوست آماده ارسال شد.');
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploading = false);
      karaToast(context, 'آپلود پیوست ناموفق بود.', error: true);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  void _openTickets() {
    Navigator.of(context).pushNamed('/tickets');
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
        titleSpacing: 0,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: c.primaryGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.auto_awesome_rounded, size: 18, color: Colors.white),
            )
                .animate(onPlay: (ctrl) => ctrl.repeat(reverse: true))
                .scaleXY(begin: 0.94, end: 1.06, duration: 1400.ms, curve: Curves.easeInOut),
            const SizedBox(width: 10),
            const Text('دستیار هوشمند کارا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: FontWeight.bold)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'پشتیبانی انسانی',
            onPressed: _openTickets,
            icon: Icon(Icons.support_agent_rounded, color: c.textSecondary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : ListView.builder(
                    controller: _scroll,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    itemCount: _messages.length + (_sending ? 1 : 0) + (_error != null ? 1 : 0),
                    itemBuilder: (context, i) {
                      if (i < _messages.length) {
                        final msg = _messages[i];
                        return _Bubble(
                          msg: msg,
                          onEscalate: msg.escalate ? _openTickets : null,
                        ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic);
                      }
                      if (_sending && i == _messages.length) {
                        return _TypingBubble(c: c);
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: KaraErrorBanner(message: _error!, onRetry: () => _send()),
                      );
                    },
                  ),
          ),
          if (_messages.length <= 2 && !_loading)
            Padding(
              padding: const EdgeInsets.fromLTRB(0, 4, 0, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
                    child: Row(
                      children: [
                        Icon(Icons.bolt_rounded, size: 14, color: c.primary),
                        const SizedBox(width: 4),
                        Text(
                          'پیشنهادهای سریع',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontFamilyFallback: const ['Shabnam'],
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 38,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _suggestions.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (context, i) => InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _send(_suggestions[i]),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: c.primary.withValues(alpha: 0.35)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.auto_awesome_rounded, size: 13, color: c.primary),
                              const SizedBox(width: 6),
                              Text(
                                _suggestions[i],
                                style: TextStyle(
                                  fontFamily: 'Poppins',
                                  fontFamilyFallback: const ['Shabnam'],
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ).animate().fadeIn(delay: (i * 45).ms, duration: 220.ms).slideX(begin: 0.06, end: 0),
                    ),
                  ),
                ],
              ),
            ),
          _Composer(
            controller: _controller,
            sending: _sending,
            uploading: _uploading,
            hasAttachment: _attachmentUrl != null && _attachmentUrl!.isNotEmpty,
            onAttach: _pickAttachment,
            onSend: _send,
          ),
        ],
      ),
    );
  }
}

enum _Role { user, assistant }

class _Msg {
  final _Role role;
  final String text;
  final bool escalate;
  const _Msg({required this.role, required this.text, this.escalate = false});
}

class _TypingBubble extends StatelessWidget {
  final KaraColors c;
  const _TypingBubble({required this.c});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.fromLTRB(14, 11, 12, 11),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [c.card, c.primary.withValues(alpha: 0.08)],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(18),
            topLeft: Radius.circular(18),
            bottomRight: Radius.circular(5),
            bottomLeft: Radius.circular(18),
          ),
          border: Border.all(color: c.primary.withValues(alpha: 0.35)),
          boxShadow: [
            BoxShadow(color: c.primary.withValues(alpha: 0.12), blurRadius: 14, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                gradient: c.primaryGradient,
                borderRadius: BorderRadius.circular(9),
              ),
              child: const Icon(Icons.auto_awesome_rounded, size: 15, color: Colors.white),
            ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scaleXY(begin: 0.9, end: 1.08, duration: 700.ms),
            const SizedBox(width: 10),
            Text(
              'دستیار کارا در حال نوشتن',
              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textPrimary),
            ),
            const SizedBox(width: 6),
            ...List.generate(3, (idx) => Container(
              width: 6.5,
              height: 6.5,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
            ).animate(onPlay: (ctrl) => ctrl.repeat(reverse: true)).scaleXY(
              begin: 0.55,
              end: 1.15,
              delay: (idx * 160).ms,
              duration: 500.ms,
            )),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.08, end: 0);
  }
}

class _Bubble extends StatelessWidget {
  final _Msg msg;
  final VoidCallback? onEscalate;
  const _Bubble({required this.msg, this.onEscalate});

  Widget _formattedText(String raw, KaraColors c, bool mine) {
    final cleaned = raw.replaceAll('**', '').replaceAll('__', '').trim();
    if (mine) {
      return Text(
        cleaned,
        style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.75, fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam']),
      );
    }
    final lines = cleaned.split('\n');
    final widgets = <Widget>[];
    for (final line in lines) {
      final t = line.trim();
      if (t.isEmpty) {
        widgets.add(const SizedBox(height: 6));
        continue;
      }
      final isBullet = t.startsWith('- ') || t.startsWith('• ') || t.startsWith('* ');
      final isNumbered = RegExp(r'^[0-9۰-۹]+[\.\)]\s+').hasMatch(t);
      if (isBullet || isNumbered) {
        final content = isBullet ? t.substring(2).trim() : t;
        widgets.add(
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 5),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isBullet)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 7, left: 7),
                    decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                  ),
                Expanded(
                  child: Text(
                    content,
                    style: TextStyle(color: c.textPrimary, fontSize: 12.5, height: 1.65, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  ),
                ),
              ],
            ),
          ),
        );
      } else {
        final isHeader = t.endsWith(':') && t.length <= 60;
        widgets.add(
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              t,
              style: TextStyle(
                color: isHeader ? c.primary : c.textPrimary,
                fontSize: isHeader ? 13 : 13,
                fontWeight: isHeader ? FontWeight.w800 : FontWeight.w500,
                height: 1.7,
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
              ),
            ),
          ),
        );
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final mine = msg.role == _Role.user;
    return Align(
      alignment: mine ? Alignment.centerLeft : Alignment.centerRight,
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Container(
            margin: EdgeInsets.only(bottom: onEscalate != null ? 6 : 10),
            constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.86),
            padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
            decoration: BoxDecoration(
              gradient: mine ? c.primaryGradient : null,
              color: mine ? null : c.card,
              borderRadius: BorderRadius.only(
                topRight: const Radius.circular(18),
                topLeft: const Radius.circular(18),
                bottomRight: Radius.circular(mine ? 18 : 5),
                bottomLeft: Radius.circular(mine ? 5 : 18),
              ),
              border: mine ? null : Border.all(color: c.cardBorder),
              boxShadow: c.shadow,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!mine) ...[
                  Icon(Icons.auto_awesome_rounded, size: 15, color: c.primary),
                  const SizedBox(width: 7),
                ],
                Flexible(
                  child: _formattedText(msg.text, c, mine),
                ),
              ],
            ),
          ),
          if (!mine) ..._buildSmartActions(context, c),
        ],
      ),
    );
  }

  List<Widget> _buildSmartActions(BuildContext context, KaraColors c) {
    final txt = msg.text;
    final actions = <({String label, IconData icon, Color color, VoidCallback onTap, bool primary})>[];

    void goTab(int tabIdx) {
      context.read<AppProvider>().goTab(tabIdx);
      Navigator.of(context).popUntil((r) => r.isFirst);
    }

    if (onEscalate != null || txt.contains('تیکت') || txt.contains('پشتیبانی')) {
      actions.add((
        label: 'ارجاع مستقیم به پشتیبانی انسانی',
        icon: Icons.support_agent_rounded,
        color: const Color(0xFFFF6B00),
        onTap: onEscalate ?? () => Navigator.of(context).pushNamed('/tickets'),
        primary: true,
      ));
    }
    if (txt.contains('کیف‌پول') || txt.contains('کیف پول') || txt.contains('موجودی') || txt.contains('شارژ')) {
      actions.add((label: 'رفتن به کیف‌پول', icon: Icons.account_balance_wallet_rounded, color: const Color(0xFF10B981), onTap: () => goTab(2), primary: false));
    }
    if (txt.contains('سرویس') || txt.contains('قندشکن') || txt.contains('کانفیگ') || txt.contains('پلن')) {
      actions.add((label: 'مشاهده سرویس‌ها', icon: Icons.shield_rounded, color: const Color(0xFF3B82F6), onTap: () => goTab(1), primary: false));
    }
    if (txt.contains('آگهی')) {
      actions.add((label: 'بخش آگهی‌ها', icon: Icons.storefront_rounded, color: const Color(0xFFF59E0B), onTap: () => goTab(3), primary: false));
    }
    if (txt.contains('اقامتگاه') || txt.contains('ویلا') || txt.contains('رزرو')) {
      actions.add((label: 'رزرو اقامتگاه', icon: Icons.villa_rounded, color: const Color(0xFFEC4899), onTap: () => Navigator.of(context).pushNamed('/stay'), primary: false));
    }
    if (txt.contains('فروشگاه')) {
      actions.add((label: 'فروشگاه کارا', icon: Icons.shopping_bag_rounded, color: const Color(0xFFEF4056), onTap: () => Navigator.of(context).pushNamed('/shop'), primary: false));
    }
    if (txt.contains('مولتی‌مدیا') || txt.contains('ویدیو') || txt.contains('کلیپ')) {
      actions.add((label: 'بخش مولتی‌مدیا', icon: Icons.movie_creation_rounded, color: const Color(0xFF8B5CF6), onTap: () => Navigator.of(context).pushNamed('/media'), primary: false));
    }

    if (actions.isEmpty) return const [];

    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          children: actions.asMap().entries.map((entry) {
            final idx = entry.key;
            final a = entry.value;
            return Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: a.onTap,
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: a.primary ? 14 : 11, vertical: a.primary ? 10 : 8),
                  decoration: BoxDecoration(
                    gradient: a.primary
                        ? const LinearGradient(
                            colors: [Color(0xFFFF7A1A), Color(0xFFEA580C)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          )
                        : LinearGradient(
                            colors: [a.color.withValues(alpha: 0.16), a.color.withValues(alpha: 0.08)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                    borderRadius: BorderRadius.circular(14),
                    border: a.primary ? null : Border.all(color: a.color.withValues(alpha: 0.42)),
                    boxShadow: a.primary
                        ? [
                            BoxShadow(
                              color: const Color(0xFFFF6B00).withValues(alpha: 0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(a.icon, size: a.primary ? 18 : 15, color: a.primary ? Colors.white : a.color),
                      const SizedBox(width: 6),
                      Text(
                        a.label,
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontFamilyFallback: const ['Shabnam'],
                          fontSize: a.primary ? 12 : 11,
                          fontWeight: FontWeight.w800,
                          color: a.primary ? Colors.white : a.color,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_left_rounded, size: 15, color: a.primary ? Colors.white70 : a.color),
                    ],
                  ),
                ),
              ),
            ).animate().fadeIn(delay: (idx * 55).ms, duration: 240.ms).slideY(begin: 0.12, end: 0, curve: Curves.easeOutBack);
          }).toList(),
        ),
      ),
    ];
  }
}

class _Composer extends StatelessWidget {
  final TextEditingController controller;
  final bool sending;
  final bool uploading;
  final bool hasAttachment;
  final VoidCallback onAttach;
  final void Function([String?]) onSend;

  const _Composer({
    required this.controller,
    required this.sending,
    this.uploading = false,
    this.hasAttachment = false,
    required this.onAttach,
    required this.onSend,
  });

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.cardBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
              width: 48,
              height: 48,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: (sending || uploading) ? null : onAttach,
                child: Container(
                  decoration: BoxDecoration(
                    color: (hasAttachment ? c.success : c.primary).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: (hasAttachment ? c.success : c.cardBorder),
                      width: hasAttachment ? 1.4 : 1,
                    ),
                  ),
                  child: Center(
                    child: uploading
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                        : Icon(
                            hasAttachment ? Icons.check_circle_rounded : Icons.attach_file_rounded,
                            color: hasAttachment ? c.success : c.textSecondary,
                            size: 20,
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 5,
                textInputAction: TextInputAction.send,
                onSubmitted: (v) => onSend(),
                style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                decoration: InputDecoration(
                  hintText: hasAttachment ? 'توضیح فایل پیوست را بنویسید…' : 'پیام خود را بنویسید…',
                  hintStyle: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam']),
                  prefixIcon: Icon(Icons.chat_bubble_outline_rounded, size: 18, color: c.textSecondary),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 50,
              height: 50,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(16),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: sending ? null : () => onSend(),
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: c.primaryGradient,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: sending
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white),
                          )
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 21),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
