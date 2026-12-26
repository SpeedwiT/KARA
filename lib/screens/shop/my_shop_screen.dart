import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../providers/app_provider.dart';
import '../../services/api/kara_api_client.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';

/// The customer's own shop: the products they registered themselves (a VPN config, a subscription…)
/// and the orders waiting for delivery.
class MyShopScreen extends StatefulWidget {
  final bool embedded;
  const MyShopScreen({super.key, this.embedded = false});

  @override
  State<MyShopScreen> createState() => _MyShopScreenState();
}

class _MyShopScreenState extends State<MyShopScreen> {
  Map<String, dynamic>? _products;
  Map<String, dynamic>? _orders;
  bool _loading = true;
  String? _error;
  String _orderFilter = 'all';
  String _selectedCat = 'همه';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final app = context.read<AppProvider>();
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final products = await app.api.adminShopProducts();
      final orders = await app.api.adminShopOrders();
      if (!mounted) return;
      setState(() {
        _products = products;
        _orders = orders;
        _loading = false;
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

  List<Map<String, dynamic>> _list(Map<String, dynamic>? data) {
    final items = data?['items'];
    if (items is List) {
      return items.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    return const [];
  }

  String _catOf(Map<String, dynamic> p) {
    final c = stripEmojis('${p['category_name'] ?? p['category'] ?? ''}').trim();
    if (c.isNotEmpty) return c;
    final kind = '${p['kind'] ?? ''}'.toLowerCase();
    if (kind == 'vpn') return 'قندشکن';
    if (kind == 'virtual') return 'محصولات مجازی';
    return 'سایر محصولات';
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final products = _list(_products?['products'] ?? _products);
    final orders = _list(_orders);

    final catNames = <String>{'همه', ...products.map(_catOf)}.toList();
    if (!catNames.contains(_selectedCat)) _selectedCat = 'همه';
    final filteredProducts = _selectedCat == 'همه'
        ? products
        : products.where((p) => _catOf(p) == _selectedCat).toList();

    final groupedProducts = <String, List<Map<String, dynamic>>>{};
    for (final p in filteredProducts) {
      groupedProducts.putIfAbsent(_catOf(p), () => []).add(p);
    }

    final filteredOrders = _orderFilter == 'all'
        ? orders
        : orders.where((o) => '${o['status'] ?? ''}' == _orderFilter).toList();

    final body = _loading
        ? Center(child: CircularProgressIndicator(color: c.primary))
        : (_error != null)
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: KaraErrorBanner(message: _error!, onRetry: _load),
              )
            : RefreshIndicator(
                color: c.primary,
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    KaraSectionTitle(
                      title: 'محصولات من (${faFormatInt(products.length)})',
                      subtitle: 'دسته‌بندی‌شده و آماده فروش در کارا',
                      icon: Icons.inventory_2_rounded,
                      trailing: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () => _openProductEditor(context),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('افزودن', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    if (catNames.length > 2) ...[
                      SizedBox(
                        height: 36,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: catNames.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final name = catNames[i];
                            final selected = _selectedCat == name;
                            return ChoiceChip(
                              label: Text(
                                name,
                                style: TextStyle(
                                  fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: selected ? Colors.white : c.textSecondary,
                                ),
                              ),
                              selected: selected,
                              selectedColor: c.primary,
                              backgroundColor: c.card,
                              side: BorderSide(color: selected ? c.primary : c.cardBorder),
                              onSelected: (_) => setState(() => _selectedCat = name),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (filteredProducts.isEmpty)
                      const KaraEmpty(
                        icon: Icons.add_shopping_cart_rounded,
                        title: 'هنوز محصولی ثبت نکرده‌اید',
                        message: 'با دکمهٔ افزودن یک محصول بسازید و در فروشگاه کارا بفروشید.',
                      )
                    else
                      for (final entry in groupedProducts.entries) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 8, right: 4),
                          child: Row(
                            children: [
                              Icon(Icons.folder_outlined, size: 16, color: c.primary),
                              const SizedBox(width: 6),
                              Text(
                                '${entry.key} (${faFormatInt(entry.value.length)})',
                                style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontSize: 12.5, fontWeight: FontWeight.w800, color: c.textPrimary),
                              ),
                            ],
                          ),
                        ),
                        ...entry.value.map((p) => _ProductCard(product: p)),
                      ],
                    const SizedBox(height: 20),
                    KaraSectionTitle(
                      title: 'سفارش‌ها (${faFormatInt(orders.length)})',
                      subtitle: 'سفارش‌هایی که باید تحویل دهید یا تحویل شده‌اند.',
                      icon: Icons.receipt_long_rounded,
                    ),
                    SizedBox(
                      height: 36,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (final f in const [
                            (id: 'all', label: 'همه'),
                            (id: 'pending', label: 'در انتظار تحویل'),
                            (id: 'active', label: 'تحویل شده'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: ChoiceChip(
                                label: Text(
                                  f.label,
                                  style: TextStyle(
                                    fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: _orderFilter == f.id ? Colors.white : c.textSecondary,
                                  ),
                                ),
                                selected: _orderFilter == f.id,
                                selectedColor: c.primary,
                                backgroundColor: c.card,
                                side: BorderSide(color: _orderFilter == f.id ? c.primary : c.cardBorder),
                                onSelected: (_) => setState(() => _orderFilter = f.id),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (filteredOrders.isEmpty)
                      const KaraEmpty(
                        icon: Icons.inbox_rounded,
                        title: 'سفارشی وجود ندارد',
                        message: 'سفارش‌های خریداران اینجا نمایش داده می‌شود.',
                      )
                    else
                      ...filteredOrders.map((o) => _OrderCard(order: o, onChanged: _load)),
                  ],
                ),
              );

    if (widget.embedded) {
      return body;
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.bg,
        elevation: 0,
        centerTitle: true,
        title: const Text('فروشگاه من', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontSize: 16)),
        actions: [
          IconButton(
            tooltip: 'افزودن محصول',
            onPressed: () => _openProductEditor(context),
            icon: Icon(Icons.add_box_rounded, color: c.primary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: body,
    );
  }

  Future<void> _openProductEditor(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ProductEditor(categories: _list(_products?['categories']), onSaved: _load),
    );
  }
}

/// One of the customer's own products.
class _ProductCard extends StatelessWidget {
  final Map<String, dynamic> product;
  const _ProductCard({required this.product});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final price = product['price'];
    final stock = product['stock'];
    final active = product['is_active'] != false;

    return KaraCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: active ? c.cardBorder : c.danger.withValues(alpha: 0.35),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: c.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(Icons.sell_rounded, color: c.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${product['title'] ?? ''}',
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${price is int ? karaMoney(price) : 0} تومان'
                  '${stock == null ? ' • نامحدود' : ' • موجودی: $stock'}'
                  '${active ? '' : ' • غیرفعال'}',
                  style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                ),
              ],
            ),
          ),
          KaraChip(
            label: active ? 'فعال' : 'غیرفعال',
            color: active ? c.success : c.danger,
            filled: true,
          ),
        ],
      ),
    );
  }
}

