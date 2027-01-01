import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_duotone_tile.dart';
import '../../widgets/kara_kit.dart';
import '../stay/iran_locations.dart';
import 'karapay_checkout_sheet.dart';
import 'karapay_addresses_sheet.dart';
import 'karapay_data.dart';
import 'karapay_product_detail.dart';

/// Full Digikala-inspired **کارا پی** (KARA Pay) marketplace experience:
/// - Floating glassmorphic pill bottom dock + detached blue-purple Support FAB
/// - Home with live countdown «شگفت‌انگیز», search capsule, delivery city picker & shortcuts
/// - Two-column accordion Categories
/// - Shopping Cart + full Post/Tipax/Wallet/Card-to-Card Checkout
/// - Support & FAQ tab
/// - «کارا پی من» profile with live order status counters & seller shortcut
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  int _tab = 0; // 0: home, 1: categories, 2: cart, 3: support, 4: profile
  final List<int> _tabHistory = [];
  int _catRailIdx = 0;

  void _switchTab(int idx) {
    if (idx == _tab) return;
    _tabHistory.add(_tab);
    if (_tabHistory.length > 10) _tabHistory.removeAt(0);
    setState(() => _tab = idx);
  }

  void _handleBack() {
    if (_tab == 0 && _searchCtrl.text.trim().isNotEmpty) {
      setState(() => _searchCtrl.clear());
      return;
    }
    if (_tabHistory.isNotEmpty) {
      setState(() => _tab = _tabHistory.removeLast());
    } else if (_tab != 0) {
      setState(() => _tab = 0);
    } else {
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        context.read<AppProvider>().goTab(0);
      }
    }
  }
  final Set<String> _expandedGroups = {};
  final _searchCtrl = TextEditingController();
  String _deliveryCity = 'تهران';

  // Digikala-style smart search filters
  String _sortBy = 'smart'; // smart | price_asc | price_desc | discount | newest | popular
  String _filterCategory = '';
  String _filterBrand = '';
  int? _filterMinPrice;
  int? _filterMaxPrice;
  bool _filterInStock = false;
  bool _filterDiscounted = false;
  bool _filterAmazing = false;
  bool _filterFreeShipping = false;

  int get _activeFilterCount {
    int n = 0;
    if (_sortBy != 'smart') n++;
    if (_filterCategory.isNotEmpty) n++;
    if (_filterBrand.isNotEmpty) n++;
    if (_filterMinPrice != null || _filterMaxPrice != null) n++;
    if (_filterInStock) n++;
    if (_filterDiscounted) n++;
    if (_filterAmazing) n++;
    if (_filterFreeShipping) n++;
    return n;
  }

  void _resetFilters() {
    setState(() {
      _sortBy = 'smart';
      _filterCategory = '';
      _filterBrand = '';
      _filterMinPrice = null;
      _filterMaxPrice = null;
      _filterInStock = false;
      _filterDiscounted = false;
      _filterAmazing = false;
      _filterFreeShipping = false;
    });
  }

  int _prodPrice(Map<String, dynamic> p) {
    final v = p['price'];
    if (v is num) return v.toInt();
    return int.tryParse('$v'.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
  }

  int _prodOldPrice(Map<String, dynamic> p) {
    for (final k in const ['old_price', 'original_price', 'compare_price']) {
      final v = p[k];
      if (v is num && v > 0) return v.toInt();
      final parsed = int.tryParse('${v ?? ''}'.replaceAll(RegExp(r'[^0-9]'), ''));
      if (parsed != null && parsed > 0) return parsed;
    }
    return 0;
  }

  int _prodDiscountPct(Map<String, dynamic> p) {
    final d = p['discount_percent'] ?? p['discount'];
    if (d is num && d > 0) return d.toInt();
    final price = _prodPrice(p);
    final old = _prodOldPrice(p);
    if (old > price && price > 0) return (((old - price) * 100) / old).round();
    return 0;
  }

  bool _prodInStock(Map<String, dynamic> p) {
    final st = p['stock'];
    if (st is num) return st > 0;
    if (p['in_stock'] is bool) return p['in_stock'] as bool;
    if (p['available'] is bool) return p['available'] as bool;
    return true;
  }

  bool _prodFreeShip(Map<String, dynamic> p) {
    if (p['free_shipping'] == true) return true;
    final ship = p['shipping_fee'] ?? p['shipping_price'];
    if (ship is num && ship == 0) return true;
    final price = _prodPrice(p);
    return price >= 2500000;
  }

  String _prodCategory(Map<String, dynamic> p) {
    for (final k in const ['category_title', 'category_name', 'category']) {
      final v = '${p[k] ?? ''}'.trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  String _prodBrand(Map<String, dynamic> p) {
    for (final k in const ['brand', 'seller_name', 'shop_name']) {
      final v = '${p[k] ?? ''}'.trim();
      if (v.isNotEmpty) return v;
    }
    return '';
  }

  int _prodId(Map<String, dynamic> p) {
    final v = p['id'];
    if (v is num) return v.toInt();
    return int.tryParse('$v') ?? 0;
  }

  List<Map<String, dynamic>> _applyFilters(
    List<Map<String, dynamic>> source, {
    String? query,
    String? sortBy,
    String? category,
    String? brand,
    int? minPrice,
    int? maxPrice,
    bool? inStock,
    bool? discounted,
    bool? amazing,
    bool? freeShipping,
  }) {
    final q = (query ?? _searchCtrl.text).trim().toLowerCase();
    final sort = sortBy ?? _sortBy;
    final cat = category ?? _filterCategory;
    final br = brand ?? _filterBrand;
    final minP = minPrice ?? _filterMinPrice;
    final maxP = maxPrice ?? _filterMaxPrice;
    final stockOnly = inStock ?? _filterInStock;
    final discOnly = discounted ?? _filterDiscounted;
    final amzOnly = amazing ?? _filterAmazing;
    final freeOnly = freeShipping ?? _filterFreeShipping;

    final out = source.where((p) {
      if (q.isNotEmpty) {
        final hay = '${p['title'] ?? ''} ${p['description'] ?? ''} ${_prodCategory(p)} ${_prodBrand(p)}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      if (cat.isNotEmpty && _prodCategory(p) != cat) return false;
      if (br.isNotEmpty && _prodBrand(p) != br) return false;
      final price = _prodPrice(p);
      if (minP != null && price < minP) return false;
      if (maxP != null && price > maxP) return false;
      if (stockOnly && !_prodInStock(p)) return false;
      if (discOnly && _prodDiscountPct(p) <= 0) return false;
      if (amzOnly && !_amazingProductIds.contains(_prodId(p)) && p['is_amazing'] != true) return false;
      if (freeOnly && !_prodFreeShip(p)) return false;
      return true;
    }).toList();

    switch (sort) {
      case 'price_asc':
        out.sort((a, b) => _prodPrice(a).compareTo(_prodPrice(b)));
        break;
      case 'price_desc':
        out.sort((a, b) => _prodPrice(b).compareTo(_prodPrice(a)));
        break;
      case 'discount':
        out.sort((a, b) => _prodDiscountPct(b).compareTo(_prodDiscountPct(a)));
        break;
      case 'newest':
        out.sort((a, b) => _prodId(b).compareTo(_prodId(a)));
        break;
      case 'popular':
        int score(Map<String, dynamic> p) {
          final v = p['sales_count'] ?? p['views'] ?? p['rating_count'] ?? 0;
          return v is num ? v.toInt() : 0;
        }
        out.sort((a, b) => score(b).compareTo(score(a)));
        break;
      default:
        break;
    }
    return out;
  }

  String _sortLabel(String key) => switch (key) {
        'price_asc' => 'ارزان‌ترین',
        'price_desc' => 'گران‌ترین',
        'discount' => 'پرتخفیف‌ترین',
        'newest' => 'جدیدترین',
        'popular' => 'محبوب‌ترین',
        _ => 'پیشنهاد هوشمند',
      };

  int? _parsePriceInput(String text) {
    final norm = text
        .replaceAll('۰', '0').replaceAll('۱', '1').replaceAll('۲', '2')
        .replaceAll('۳', '3').replaceAll('۴', '4').replaceAll('۵', '5')
        .replaceAll('۶', '6').replaceAll('۷', '7').replaceAll('۸', '8')
        .replaceAll('۹', '9')
        .replaceAll(RegExp(r'[^0-9]'), '');
    if (norm.isEmpty) return null;
    return int.tryParse(norm);
  }

  List<Map<String, dynamic>> _apiCategories = [];
  List<Map<String, dynamic>> _products = [];
  List<Map<String, dynamic>> _orders = [];
  List<Map<String, dynamic>> _banners = [];
  Map<String, dynamic>? _profileData;
  final List<KaraPayCartItem> _cart = [];

  bool _loading = true;
  String? _error;

  Timer? _countdownTimer;
  Duration _dealLeft = const Duration(hours: 11, minutes: 17, seconds: 18);
  late final ValueNotifier<Duration> _dealLeftN = ValueNotifier<Duration>(_dealLeft);
  bool _amazingEnabled = true;
  bool _amazingTimerEnabled = true;
  String _amazingTitle = 'شگفت‌انگیز کارا پی';
  String _amazingSubtitle = 'پیشنهادهای ویژه با زمان محدود';
  String _amazingTheme = 'crimson';
  DateTime? _amazingEndsAt;
  Set<int> _amazingProductIds = {};

  static List<Color> _amazingColors(String key) => switch (key) {
        'sunset' => const [Color(0xFFF97316), Color(0xFFEC4899)],
        'violet' => const [Color(0xFF7C3AED), Color(0xFFEC4899)],
        'emerald' => const [Color(0xFF047857), Color(0xFF10B981)],
        'ocean' => const [Color(0xFF0284C7), Color(0xFF6366F1)],
        'dark_gold' => const [Color(0xFF1E293B), Color(0xFFD97706)],
        _ => const [Color(0xFFE11D48), Color(0xFFF43F5E), Color(0xFFFF6B00)],
      };

  @override
  void initState() {
    super.initState();
    _load();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_amazingEndsAt != null) {
        final diff = _amazingEndsAt!.toUtc().difference(DateTime.now().toUtc());
        _dealLeft = diff.isNegative ? Duration.zero : diff;
      } else if (_dealLeft.inSeconds > 0) {
        _dealLeft -= const Duration(seconds: 1);
      } else {
        _dealLeft = const Duration(hours: 12);
      }
      // Update ONLY the 3 countdown boxes — never rebuild the whole 2,400-line ShopScreen!
      _dealLeftN.value = _dealLeft;
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _dealLeftN.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    setState(() => _loading = true);
    try {
      List<Map<String, dynamic>> cats = [];
      try {
        final catsRes = await app.api.getShopCategories();
        cats = ((catsRes['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      try {
        final dash = await app.api.getDashboard();
        if (mounted) {
          setState(() => _profileData = dash);
        }
      } catch (_) {}

      try {
        final amz = await app.api.get('/api/shop/amazing');
        if (mounted) {
          final ends = DateTime.tryParse('${amz['ends_at'] ?? ''}');
          setState(() {
            _amazingEnabled = amz['enabled'] != false;
            _amazingTimerEnabled = amz['timer_enabled'] != false;
            _amazingTitle = '${amz['title'] ?? 'شگفت‌انگیز کارا پی'}'.trim();
            _amazingSubtitle = '${amz['subtitle'] ?? ''}'.trim();
            _amazingTheme = '${amz['theme'] ?? 'crimson'}';
            _amazingEndsAt = ends;
            if (ends != null) {
              final d = ends.toUtc().difference(DateTime.now().toUtc());
              _dealLeft = d.isNegative ? Duration.zero : d;
            }
            _amazingProductIds = ((amz['product_ids'] as List?) ?? const [])
                .map((e) => int.tryParse('$e') ?? 0)
                .where((id) => id > 0)
                .toSet();
          });
        }
      } catch (_) {}

      final allProducts = <Map<String, dynamic>>[];
      try {
        // Fetch ALL active KARA shop products in one call (no 6-category cap!)
        final prAll = await app.api.get('/api/shop/products', {'category_id': '0'});
        final itemsAll = ((prAll['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e));
        allProducts.addAll(itemsAll);
      } catch (_) {
        // Fallback: iterate through ALL categories
        for (final cat in cats) {
          final cid = int.tryParse('${cat['id'] ?? ''}');
          if (cid == null || cid <= 0) continue;
          try {
            final pr = await app.api.getShopProducts(cid);
            final items = ((pr['items'] as List?) ?? const [])
                .whereType<Map>()
                .map((e) => Map<String, dynamic>.from(e));
            allProducts.addAll(items);
          } catch (_) {}
        }
      }

      List<Map<String, dynamic>> banners = [];
      try {
        final bRes = await app.api.get('/api/shop/banners');
        banners = ((bRes['items'] as List?) ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      } catch (_) {}

      final mergedOrders = <Map<String, dynamic>>[];
      if (app.isLoggedIn) {
        try {
          final kp = await app.api.get('/api/shop/karapay-orders');
          mergedOrders.addAll(
            ((kp['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          );
        } catch (_) {}
        try {
          final legacy = await app.api.getMyShopOrders();
          mergedOrders.addAll(
            ((legacy['items'] as List?) ?? const []).whereType<Map>().map((e) => Map<String, dynamic>.from(e)),
          );
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _apiCategories = cats;
        _products = allProducts;
        _banners = banners;
        _orders = mergedOrders;
        _loading = false;
        _error = null;
      });
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'ارتباط با سرور برقرار نشد.';
        _loading = false;
      });
    }
  }

  String _imgUrl(String baseUrl, Map<String, dynamic> p) {
    final specs = (p['specs'] is Map) ? p['specs'] as Map : const {};
    final raw = '${specs['image_url'] ?? specs['image'] ?? p['image'] ?? ''}'.trim();
    if (raw.isEmpty) return '';
    if (raw.startsWith('http')) return raw;
    return raw.startsWith('/') ? '$baseUrl$raw' : '$baseUrl/$raw';
  }

  void _addToCart(Map<String, dynamic> p, {String variant = ''}) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    final id = int.tryParse('${p['id'] ?? 0}') ?? 0;
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final orig = int.tryParse('${p['original_price'] ?? 0}') ?? 0;
    final idx = _cart.indexWhere((e) => e.id == id && e.variant == variant);
    setState(() {
      if (idx >= 0) {
        _cart[idx].qty++;
      } else {
        _cart.add(KaraPayCartItem(
          id: id,
          title: '${p['title'] ?? 'محصول'}',
          price: price,
          originalPrice: orig > price ? orig : (price * 1.12).round(),
          image: _imgUrl(baseUrl, p),
          variant: variant,
        ));
      }
    });
    HapticFeedback.lightImpact();
    karaToast(context, '«${p['title']}» به سبد خرید اضافه شد.');
  }

  int get _cartCount => _cart.fold(0, (s, e) => s + e.qty);

  void _openProduct(Map<String, dynamic> p) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => KaraPayProductDetailScreen(
          product: p,
          baseUrl: baseUrl,
          onAddToCart: (variant) => _addToCart(p, variant: variant),
        ),
      ),
    );
  }

  Future<void> _pickDeliveryCity() async {
    final c = KaraColors.of(context);
    final provs = kIranProvincesCities.keys.toList()..sort();
    String selProv = '';
    final search = TextEditingController();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) {
          final q = search.text.trim();
          final list = selProv.isEmpty
              ? provs.where((p) => q.isEmpty || p.contains(q)).toList()
              : (kIranProvincesCities[selProv] ?? const <String>[]).where((ct) => q.isEmpty || ct.contains(q)).toList();
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.72,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(26))),
            child: Column(
              children: [
                Container(width: 42, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99))),
                const SizedBox(height: 12),
                Text(
                  selProv.isEmpty ? 'انتخاب شهر تحویل' : 'شهرهای استان $selProv',
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: search,
                  onChanged: (_) => setS(() {}),
                  decoration: InputDecoration(
                    hintText: 'جستجو...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: c.card,
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: ListView.builder(
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final it = list[i];
                      return ListTile(
                        title: Text(it, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        trailing: Icon(Icons.chevron_left_rounded, color: c.textSecondary),
                        onTap: () {
                          if (selProv.isEmpty) {
                            setS(() { selProv = it; search.clear(); });
                          } else {
                            setState(() => _deliveryCity = it);
                            Navigator.pop(ctx);
                          }
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
    search.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return PopScope(
      canPop: _tab == 0 && _tabHistory.isEmpty && _searchCtrl.text.trim().isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: SafeArea(
              bottom: false,
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: Color(0xFFFF6B00)))
                  : (_error != null)
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                KaraErrorBanner(message: _error!, onRetry: _load),
                                const SizedBox(height: 12),
                                TextButton.icon(
                                  onPressed: () => Navigator.pop(context),
                                  icon: const Icon(Icons.arrow_forward_rounded),
                                  label: const Text('بازگشت به خانه کارا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                                ),
                              ],
                            ),
                          ),
                        )
                      : AnimatedSwitcher(
                          duration: const Duration(milliseconds: 220),
                          child: _tab == 0
                              ? _buildHome(c)
                              : (_tab == 1
                                  ? _buildCategories(c)
                                  : (_tab == 2
                                      ? _buildCart(c)
                                      : (_tab == 3 ? _buildSupport(c) : _buildProfile(c)))),
                        ),
            ),
          ),
          // Floating Digikala-style pill bottom dock + detached blue-purple Support FAB
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Row(
                children: [
                  // Glassmorphic pill dock (5 tabs)
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          height: 62,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          decoration: BoxDecoration(
                            color: c.isDark
                                ? const Color(0xFF181C24).withValues(alpha: 0.90)
                                : Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(32),
                            border: Border.all(
                              color: c.isDark
                                  ? Colors.white.withValues(alpha: 0.12)
                                  : Colors.black.withValues(alpha: 0.06),
                            ),
                            boxShadow: [
                              BoxShadow(color: Colors.black.withValues(alpha: 0.16), blurRadius: 24, offset: const Offset(0, 8)),
                            ],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _dockItem(0, Icons.home_outlined, Icons.home_rounded, 'خانه'),
                              _dockItem(1, Icons.grid_view_outlined, Icons.grid_view_rounded, 'دسته'),
                              _dockItem(2, Icons.shopping_cart_outlined, Icons.shopping_cart_rounded, 'سبد', badge: _cartCount),
                              _dockItem(3, Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, 'پشتیبانی'),
                              _dockItem(4, Icons.person_outline_rounded, Icons.person_rounded, 'پروفایل'),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // Detached gradient blue-purple Support FAB (exact Digikala look!)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _switchTab(3);
                    },
                    child: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4F46E5), Color(0xFF6366F1), Color(0xFF3B82F6)],
                          begin: Alignment.topRight,
                          end: Alignment.bottomLeft,
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: const Color(0xFF4F46E5).withValues(alpha: 0.45), blurRadius: 16, offset: const Offset(0, 6)),
                        ],
                      ),
                      child: const Icon(Icons.headset_mic_rounded, color: Colors.white, size: 25),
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

  Widget _dockItem(int idx, IconData icon, IconData activeIcon, String label, {int badge = 0}) {
    final c = KaraColors.of(context);
    final sel = _tab == idx;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        HapticFeedback.selectionClick();
        _switchTab(idx);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: sel ? (c.isDark ? Colors.white.withValues(alpha: 0.14) : const Color(0xFFF1F5F9)) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            AnimatedScale(
              duration: const Duration(milliseconds: 200),
              scale: sel ? 1.12 : 1.0,
              child: Icon(sel ? activeIcon : icon, size: 23, color: sel ? (c.isDark ? Colors.white : const Color(0xFF0F172A)) : c.textSecondary),
            ),
            if (badge > 0)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: const BoxDecoration(color: Color(0xFFEF4444), shape: BoxShape.circle),
                  child: Text(faFormatInt(badge), style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ============================================================== TAB 0: HOME
  Widget _buildHome(KaraColors c) {
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    final shown = _applyFilters(_products);
    final hasFilter = _activeFilterCount > 0;
    final isFiltering = _searchCtrl.text.trim().isNotEmpty || hasFilter;

    final hh = _dealLeft.inHours.toString().padLeft(2, '0');
    final mm = (_dealLeft.inMinutes % 60).toString().padLeft(2, '0');
    final ss = (_dealLeft.inSeconds % 60).toString().padLeft(2, '0');

    return RefreshIndicator(
      color: const Color(0xFFFF6B00),
      onRefresh: _load,
      child: ListView(
        key: const ValueKey('kp_home'),
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 108),
        children: [
          // Framed Luxury Marketplace Header
          Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: c.cardBorder.withValues(alpha: 0.9)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.28 : 0.06),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Row 1: Back | Brand Logo + Title | Bell + Cart
                Row(
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          _handleBack();
                        },
                        child: Container(
                          height: 38,
                          padding: const EdgeInsets.fromLTRB(11, 4, 5, 4),
                          decoration: BoxDecoration(
                            color: c.isDark ? c.surface : Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFFF6B00).withValues(alpha: c.isDark ? 0.35 : 0.28),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.05),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 28,
                                height: 28,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFFF8A3D), Color(0xFFFF5500)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  ),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 16),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _tab == 0
                                    ? (_searchCtrl.text.trim().isNotEmpty ? 'قبلی' : 'کارا')
                                    : 'قبلی',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 11.4,
                                  fontWeight: FontWeight.w900,
                                  color: c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    KaraSquircleCover(
                      isDark: c.isDark,
                      size: 38,
                      borderColor: const Color(0xFFFF6B00).withValues(alpha: 0.28),
                      child: KaraDuotoneIcon(
                        icon: Icons.shopping_bag_rounded,
                        color: const Color(0xFFFF6B00),
                        size: 22,
                        isDark: c.isDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('کارا پی', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary, height: 1.1)),
                        Text('فروشگاه هوشمند کارا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.5, color: c.textSecondary, height: 1.2)),
                      ],
                    ),
                    const Spacer(),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pushNamed('/notifications'),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: c.cardBorder),
                        ),
                        child: Icon(Icons.notifications_outlined, color: c.textPrimary, size: 19),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                // Row 2: Sleek Engineered Search Capsule (no clutter filter button)
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: c.isDark ? c.surface : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isFiltering
                          ? const Color(0xFFFF6B00).withValues(alpha: 0.55)
                          : c.cardBorder,
                      width: isFiltering ? 1.3 : 1.0,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: c.isDark ? 0.20 : 0.045),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFFF8A3D), Color(0xFFFF5500)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(11),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF6B00).withValues(alpha: 0.28),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: const Icon(Icons.search_rounded, color: Colors.white, size: 19),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          onChanged: (_) => setState(() {}),
                          textInputAction: TextInputAction.search,
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w600, color: c.textPrimary),
                          decoration: InputDecoration(
                            hintText: 'جستجوی هوشمند در محصولات کارا پی...',
                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11.8, color: c.textSecondary),
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                        ),
                      ),
                      if (_searchCtrl.text.isNotEmpty)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() {});
                          },
                          icon: Icon(Icons.close_rounded, color: c.textSecondary, size: 18),
                        ),
                      const SizedBox(width: 4),
                      // Digikala-style smart filter button with live active badge
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          _openFilterSheet(c);
                        },
                        child: Container(
                          height: 34,
                          padding: EdgeInsets.symmetric(horizontal: hasFilter ? 9 : 10),
                          decoration: BoxDecoration(
                            gradient: hasFilter
                                ? const LinearGradient(
                                    colors: [Color(0xFFEF4444), Color(0xFFFF6B00)],
                                    begin: Alignment.topRight,
                                    end: Alignment.bottomLeft,
                                  )
                                : null,
                            color: hasFilter
                                ? null
                                : (c.isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: hasFilter ? Colors.transparent : c.cardBorder,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.tune_rounded,
                                size: 16,
                                color: hasFilter ? Colors.white : c.textPrimary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                hasFilter ? 'فیلتر (${faFormatInt(_activeFilterCount)})' : 'فیلتر',
                                style: TextStyle(
                                  fontFamily: 'Shabnam',
                                  fontSize: 10.6,
                                  fontWeight: FontWeight.w800,
                                  color: hasFilter ? Colors.white : c.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isFiltering) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF0EA5E9).withValues(alpha: 0.26)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.filter_alt_rounded, size: 15, color: Color(0xFF0284C7)),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                _searchCtrl.text.trim().isNotEmpty
                                    ? 'نتایج برای «${_searchCtrl.text.trim()}» · ${faFormatInt(shown.length)} کالا'
                                    : 'فیلتر فعال · نمایش ${faFormatInt(shown.length)} کالا',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFF0369A1)),
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                _searchCtrl.clear();
                                _resetFilters();
                              },
                              child: const Text(
                                'پاک کردن همه',
                                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, fontWeight: FontWeight.w900, color: Color(0xFFEF4444)),
                              ),
                            ),
                          ],
                        ),
                        if (hasFilter) ...[
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                if (_sortBy != 'smart')
                                  _activeFilterChip(_sortLabel(_sortBy), () => setState(() => _sortBy = 'smart')),
                                if (_filterCategory.isNotEmpty)
                                  _activeFilterChip(_filterCategory, () => setState(() => _filterCategory = '')),
                                if (_filterBrand.isNotEmpty)
                                  _activeFilterChip(_filterBrand, () => setState(() => _filterBrand = '')),
                                if (_filterMinPrice != null || _filterMaxPrice != null)
                                  _activeFilterChip(
                                    'قیمت: ${_filterMinPrice != null ? faFormatInt(_filterMinPrice!) : '۰'} تا ${_filterMaxPrice != null ? faFormatInt(_filterMaxPrice!) : 'نامحدود'}',
                                    () => setState(() { _filterMinPrice = null; _filterMaxPrice = null; }),
                                  ),
                                if (_filterInStock)
                                  _activeFilterChip('فقط موجود', () => setState(() => _filterInStock = false)),
                                if (_filterDiscounted)
                                  _activeFilterChip('تخفیف‌دار', () => setState(() => _filterDiscounted = false)),
                                if (_filterAmazing)
                                  _activeFilterChip('شگفت‌انگیز', () => setState(() => _filterAmazing = false)),
                                if (_filterFreeShipping)
                                  _activeFilterChip('ارسال رایگان', () => setState(() => _filterFreeShipping = false)),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                // Row 3: Delivery city pill + sleek quick category pills (zero clipping!)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InkWell(
                      onTap: _pickDeliveryCity,
                      borderRadius: BorderRadius.circular(13),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                            colors: c.isDark
                                ? [const Color(0xFFFF6B00).withValues(alpha: 0.22), c.surface]
                                : [const Color(0xFFFFF7ED), Colors.white],
                          ),
                          borderRadius: BorderRadius.circular(13),
                          border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.34)),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B00).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.location_on_rounded, size: 15, color: Color(0xFFFF6B00)),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              'تحویل به $_deliveryCity',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w800, color: c.isDark ? const Color(0xFFFDBA74) : const Color(0xFFEA580C)),
                            ),
                            const Spacer(),
                            Text(
                              'تغییر شهر',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w700, color: c.textSecondary),
                            ),
                            Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: c.textSecondary),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        for (final pill in [
                          (label: 'پیشنهاد ویژه', icon: Icons.local_fire_department_rounded, color: const Color(0xFFE11D48), active: true),
                          (label: 'ارسال سریع', icon: Icons.bolt_rounded, color: const Color(0xFF0EA5E9), active: false),
                          (label: 'پرفروش‌ترین‌ها', icon: Icons.workspace_premium_rounded, color: const Color(0xFF10B981), active: false),
                        ]) ...[
                          Expanded(
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 2.5),
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
                              decoration: BoxDecoration(
                                gradient: pill.active
                                    ? LinearGradient(colors: [pill.color, pill.color.withValues(alpha: 0.85)])
                                    : null,
                                color: pill.active ? null : (c.isDark ? c.surface : const Color(0xFFF8FAFC)),
                                borderRadius: BorderRadius.circular(11),
                                border: Border.all(
                                  color: pill.active ? pill.color : pill.color.withValues(alpha: 0.28),
                                ),
                                boxShadow: pill.active
                                    ? [BoxShadow(color: pill.color.withValues(alpha: 0.26), blurRadius: 8, offset: const Offset(0, 2))]
                                    : null,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(pill.icon, size: 13.5, color: pill.active ? Colors.white : pill.color),
                                  const SizedBox(width: 3.5),
                                  Flexible(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        pill.label,
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 10.2,
                                          fontWeight: FontWeight.w800,
                                          color: pill.active ? Colors.white : c.textPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          // Framed Balanced 3x2 Quick Services Dock (zero clipping on any screen!)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
            decoration: BoxDecoration(
              color: c.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: c.cardBorder.withValues(alpha: 0.90)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: c.isDark ? 0.22 : 0.045),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.08,
              children: [
                _quickTile(c, 'ارسال سریع', 'تحویل فوری', Icons.bolt_rounded, const Color(0xFFF59E0B), () => _switchTab(1)),
                _quickTile(c, 'شگفت‌انگیز', 'تخفیف ویژه', Icons.local_fire_department_rounded, const Color(0xFFE11D48), () {}),
                _quickTile(c, 'پست پیشتاز', 'ارسال کشوری', Icons.local_post_office_rounded, const Color(0xFF0EA5E9), () {}),
                _quickTile(c, 'تیپاکس', 'درب تا درب', Icons.local_shipping_rounded, const Color(0xFFFF6B00), () {}),
                _quickTile(c, 'ضمانت اصالت', '۱۰۰٪ اصلی', Icons.verified_rounded, const Color(0xFF10B981), () {}),
                _quickTile(c, 'پشتیبانی سریع', 'پاسخگویی آنی', Icons.support_agent_rounded, const Color(0xFF6366F1), () => _switchTab(3)),
              ],
            ),
          ),
          // Amazing Deals (شگفت‌انگیز کارا پی) dynamic admin-controlled banner with FIXED LTR countdown
          if (_amazingEnabled) ...[
            Builder(builder: (_) {
              final amazingItems = shown
                  .where((p) => _amazingProductIds.contains(int.tryParse('${p['id']}') ?? -1))
                  .toList();
              final gradColors = _amazingColors(_amazingTheme);
              return Container(
                padding: const EdgeInsets.fromLTRB(0, 14, 0, 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: gradColors,
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.20),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(Icons.local_fire_department_rounded, color: Colors.white, size: 18),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _amazingTitle.isNotEmpty ? _amazingTitle : 'شگفت‌انگیز کارا پی',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontFamily: 'Shabnam', fontSize: 14.5, fontWeight: FontWeight.w900, color: Colors.white),
                                ),
                                if (_amazingSubtitle.isNotEmpty)
                                  Text(
                                    _amazingSubtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: Colors.white.withValues(alpha: 0.86)),
                                  ),
                              ],
                            ),
                          ),
                          if (_amazingTimerEnabled) ...[
                            const SizedBox(width: 8),
                            // Fixed LTR order: HH : MM : SS (isolated repaint via ValueListenableBuilder!)
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: RepaintBoundary(
                                child: ValueListenableBuilder<Duration>(
                                  valueListenable: _dealLeftN,
                                  builder: (_, d, __) {
                                    final h = d.inHours.toString().padLeft(2, '0');
                                    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
                                    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
                                    return Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        _timerBox(faDigits(h)),
                                        const Text(' : ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                                        _timerBox(faDigits(m)),
                                        const Text(' : ', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
                                        _timerBox(faDigits(s)),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (amazingItems.isEmpty)
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 16),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(18)),
                        child: const Text(
                          'به‌زودی پیشنهادهای شگفت‌انگیز در این بخش قرار می‌گیرد.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w700, color: Colors.white),
                        ),
                      )
                    else
                      SizedBox(
                        height: 222,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          itemCount: amazingItems.length.clamp(0, 12),
                          itemBuilder: (_, i) => _dealCard(c, baseUrl, amazingItems[i]),
                        ),
                      ),
                  ],
                ),
              ).animate().fadeIn(duration: 280.ms).slideY(begin: 0.03, end: 0);
            }),
          ],
          const SizedBox(height: 16),
          // All Products Grid
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text('همه محصولات کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: c.textPrimary)),
                const Spacer(),
                Text('${faFormatInt(shown.length)} کالا', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (shown.isEmpty)
            const Padding(
              padding: EdgeInsets.all(20),
              child: KaraEmpty(
                icon: Icons.shopping_bag_outlined,
                title: 'محصولی ثبت نشده است',
                message: 'به‌زودی محصولات جدید فروشگاه کارا پی در این بخش قرار می‌گیرند.',
              ),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: shown.length,
              itemBuilder: (_, i) => _productGridCard(c, baseUrl, shown[i]),
            ),
          if (_banners.isNotEmpty) ...[
            const SizedBox(height: 14),
            SizedBox(
              height: 148,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                itemCount: _banners.length,
                itemBuilder: (_, i) {
                  final b = _banners[i];
                  Color parseHex(String raw, Color fb) {
                    final h = raw.replaceAll('#', '').trim();
                    if (h.length == 6) {
                      final v = int.tryParse('FF$h', radix: 16);
                      if (v != null) return Color(v);
                    }
                    return fb;
                  }
                  final bc1 = parseHex('${b['color'] ?? ''}', const Color(0xFFE11D48));
                  final bc2 = parseHex('${b['color2'] ?? ''}', bc1.withValues(alpha: 0.78));
                  final bFont = '${b['font'] ?? 'Shabnam'}';
                  final linkType = '${b['link_type'] ?? ''}';
                  final linkTarget = '${b['link_target'] ?? ''}';
                  return GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      if (linkType == 'product' && linkTarget.isNotEmpty) {
                        final match = _products.where((p) => '${p['id']}' == linkTarget).toList();
                        if (match.isNotEmpty) {
                          _openProduct(match.first);
                          return;
                        }
                      } else if (linkType == 'category') {
                        _switchTab(1);
                        return;
                      }
                      _switchTab(0);
                    },
                    child: Container(
                      width: MediaQuery.of(context).size.width * 0.84,
                      margin: const EdgeInsets.only(left: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(colors: [bc1, bc2], begin: Alignment.topRight, end: Alignment.bottomLeft),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [BoxShadow(color: bc1.withValues(alpha: 0.28), blurRadius: 14, offset: const Offset(0, 6))],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if ('${b['badge'] ?? ''}'.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(99)),
                              child: Text('${b['badge']}', style: TextStyle(fontFamily: bFont, fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                            ),
                          const SizedBox(height: 6),
                          Text('${b['title'] ?? ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: bFont, fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w900, color: Colors.white)),
                          if ('${b['subtitle'] ?? ''}'.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text('${b['subtitle']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: bFont, fontFamilyFallback: const ['Shabnam'], fontSize: 11, color: Colors.white.withValues(alpha: 0.88))),
                          ],
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(9)),
                            child: Text('${b['cta_text'] ?? 'مشاهده'}', style: TextStyle(fontFamily: bFont, fontFamilyFallback: const ['Shabnam'], fontSize: 11, fontWeight: FontWeight.w900, color: bc1)),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _topPill(String label, bool active, Color color) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 0),
        decoration: BoxDecoration(
          gradient: active ? LinearGradient(colors: [color, color.withValues(alpha: 0.78)]) : null,
          color: active ? null : KaraColors.of(context).surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: active ? color : KaraColors.of(context).cardBorder),
          boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.28), blurRadius: 8, offset: const Offset(0, 2))] : const [],
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: 'Shabnam',
              fontSize: 10.6,
              fontWeight: FontWeight.w800,
              color: active ? Colors.white : KaraColors.of(context).textPrimary,
            ),
          ),
        ),
      );

  Widget _quickTile(KaraColors c, String title, String sub, IconData icon, Color accent, VoidCallback onTap) {
    final isDark = c.isDark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [accent.withValues(alpha: 0.16), c.surface]
                  : [accent.withValues(alpha: 0.08), Colors.white],
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: accent.withValues(alpha: isDark ? 0.30 : 0.22)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [accent, accent.withValues(alpha: 0.78)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(color: accent.withValues(alpha: 0.30), blurRadius: 8, offset: const Offset(0, 3)),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 20),
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  title,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: c.textPrimary),
                ),
              ),
              const SizedBox(height: 1),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  sub,
                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 8.8, color: c.textSecondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _circleShortcut(String label, IconData icon, Color bg, Color fg, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          margin: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [bg, bg.withValues(alpha: 0.74)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.30)),
                  boxShadow: [BoxShadow(color: bg.withValues(alpha: 0.32), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Icon(icon, color: fg, size: 24),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Shabnam', fontSize: 10, fontWeight: FontWeight.w800, color: KaraColors.of(context).textPrimary),
              ),
            ],
          ),
        ),
      );

  Widget _timerBox(String v) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
        child: Text(v, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w900, color: Color(0xFFE11D48))),
      );

  Widget _dealCard(KaraColors c, String baseUrl, Map<String, dynamic> p) {
    final img = _imgUrl(baseUrl, p);
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    final orig = (price * 1.15).round();
    return GestureDetector(
      onTap: () => _openProduct(p),
      child: Container(
        width: 152,
        margin: const EdgeInsets.only(left: 10),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Center(
                child: img.isNotEmpty
                    ? Image.network(img, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, size: 46, color: Color(0xFFFF6B00)))
                    : const Icon(Icons.shopping_bag_rounded, size: 46, color: Color(0xFFFF6B00)),
              ),
            ),
            const SizedBox(height: 6),
            Text('${p['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFE11D48), borderRadius: BorderRadius.circular(99)),
                  child: const Text('۱۳٪', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w900)),
                ),
                const Spacer(),
                Text(faFormatInt(orig), style: const TextStyle(decoration: TextDecoration.lineThrough, fontSize: 10, color: Color(0xFF94A3B8))),
              ],
            ),
            const SizedBox(height: 2),
            Text('${faFormatInt(price)} تومان', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w900, color: Color(0xFF0F172A))),
          ],
        ),
      ),
    );
  }

  Widget _productGridCard(KaraColors c, String baseUrl, Map<String, dynamic> p) {
    final img = _imgUrl(baseUrl, p);
    final price = int.tryParse('${p['price'] ?? 0}') ?? 0;
    return GestureDetector(
      onTap: () => _openProduct(p),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: c.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
                child: img.isNotEmpty
                    ? ClipRRect(borderRadius: BorderRadius.circular(12), child: Image.network(img, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, size: 42, color: Color(0xFFFF6B00))))
                    : const Icon(Icons.shopping_bag_rounded, size: 42, color: Color(0xFFFF6B00)),
              ),
            ),
            const SizedBox(height: 8),
            Text('${p['title'] ?? ''}', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text('${faFormatInt(price)} ت', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.2, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00))),
                ),
                GestureDetector(
                  onTap: () => _addToCart(p),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: const BoxDecoration(color: Color(0xFFFF6B00), shape: BoxShape.circle),
                    child: const Icon(Icons.add_rounded, color: Colors.white, size: 18),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================== TAB 1: CATEGORIES
  Widget _buildCategories(KaraColors c) {
    final activeNode = kKaraPayCategoryTree[_catRailIdx.clamp(0, kKaraPayCategoryTree.length - 1)];
    return Column(
      key: const ValueKey('kp_cats'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 42,
                  height: 44,
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.cardBorder)),
                  child: Icon(Icons.arrow_forward_rounded, color: c.textPrimary, size: 20),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  height: 44,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(99), border: Border.all(color: c.cardBorder)),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: c.textSecondary, size: 20),
                      const SizedBox(width: 8),
                      Text('جستجو در دسته‌بندی‌های کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textSecondary)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Row(
            children: [
              // Right vertical rail (in RTL, first child is right!)
              Container(
                width: 96,
                color: c.surface,
                child: ListView.builder(
                  padding: const EdgeInsets.only(bottom: 100),
                  itemCount: kKaraPayCategoryTree.length,
                  itemBuilder: (_, i) {
                    final node = kKaraPayCategoryTree[i];
                    final sel = i == _catRailIdx;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _catRailIdx = i);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                        decoration: BoxDecoration(
                          color: sel ? c.bg : c.surface,
                          border: Border(right: BorderSide(color: sel ? node.color : Colors.transparent, width: 3)),
                        ),
                        child: Column(
                          children: [
                            Icon(node.icon, size: 22, color: sel ? node.color : c.textSecondary),
                            const SizedBox(height: 5),
                            Text(
                              node.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.2, fontWeight: sel ? FontWeight.w900 : FontWeight.w600, color: sel ? node.color : c.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              // Left accordion panel
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 110),
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text('همه محصولات ${activeNode.label} ‹', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: activeNode.color)),
                    ),
                    ...activeNode.groups.map((g) {
                      final title = '${g['title']}';
                      final key = '${activeNode.key}:$title';
                      final open = _expandedGroups.contains(key);
                      final items = (g['items'] as List).map((e) => '$e').toList();
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: open ? activeNode.color.withValues(alpha: 0.55) : c.cardBorder,
                            width: open ? 1.3 : 1,
                          ),
                          boxShadow: open
                              ? [
                                  BoxShadow(
                                    color: activeNode.color.withValues(alpha: 0.14),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : const [],
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() {
                                  if (_expandedGroups.contains(key)) {
                                    _expandedGroups.remove(key);
                                  } else {
                                    _expandedGroups.add(key);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                child: Row(
                                  children: [
                                    AnimatedContainer(
                                      duration: const Duration(milliseconds: 220),
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: open ? activeNode.color : activeNode.color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        open ? Icons.folder_open_rounded : Icons.folder_rounded,
                                        size: 15,
                                        color: open ? Colors.white : activeNode.color,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 12.2,
                                          fontWeight: FontWeight.w800,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: activeNode.color.withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(99),
                                      ),
                                      child: Text(
                                        faFormatInt(items.length),
                                        style: TextStyle(
                                          fontFamily: 'Shabnam',
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                          color: activeNode.color,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    AnimatedRotation(
                                      turns: open ? 0.5 : 0.0,
                                      duration: const Duration(milliseconds: 240),
                                      curve: Curves.easeOutCubic,
                                      child: Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        color: open ? activeNode.color : c.textSecondary,
                                        size: 22,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 250),
                              curve: Curves.easeOutCubic,
                              child: !open
                                  ? const SizedBox.shrink()
                                  : Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                                      decoration: BoxDecoration(
                                        border: Border(top: BorderSide(color: activeNode.color.withValues(alpha: 0.14))),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.only(top: 10),
                                        child: Wrap(
                                          spacing: 7,
                                          runSpacing: 7,
                                          children: items
                                              .map((it) => GestureDetector(
                                                    onTap: () {
                                                      HapticFeedback.lightImpact();
                                                      _searchCtrl.text = it;
                                                      _switchTab(0);
                                                    },
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                                                      decoration: BoxDecoration(
                                                        color: c.surface,
                                                        borderRadius: BorderRadius.circular(10),
                                                        border: Border.all(color: activeNode.color.withValues(alpha: 0.25)),
                                                      ),
                                                      child: Text(
                                                        it,
                                                        style: TextStyle(
                                                          fontFamily: 'Shabnam',
                                                          fontSize: 10.8,
                                                          fontWeight: FontWeight.w700,
                                                          color: c.textPrimary,
                                                        ),
                                                      ),
                                                    ),
                                                  ))
                                              .toList(),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      );
                    }),
                    if (_apiCategories.isNotEmpty)
                      Builder(builder: (_) {
                        bool isLegacy(String raw) {
                          final s = raw.toLowerCase();
                          const banned = ['تلگرام', 'telegram', 'کلاد', 'claude', 'chatgpt', 'gpt', 'جمنای', 'جمنی', 'gemini', 'استارز', 'ویزا کارت', 'گوگل ویس', 'google voice', 'نرم‌افزار ویندوز', 'مالتی مدیا', 'اینترنت و شبکه', 'اپلیکیشن‌های پریمیوم', 'پریمیوم', 'تست دسته'];
                          return banned.any((k) => s.contains(k));
                        }
                        final seen = <String>{};
                        final clean = <Map<String, dynamic>>[];
                        for (final cat in _apiCategories) {
                          final title = '${cat['title'] ?? ''}'.trim();
                          if (title.isEmpty || isLegacy(title)) continue;
                          final key = title.replaceAll('‌', '').replaceAll(' ', '').toLowerCase();
                          if (!seen.add(key)) continue;
                          clean.add(cat);
                        }
                        if (clean.isEmpty) return const SizedBox.shrink();
                        final expanded = _expandedGroups.contains('__store_cats__');
                        return Container(
                          margin: const EdgeInsets.only(top: 10),
                          decoration: BoxDecoration(
                            color: c.card,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: expanded ? const Color(0xFFFF6B00).withValues(alpha: 0.45) : c.cardBorder),
                          ),
                          child: Column(
                            children: [
                              InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () => setState(() {
                                  if (expanded) {
                                    _expandedGroups.remove('__store_cats__');
                                  } else {
                                    _expandedGroups.add('__store_cats__');
                                  }
                                }),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 30,
                                        height: 30,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF6B00).withValues(alpha: 0.14),
                                          borderRadius: BorderRadius.circular(9),
                                        ),
                                        child: const Icon(Icons.apps_rounded, size: 16, color: Color(0xFFFF6B00)),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'سایر دسته‌های فروشگاه',
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.6, fontWeight: FontWeight.w800, color: c.textPrimary),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(99),
                                        ),
                                        child: Text(faFormatInt(clean.length), style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00))),
                                      ),
                                      const SizedBox(width: 4),
                                      AnimatedRotation(
                                        turns: expanded ? 0.5 : 0,
                                        duration: const Duration(milliseconds: 200),
                                        child: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: c.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (expanded)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
                                  child: Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: clean.map((cat) {
                                      final title = '${cat['title'] ?? ''}'.trim();
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(10),
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          _searchCtrl.text = title;
                                          _switchTab(0);
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6.5),
                                          decoration: BoxDecoration(
                                            color: c.surface,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: c.cardBorder),
                                          ),
                                          child: Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================== TAB 2: CART
  Widget _buildCart(KaraColors c) {
    final subtotal = _cart.fold(0, (s, e) => s + e.lineTotal);
    final savings = _cart.fold(0, (s, e) => s + e.lineDiscount);
    return Column(
      key: const ValueKey('kp_cart'),
      children: [
        AppBar(
          backgroundColor: c.surface,
          automaticallyImplyLeading: false,
          leading: IconButton(
            onPressed: _handleBack,
            icon: Icon(Icons.arrow_forward_rounded, color: c.textPrimary),
            tooltip: 'بازگشت به بخش قبلی',
          ),
          centerTitle: true,
          title: Text('سبد خرید (${faFormatInt(_cartCount)})', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
        ),
        Expanded(
          child: _cart.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(color: const Color(0xFFFF6B00).withValues(alpha: 0.12), shape: BoxShape.circle),
                        child: const Icon(Icons.shopping_cart_outlined, size: 46, color: Color(0xFFFF6B00)),
                      ).animate().scale(begin: const Offset(0.85, 0.85), end: const Offset(1, 1), curve: Curves.easeOutBack),
                      const SizedBox(height: 14),
                      Text('سبد خرید شما خالی است!', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 16, fontWeight: FontWeight.w900, color: c.textPrimary)),
                      const SizedBox(height: 6),
                      Text('برای مشاهده محصولات شگفت‌انگیز به صفحه خانه بروید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: () => _switchTab(0),
                        style: OutlinedButton.styleFrom(side: const BorderSide(color: Color(0xFFFF6B00)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                        child: const Text('بازگشت به فروشگاه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800, color: Color(0xFFFF6B00))),
                      ),
                    ],
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 125),
                  children: [
                    // Animated Free Shipping Progress Banner
                    Builder(builder: (_) {
                      const freeGoal = 2500000;
                      final ratio = (subtotal / freeGoal).clamp(0.0, 1.0);
                      final unlocked = subtotal >= freeGoal;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: unlocked
                                ? [const Color(0xFF10B981).withValues(alpha: 0.16), const Color(0xFF059669).withValues(alpha: 0.06)]
                                : [const Color(0xFF0EA5E9).withValues(alpha: 0.14), const Color(0xFF6366F1).withValues(alpha: 0.06)],
                            begin: Alignment.topRight,
                            end: Alignment.bottomLeft,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: (unlocked ? const Color(0xFF10B981) : const Color(0xFF0EA5E9)).withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  unlocked ? Icons.verified_rounded : Icons.local_shipping_rounded,
                                  size: 18,
                                  color: unlocked ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                                ),
                                const SizedBox(width: 7),
                                Expanded(
                                  child: Text(
                                    unlocked
                                        ? 'سفارش شما مشمول ارسال رایگان پست پیشتاز است!'
                                        : '${faFormatInt(freeGoal - subtotal)} تومان تا ارسال رایگان پست پیشتاز',
                                    style: TextStyle(
                                      fontFamily: 'Shabnam',
                                      fontSize: 11.2,
                                      fontWeight: FontWeight.w900,
                                      color: unlocked ? const Color(0xFF047857) : c.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: ratio),
                                duration: const Duration(milliseconds: 500),
                                builder: (_, v, __) => LinearProgressIndicator(
                                  value: v,
                                  minHeight: 6,
                                  backgroundColor: c.isDark ? Colors.white12 : Colors.white.withValues(alpha: 0.8),
                                  color: unlocked ? const Color(0xFF10B981) : const Color(0xFF0EA5E9),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(duration: 260.ms).slideY(begin: -0.05, end: 0);
                    }),

                    // Luxury Animated Cart Item Cards
                    ..._cart.asMap().entries.map((entry) {
                      final i = entry.key;
                      final it = entry.value;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: c.card,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.cardBorder),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: c.isDark ? 0.18 : 0.045),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 74,
                                  height: 74,
                                  clipBehavior: Clip.antiAlias,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFF6B00).withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.18)),
                                  ),
                                  child: it.image.isNotEmpty
                                      ? Image.network(
                                          context.read<AppProvider>().resolveMediaUrl(it.image),
                                          fit: BoxFit.contain,
                                          errorBuilder: (_, __, ___) => const Icon(Icons.shopping_bag_rounded, color: Color(0xFFFF6B00), size: 30),
                                        )
                                      : const Icon(Icons.shopping_bag_rounded, color: Color(0xFFFF6B00), size: 30),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        it.title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary, height: 1.4),
                                      ),
                                      if (it.variant.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                                          decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(7), border: Border.all(color: c.cardBorder)),
                                          child: Text(it.variant, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: c.textSecondary, fontWeight: FontWeight.w700)),
                                        ),
                                      ],
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          const Icon(Icons.verified_outlined, size: 13, color: Color(0xFF10B981)),
                                          const SizedBox(width: 4),
                                          Text('ضمانت اصالت و سلامت کالا', style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Divider(height: 1, color: c.cardBorder),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(11),
                                    border: Border.all(color: c.cardBorder),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => setState(() => it.qty++),
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(Icons.add_rounded, size: 18, color: Color(0xFFFF6B00)),
                                        ),
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                        child: Text(faFormatInt(it.qty), style: TextStyle(fontFamily: 'Shabnam', fontSize: 13, fontWeight: FontWeight.w900, color: c.textPrimary)),
                                      ),
                                      InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => setState(() {
                                          if (it.qty > 1) {
                                            it.qty--;
                                          } else {
                                            _cart.removeAt(i);
                                          }
                                        }),
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Icon(
                                            it.qty > 1 ? Icons.remove_rounded : Icons.delete_outline_rounded,
                                            size: 18,
                                            color: c.danger,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Spacer(),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (it.qty > 1)
                                      Text(
                                        'واحد: ${faFormatInt(it.price)} ت',
                                        style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.6, color: c.textSecondary),
                                      ),
                                    Text(
                                      '${faFormatInt(it.lineTotal)} تومان',
                                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00)),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ).animate(delay: Duration(milliseconds: i * 50)).fadeIn(duration: 240.ms).slideX(begin: 0.04, end: 0);
                    }),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
                      child: Column(
                        children: [
                          if (savings > 0)
                            Row(
                              children: [
                                Text('سود شما از این خرید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, color: c.textSecondary)),
                                const Spacer(),
                                Text('${faFormatInt(savings)} تومان', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF10B981))),
                              ],
                            ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Text('جمع سبد خرید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                              const Spacer(),
                              Text('${faFormatInt(subtotal)} تومان', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
                            ],
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () async {
                              final ok = await Navigator.of(context).push<bool>(
                                MaterialPageRoute(
                                  builder: (_) => KaraPayCheckoutScreen(
                                    items: List<KaraPayCartItem>.from(_cart),
                                    onSuccess: () => setState(() => _cart.clear()),
                                  ),
                                ),
                              );
                              if (ok == true && mounted) {
                                _load();
                                _switchTab(4);
                              }
                            },
                            icon: const Icon(Icons.local_shipping_rounded, size: 20),
                            label: const Text('ادامه و انتخاب پست / تیپاکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w900)),
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B00),
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  // ============================================================== TAB 3: SUPPORT & FAQ
  Widget _buildSupport(KaraColors c) => ListView(
        key: const ValueKey('kp_support'),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        children: [
          Row(
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: _handleBack,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(color: c.surface, borderRadius: BorderRadius.circular(12), border: Border.all(color: c.cardBorder)),
                  child: Icon(Icons.arrow_forward_rounded, color: c.textPrimary, size: 20),
                ),
              ),
              const SizedBox(width: 10),
              KaraSquircleCover(
                isDark: c.isDark,
                size: 38,
                borderColor: const Color(0xFFFF6B00).withValues(alpha: 0.28),
                child: KaraDuotoneIcon(
                  icon: Icons.shopping_bag_rounded,
                  color: const Color(0xFFFF6B00),
                  size: 22,
                  isDark: c.isDark,
                ),
              ),
              const SizedBox(width: 10),
              Text('پشتیبانی کارا پی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 17, fontWeight: FontWeight.w900, color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF4F46E5), Color(0xFF3B82F6)]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                const Icon(Icons.headset_mic_rounded, color: Colors.white, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('برای کدام سفارش نیاز به راهنمایی دارید؟', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w900, color: Colors.white)),
                      const SizedBox(height: 3),
                      Text('روی دکمه زیر بزنید تا مستقیماً با پشتیبانی در ارتباط باشید.', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.8, color: Colors.white.withValues(alpha: 0.85))),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pushNamed('/tickets'),
                  style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF4F46E5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11))),
                  child: const Text('تیکت', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w900)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('پرسش‌های متداول', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14.5, fontWeight: FontWeight.w900, color: c.textPrimary)),
          const SizedBox(height: 10),
          ...kKaraPayFaqs.map((faq) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(16), border: Border.all(color: c.cardBorder)),
                child: ExpansionTile(
                  shape: const Border(),
                  title: Text(faq['q']!, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.8, fontWeight: FontWeight.w800, color: c.textPrimary)),
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                  children: [
                    Text(faq['a']!, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.7, color: c.textSecondary)),
                  ],
                ),
              )),
        ],
      );

  // ============================================================== TAB 4: PROFILE
  Widget _buildProfile(KaraColors c) {
    final app = context.watch<AppProvider>();
    final isDark = c.isDark;
    final p = _profileData ?? const <String, dynamic>{};
    final uMap = (p['user'] is Map) ? (p['user'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final fullName = '${p['full_name'] ?? uMap['full_name'] ?? ''}'.trim();
    final karaId = '${p['kara_id'] ?? uMap['kara_id'] ?? ''}'.trim();
    final contact = '${p['phone'] ?? uMap['phone'] ?? p['email'] ?? uMap['email'] ?? app.phone ?? ''}'.trim();
    final bal = num.tryParse('${p['balance'] ?? uMap['balance'] ?? 0}') ?? 0;

    final preparing = _orders.where((o) => const {'preparing', 'pending_review', 'pending', 'paid'}.contains('${o['status']}')).length;
    final shipped = _orders.where((o) => '${o['status']}' == 'shipped').length;
    final delivered = _orders.where((o) => const {'delivered', 'active', 'completed'}.contains('${o['status']}')).length;
    final cancelled = _orders.where((o) => const {'cancelled', 'rejected', 'returned'}.contains('${o['status']}')).length;

    return ListView(
      key: const ValueKey('kp_profile'),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
      children: [
        // Luxury Identity Hero Card (Full Name + Kara ID + Contact + Balance)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: isDark
                  ? [const Color(0xFFFF6B00).withValues(alpha: 0.16), c.card]
                  : [const Color(0xFFFFF7ED), Colors.white],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.28)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFFF6B00).withValues(alpha: isDark ? 0.16 : 0.08),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  KaraSquircleCover(
                    isDark: isDark,
                    size: 58,
                    borderColor: const Color(0xFFFF6B00).withValues(alpha: 0.35),
                    child: KaraDuotoneIcon(
                      icon: Icons.shopping_bag_rounded,
                      color: const Color(0xFFFF6B00),
                      size: 34,
                      isDark: isDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          fullName.isNotEmpty ? fullName : (contact.isNotEmpty ? contact : 'کاربر کارا پی'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 15.5, fontWeight: FontWeight.w900, color: c.textPrimary),
                        ),
                        const SizedBox(height: 5),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (karaId.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFF6B00).withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.30)),
                                ),
                                child: Text(
                                  karaId.toUpperCase(),
                                  textDirection: TextDirection.ltr,
                                  style: const TextStyle(fontFamily: 'Poppins', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFFFF6B00)),
                                ),
                              ),
                            if (contact.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                                decoration: BoxDecoration(
                                  color: c.surface,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: c.cardBorder),
                                ),
                                child: Text(
                                  contact,
                                  textDirection: TextDirection.ltr,
                                  style: TextStyle(fontFamily: 'Poppins', fontSize: 10, fontWeight: FontWeight.w600, color: c.textSecondary),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pushNamed('/notifications'),
                    child: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: c.cardBorder),
                      ),
                      child: Icon(Icons.notifications_outlined, color: c.textPrimary, size: 19),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: isDark ? 0.16 : 0.09),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.28)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.account_balance_wallet_rounded, size: 18, color: Color(0xFF10B981)),
                    const SizedBox(width: 7),
                    Text('موجودی کیف‌پول کارا:', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.4, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    const Spacer(),
                    Text(
                      '${faFormatInt(bal)} تومان',
                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 12.8, fontWeight: FontWeight.w900, color: Color(0xFF10B981)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ).animate().fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),
        const SizedBox(height: 14),
        // Order status counters
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(22), border: Border.all(color: c.cardBorder)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(Icons.inventory_2_rounded, size: 18, color: Color(0xFFFF6B00)),
                  const SizedBox(width: 7),
                  Text('سفارش‌های من', style: TextStyle(fontFamily: 'Shabnam', fontSize: 14, fontWeight: FontWeight.w900, color: c.textPrimary)),
                  const Spacer(),
                  Text('${faFormatInt(_orders.length)} سفارش', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w700, color: c.textSecondary)),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _orderStatTile('جاری', preparing, Icons.inventory_2_rounded, const Color(0xFF0EA5E9)),
                  _orderStatTile('ارسال‌شده', shipped, Icons.local_shipping_rounded, const Color(0xFFFF6B00)),
                  _orderStatTile('تحویل‌شده', delivered, Icons.check_circle_rounded, const Color(0xFF10B981)),
                  _orderStatTile('لغو/مرجوعی', cancelled, Icons.cancel_rounded, const Color(0xFFEF4444)),
                ],
              ),
            ],
          ),
        ).animate(delay: 50.ms).fadeIn(duration: 240.ms).slideY(begin: 0.03, end: 0),
        const SizedBox(height: 14),
        // Recent Orders list with live 4-stage visual tracker & copyable tracking code
        if (_orders.isNotEmpty) ...[
          Row(
            children: [
              const Icon(Icons.receipt_long_rounded, size: 17, color: Color(0xFFFF6B00)),
              const SizedBox(width: 6),
              Text('آخرین سفارش‌ها و وضعیت ارسال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.4, fontWeight: FontWeight.w900, color: c.textPrimary)),
            ],
          ),
          const SizedBox(height: 8),
          ..._orders.take(10).toList().asMap().entries.map((entry) {
            final idx = entry.key;
            final o = entry.value;
            final st = '${o['status'] ?? 'pending_review'}';
            final stageIdx = switch (st) {
              'delivered' || 'active' => 3,
              'shipped' => 2,
              'preparing' => 1,
              'cancelled' || 'rejected' || 'returned' => -1,
              _ => 0,
            };
            final (String stLabel, Color stColor) = switch (st) {
              'delivered' || 'active' => ('تحویل‌شده', const Color(0xFF10B981)),
              'shipped' => ('ارسال‌شده', const Color(0xFF0EA5E9)),
              'preparing' => ('در حال آماده‌سازی', const Color(0xFF8B5CF6)),
              'cancelled' || 'rejected' => ('رد / لغو شده', const Color(0xFFEF4444)),
              'returned' => ('مرجوعی', const Color(0xFFF59E0B)),
              _ => ('در انتظار تأیید رسید', const Color(0xFFF59E0B)),
            };
            final tracking = '${o['tracking_code'] ?? ''}'.trim();
            final rejectReason = '${o['reject_reason'] ?? ''}'.trim();
            return Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: c.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: stColor.withValues(alpha: 0.35), width: 1.2),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.16 : 0.04), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text('${o['code'] ?? '#${o['id']}'}', style: const TextStyle(fontFamily: 'Poppins', fontSize: 13, fontWeight: FontWeight.w900, color: Color(0xFFFF6B00))),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: stColor.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(99)),
                        child: Text(stLabel, style: TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, fontWeight: FontWeight.w900, color: stColor)),
                      ),
                      const Spacer(),
                      Text('${faFormatInt(int.tryParse('${o['total'] ?? o['price'] ?? 0}') ?? 0)} ت', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary)),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    '${o['shipping_label'] ?? o['title'] ?? 'سفارش کارا پی'}${('${o['created_jalali'] ?? ''}'.isNotEmpty) ? ' • ${o['created_jalali']}' : ''}',
                    style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, color: c.textSecondary),
                  ),
                  if (stageIdx >= 0) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (int s = 0; s < 4; s++) ...[
                          Expanded(
                            child: Column(
                              children: [
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 280),
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: s <= stageIdx ? stColor : (c.isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  const ['تأیید رسید', 'آماده‌سازی', 'ارسال', 'تحویل'][s],
                                  style: TextStyle(
                                    fontFamily: 'Shabnam',
                                    fontSize: 8.8,
                                    fontWeight: s <= stageIdx ? FontWeight.w900 : FontWeight.w600,
                                    color: s <= stageIdx ? stColor : c.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (s < 3) const SizedBox(width: 5),
                        ],
                      ],
                    ),
                  ],
                  if (tracking.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: tracking));
                        karaToast(context, 'کد رهگیری کپی شد.');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.qr_code_rounded, size: 15, color: Color(0xFF10B981)),
                            const SizedBox(width: 6),
                            Expanded(child: Text('کد رهگیری: $tracking', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.6, fontWeight: FontWeight.w800, color: Color(0xFF059669)))),
                            const Icon(Icons.copy_rounded, size: 14, color: Color(0xFF10B981)),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (rejectReason.isNotEmpty && stageIdx < 0) ...[
                    const SizedBox(height: 8),
                    Text('دلیل رد / لغو: $rejectReason', style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, fontWeight: FontWeight.w700, color: Color(0xFFEF4444))),
                  ],
                ],
              ),
            ).animate(delay: Duration(milliseconds: idx * 45)).fadeIn(duration: 240.ms).slideY(begin: 0.04, end: 0);
          }),
          const SizedBox(height: 6),
        ],
        // Quick menu rows (clean, rich, zero duplicates)
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: c.cardBorder),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: c.isDark ? 0.18 : 0.04), blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: Column(
            children: [
              _menuRow(c, Icons.location_on_rounded, 'دفترچه آدرس‌های من', const Color(0xFFFF6B00), () {
                showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (_) => const KaraPayAddressesSheet(),
                );
              }),
              Divider(height: 1, color: c.cardBorder),
              _menuRow(c, Icons.shopping_cart_rounded, 'سبد خرید من (${faFormatInt(_cartCount)})', const Color(0xFF8B5CF6), () => _switchTab(2)),
              Divider(height: 1, color: c.cardBorder),
              _menuRow(c, Icons.account_balance_wallet_rounded, 'کیف پول و شارژ اعتبار', const Color(0xFF10B981), () {
                Navigator.pop(context);
                context.read<AppProvider>().goTab(2);
              }),
              Divider(height: 1, color: c.cardBorder),
              _menuRow(c, Icons.support_agent_rounded, 'پشتیبانی و پیگیری مرسوله', const Color(0xFF4F46E5), () => _switchTab(3)),
            ],
          ),
        ).animate(delay: 90.ms).fadeIn(duration: 260.ms).slideY(begin: 0.04, end: 0),
      ],
    );
  }

  Widget _orderStatTile(String label, int count, IconData icon, Color color) => Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
                child: Icon(icon, color: color, size: 24),
              ),
              if (count > 0)
                Positioned(
                  top: -5,
                  left: -5,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(99)),
                    child: Text(faFormatInt(count), style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w900)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 10.5, fontWeight: FontWeight.w700, color: KaraColors.of(context).textPrimary)),
        ],
      );

  Widget _menuRow(KaraColors c, IconData icon, String title, Color color, VoidCallback onTap) => ListTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, color: color, size: 20),
        ),
        title: Text(title, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.textPrimary)),
        trailing: Icon(Icons.chevron_left_rounded, color: c.textSecondary),
        onTap: onTap,
      );

  Widget _activeFilterChip(String label, VoidCallback onRemove) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFF6B00).withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: const Color(0xFFFF6B00).withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, fontWeight: FontWeight.w800, color: Color(0xFFC2410C)),
            ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onRemove,
              child: const Icon(Icons.close_rounded, size: 13, color: Color(0xFFEA580C)),
            ),
          ],
        ),
      );

  Future<void> _openFilterSheet(KaraColors c) async {
    String tmpSort = _sortBy;
    String tmpCat = _filterCategory;
    String tmpBrand = _filterBrand;
    bool tmpStock = _filterInStock;
    bool tmpDisc = _filterDiscounted;
    bool tmpAmz = _filterAmazing;
    bool tmpFree = _filterFreeShipping;
    final minCtrl = TextEditingController(text: _filterMinPrice?.toString() ?? '');
    final maxCtrl = TextEditingController(text: _filterMaxPrice?.toString() ?? '');

    final cats = <String>{
      for (final item in _apiCategories)
        if ('${item['title'] ?? item['name'] ?? ''}'.trim().isNotEmpty)
          '${item['title'] ?? item['name'] ?? ''}'.trim(),
      for (final prod in _products)
        if (_prodCategory(prod).isNotEmpty) _prodCategory(prod),
    }.toList()
      ..sort();

    final brands = <String>{
      for (final prod in _products)
        if (_prodBrand(prod).isNotEmpty) _prodBrand(prod),
    }.toList()
      ..sort();

    const sortOptions = <(String, String, IconData)>[
      ('smart', 'پیشنهاد هوشمند', Icons.auto_awesome_rounded),
      ('price_asc', 'ارزان‌ترین', Icons.arrow_downward_rounded),
      ('price_desc', 'گران‌ترین', Icons.arrow_upward_rounded),
      ('discount', 'پرتخفیف‌ترین', Icons.local_offer_rounded),
      ('newest', 'جدیدترین', Icons.schedule_rounded),
      ('popular', 'محبوب‌ترین', Icons.trending_up_rounded),
    ];

    const pricePresets = <(String, int?, int?)>[
      ('زیر ۵۰۰ هزار', null, 500000),
      ('۵۰۰ هزار تا ۲ م.ت', 500000, 2000000),
      ('۲ تا ۱۰ م.ت', 2000000, 10000000),
      ('بالای ۱۰ م.ت', 10000000, null),
    ];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final liveCount = _applyFilters(
            _products,
            sortBy: tmpSort,
            category: tmpCat,
            brand: tmpBrand,
            minPrice: _parsePriceInput(minCtrl.text),
            maxPrice: _parsePriceInput(maxCtrl.text),
            inStock: tmpStock,
            discounted: tmpDisc,
            amazing: tmpAmz,
            freeShipping: tmpFree,
          ).length;

          Widget sectionCard(String title, IconData icon, Color accent, Widget child) => Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.isDark ? Colors.white.withValues(alpha: 0.04) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(color: accent.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(9)),
                          child: Icon(icon, size: 16, color: accent),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          title,
                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12.2, fontWeight: FontWeight.w900, color: c.textPrimary),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    child,
                  ],
                ),
              );

          Widget toggleRow(String title, String sub, bool val, Color color, ValueChanged<bool> onChanged) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary)),
                          Text(sub, style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary)),
                        ],
                      ),
                    ),
                    Switch(
                      value: val,
                      activeColor: color,
                      onChanged: onChanged,
                    ),
                  ],
                ),
              );

          return Directionality(
            textDirection: TextDirection.rtl,
            child: Padding(
              padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: Container(
                constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.88),
                decoration: BoxDecoration(
                  color: c.isDark ? const Color(0xFF0F172A) : Colors.white,
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 42,
                      height: 4,
                      decoration: BoxDecoration(
                        color: c.textSecondary.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFFEF4444), Color(0xFFFF6B00)]),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(Icons.tune_rounded, color: Colors.white, size: 18),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'فیلترهای پیشرفته کارا پی',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 13.8, fontWeight: FontWeight.w900, color: c.textPrimary),
                                ),
                                Text(
                                  'جستجو و مرتب‌سازی هوشمند به سبک دیجی‌کالا',
                                  style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: c.textSecondary),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setSheet(() {
                                tmpSort = 'smart';
                                tmpCat = '';
                                tmpBrand = '';
                                tmpStock = false;
                                tmpDisc = false;
                                tmpAmz = false;
                                tmpFree = false;
                                minCtrl.clear();
                                maxCtrl.clear();
                              });
                            },
                            child: const Text(
                              'پاک کردن همه',
                              style: TextStyle(fontFamily: 'Shabnam', fontSize: 11, fontWeight: FontWeight.w800, color: Color(0xFFEF4444)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: c.cardBorder),
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Sort
                            sectionCard(
                              'مرتب‌سازی هوشمند',
                              Icons.sort_rounded,
                              const Color(0xFF6366F1),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: [
                                  for (final opt in sortOptions)
                                    GestureDetector(
                                      onTap: () => setSheet(() => tmpSort = opt.$1),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                                        decoration: BoxDecoration(
                                          color: tmpSort == opt.$1 ? const Color(0xFF6366F1) : (c.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
                                          borderRadius: BorderRadius.circular(11),
                                          border: Border.all(color: tmpSort == opt.$1 ? const Color(0xFF6366F1) : c.cardBorder),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(opt.$3, size: 14, color: tmpSort == opt.$1 ? Colors.white : c.textSecondary),
                                            const SizedBox(width: 4),
                                            Text(
                                              opt.$2,
                                              style: TextStyle(
                                                fontFamily: 'Shabnam',
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                color: tmpSort == opt.$1 ? Colors.white : c.textPrimary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),

                            // 2. Price range
                            sectionCard(
                              'محدوده قیمت (تومان)',
                              Icons.payments_rounded,
                              const Color(0xFF10B981),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: minCtrl,
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => setSheet(() {}),
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                                          decoration: InputDecoration(
                                            labelText: 'از مبلغ',
                                            hintText: '۰',
                                            isDense: true,
                                            filled: true,
                                            fillColor: c.isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: TextField(
                                          controller: maxCtrl,
                                          keyboardType: TextInputType.number,
                                          onChanged: (_) => setSheet(() {}),
                                          style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w800, color: c.textPrimary),
                                          decoration: InputDecoration(
                                            labelText: 'تا مبلغ',
                                            hintText: 'نامحدود',
                                            isDense: true,
                                            filled: true,
                                            fillColor: c.isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
                                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: c.cardBorder)),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      for (final pr in pricePresets)
                                        GestureDetector(
                                          onTap: () => setSheet(() {
                                            minCtrl.text = pr.$2?.toString() ?? '';
                                            maxCtrl.text = pr.$3?.toString() ?? '';
                                          }),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF10B981).withValues(alpha: 0.10),
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.28)),
                                            ),
                                            child: Text(
                                              pr.$1,
                                              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, fontWeight: FontWeight.w800, color: Color(0xFF047857)),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // 3. Categories (dynamic)
                            if (cats.isNotEmpty)
                              sectionCard(
                                'دسته‌بندی کالا',
                                Icons.category_rounded,
                                const Color(0xFF0EA5E9),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    for (final cat in cats)
                                      GestureDetector(
                                        onTap: () => setSheet(() => tmpCat = tmpCat == cat ? '' : cat),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: tmpCat == cat ? const Color(0xFF0EA5E9) : (c.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: tmpCat == cat ? const Color(0xFF0EA5E9) : c.cardBorder),
                                          ),
                                          child: Text(
                                            cat,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 10.8,
                                              fontWeight: FontWeight.w800,
                                              color: tmpCat == cat ? Colors.white : c.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // 4. Brands / Sellers (dynamic)
                            if (brands.isNotEmpty)
                              sectionCard(
                                'برند و فروشنده',
                                Icons.storefront_rounded,
                                const Color(0xFFF59E0B),
                                Wrap(
                                  spacing: 7,
                                  runSpacing: 7,
                                  children: [
                                    for (final br in brands)
                                      GestureDetector(
                                        onTap: () => setSheet(() => tmpBrand = tmpBrand == br ? '' : br),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                          decoration: BoxDecoration(
                                            color: tmpBrand == br ? const Color(0xFFF59E0B) : (c.isDark ? Colors.white.withValues(alpha: 0.06) : Colors.white),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: tmpBrand == br ? const Color(0xFFF59E0B) : c.cardBorder),
                                          ),
                                          child: Text(
                                            br,
                                            style: TextStyle(
                                              fontFamily: 'Shabnam',
                                              fontSize: 10.8,
                                              fontWeight: FontWeight.w800,
                                              color: tmpBrand == br ? Colors.white : c.textPrimary,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            // 5. Status & perks toggles
                            sectionCard(
                              'وضعیت و مزایا',
                              Icons.verified_rounded,
                              const Color(0xFFEF4444),
                              Column(
                                children: [
                                  toggleRow('فقط کالاهای موجود', 'حذف کالاهای ناموجود از نتایج', tmpStock, const Color(0xFF10B981), (v) => setSheet(() => tmpStock = v)),
                                  Divider(height: 6, color: c.cardBorder),
                                  toggleRow('فقط کالاهای تخفیف‌دار', 'نمایش پیشنهادهای با درصد تخفیف', tmpDisc, const Color(0xFFEF4444), (v) => setSheet(() => tmpDisc = v)),
                                  Divider(height: 6, color: c.cardBorder),
                                  toggleRow('پیشنهادهای شگفت‌انگیز', 'کالاهای داخل کمپین زمان‌دار', tmpAmz, const Color(0xFFFF6B00), (v) => setSheet(() => tmpAmz = v)),
                                  Divider(height: 6, color: c.cardBorder),
                                  toggleRow('دارای ارسال رایگان', 'سفارش‌های بدون هزینه ارسال', tmpFree, const Color(0xFF0EA5E9), (v) => setSheet(() => tmpFree = v)),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Sticky Apply CTA
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
                      decoration: BoxDecoration(
                        color: c.isDark ? const Color(0xFF0F172A) : Colors.white,
                        border: Border(top: BorderSide(color: c.cardBorder)),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF6B00),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            elevation: 0,
                          ),
                          onPressed: () {
                            setState(() {
                              _sortBy = tmpSort;
                              _filterCategory = tmpCat;
                              _filterBrand = tmpBrand;
                              _filterMinPrice = _parsePriceInput(minCtrl.text);
                              _filterMaxPrice = _parsePriceInput(maxCtrl.text);
                              _filterInStock = tmpStock;
                              _filterDiscounted = tmpDisc;
                              _filterAmazing = tmpAmz;
                              _filterFreeShipping = tmpFree;
                            });
                            Navigator.of(ctx).pop();
                          },
                          icon: const Icon(Icons.check_rounded, size: 19),
                          label: Text(
                            'اعمال فیلتر · نمایش ${faFormatInt(liveCount)} کالا',
                            style: const TextStyle(fontFamily: 'Shabnam', fontSize: 13.2, fontWeight: FontWeight.w900),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );

    minCtrl.dispose();
    maxCtrl.dispose();
  }
}
