import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import 'divar_data.dart';

class DivarChatScreen extends StatefulWidget {
  final String? threadId;
  final int adId;
  final String adTitle;
  final int adPrice;
  final String adImage;
  final String peerName;
  const DivarChatScreen({
    super.key,
    this.threadId,
    required this.adId,
    required this.adTitle,
    this.adPrice = 0,
    this.adImage = '',
    this.peerName = 'کاربر کارا',
  });

  @override
  State<DivarChatScreen> createState() => _DivarChatScreenState();
}

class _DivarChatScreenState extends State<DivarChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  String? _threadId;
  int _myUserId = 0;
  String _peerName = '';
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  bool _sending = false;
  bool _uploading = false;
  String? _attachmentUrl;
  Timer? _syncTimer;

  static const _quickReplies = [
    'سلام، موجوده؟',
    'آخرش چند؟',
    'امکان بازدید هست؟',
    'شرایط معاوضه دارید؟',
  ];

  @override
  void initState() {
    super.initState();
    _threadId = widget.threadId;
    _peerName = widget.peerName;
    _initChat();
    _syncTimer = Timer.periodic(const Duration(seconds: 3), (_) => _pollMessages());
  }

  @override
  void dispose() {
    _syncTimer?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _pollMessages() async {
    if (!mounted || _loading || _sending || _threadId == null || _threadId!.isEmpty) return;
    try {
      final res = await context.read<AppProvider>().api.getClassifiedChatMessages(_threadId!);
      if (!mounted) return;
      final incoming = ((res['messages'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      final uid = int.tryParse('${res['my_user_id'] ?? 0}') ?? 0;
      if (uid > 0) _myUserId = uid;
      if (incoming.length != _messages.length) {
        setState(() => _messages = incoming);
        _scrollToEnd();
      }
    } catch (_) {}
  }

  Future<void> _initChat() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    try {
      Map<String, dynamic> res;
      if (_threadId != null && _threadId!.isNotEmpty) {
        res = await app.api.getClassifiedChatMessages(_threadId!);
      } else {
        res = await app.api.openClassifiedChat(widget.adId);
      }
      if (!mounted) return;
      final th = (res['thread'] as Map?) ?? const {};
      final uid = int.tryParse('${res['my_user_id'] ?? 0}') ?? 0;
      setState(() {
        if (uid > 0) _myUserId = uid;
        _threadId = '${th['id'] ?? _threadId ?? ''}';
        if ('${th['peer_name'] ?? ''}'.isNotEmpty) _peerName = '${th['peer_name']}';
        _messages = ((res['messages'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
        _loading = false;
      });
      _scrollToEnd();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
        );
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
      if (url.isNotEmpty) karaToast(context, 'تصویر پیوست آماده ارسال است.');
    } catch (_) {
      if (mounted) {
        setState(() => _uploading = false);
        karaToast(context, 'آپلود تصویر ناموفق بود.', error: true);
      }
    }
  }

  Future<void> _send({String? presetText}) async {
    final text = (presetText ?? _ctrl.text).trim();
    final att = _attachmentUrl ?? '';
    if ((text.isEmpty && att.isEmpty) || _sending || _threadId == null || _threadId!.isEmpty) return;
    setState(() => _sending = true);
    try {
      final res = await context.read<AppProvider>().api.sendClassifiedChatMessage(
        _threadId!,
        text: text,
        attachmentUrl: att,
      );
      if (!mounted) return;
      if (presetText == null) _ctrl.clear();
      final msg = res['message'];
      setState(() {
        _attachmentUrl = null;
        if (msg is Map) _messages.add(Map<String, dynamic>.from(msg));
        _sending = false;
      });
      _scrollToEnd();
    } catch (_) {
      if (mounted) {
        setState(() => _sending = false);
        karaToast(context, 'ارسال پیام ناموفق بود.', error: true);
      }
    }
  }

  void _openImageViewer(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Center(
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.0,
            child: Image.network(url, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final app = context.watch<AppProvider>();
    final baseUrl = app.api.baseUrl;

    final adImg = resolveAdImageUrl(baseUrl, widget.adImage);
    final peerInitial = _peerName.trim().isNotEmpty ? _peerName.trim().substring(0, 1) : 'ک';

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: c.danger,
                shape: BoxShape.circle,
              ),
              child: Text(peerInitial, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w800, color: Colors.white)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _peerName.isNotEmpty ? _peerName : 'کاربر کارا',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary),
                  ),
                  Text(
                    'گفتگوی مستقیم درباره آگهی',
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _initChat,
            icon: Icon(Icons.refresh_rounded, color: c.textSecondary),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(62),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: c.card,
              border: Border(top: BorderSide(color: c.cardBorder), bottom: BorderSide(color: c.cardBorder)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 44,
                    height: 44,
                    color: c.surface,
                    child: adImg.isNotEmpty
                        ? Image.network(adImg, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront_rounded, color: c.textSecondary, size: 20))
                        : Icon(Icons.storefront_rounded, color: c.textSecondary, size: 20),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.adTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                      ),
                      Text(
                        formatAdPriceFa(widget.adPrice),
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w700, color: c.primary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Messages area
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: c.primary))
                : ListView(
                    controller: _scroll,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                    children: [
                      // Safety notice banner
                      Container(
                        margin: const EdgeInsets.only(bottom: 14),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.3)),
                        ),
                        child: Text(
                          'برای حفظ امنیت معاملات، لطفاً از ارسال اطلاعات محرمانه و بانکی خودداری کنید و برای هرگونه بیعانه از «پرداخت امن کارا» استفاده نمایید.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.65, color: c.textPrimary),
                        ),
                      ),
                      if (_messages.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 28),
                          child: Column(
                            children: [
                              Icon(Icons.chat_bubble_outline_rounded, size: 42, color: c.textSecondary.withValues(alpha: 0.5)),
                              const SizedBox(height: 8),
                              Text(
                                'گفتگو را با یکی از پیام‌های سریع پایین شروع کنید',
                                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ..._messages.asMap().entries.map((entry) {
                        final i = entry.key;
                        final m = entry.value;
                        final senderId = int.tryParse('${m['sender_id']}') ?? 0;
                        final isMine = m['is_mine'] == true || (_myUserId > 0 && senderId == _myUserId);
                        final attUrl = resolveAdImageUrl(baseUrl, '${m['attachment_url'] ?? ''}');
                        final msgText = '${m['text'] ?? ''}'.trim();

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Align(
                            alignment: isMine ? Alignment.centerLeft : Alignment.centerRight,
                            child: Container(
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              padding: const EdgeInsets.fromLTRB(12, 9, 12, 8),
                              decoration: BoxDecoration(
                                gradient: isMine ? c.primaryGradient : null,
                                color: isMine ? null : c.card,
                                borderRadius: BorderRadius.only(
                                  topLeft: const Radius.circular(18),
                                  topRight: const Radius.circular(18),
                                  bottomLeft: Radius.circular(isMine ? 4 : 18),
                                  bottomRight: Radius.circular(isMine ? 18 : 4),
                                ),
                                border: isMine ? null : Border.all(color: c.cardBorder),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (attUrl.isNotEmpty) ...[
                                    GestureDetector(
                                      onTap: () => _openImageViewer(attUrl),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(attUrl, height: 165, width: 210, fit: BoxFit.cover),
                                      ),
                                    ),
                                    if (msgText.isNotEmpty) const SizedBox(height: 6),
                                  ],
                                  if (msgText.isNotEmpty)
                                    Text(
                                      msgText,
                                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, height: 1.55, color: isMine ? Colors.white : c.textPrimary),
                                    ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        faDigits('${m['created_jalali'] ?? ''}'),
                                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: (isMine ? Colors.white : c.textSecondary).withValues(alpha: 0.75)),
                                      ),
                                      if (isMine) ...[
                                        const SizedBox(width: 4),
                                        Icon(Icons.done_all_rounded, size: 13, color: Colors.white.withValues(alpha: 0.85)),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ).animate().fadeIn(delay: (i.clamp(0, 6) * 24).ms, duration: 200.ms).slideY(begin: 0.05, end: 0);
                      }),
                    ],
                  ),
          ),
          // Quick-reply strip + Safe Pay pill
          Container(
            height: 44,
            padding: const EdgeInsets.symmetric(vertical: 4),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder.withValues(alpha: 0.5)))),
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                GestureDetector(
                  onTap: () => karaToast(context, 'پرداخت امن کارا به‌زودی فعال می‌شود؛ برای اطمینان از تیکت پشتیبانی استفاده کنید.'),
                  child: Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFF2563EB),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.credit_card_rounded, color: Colors.white, size: 15),
                        SizedBox(width: 5),
                        Text('پرداخت امن', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Colors.white)),
                      ],
                    ),
                  ),
                ),
                ..._quickReplies.map((q) => GestureDetector(
                      onTap: () => _send(presetText: q),
                      child: Container(
                        margin: const EdgeInsets.only(left: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Text(q, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w600, color: c.textPrimary)),
                      ),
                    )),
              ],
            ),
          ),
          // Composer
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder))),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_attachmentUrl != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: c.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.primary.withValues(alpha: 0.3)),
                      ),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: Image.network(resolveAdImageUrl(baseUrl, _attachmentUrl!), width: 32, height: 32, fit: BoxFit.cover),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text('تصویر پیوست آماده ارسال', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textPrimary))),
                          IconButton(
                            onPressed: () => setState(() => _attachmentUrl = null),
                            icon: Icon(Icons.close_rounded, color: c.danger, size: 18),
                            constraints: const BoxConstraints(),
                            padding: const EdgeInsets.all(4),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Material(
                          color: c.card,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: _uploading ? null : _pickAttachment,
                            child: Container(
                              decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), border: Border.all(color: c.cardBorder)),
                              child: _uploading
                                  ? Padding(padding: const EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                                  : Icon(Icons.attach_file_rounded, color: c.textSecondary, size: 20),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(15), border: Border.all(color: c.cardBorder)),
                          child: TextField(
                            controller: _ctrl,
                            minLines: 1,
                            maxLines: 4,
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, color: c.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'پیامی بنویسید...',
                              hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 44,
                        height: 44,
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: _sending ? null : () => _send(),
                            child: Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(gradient: c.primaryGradient, borderRadius: BorderRadius.circular(14)),
                              child: _sending
                                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                  : const Icon(Icons.send_rounded, color: Colors.white, size: 19),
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