/// An order that waits for delivery.
class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final VoidCallback onChanged;

  const _OrderCard({required this.order, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final status = '${order['status'] ?? ''}';
    final pending = status == 'pending';
    final delivery = '${order['delivery'] ?? ''}';
    final input = '${order['input'] ?? ''}';

    return KaraCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderColor: pending ? c.primary.withValues(alpha: 0.4) : c.cardBorder,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${faDigits('#${order['id']}')} • ${faDigits(stripEmojis('${order['title'] ?? ''}'))}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              KaraChip(
                label: _statusLabel(status),
                color: pending ? c.primary : (status == 'active' ? c.success : c.textSecondary),
                filled: true,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'خریدار: ${stripEmojis('${order['buyer'] ?? '—'}')}'
            '${order['buyer_username'] != null ? ' (@${order['buyer_username']})' : ''}',
            style: TextStyle(color: c.textSecondary, fontSize: 11.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
          ),
          if (input.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'نیاز خریدار: ${faDigits(stripEmojis(input))}',
                style: TextStyle(color: c.textPrimary, fontSize: 12, height: 1.6, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
              ),
            ),
          if (delivery.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: delivery));
                  karaToast(context, 'متن/لینک تحویل کپی شد.');
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: c.success.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: c.success.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline_rounded, size: 16, color: c.success),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          faDigits(stripEmojis(delivery)),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: c.success, fontSize: 11.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(Icons.copy_rounded, size: 15, color: c.success),
                    ],
                  ),
                ),
              ),
            ),
          if (pending)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  Expanded(
                    child: KaraPrimaryButton(
                      label: 'تحویل کانفیگ',
                      icon: Icons.send_rounded,
                      expand: true,
                      onPressed: () => _deliver(context, order),
                    ),
                  ),
                  const SizedBox(width: 8),
                  KaraGhostButton(
                    label: 'رد',
                    icon: Icons.close_rounded,
                    color: c.danger,
                    onPressed: () => _reject(context, order),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  static String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'در انتظار تحویل';
      case 'active':
        return 'تحویل شد';
      case 'cancelled':
        return 'رد شد';
      case 'expired':
        return 'منقضی';
      default:
        return status;
    }
  }

  Future<void> _deliver(BuildContext context, Map<String, dynamic> order) async {
    final text = await _askDelivery(context, order);
    if (text == null || text.isEmpty) return;
    final app = context.read<AppProvider>();
    try {
      await app.api.adminDeliverShopOrder(int.tryParse('${order['id']}') ?? 0, text);
      if (!context.mounted) return;
      karaToast(context, 'کانفیگ تحویل شد.');
      onChanged();
    } on KaraApiException catch (e) {
      if (context.mounted) karaToast(context, e.message, error: true);
    }
  }

  Future<void> _reject(BuildContext context, Map<String, dynamic> order) async {
    final app = context.read<AppProvider>();
    try {
      await app.api.adminRejectShopOrder(int.tryParse('${order['id']}') ?? 0, 'رد توسط مدیر');
      if (!context.mounted) return;
      karaToast(context, 'سفارش رد شد و مبلغ به خریدار برگشت.');
      onChanged();
    } on KaraApiException catch (e) {
      if (context.mounted) karaToast(context, e.message, error: true);
    }
  }

  Future<String?> _askDelivery(BuildContext context, Map<String, dynamic> order) async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: KaraColors.of(ctx).card,
        title: const Text('تحویل سفارش', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'], fontSize: 15)),
        content: TextField(
          controller: ctrl,
          maxLines: 5,
          autofocus: true,
          style: TextStyle(color: KaraColors.of(ctx).textPrimary, fontSize: 13, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
          decoration: InputDecoration(
            hintText: 'کانفیگ یا توضیحی که به خریدار تحویل می‌دهید',
            hintStyle: TextStyle(color: KaraColors.of(ctx).textSecondary, fontSize: 12.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
            filled: true,
            fillColor: KaraColors.of(ctx).bg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'])),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('تحویل', style: TextStyle(fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'])),
          ),
        ],
      ),
    );
    ctrl.dispose();
    return result;
  }
}

