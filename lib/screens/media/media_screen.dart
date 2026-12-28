import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// Instagram-inspired Multimedia Feed for KARA users:
/// - Story-ring horizontal category filter bar
/// - Feed-style video cards with cover thumbnail, play badge, duration,
///   Like / Bookmark / Share actions, and full formatted caption
class MediaScreen extends StatefulWidget {
  const MediaScreen({super.key});

  @override
  State<MediaScreen> createState() => _MediaScreenState();
}

class _MediaScreenState extends State<MediaScreen> {
  static const _igGrad = [Color(0xFF833AB4), Color(0xFFFD1D1D), Color(0xFFFCB045)];
  static const _igPink = Color(0xFFE1306C);

  bool _loading = true;
  bool _hasSub = false;
  int _monthlyPrice = 0;
  String _selectedCat = 'all';
  String _query = '';
  final Set<String> _liked = {};
  final Set<String> _saved = {};

  List<Map<String, dynamic>> _cats = [];
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _plans = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _resolveUrl(String raw) {
    final u = raw.trim();
    if (u.isEmpty) return '';
    if (u.startsWith('http://') || u.startsWith('https://')) return u;
    final base = context.read<AppProvider>().api.baseUrl.replaceAll(RegExp(r'/+$'), '');
    return u.startsWith('/') ? '$base$u' : '$base/$u';
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final api = context.read<AppProvider>().api;
      final cRes = await api.get('/api/media/categories');
      final iRes = await api.get('/api/media/items');
      if (!mounted) return;
      final rawCats = (cRes['items'] as List?) ?? (cRes['categories'] as List?) ?? const [];
      final rawItems = (iRes['items'] as List?) ?? const [];
      final rawPlans = (cRes['plans'] as List?) ?? const [];
      setState(() {
        _cats = rawCats.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _items = rawItems.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _plans = rawPlans.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
        _hasSub = cRes['global_free'] == true || cRes['global_subscribed'] == true || cRes['subscribed'] == true || iRes['subscribed'] == true;
        _monthlyPrice = int.tryParse('${cRes['monthly_price'] ?? 0}') ?? 0;
      });
    } catch (_) {
      if (mounted) karaToast(context, 'خطا در بارگذاری مولتی‌مدیا', error: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _catTitle(String id) {
    final hit = _cats.where((c) => '${c['id']}' == id);
    return hit.isNotEmpty ? '${hit.first['title'] ?? 'مولتی‌مدیا'}' : 'مولتی‌مدیا';
  }

  Future<void> _openVideo(Map<String, dynamic> it) async {
    final free = it['is_free'] == true;
    if (!free && !_hasSub) {
      karaToast(context, 'برای مشاهده این ویدیو اشتراک مولتی‌مدیا لازم است.', error: true);
      return;
    }
    final url = _resolveUrl('${it['url'] ?? ''}');
    if (url.isEmpty) return;
    final uri = Uri.tryParse(url);
    if (uri != null) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Color _hex(String raw, Color fallback) {
    final s = raw.replaceAll('#', '').trim();
    if (s.length == 6) {
      final v = int.tryParse('FF$s', radix: 16);
      if (v != null) return Color(v);
    }
    return fallback;
  }

  Future<void> _subscribe({String? planId}) async {
    try {
      await context.read<AppProvider>().api.post('/api/media/subscribe', {
        if (planId != null && planId.isNotEmpty) 'plan_id': planId,
      });
      if (mounted) {
        HapticFeedback.heavyImpact();
        karaToast(context, 'اشتراک ویژه مولتی‌مدیا با موفقیت فعال شد!');
      }
      await _load();
    } catch (_) {
      if (mounted) karaToast(context, 'موجودی کیف‌پول کافی نیست یا خطا رخ داد. ابتدا کیف‌پول را شارژ کنید.', error: true);
    }
  }

  void _openPlansSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.82),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
        decoration: const BoxDecoration(
          color: Color(0xFF0B1120),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)))),
            const SizedBox(height: 14),
            const Text('انتخاب اشتراک مولتی‌مدیا کارا', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 16, fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text('پرداخت آنی از کیف‌پول کارا و فعال‌سازی لحظه‌ای', textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.65), fontSize: 11)),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _plans.length,
                itemBuilder: (_, i) {
                  final p = _plans[i];
                  final col1 = _hex('${p['color'] ?? '#833AB4'}', const Color(0xFF833AB4));
                  final col2 = _hex('${p['color2'] ?? '#E1306C'}', _igPink);
                  final feats = (p['features'] is List) ? (p['features'] as List).map((e) => '$e').toList() : <String>[];
                  final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
                  final days = int.tryParse('${p['duration_days'] ?? 30}') ?? 30;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [col1, col2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [BoxShadow(color: col2.withValues(alpha: 0.32), blurRadius: 16, offset: const Offset(0, 6))],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if ('${p['badge'] ?? ''}'.trim().isNotEmpty)
                                    Container(
                                      margin: const EdgeInsets.only(bottom: 4),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(99)),
                                      child: Text('${p['badge']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                                    ),
                                  Text('${p['title']}', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15, fontWeight: FontWeight.w900)),
                                  Text('${faFormatInt(days)} روز دسترسی نامحدود', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.85), fontSize: 10.8)),
                                ],
                              ),
                            ),
                            Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w900)),
                          ],
                        ),
                        if (feats.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          ...feats.map((f) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    const Icon(Icons.check_circle_rounded, color: Colors.white, size: 14),
                                    const SizedBox(width: 6),
                                    Expanded(child: Text(f, style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.94), fontSize: 11.2))),
                                  ],
                                ),
                              )),
                        ],
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.pop(ctx);
                            _subscribe(planId: '${p['id']}');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: col1,
                            elevation: 0,
                            minimumSize: const Size.fromHeight(44),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                          ),
                          child: const Text('خرید آنی با کیف‌پول کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final filtered = _items.where((it) {
      final catOk = _selectedCat == 'all' || '${it['category_id']}' == _selectedCat;
      final q = _query.trim();
      final qOk = q.isEmpty || '${it['title'] ?? ''}'.contains(q) || '${it['desc'] ?? ''}'.contains(q);
      return catOk && qOk;
    }).toList();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          backgroundColor: c.card,
          elevation: 0,
          centerTitle: true,
          title: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.play_circle_fill_rounded, color: _igPink, size: 22),
              SizedBox(width: 6),
              Text('مولتی‌مدیا کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 16, fontWeight: FontWeight.w900)),
            ],
          ),
          actions: [
            IconButton(onPressed: _load, icon: Icon(Icons.refresh_rounded, color: c.primary)),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: _load,
          color: _igPink,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 36),
            children: [
              // Instagram Story-Style Category Bar
              Container(
                color: c.card,
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
                child: SizedBox(
                  height: 92,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    children: [
                      _storyCircle(c, 'همه', Icons.grid_view_rounded, _selectedCat == 'all', () => setState(() => _selectedCat = 'all')),
                      ..._cats.map((cat) {
                        final id = '${cat['id']}';
                        return _storyCircle(c, '${cat['title']}', Icons.video_collection_rounded, _selectedCat == id, () => setState(() => _selectedCat = id));
                      }),
                    ],
                  ),
                ),
              ),
              Divider(height: 1, color: c.cardBorder),

              // Search bar
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _query = v),
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.5, color: c.textPrimary),
                  decoration: InputDecoration(
                    hintText: 'جستجو در ویدیوها و کپشن‌ها...',
                    hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 12, color: c.textSecondary),
                    prefixIcon: const Icon(Icons.search_rounded, color: _igPink, size: 20),
                    filled: true,
                    fillColor: c.card,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
                  ),
                ),
              ),

              if (!_hasSub && (_plans.isNotEmpty || _monthlyPrice > 0))
                Container(
                  margin: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(colors: _igGrad),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('اشتراک ویژه مولتی‌مدیا', style: TextStyle(fontFamily: 'Shabnam', color: Colors.white, fontSize: 13, fontWeight: FontWeight.w900)),
                            Text(
                              _plans.isNotEmpty ? '${faFormatInt(_plans.length)} پلن متنوع با فعال‌سازی آنی' : '${faFormatInt(_monthlyPrice)} تومان / ماهانه',
                              style: TextStyle(fontFamily: 'Shabnam', color: Colors.white.withValues(alpha: 0.9), fontSize: 10.5),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: _plans.isNotEmpty ? _openPlansSheet : () => _subscribe(),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF833AB4), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                        child: Text(_plans.isNotEmpty ? 'مشاهده پلن‌ها' : 'فعال‌سازی', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),

              if (_loading)
                const Padding(padding: EdgeInsets.all(48), child: Center(child: CircularProgressIndicator(color: _igPink)))
              else if (filtered.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: KaraEmpty(icon: Icons.play_circle_outline_rounded, title: 'ویدیویی موجود نیست', message: 'به‌زودی ویدیوهای جدید در این دسته‌بندی منتشر می‌شود.'),
                )
              else
                ...filtered.map((it) => _feedCard(c, it)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _storyCircle(KaraColors c, String label, IconData icon, bool sel, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        width: 72,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(2.8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: sel
                    ? const LinearGradient(colors: _igGrad, begin: Alignment.topRight, end: Alignment.bottomLeft)
                    : LinearGradient(colors: [c.cardBorder, c.cardBorder]),
              ),
              child: Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.surface,
                  border: Border.all(color: c.card, width: 2),
                ),
                child: Icon(icon, color: sel ? _igPink : c.textSecondary, size: 24),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? c.textPrimary : c.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feedCard(KaraColors c, Map<String, dynamic> it) {
    final id = '${it['id']}';
    final liked = _liked.contains(id);
    final saved = _saved.contains(id);
    final free = it['is_free'] == true;
    final thumb = _resolveUrl('${it['thumb_url'] ?? ''}');
    final duration = '${it['duration'] ?? ''}'.trim();
    final caption = '${it['desc'] ?? ''}'.trim();

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Post header (Instagram style)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(shape: BoxShape.circle, gradient: LinearGradient(colors: _igGrad)),
                  child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 20),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${it['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      Text(_catTitle('${it['category_id']}'), style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (free ? const Color(0xFF10B981) : const Color(0xFFF59E0B)).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: Text(
                    free ? 'رایگان' : 'VIP',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w800, color: free ? const Color(0xFF10B981) : const Color(0xFFD97706)),
                  ),
                ),
              ],
            ),
          ),

          // Video Preview Area
          GestureDetector(
            onTap: () => _openVideo(it),
            child: Container(
              height: 215,
              color: const Color(0xFF0F172A),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (thumb.isNotEmpty)
                    Image.network(thumb, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                  Container(color: Colors.black.withValues(alpha: 0.25)),
                  Center(
                    child: Container(
                      width: 62,
                      height: 62,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(colors: _igGrad),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.4), blurRadius: 16)],
                      ),
                      child: Icon(
                        (!free && !_hasSub) ? Icons.lock_rounded : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  if (duration.isNotEmpty)
                    Positioned(
                      bottom: 10,
                      left: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.72), borderRadius: BorderRadius.circular(7)),
                        child: Text(duration, style: const TextStyle(fontFamily: 'Poppins', color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700)),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Action Bar (Like / Share / Bookmark)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: Row(
              children: [
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() => liked ? _liked.remove(id) : _liked.add(id));
                  },
                  icon: Icon(liked ? Icons.favorite_rounded : Icons.favorite_border_rounded, color: liked ? const Color(0xFFEF4444) : c.textPrimary),
                ),
                IconButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _resolveUrl('${it['url'] ?? ''}')));
                    karaToast(context, 'لینک ویدیو کپی شد.');
                  },
                  icon: Icon(Icons.share_outlined, color: c.textPrimary),
                ),
                const Spacer(),
                IconButton(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    setState(() => saved ? _saved.remove(id) : _saved.add(id));
                  },
                  icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded, color: saved ? _igPink : c.textPrimary),
                ),
              ],
            ),
          ),

          // Caption
          if (caption.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Text(
                caption,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, height: 1.55, color: c.textPrimary),
              ),
            ),
        ],
      ),
    );
  }
}
