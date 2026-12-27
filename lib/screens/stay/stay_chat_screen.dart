import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import 'stay_data.dart';

class StayChatScreen extends StatefulWidget {
  final String threadId;
  final Map<String, dynamic> threadMeta;
  final List<Map<String, dynamic>> initialMessages;

  const StayChatScreen({
    super.key,
    required this.threadId,
    required this.threadMeta,
    this.initialMessages = const [],
  });

  @override
  State<StayChatScreen> createState() => _StayChatScreenState();
}

class _StayChatScreenState extends State<StayChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  List<Map<String, dynamic>> _messages = [];
  bool _sending = false;
  bool _uploading = false;
  Timer? _poll;

  static const _quickReplies = [
    'سلام، این تاریخ خالیه؟',
    'امکان تخفیف برای چند شب هست؟',
    'پارکینگ اختصاصی داره؟',
    'ساعت تحویل منعطفه؟',
  ];

  @override
  void initState() {
    super.initState();
    _messages = List<Map<String, dynamic>>.from(widget.initialMessages);
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 6), (_) => _refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent + 80,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Future<void> _refresh() async {
    try {
      final api = context.read<AppProvider>().api;
      final res = await api.getStayChatMessages(widget.threadId);
      final list = res['messages'];
      if (!mounted || list is! List) return;
      final parsed = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      if (parsed.length != _messages.length) {
        setState(() => _messages = parsed);
        _scrollBottom();
      }
    } catch (_) {}
  }

  Future<void> _send({String? overrideText, String attachmentUrl = ''}) async {
    final text = (overrideText ?? _ctrl.text).trim();
    if ((text.isEmpty && attachmentUrl.isEmpty) || _sending) return;
    if (overrideText == null) _ctrl.clear();
    setState(() => _sending = true);
    try {
      final api = context.read<AppProvider>().api;
      final res = await api.sendStayChatMessage(
        widget.threadId,
        text: text,
        attachmentUrl: attachmentUrl,
      );
      final msg = res['message'];
      if (!mounted) return;
      if (msg is Map) {
        setState(() => _messages.add(Map<String, dynamic>.from(msg)));
        _scrollBottom();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ارسال پیام انجام نشد. دوباره تلاش کنید.')),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAndSendImage() async {
    final picker = ImagePicker();
    final x = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1280, imageQuality: 78);
    if (x == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final api = context.read<AppProvider>().api;
      final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
      final url = '${res['url'] ?? ''}';
      if (url.isNotEmpty) {
        await _send(overrideText: '', attachmentUrl: url);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('آپلود تصویر ناموفق بود.')),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _openImage(String url) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => GestureDetector(
        onTap: () => Navigator.pop(ctx),
        child: Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              Center(
                child: InteractiveViewer(
                  child: CachedNetworkImage(imageUrl: url, fit: BoxFit.contain),
                ),
              ),
              Positioned(
                top: 40,
                right: 16,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final peerId = int.tryParse('${widget.threadMeta['peer_id'] ?? 0}') ?? 0;
    final title = '${widget.threadMeta['ad_title'] ?? widget.threadMeta['title'] ?? 'اقامتگاه'}';
    final peer = '${widget.threadMeta['peer_name'] ?? 'میزبان کارا'}';
    final image = '${widget.threadMeta['ad_image'] ?? widget.threadMeta['image'] ?? ''}';
    final price = num.tryParse('${widget.threadMeta['ad_price'] ?? widget.threadMeta['price'] ?? 0}') ?? 0;

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: c.primary.withValues(alpha: 0.14),
              child: Icon(Icons.home_work_rounded, color: c.primary, size: 18),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(peer, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  Text('پاسخگویی مستقیم درباره اقامتگاه',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                ],
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // Pinned stay header
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 6),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: c.cardBorder),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: image.isNotEmpty
                        ? CachedNetworkImage(imageUrl: image, fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(color: c.surface, child: Icon(Icons.villa_rounded, color: c.textSecondary)))
                        : Container(color: c.surface, child: Icon(Icons.villa_rounded, color: c.textSecondary)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                      if (price > 0)
                        Text('شبی ${stayToman(price)}',
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.primary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Safety tip
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: c.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 15, color: c.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('برای حفظ ضمانت تحویل کارا، رزرو و پرداخت را فقط داخل اپلیکیشن انجام دهید.',
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, color: c.textSecondary)),
                ),
              ],
            ),
          ),
          // Messages
          Expanded(
            child: _messages.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.forum_outlined, size: 48, color: c.textSecondary.withValues(alpha: 0.5)),
                          const SizedBox(height: 10),
                          Text('هنوز پیامی ارسال نشده است.\nاز پیام‌های آماده پایین شروع کنید!',
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, height: 1.6, color: c.textSecondary)),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scroll,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: _messages.length,
                    itemBuilder: (_, i) {
                      final m = _messages[i];
                      final senderId = int.tryParse('${m['sender_id'] ?? 0}') ?? 0;
                      final isMe = peerId > 0 ? senderId != peerId : senderId > 0;
                      final text = '${m['text'] ?? ''}';
                      final img = '${m['attachment_url'] ?? ''}';
                      final time = '${m['created_jalali'] ?? ''}';
                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.76),
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.fromLTRB(12, 9, 12, 7),
                          decoration: BoxDecoration(
                            color: isMe ? c.primary : c.card,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(16),
                              topRight: const Radius.circular(16),
                              bottomLeft: Radius.circular(isMe ? 16 : 4),
                              bottomRight: Radius.circular(isMe ? 4 : 16),
                            ),
                            border: isMe ? null : Border.all(color: c.cardBorder),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (img.isNotEmpty) ...[
                                GestureDetector(
                                  onTap: () => _openImage(img),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: CachedNetworkImage(
                                      imageUrl: img,
                                      width: 210,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                                if (text.isNotEmpty) const SizedBox(height: 6),
                              ],
                              if (text.isNotEmpty)
                                Text(text,
                                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, height: 1.5, color: isMe ? Colors.white : c.textPrimary)),
                              const SizedBox(height: 4),
                              Text(time,
                                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: isMe ? Colors.white70 : c.textSecondary)),
                            ],
                          ),
                        ).animate().fadeIn(duration: 180.ms).slideY(begin: 0.08, end: 0),
                      );
                    },
                  ),
          ),
          // Quick replies
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: _quickReplies.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) => ActionChip(
                onPressed: () => _send(overrideText: _quickReplies[i]),
                backgroundColor: c.card,
                side: BorderSide(color: c.cardBorder),
                label: Text(_quickReplies[i],
                    style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textPrimary)),
              ),
            ),
          ),
          // Input bar
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              decoration: BoxDecoration(
                color: c.surface,
                border: Border(top: BorderSide(color: c.cardBorder)),
              ),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _uploading ? null : _pickAndSendImage,
                    icon: _uploading
                        ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: c.primary))
                        : Icon(Icons.photo_library_outlined, color: c.primary),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textPrimary),
                      decoration: InputDecoration(
                        hintText: 'پیام خود را بنویسید...',
                        hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                        filled: true,
                        fillColor: c.card,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: c.cardBorder)),
                        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: c.cardBorder)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: _sending ? null : () => _send(),
                    style: FilledButton.styleFrom(
                      backgroundColor: c.primary,
                      shape: const CircleBorder(),
                      minimumSize: const Size(44, 44),
                      padding: EdgeInsets.zero,
                    ),
                    child: _sending
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.send_rounded, color: Colors.white, size: 19),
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
