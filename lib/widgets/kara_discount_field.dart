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

/// Luxury, smart, reusable collapsible "کد تخفیف داری؟" voucher card for all checkout flows.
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
      setState(() => _error = 'لطفاً کد تخفیف خود را وارد کنید.');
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
      duration: const Duration(milliseconds: 240),
      margin: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        gradient: hasApplied
            ? LinearGradient(
                colors: isDark
                    ? [const Color(0xFF064E3B).withValues(alpha: 0.55), const Color(0xFF0F172A)]
                    : [const Color(0xFFECFDF5), Colors.white],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              )
            : LinearGradient(
                colors: isDark
                    ? [const Color(0xFF1E1B4B).withValues(alpha: 0.45), const Color(0xFF131C31)]
                    : [const Color(0xFFFAF5FF), Colors.white],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasApplied
              ? const Color(0xFF10B981).withValues(alpha: 0.65)
              : (_expanded
                  ? const Color(0xFF8B5CF6).withValues(alpha: 0.55)
                  : (isDark ? Colors.white12 : const Color(0xFFE9D5FF))),
          width: (hasApplied || _expanded) ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (hasApplied ? const Color(0xFF10B981) : const Color(0xFF8B5CF6))
                .withValues(alpha: isDark ? 0.16 : 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: hasApplied
                            ? const [Color(0xFF059669), Color(0xFF10B981)]
                            : const [Color(0xFF7C3AED), Color(0xFFEC4899)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      ),
                      borderRadius: BorderRadius.circular(11),
                      boxShadow: [
                        BoxShadow(
                          color: (hasApplied ? const Color(0xFF10B981) : const Color(0xFF7C3AED)).withValues(alpha: 0.32),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      hasApplied ? Icons.verified_rounded : Icons.confirmation_number_rounded,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          hasApplied ? 'کد تخفیف با موفقیت اعمال شد' : 'کد تخفیف داری؟',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 12.2,
                            fontWeight: FontWeight.w900,
                            color: hasApplied
                                ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857))
                                : (isDark ? Colors.white : const Color(0xFF0F172A)),
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          hasApplied
                              ? '${_applied!.code} • صرفه‌جویی ${faFormatInt(_applied!.discountAmount)} تومان'
                              : 'کد را وارد کنید تا مبلغ آنی کسر شود',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 10,
                            fontWeight: hasApplied ? FontWeight.w800 : FontWeight.w600,
                            color: hasApplied
                                ? (isDark ? Colors.white70 : const Color(0xFF065F46))
                                : (isDark ? Colors.white54 : const Color(0xFF64748B)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (hasApplied)
                    InkWell(
                      borderRadius: BorderRadius.circular(9),
                      onTap: _removeCode,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: const Color(0xFFEF4444).withValues(alpha: 0.35)),
                        ),
                        child: const Text('حذف', style: TextStyle(fontFamily: 'Shabnam', fontSize: 10.2, color: Color(0xFFEF4444), fontWeight: FontWeight.w800)),
                      ),
                    )
                  else
                    AnimatedRotation(
                      turns: _expanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 220),
                      child: Icon(Icons.keyboard_arrow_down_rounded, color: isDark ? Colors.white70 : const Color(0xFF7C3AED), size: 22),
                    ),
                ],
              ),
            ),
          ),

          // Applied Summary Strip
          if (hasApplied)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
              decoration: BoxDecoration(
                color: isDark ? Colors.black.withValues(alpha: 0.25) : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF10B981).withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(color: const Color(0xFF10B981), borderRadius: BorderRadius.circular(7)),
                    child: Text(
                      _applied!.kind == 'percent' ? '${faFormatInt(_applied!.value)}٪' : 'مبلغ ثابت',
                      style: const TextStyle(fontFamily: 'Shabnam', fontSize: 9.8, color: Colors.white, fontWeight: FontWeight.w900),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'قبل: ${faFormatInt(widget.amount)} ت  ←  بعد: ${faFormatInt(_applied!.finalAmount)} ت',
                      style: TextStyle(
                        fontFamily: 'Shabnam',
                        fontSize: 10.6,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Expandable Input Bar
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            crossFadeState: (_expanded && !hasApplied) ? CrossFadeState.showFirst : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF0B1120) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: const Color(0xFF8B5CF6).withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _ctrl,
                            textCapitalization: TextCapitalization.characters,
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.2,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              border: InputBorder.none,
                              hintText: 'KARA20',
                              hintStyle: TextStyle(
                                fontFamily: 'Poppins',
                                fontSize: 12,
                                letterSpacing: 1.0,
                                color: isDark ? Colors.white30 : const Color(0xFF94A3B8),
                              ),
                            ),
                            onSubmitted: (_) => _applyCode(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: _loading ? null : () => _applyCode(),
                          child: Container(
                            height: 38,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(colors: [Color(0xFF7C3AED), Color(0xFFEC4899)]),
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: _loading
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                                : const Text('اعمال کد', style: TextStyle(fontFamily: 'Shabnam', fontSize: 11.5, fontWeight: FontWeight.w900, color: Colors.white)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error.isNotEmpty) ...[
                    const SizedBox(height: 7),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, size: 14, color: Color(0xFFEF4444)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _error,
                              style: const TextStyle(fontFamily: 'Shabnam', fontSize: 10.4, color: Color(0xFFEF4444), fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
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
