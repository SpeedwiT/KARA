import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';

/// Sleek animated selector for the user's saved bank card ("کارت من").
/// Appears automatically above any Card-to-Card payer input when a card is saved.
class KaraSavedCardPicker extends StatefulWidget {
  final TextEditingController controller;
  final bool dark;
  final VoidCallback? onSelected;

  const KaraSavedCardPicker({
    super.key,
    required this.controller,
    this.dark = true,
    this.onSelected,
  });

  @override
  State<KaraSavedCardPicker> createState() => _KaraSavedCardPickerState();
}

class _KaraSavedCardPickerState extends State<KaraSavedCardPicker> {
  Map<String, dynamic>? _card;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await context.read<AppProvider>().api.get('/api/wallet/my-card');
      final raw = res['card'];
      if (raw is Map && '${raw['card_number'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '').length >= 12) {
        if (mounted) {
          setState(() => _card = Map<String, dynamic>.from(raw));
        }
      }
    } catch (_) {}
  }

  String _fmtCard(String raw) {
    final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final buf = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('  ');
      buf.write(d[i]);
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (card == null) return const SizedBox.shrink();

    final rawNum = '${card['card_number'] ?? ''}'.replaceAll(RegExp(r'[^0-9]'), '');
    final holder = '${card['holder_name'] ?? ''}'.trim();
    final bank = '${card['bank_name'] ?? 'کارت بانکی من'}'.trim();
    final curDigits = widget.controller.text.replaceAll(RegExp(r'[^0-9]'), '');
    final selected = curDigits.isNotEmpty && curDigits == rawNum;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          final formatted = _fmtCard(rawNum).replaceAll('  ', '-');
          widget.controller.text = widget.dark ? rawNum : formatted;
          widget.controller.selection = TextSelection.collapsed(offset: widget.controller.text.length);
          widget.onSelected?.call();
          setState(() {});
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            gradient: selected
                ? const LinearGradient(
                    colors: [Color(0xFF065F46), Color(0xFF0F172A)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  )
                : (widget.dark
                    ? const LinearGradient(
                        colors: [Color(0xFF1E293B), Color(0xFF0F172A)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      )
                    : const LinearGradient(
                        colors: [Color(0xFFF0F9FF), Color(0xFFE0F2FE)],
                        begin: Alignment.topRight,
                        end: Alignment.bottomLeft,
                      )),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected
                  ? const Color(0xFF10B981)
                  : (widget.dark ? const Color(0xFF38BDF8).withValues(alpha: 0.45) : const Color(0xFF0EA5E9).withValues(alpha: 0.45)),
              width: selected ? 1.5 : 1.1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.25),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : const [],
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: (selected ? const Color(0xFF10B981) : const Color(0xFF0EA5E9)).withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.credit_score_rounded,
                  color: selected ? const Color(0xFF34D399) : const Color(0xFF0EA5E9),
                  size: 19,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'انتخاب سریع از کارت من',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            fontSize: 10.2,
                            fontWeight: FontWeight.w900,
                            color: selected
                                ? const Color(0xFF34D399)
                                : (widget.dark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7)),
                          ),
                        ),
                        const SizedBox(width: 6),
                        if (bank.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: (widget.dark || selected)
                                  ? Colors.white.withValues(alpha: 0.14)
                                  : Colors.black.withValues(alpha: 0.06),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bank,
                              style: TextStyle(
                                fontFamily: 'Shabnam',
                                fontSize: 8.8,
                                fontWeight: FontWeight.w800,
                                color: (widget.dark || selected) ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _fmtCard(rawNum),
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: (widget.dark || selected) ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    if (holder.isNotEmpty)
                      Text(
                        holder,
                        style: TextStyle(
                          fontFamily: 'Shabnam',
                          fontSize: 9.8,
                          color: (widget.dark || selected) ? Colors.white70 : const Color(0xFF475569),
                        ),
                      ),
                  ],
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? const Color(0xFF10B981) : Colors.transparent,
                  border: Border.all(
                    color: selected
                        ? Colors.white
                        : (widget.dark ? Colors.white30 : const Color(0xFF94A3B8)),
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 15)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
