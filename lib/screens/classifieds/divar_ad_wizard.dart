import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../providers/app_provider.dart';
import '../../theme/kara/kara_colors.dart';
import '../../utils/fa_digits.dart';
import '../../widgets/kara_kit.dart';
import 'divar_data.dart';
import 'divar_map_picker.dart';

class DivarAdWizardScreen extends StatefulWidget {
  const DivarAdWizardScreen({super.key});

  @override
  State<DivarAdWizardScreen> createState() => _DivarAdWizardScreenState();
}

class _DivarAdWizardScreenState extends State<DivarAdWizardScreen> {
  int _step = 0; // 0: photos+intro, 1: category+specs, 2: location, 3: price+contact
  bool _uploading = false;
  bool _submitting = false;

  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  final List<String> _images = [];
  String _category = 'digital';
  final Map<String, String> _specValues = {};
  bool _installment = false;
  bool _fixedPrice = false;
  bool _exchangeable = false;
  bool _hidePhone = false;
  DivarLocationResult? _location;

  @override
  void initState() {
    super.initState();
    final phone = context.read<AppProvider>().phone ?? '';
    if (phone.isNotEmpty && !phone.contains('@')) {
      _phoneCtrl.text = phone;
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhotos() async {
    if (_uploading) return;
    try {
      final picker = ImagePicker();
      List<XFile> picked = [];
      try {
        picked = await picker.pickMultiImage(imageQuality: 85);
      } catch (_) {
        final one = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
        if (one != null) picked = [one];
      }
      if (picked.isEmpty || !mounted) return;
      setState(() => _uploading = true);
      final api = context.read<AppProvider>().api;
      int added = 0;
      for (final x in picked) {
        try {
          final res = await api.uploadFile('/api/forms/upload', 'file', x.path);
          final url = '${res['url'] ?? ''}'.trim();
          if (url.isNotEmpty && mounted) {
            setState(() => _images.add(url));
            added++;
          }
        } catch (_) {}
      }
      if (mounted) {
        setState(() => _uploading = false);
        if (added > 0) karaToast(context, '${faFormatInt(added)} تصویر اضافه شد.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _uploading = false);
        karaToast(context, 'انتخاب عکس ناموفق بود.', error: true);
      }
    }
  }

  Future<void> _openOptionSheet(DivarSpecField field) async {
    final c = KaraColors.of(context);
    if (field.options.isEmpty) {
      final ctrl = TextEditingController(text: _specValues[field.key] ?? '');
      final val = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
            decoration: BoxDecoration(color: c.surface, borderRadius: const BorderRadius.vertical(top: Radius.circular(24))),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: c.cardBorder, borderRadius: BorderRadius.circular(99)))),
                const SizedBox(height: 14),
                Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textPrimary)),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  keyboardType: field.numeric ? TextInputType.number : TextInputType.text,
                  style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, color: c.textPrimary),
                  decoration: InputDecoration(hintText: field.label),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
                  style: FilledButton.styleFrom(backgroundColor: c.danger, minimumSize: const Size.fromHeight(46), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13))),
                  child: const Text('تأیید', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontWeight: FontWeight.w800)),
                ),
              ],
            ),
          ),
        ),
      );
      ctrl.dispose();
      if (val != null) setState(() => _specValues[field.key] = val);
      return;
    }

    final chosen = await showModalBottomSheet<String>(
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
            Text(field.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15, fontWeight: FontWeight.w800, color: c.textSecondary)),
            const SizedBox(height: 10),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: field.options.length,
                separatorBuilder: (_, __) => Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
                itemBuilder: (_, i) {
                  final opt = field.options[i];
                  final sel = _specValues[field.key] == opt;
                  return ListTile(
                    title: Text(
                      opt,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontFamilyFallback: const ['Shabnam'],
                        fontSize: 14.5,
                        fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
                        color: sel ? c.danger : c.textPrimary,
                      ),
                    ),
                    onTap: () => Navigator.pop(ctx, opt),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (chosen != null) setState(() => _specValues[field.key] = chosen);
  }

  Future<void> _openMapPicker() async {
    final res = await Navigator.of(context).push<DivarLocationResult>(
      MaterialPageRoute(
        builder: (_) => DivarMapPickerScreen(
          initialCity: _location?.city,
          initialNeighborhood: _location?.neighborhood,
          initialExact: _location?.exact ?? false,
        ),
      ),
    );
    if (res != null && mounted) setState(() => _location = res);
  }

  void _next() {
    if (_step == 0) {
      if (_titleCtrl.text.trim().length < 5) {
        karaToast(context, 'عنوان آگهی را کامل‌تر بنویسید (حداقل ۵ حرف).', error: true);
        return;
      }
      if (_descCtrl.text.trim().isEmpty) {
        karaToast(context, 'توضیحات آگهی را وارد کنید.', error: true);
        return;
      }
    } else if (_step == 2 && _location == null) {
      _openMapPicker();
      return;
    }
    if (_step < 3) {
      setState(() => _step++);
    } else {
      _submit();
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final rawPrice = _priceCtrl.text.replaceAll(RegExp(r'[^0-9۰-۹]'), '');
      final asciiPrice = rawPrice.replaceAllMapped(RegExp(r'[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}');
      final price = int.tryParse(asciiPrice) ?? 0;

      final specs = <String, dynamic>{
        ..._specValues,
        'installment': _installment,
        'fixed_price': _fixedPrice,
        'exchangeable': _exchangeable,
        'hide_phone': _hidePhone,
        if (_location != null) 'lat': _location!.lat,
        if (_location != null) 'lng': _location!.lng,
        if (_location != null) 'loc_exact': _location!.exact,
      };
      await context.read<AppProvider>().api.createClassified({
        'title': _titleCtrl.text.trim(),
        'description': _descCtrl.text.trim(),
        'category': _category,
        'price': price,
        'city': _location?.city ?? '',
        'neighborhood': _location?.neighborhood ?? '',
        'contact_phone': _hidePhone ? '' : _phoneCtrl.text.trim(),
        'images': _images,
        'specs': specs,
      });
      if (!mounted) return;
      karaToast(context, 'آگهی شما با موفقیت ثبت شد و پس از بررسی ادمین منتشر می‌شود.');
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      karaToast(context, 'ثبت آگهی ناموفق بود.', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = KaraColors.of(context);
    final baseUrl = context.read<AppProvider>().api.baseUrl;
    const titles = ['ثبت آگهی', 'مشخصات آگهی', 'مکان آگهی', 'قیمت و تماس'];

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          onPressed: () {
            if (_step > 0) {
              setState(() => _step--);
            } else {
              Navigator.pop(context);
            }
          },
          icon: Icon(_step > 0 ? Icons.arrow_back_rounded : Icons.close_rounded, color: c.textPrimary),
        ),
        title: Text(titles[_step], style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 15.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: (_step + 1) / 4),
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            builder: (_, val, __) => LinearProgressIndicator(
              value: val,
              minHeight: 3.5,
              backgroundColor: c.cardBorder,
              valueColor: AlwaysStoppedAnimation<Color>(c.danger),
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              switchInCurve: Curves.easeOutCubic,
              child: ListView(
                key: ValueKey('wizard_step_$_step'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: _step == 0
                    ? _buildStep0(c, baseUrl)
                    : (_step == 1
                        ? _buildStep1(c)
                        : (_step == 2 ? _buildStep2(c) : _buildStep3(c))),
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(color: c.surface, border: Border(top: BorderSide(color: c.cardBorder))),
            child: SafeArea(
              top: false,
              child: FilledButton(
                onPressed: _submitting ? null : _next,
                style: FilledButton.styleFrom(
                  backgroundColor: c.danger,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                ),
                child: _submitting
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.3, color: Colors.white))
                    : Text(_step < 3 ? 'بعدی' : 'ثبت نهایی آگهی', style: const TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStep0(KaraColors c, String baseUrl) {
    return [
      Text('عکس آگهی *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 10),
      SizedBox(
        height: 104,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            GestureDetector(
              onTap: _uploading ? null : _pickPhotos,
              child: Container(
                width: 104,
                height: 104,
                decoration: BoxDecoration(
                  color: c.card,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: c.danger.withValues(alpha: 0.45), width: 1.4),
                ),
                child: _uploading
                    ? Center(child: CircularProgressIndicator(strokeWidth: 2.2, color: c.danger))
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add_a_photo_outlined, size: 28, color: c.textSecondary),
                          const SizedBox(height: 6),
                          Text('افزودن عکس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: FontWeight.w700, color: c.textSecondary)),
                        ],
                      ),
              ),
            ),
            ..._images.asMap().entries.map((e) => Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.network(resolveAdImageUrl(baseUrl, e.value), width: 104, height: 104, fit: BoxFit.cover),
                      ),
                      if (e.key == 0)
                        Positioned(
                          bottom: 5,
                          right: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(6)),
                            child: const Text('کاور', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: ['Shabnam'], fontSize: 9, color: Colors.white, fontWeight: FontWeight.w800)),
                          ),
                        ),
                      Positioned(
                        top: 5,
                        left: 5,
                        child: InkWell(
                          onTap: () => setState(() => _images.removeAt(e.key)),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
                            child: const Icon(Icons.close_rounded, color: Colors.white, size: 13),
                          ),
                        ),
                      ),
                    ],
                  ).animate().scale(begin: const Offset(0.9, 0.9), end: const Offset(1, 1)),
                )),
          ],
        ),
      ),
      const SizedBox(height: 22),
      Text('عنوان آگهی *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 8),
      TextField(
        controller: _titleCtrl,
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: 'عنوان آگهی خود را بنویسید',
          filled: true,
          fillColor: c.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      ),
      const SizedBox(height: 20),
      Text('توضیحات آگهی *', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 8),
      TextField(
        controller: _descCtrl,
        maxLines: 5,
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, height: 1.65, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: 'توضیحات مربوط به آگهی را بنویسید',
          filled: true,
          fillColor: c.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      ),
    ];
  }

  List<Widget> _buildStep1(KaraColors c) {
    final fields = divarSpecsForCategory(_category);
    return [
      Text('دسته‌بندی آگهی', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: kDivarCategories.map((cat) {
          final sel = _category == cat.id;
          return GestureDetector(
            onTap: () => setState(() => _category = cat.id),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: sel ? cat.color.withValues(alpha: 0.14) : c.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: sel ? cat.color : c.cardBorder, width: sel ? 1.4 : 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(cat.icon, size: 16, color: sel ? cat.color : c.textSecondary),
                  const SizedBox(width: 6),
                  Text(cat.label, style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, fontWeight: sel ? FontWeight.w800 : FontWeight.w600, color: sel ? cat.color : c.textPrimary)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
      const SizedBox(height: 18),
      Container(
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
        child: Column(
          children: [
            for (var i = 0; i < fields.length; i++) ...[
              if (i > 0) Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
              InkWell(
                onTap: () => _openOptionSheet(fields[i]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                  child: Row(
                    children: [
                      Text(
                        '${fields[i].label}${fields[i].required ? ' *' : ''}',
                        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w700, color: c.textPrimary),
                      ),
                      const Spacer(),
                      Text(
                        (_specValues[fields[i].key]?.isNotEmpty ?? false) ? _specValues[fields[i].key]! : 'انتخاب',
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontFamilyFallback: const ['Shabnam'],
                          fontSize: 12.5,
                          fontWeight: (_specValues[fields[i].key]?.isNotEmpty ?? false) ? FontWeight.w700 : FontWeight.w500,
                          color: (_specValues[fields[i].key]?.isNotEmpty ?? false) ? c.danger : c.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_left_rounded, size: 18, color: c.textSecondary),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 14),
      Container(
        decoration: BoxDecoration(color: c.card, borderRadius: BorderRadius.circular(18), border: Border.all(color: c.cardBorder)),
        child: Column(
          children: [
            CheckboxListTile(
              title: Text('امکان فروش به‌صورت قسطی هم وجود دارد', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
              value: _installment,
              activeColor: c.danger,
              onChanged: (v) => setState(() => _installment = v ?? false),
            ),
            Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
            CheckboxListTile(
              title: Text('قیمت مقطوع است', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
              value: _fixedPrice,
              activeColor: c.danger,
              onChanged: (v) => setState(() => _fixedPrice = v ?? false),
            ),
            Divider(height: 1, color: c.cardBorder.withValues(alpha: 0.6)),
            CheckboxListTile(
              title: Text('مایل به معاوضه هستم', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
              value: _exchangeable,
              activeColor: c.danger,
              onChanged: (v) => setState(() => _exchangeable = v ?? false),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildStep2(KaraColors c) {
    return [
      Text('مکان آگهی روی نقشه', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 14, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 6),
      Text(
        'شهر و محله را انتخاب کنید و مشخص کنید موقعیت به‌صورت دقیق نمایش داده شود یا محدوده حدودی.',
        style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12, height: 1.6, color: c.textSecondary),
      ),
      const SizedBox(height: 16),
      if (_location != null) ...[
        DivarMapPreviewCard(
          city: _location!.city,
          neighborhood: _location!.neighborhood,
          lat: _location!.lat,
          lng: _location!.lng,
          exact: _location!.exact,
        ),
        const SizedBox(height: 14),
      ],
      OutlinedButton.icon(
        onPressed: _openMapPicker,
        icon: Icon(Icons.map_rounded, color: c.danger),
        label: Text(
          _location == null ? 'انتخاب موقعیت روی نقشه' : 'تغییر موقعیت (${_location!.city})',
          style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13, fontWeight: FontWeight.w800, color: c.danger),
        ),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(50),
          side: BorderSide(color: c.danger),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
    ];
  }

  List<Widget> _buildStep3(KaraColors c) {
    return [
      Text('قیمت (تومان)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 8),
      TextField(
        controller: _priceCtrl,
        keyboardType: TextInputType.number,
        textDirection: TextDirection.ltr,
        style: TextStyle(fontFamily: 'Poppins', fontSize: 15, fontWeight: FontWeight.w700, color: c.textPrimary),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          hintText: '0 = توافقی',
          filled: true,
          fillColor: c.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      ),
      const SizedBox(height: 20),
      Text('شماره تماس', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 13.5, fontWeight: FontWeight.w800, color: c.textPrimary)),
      const SizedBox(height: 8),
      TextField(
        controller: _phoneCtrl,
        enabled: !_hidePhone,
        keyboardType: TextInputType.phone,
        textDirection: TextDirection.ltr,
        style: TextStyle(fontFamily: 'Poppins', fontSize: 14, color: c.textPrimary),
        decoration: InputDecoration(
          hintText: '09xxxxxxxxx',
          filled: true,
          fillColor: c.card,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c.cardBorder)),
        ),
      ),
      const SizedBox(height: 10),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text('شماره تماس نمایش داده نشود (فقط چت)', style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 12.5, color: c.textPrimary)),
        value: _hidePhone,
        activeColor: c.danger,
        onChanged: (v) => setState(() => _hidePhone = v),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.primary.withValues(alpha: 0.25)),
        ),
        child: Row(
          children: [
            Icon(Icons.verified_user_outlined, color: c.primary, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'آگهی پس از تأیید مدیریت با اعتبار ۳۰ روزه منتشر می‌شود و اعلان آن برای شما ارسال خواهد شد.',
                style: TextStyle(fontFamily: 'Poppins', fontFamilyFallback: const ['Shabnam'], fontSize: 11.5, height: 1.55, color: c.textPrimary),
              ),
            ),
          ],
        ),
      ),
    ];
  }
}
