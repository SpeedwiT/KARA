import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import 'divar_ad_detail.dart';
import 'divar_ad_wizard.dart';
import 'divar_chat_screen.dart';
import 'divar_data.dart';

class ClassifiedsScreen extends StatefulWidget {
  const ClassifiedsScreen({super.key});

  @override
  State<ClassifiedsScreen> createState() => _ClassifiedsScreenState();
}

class _ClassifiedsScreenState extends State<ClassifiedsScreen> {
  int _tab = 0; // 0: آگهی‌ها, 1: نشان‌ها, 2: (wizard button), 3: چت و تماس, 4: دیوار من
  final _searchCtrl = TextEditingController();
  String _selectedCity = '';
  String _selectedCategory = '';
  bool _loading = true;
  List<Map<String, dynamic>> _ads = [];
  List<Map<String, dynamic>> _favorites = [];
  List<Map<String, dynamic>> _chats = [];
  List<Map<String, dynamic>> _myAds = [];

  @override
  void initState() {
    super.initState();
    _loadFeed();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFeed() async {
    setState(() => _loading = true);
    try {
      final res = await context.read<AppProvider>().api.getClassifieds(
        category: _selectedCategory.isEmpty ? null : _selectedCategory,
        query: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
        city: _selectedCity.isEmpty ? null : _selectedCity,
      );
      if (!mounted) return;
      setState(() {
        _ads = _list(res['items']);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadFavorites() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.getClassifiedFavorites();
      if (mounted) setState(() => _favorites = _list(res['items']));
    } catch (_) {}
  }

  Future<void> _loadChats() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.getClassifiedChats();
      if (mounted) setState(() => _chats = _list(res['items']));
    } catch (_) {}
  }

  Future<void> _loadMyAds() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) return;
    try {
      final res = await app.api.get('/api/classifieds?mine=true');
      if (mounted) setState(() => _myAds = _list(res['items']));
    } catch (_) {}
  }

  List<Map<String, dynamic>> _list(dynamic raw) {
    if (raw is! List) return [];
    return raw.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<void> _openWizard() async {
    final app = context.read<AppProvider>();
    if (!app.isLoggedIn || app.isGuest) {
      karaToast(context, 'برای ثبت آگهی ابتدا وارد حساب کاربری شوید.', error: true);
      return;
    }
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const DivarAdWizardScreen()),
    );
    if (created == true && mounted) {
      _loadFeed();
      _loadMyAds();
    }
  }

  void _openCitySheet() {
    final c = KaraColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.65),
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
        decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 44, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
            const SizedBox(height: 14),
            Text('انتخاب موقعیت مکانی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(
                    leading: Icon(Icons.public_rounded, color: _selectedCity.isEmpty ? c.danger : c.textSecondary),
                    title: Text('همه شهرهای ایران', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: _selectedCity.isEmpty ? FontWeight.w800 : FontWeight.w600, color: _selectedCity.isEmpty ? c.danger : c.textPrimary)),
                    onTap: () {
                      Navigator.pop(ctx);
                      setState(() => _selectedCity = '');
                      _loadFeed();
                    },
                  ),
                  const Divider(height: 1),
                  ...kDivarCities.map((ct) {
                    final sel = _selectedCity == ct.name;
                    return ListTile(
                      leading: Icon(Icons.location_on_outlined, color: sel ? c.danger : c.textSecondary),
                      title: Text(ct.name, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? c.danger : c.textPrimary)),
                      subtitle: Text(ct.province, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary)),
                      onTap: () {
                        Navigator.pop(ctx);
                        setState(() => _selectedCity = ct.name);
                        _loadFeed();
                      },
                    );
                  }),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openDetail(Map<String, dynamic> ad) {
    final id = int.tryParse('${ad['id']}') ?? 0;
    if (id == 0) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => DivarAdDetailScreen(adId: id, initialAd: ad)),
    ).then((_) {
      if (_tab == 1) _loadFavorites();
      if (_tab == 4) _loadMyAds();
    });
  }

  void _switchTab(int t) {
    if (t == 2) {
      _openWizard();
      return;
    }
    setState(() => _tab = t);
    if (t == 0) _loadFeed();
    if (t == 1) _loadFavorites();
    if (t == 3) _loadChats();
    if (t == 4) _loadMyAds();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final unreadChats = _chats.fold<int>(0, (sum, ch) => sum + (int.tryParse('${ch['unread'] ?? 0}') ?? 0));

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _tab == 0
              ? _buildFeedTab(c)
              : (_tab == 1
                  ? _buildFavoritesTab(c)
                  : (_tab == 3 ? _buildChatsTab(c) : _buildMyAdsTab(c))),
        ),
      ),
      // Dedicated Divar-style bottom dock
      bottomNavigationBar: Container(
        height: 66,
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(top: BorderSide(color: c.cardBorder)),
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 12, offset: const Offset(0, -3))],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              _dockItem(c, idx: 0, icon: Icons.home_rounded, label: 'آگهی‌ها'),
              _dockItem(c, idx: 1, icon: Icons.bookmark_border_rounded, activeIcon: Icons.bookmark_rounded, label: 'نشان‌ها'),
              _dockItem(c, idx: 2, icon: Icons.add_circle_outline_rounded, label: 'ثبت آگهی', accent: true),
              _dockItem(c, idx: 3, icon: Icons.chat_bubble_outline_rounded, activeIcon: Icons.chat_bubble_rounded, label: 'چت و تماس', badge: unreadChats),
              _dockItem(c, idx: 4, icon: Icons.person_outline_rounded, activeIcon: Icons.person_rounded, label: 'دیوار من'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dockItem(KaraColors c, {required int idx, required IconData icon, IconData? activeIcon, required String label, bool accent = false, int badge = 0}) {
    final sel = _tab == idx;
    final col = accent ? c.danger : (sel ? c.danger : c.textSecondary);
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _switchTab(idx),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(sel ? (activeIcon ?? icon) : icon, color: col, size: accent ? 26 : 22),
                if (badge > 0)
                  Positioned(
                    top: -4,
                    left: -6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(99)),
                      child: Text(faFormatInt(badge), style: const TextStyle(color: Colors.white, fontSize: 8.5, fontWeight: FontWeight.w800)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: 'Poppins',
                fontFamilyFallback: const ['Shabnam'],
                fontSize: 10,
                fontWeight: sel || accent ? FontWeight.w800 : FontWeight.w600,
                color: col,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFeedTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return RefreshIndicator(
      key: const ValueKey('divar_feed'),
      onRefresh: _loadFeed,
      color: c.danger,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        slivers: [
          // Search Bar + Location Selector
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Column(
                children: [
                  Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: c.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.search_rounded, color: c.textSecondary, size: 21),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onSubmitted: (_) => _loadFeed(),
                            style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, color: c.textPrimary),
                            decoration: InputDecoration(
                              hintText: 'جستجو در همهٔ آگهی‌ها',
                              hintStyle: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, color: c.textSecondary),
                              border: InputBorder.none,
                              isDense: true,
                            ),
                          ),
                        ),
                        if (_searchCtrl.text.isNotEmpty)
                          IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              _loadFeed();
                            },
                            icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                            constraints: const BoxConstraints(),
                            padding: EdgeInsets.zero,
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: _openCitySheet,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.location_on_outlined, size: 17, color: c.danger),
                        const SizedBox(width: 4),
                        Text(
                          'موقعیت: ',
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary),
                        ),
                        Text(
                          _selectedCity.isEmpty ? 'همه شهرها' : _selectedCity,
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.danger),
                        ),
                        Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: c.danger),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // 10-Category Dual-tone Grid
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: kDivarCategories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 6,
                  childAspectRatio: 0.96,
                ),
                itemBuilder: (_, i) {
                  final cat = kDivarCategories[i];
                  final sel = _selectedCategory == cat.id;
                  return GestureDetector(
                    onTap: () {
                      setState(() => _selectedCategory = sel ? '' : cat.id);
                      _loadFeed();
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                      decoration: BoxDecoration(
                        color: sel ? cat.color.withValues(alpha: 0.14) : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: sel ? Border.all(color: cat.color.withValues(alpha: 0.5)) : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: cat.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(cat.icon, color: cat.color, size: 22),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            cat.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontFamilyFallback: const ['Shabnam'],
                              fontSize: 10,
                              fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                              color: sel ? cat.color : c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // Divider
          SliverToBoxAdapter(child: Divider(height: 1, color: c.cardBorder)),
          if (_loading)
            const SliverFillRemaining(child: Center(child: CircularProgressIndicator()))
          else if (_ads.isEmpty)
            const SliverFillRemaining(
              child: KaraEmpty(icon: Icons.search_off_rounded, title: 'آگهی‌ای پیدا نشد', message: 'فیلترها یا موقعیت مکانی را تغییر دهید.'),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (ctx, i) => _DivarAdRowCard(
                  ad: _ads[i],
                  baseUrl: baseUrl,
                  onTap: () => _openDetail(_ads[i]),
                ).animate().fadeIn(delay: (i.clamp(0, 6) * 30).ms, duration: 220.ms).slideY(begin: 0.04, end: 0),
                childCount: _ads.length,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildFavoritesTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return Column(
      key: const ValueKey('divar_favs'),
      children: [
        AppBar(backgroundColor: c.surface, title: const Text('نشان‌های من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)), centerTitle: true, automaticallyImplyLeading: false),
        Expanded(
          child: _favorites.isEmpty
              ? const KaraEmpty(icon: Icons.bookmark_border_rounded, title: 'هنوز آگهی‌ای نشان نکرده‌اید', message: 'با لمس آیکون نشان در صفحه آگهی، آن را اینجا نگه دارید.')
              : ListView.builder(
                  itemCount: _favorites.length,
                  itemBuilder: (_, i) => _DivarAdRowCard(ad: _favorites[i], baseUrl: baseUrl, onTap: () => _openDetail(_favorites[i])),
                ),
        ),
      ],
    );
  }

  Widget _buildChatsTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return Column(
      key: const ValueKey('divar_chats'),
      children: [
        AppBar(backgroundColor: c.surface, title: const Text('چت و تماس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)), centerTitle: true, automaticallyImplyLeading: false),
        Expanded(
          child: _chats.isEmpty
              ? const KaraEmpty(icon: Icons.chat_bubble_outline_rounded, title: 'هنوز گفتگویی ندارید', message: 'از صفحه هر آگهی روی دکمه «چت» بزنید تا گفتگو اینجا نمایش داده شود.')
              : RefreshIndicator(
                  onRefresh: _loadChats,
                  color: c.danger,
                  child: ListView.separated(
                    itemCount: _chats.length,
                    separatorBuilder: (_, __) => Divider(height: 1, color: c.cardBorder),
                    itemBuilder: (_, i) {
                      final ch = _chats[i];
                      final img = resolveAdImageUrl(baseUrl, '${ch['ad_image'] ?? ''}');
                      final unread = int.tryParse('${ch['unread'] ?? 0}') ?? 0;
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            width: 52,
                            height: 52,
                            color: c.card,
                            child: img.isNotEmpty
                                ? Image.network(img, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.chat_rounded, color: c.textSecondary))
                                : Icon(Icons.chat_rounded, color: c.textSecondary),
                          ),
                        ),
                        title: Text('${ch['ad_title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
                        subtitle: Text('${ch['peer_name'] ?? ''} • ${ch['last_message'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, color: c.textSecondary)),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(faDigits('${ch['last_time'] ?? ''}'), style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, color: c.textSecondary)),
                            if (unread > 0) ...[
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(99)),
                                child: Text(faFormatInt(unread), style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800)),
                              ),
                            ],
                          ],
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DivarChatScreen(
                              threadId: '${ch['id']}',
                              adId: int.tryParse('${ch['ad_id']}') ?? 0,
                              adTitle: '${ch['ad_title'] ?? ''}',
                              adPrice: int.tryParse('${ch['ad_price'] ?? 0}') ?? 0,
                              adImage: '${ch['ad_image'] ?? ''}',
                              peerName: '${ch['peer_name'] ?? ''}',
                            ),
                          ),
                        ).then((_) => _loadChats()),
                      );
                    },
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildMyAdsTab(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    return Column(
      key: const ValueKey('divar_mine'),
      children: [
        AppBar(
          backgroundColor: c.surface,
          title: const Text('دیوار من', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800)),
          centerTitle: true,
          automaticallyImplyLeading: false,
          actions: [
            IconButton(onPressed: _openWizard, icon: Icon(Icons.add_rounded, color: c.danger)),
          ],
        ),
        Expanded(
          child: _myAds.isEmpty
              ? KaraEmpty(
                  icon: Icons.storefront_outlined,
                  title: 'هنوز آگهی‌ای ثبت نکرده‌اید',
                  message: 'با دکمه «ثبت آگهی» اولین آگهی خود را در چند ثانیه منتشر کنید.',
                )
              : ListView.builder(
                  itemCount: _myAds.length,
                  itemBuilder: (_, i) => _DivarAdRowCard(ad: _myAds[i], baseUrl: baseUrl, showStatus: true, onTap: () => _openDetail(_myAds[i])),
                ),
        ),
      ],
    );
  }
}

class _DivarAdRowCard extends StatelessWidget {
  final Map<String, dynamic> ad;
  final String baseUrl;
  final bool showStatus;
  final VoidCallback onTap;
  const _DivarAdRowCard({required this.ad, required this.baseUrl, this.showStatus = false, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final imgs = ((ad['images'] as List?) ?? const []).map((e) => resolveAdImageUrl(baseUrl, '$e')).where((e) => e.isNotEmpty).toList();
    final price = num.tryParse('${ad['price'] ?? 0}') ?? 0;
    final city = '${ad['city'] ?? ''}'.trim();
    final timeStr = relativeAdTime('${ad['created_at'] ?? ''}', '${ad['created_jalali'] ?? ''}');
    final st = '${ad['status'] ?? 'approved'}';

    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.cardBorder))),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Details (right side in RTL)
            Expanded(
              child: SizedBox(
                height: 112,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${ad['title'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, height: 1.45, color: c.textPrimary),
                    ),
                    const Spacer(),
                    if (showStatus)
                      Container(
                        margin: const EdgeInsets.only(bottom: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: (st == 'approved' ? c.success : (st == 'rejected' ? c.danger : c.warning)).withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          st == 'approved' ? 'منتشرشده' : (st == 'rejected' ? 'ردشده' : 'در انتظار تأیید'),
                          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 9.5, fontWeight: FontWeight.w800, color: st == 'approved' ? c.success : (st == 'rejected' ? c.danger : c.warning)),
                        ),
                      ),
                    Text(
                      formatAdPriceFa(price),
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textSecondary),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$timeStr${city.isNotEmpty ? ' در $city' : ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: c.textSecondary.withValues(alpha: 0.85)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Thumbnail with camera count badge (left side in RTL)
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 118,
                height: 112,
                color: c.card,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (imgs.isNotEmpty)
                      Hero(
                        tag: 'ad_img_${ad['id']}',
                        child: Image.network(imgs.first, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.storefront_rounded, size: 32, color: c.textSecondary)),
                      )
                    else
                      Icon(Icons.storefront_outlined, size: 34, color: c.textSecondary.withValues(alpha: 0.5)),
                    if (imgs.isNotEmpty)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.6), borderRadius: BorderRadius.circular(6)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.camera_alt_outlined, color: Colors.white, size: 11),
                              const SizedBox(width: 3),
                              Text(faFormatInt(imgs.length), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