/// The form where the customer registers one of their own products.
class _ProductEditor extends StatefulWidget {
  final List<Map<String, dynamic>> categories;
  final VoidCallback onSaved;

  const _ProductEditor({required this.categories, required this.onSaved});

  @override
  State<_ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends State<_ProductEditor> {
  final _title = TextEditingController();
  final _price = TextEditingController();
  final _description = TextEditingController();
  final _prompt = TextEditingController();
  final _stock = TextEditingController();
  int? _categoryId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.categories.isNotEmpty) {
      _categoryId = widget.categories.first['id'] as int?;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _price.dispose();
    _description.dispose();
    _prompt.dispose();
    _stock.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = context.read<AppProvider>();
    if (_title.text.trim().isEmpty) {
      karaToast(context, 'عنوان محصول را وارد کنید.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await app.api.adminSaveShopProduct({
        'title': _title.text.trim(),
        'price': int.tryParse(_price.text.trim()) ?? 0,
        'description': _description.text.trim(),
        'input_prompt': _prompt.text.trim(),
        'stock': _stock.text.trim().isEmpty ? null : int.tryParse(_stock.text.trim()),
        'category_id': _categoryId,
        'is_active': true,
      });
      if (!mounted) return;
      karaToast(context, 'محصول ثبت شد.');
      widget.onSaved();
      Navigator.of(context).pop();
    } on KaraApiException catch (e) {
      if (mounted) karaToast(context, e.message, error: true);
    } catch (_) {
      if (mounted) karaToast(context, 'ثبت محصول ناموفق بود.', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: c.bg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c.cardBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'محصول جدید',
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn'],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'محصولی که خودتان می‌فروشید؛ مثلاً کانفیگ VPN یا اشتراک.',
                style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
              ),
              const SizedBox(height: 16),
              _Field(c: c, controller: _title, label: 'عنوان محصول', hint: 'کانفیگ VPN'),
              const SizedBox(height: 10),
              _Field(c: c, controller: _price, label: 'قیمت (تومان)', hint: '50000', numeric: true),
              const SizedBox(height: 10),
              _Field(c: c, controller: _description, label: 'توضیحات', hint: 'توضیح کوتاه برای خریدار'),
              const SizedBox(height: 10),
              _Field(
                c: c,
                controller: _prompt,
                label: 'سؤال از خریدار (اختیاری)',
                hint: 'مثلاً: ایمیل خود را وارد کنید',
              ),
              const SizedBox(height: 10),
              _Field(c: c, controller: _stock, label: 'موجودی (خالی = نامحدود)', hint: '10', numeric: true),
              if (widget.categories.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  'دسته‌بندی',
                  style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: widget.categories.map((cat) {
                    final id = cat['id'] as int?;
                    return KaraChip(
                      label: '${cat['title'] ?? ''}',
                      color: c.primary,
                      filled: _categoryId == id,
                      onTap: () => setState(() => _categoryId = id),
                    );
                  }).toList(),
                ),
              ],
              const SizedBox(height: 18),
              KaraPrimaryButton(
                label: 'ثبت محصول',
                icon: Icons.check_rounded,
                loading: _saving,
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final KaraColors c;
  final TextEditingController controller;
  final String label;
  final String hint;
  final bool numeric;

  const _Field({
    required this.c,
    required this.controller,
    required this.label,
    required this.hint,
    this.numeric = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(color: c.textSecondary, fontSize: 12, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
        ),
        const SizedBox(height: 5),
        TextField(
          controller: controller,
          keyboardType: numeric ? TextInputType.number : TextInputType.text,
          style: TextStyle(color: c.textPrimary, fontSize: 13.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: c.textSecondary, fontSize: 12.5, fontFamily: 'PlusJakartaSans', fontFamilyFallback: const ['Vazirmatn']),
            filled: true,
            fillColor: c.card,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.cardBorder),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: c.primary, width: 2),
            ),
          ),
        ),
      ],
    );
  }
}
