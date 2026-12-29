import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/api/kara_api_client.dart';
import '../theme/kara/kara_colors.dart';
import '../utils/fa_digits.dart';

class KaraDiscountResult {
  final String code;
  final String kind; // 'percent' | 'fixed'
  final int value;
  final int discountAmount;
  final int finalAmount;
  final String label;

  const KaraDiscountResult({
    required this.code,
    required this.kind,
    required this.value,
    required this.discountAmount,
    required this.finalAmount,
    required this.label,
  });
}

/// Reusable, luxury collapsible "کد تخفیف داری؟" widget for all user checkout flows.
class KaraDiscountField extends StatefulWidget {
  final int amount;
  final String scope; // 'all' | 'shop' | 'virtual' | 'stay' | 'banner_ads' | 'vpn'
  final ValueChanged<KaraDiscountResult?> onChanged;
  final KaraDiscountResult? initial;

  const KaraDiscountField({
    super.key,
    required this.amount,
    this.scope = 'all',
    required this.onChanged,
    this.initial,
  });

  @override
  State<KaraDiscountField> createState() => _KaraDiscountFieldState();
}

class _KaraDiscountFieldState extends State<KaraDiscountField> {
  final _ctrl = TextEditingController();
  bool _expanded = false;
  bool _loading = false;
  String _error = '';
  KaraDiscountResult? _applied;

  @override
  void initState() {
    super.initState();
    if (widget.initial != null) {
      _applied = widget.initial;
      _ctrl.text = widget.initial!.code;
      _expanded = true;
    }
  }

  @override
  void didUpdateWidget(covariant KaraDiscountField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount != widget.amount && _applied != null) {
      // Re-validate silently if the payable amount changed
      _applyCode(silent: true);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _applyCode({bool silent = false}) async {
    final code = _ctrl.text.trim().toUpperCase();
    if (code.isEmpty) {
      setState(() => _error = 'لطفاً کد تخفیف را وارد کنید.');
      return;
    }
    if (widget.amount <= 0) {
      setState(() => _error = 'برای سفارش رایگان نیازی به کد تخفیف نیست.');
      return;
    }
    if (!silent) setState(() { _loading = true; _error = ''; });
    try {
      final res = await context.read<AppProvider>().api.post('/api/discounts/validate', {
        'code': code,
        'amount': widget.amount,
        'scope': widget.scope,
      });
      if (!mounted) return;
      final discAmt = int.tryParse('${res['discount_amount'] ?? 0}') ?? 0;
      final finalAmt = int.tryParse('${res['final_amount'] ?? widget.amount}') ?? widget.amount;
      final result = KaraDiscountResult(
        code: '${res['code'] ?? code}',
        kind: '${res['kind'] ?? 'fixed'}',
        value: int.tryParse('${res['value'] ?? 0}') ?? 0,
        discountAmount: discAmt,
        finalAmount: finalAmt,
        label: '${res['label'] ?? ''}',
      );
      setState(() {
        _applied = result;
        _error = '';
      });
      widget.onChanged(result);
    } on KaraApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _applied = null;
        _error = e.message;
      });
      widget.onChanged(null);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _applied = null;
        _error = 'خطا در بررسی کد تخفیف. دوباره تلاش کنید.';
      });
      widget.onChanged(null);
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  void _removeCode() {
    setState(() {
      _applied = null;
      _error = '';
      _ctrl.clear();
    });
    widget.onChanged(null);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = KaraColors.of(context).isDark;
    final hasApplied = _applied != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: hasApplied
            ? const Color(0xFF10B981).withValues(alpha: isDark ? 0.14 : 0.08)
            : (isDark ? const Color(0xFF131C31) : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasApplied
              ? const Color(0xFF10B981).withValues(alpha: 0.55)
              : (_expanded
                  ? const Color(0xFF8B5CF6).withValues(alpha: 0.5)
                  : (isDark ? Colors.white12 : const Color(0xFFE2E8F0))),
          width: hasApplied ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: hasApplied
                            ? const [Color(0xFF059669), Color(0xFF10B981)]
                            : const [Color(0xFF7C3AED), Color(0xFFEC4899)],
                      ),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      hasApplied ? Icons.verified_rounded : Icons.local_offer_rounded,
                      color: Colors.white,
                      size: 17,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasApplied ? 'کد تخفیف ${_applied!.code} اعمال شد' : 'کد تخفیف داری؟',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                            color: hasApplied
                                ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
                                : (isDark ? Colors.white : const Color(0xFF0F172A)),
                          ),
                        ),
                        if (hasApplied)
                          Text(
                            '${faFormatInt(_applied!.discountAmount)} تومان از مبلغ سفارش کسر شد',
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : const Color(0xFF065F46),
                            ),
                          )
                        else
                          Text(
                            'برای کسر آنی مبلغ روی این بخش بزنید',
                            style: TextStyle(
                              fontFamily: 'Shabnam',
                              fontSize: 9.8,
                              color: isDark ? Colors.white54 : const Color(0xFF64748B),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (hasApplied)
                    TextButton(
                      onPressed: _removeCode,
                      child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.8, color: Color(0xFFEF4444), fontWeight: FontWeight.w800)),
                    )
                  else
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 200),
                      child: Icon(Icons.keyboard_arrow_down_rounded, color: isDark ? Colors.white60 : const Color(0xFF64748B)),
                    ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 200),
            crossFadeState: (_expanded && !hasApplied) ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _ctrl,
                          textCapitalization: TextCapitalization.characters,
                          textDirection: TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                          ),
                          decoration: InputDecoration(
                            hintText: 'مثلاً KARA20',
                            hintStyle: TextStyle(fontFamily: 'Shabnam', fontSize: 11, letterSpacing: 0, color: isDark ? Colors.white38 : const Color(0xFF94A3B8)),
                            filled: true,
                            fillColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide(color: isDark ? Colors.white12 : const Color(0xFFE2E8F0)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: Color(0xFF8B5CF6), width: 1.4),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 44,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF7C3AED),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                          ),
                          onPressed: _loading ? null : () => _applyCode(),
                          child: _loading
                              ? const SizedBox(width: 17, height: 17, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                              : const Text('اعمال', style: TextStyle(fontFamily: 'Shabnam', fontSize: 12, fontWeight: FontWeight.w900)),
                        ),
                      ),
                    ],
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFEF4444)),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _error,
                            style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.5, color: Color(0xFFEF4444), fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            secondChild: const SizedBox(width: double.infinity, height: 0),
          ),
        ],
      ),
    );
  }
}
