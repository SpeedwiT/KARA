import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'kara_kit.dart';

/// Unified, sleek, framed Destination Bank Card & optional Sheba (IBAN) display box.
/// Used across ALL card-to-card gateway sections (Wallet, Virtual Products, Media, VPN, KaraPay).
class KaraDestCardBox extends StatefulWidget {
  final String cardNumber;
  final String holderName;
  final String bankName;
  final String sheba;
  final String? payableLabel;
  final String caption;

  const KaraDestCardBox({
    super.key,
    required this.cardNumber,
    this.holderName = '',
    this.bankName = '',
    this.sheba = '',
    this.payableLabel,
    this.caption = 'شماره کارت مقصد کارا',
  });

  factory KaraDestCardBox.fromMap(
    Map<String, dynamic> card, {
    Key? key,
    String? payableLabel,
    String caption = 'شماره کارت مقصد کارا',
  }) {
    return KaraDestCardBox(
      key: key,
      cardNumber: '${card['card_number'] ?? card['number'] ?? ''}',
      holderName: '${card['holder_name'] ?? card['holder'] ?? card['owner'] ?? ''}',
      bankName: '${card['bank_name'] ?? card['bank'] ?? ''}',
      sheba: '${card['sheba'] ?? ''}',
      payableLabel: payableLabel,
      caption: caption,
    );
  }

  @override
  State<KaraDestCardBox> createState() => _KaraDestCardBoxState();
}

class _KaraDestCardBoxState extends State<KaraDestCardBox> {
  bool _copiedCard = false;
  bool _copiedSheba = false;
  Timer? _cardTimer;
  Timer? _shebaTimer;

  @override
  void dispose() {
    _cardTimer?.cancel();
    _shebaTimer?.cancel();
    super.dispose();
  }

  String _formatCard(String raw) {
    final d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.isEmpty) return raw.trim();
    final buf = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write('-');
      buf.write(d[i]);
    }
    return buf.toString();
  }

  String _cleanSheba(String raw) {
    var s = raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (s.isEmpty) return '';
    if (RegExp(r'^\d{24}$').hasMatch(s)) s = 'IR$s';
    return s;
  }

  String _formatShebaDisplay(String clean) {
    if (clean.isEmpty) return '';
    final buf = StringBuffer();
    for (var i = 0; i < clean.length; i++) {
      if (i > 0 && i % 4 == 0) buf.write(' ');
      buf.write(clean[i]);
    }
    return buf.toString();
  }

  Future<void> _copyCard() async {
    final digits = widget.cardNumber.replaceAll(RegExp(r'[^0-9]'), '');
    final value = digits.isNotEmpty ? digits : widget.cardNumber.trim();
    if (value.isEmpty) return;
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    setState(() => _copiedCard = true);
    karaToast(context, 'شماره کارت کپی شد ✓');
    _cardTimer?.cancel();
    _cardTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedCard = false);
    });
  }

  Future<void> _copySheba(String clean) async {
    if (clean.isEmpty) return;
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: clean));
    if (!mounted) return;
    setState(() => _copiedSheba = true);
    karaToast(context, 'شماره شبا کپی شد ✓');
    _shebaTimer?.cancel();
    _shebaTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copiedSheba = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bank = widget.bankName.trim();
    final holder = widget.holderName.trim();
    final cleanSheba = _cleanSheba(widget.sheba);
    final payable = widget.payableLabel?.trim() ?? '';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0C4A6E), Color(0xFF0F172A), Color(0xFF1E293B)],
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF38BDF8).withValues(alpha: 0.45),
          width: 1.25,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0284C7).withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top row: Bank Name + Card Holder Pill
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
                ),
                child: const Icon(Icons.account_balance_rounded, color: Color(0xFF7DD3FC), size: 17),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  bank.isNotEmpty ? bank : 'کارت بانکی',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: 'Shabnam',
                    color: Color(0xFF7DD3FC),
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              if (holder.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  constraints: const BoxConstraints(maxWidth: 160),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
                  ),
                  child: Text(
                    holder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontFamily: 'Shabnam',
                      color: Colors.white,
                      fontSize: 10.6,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 14),

          // Card Number Bezel
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.30),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: Colors.white.withValues(alpha: 0.11)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                _formatCard(widget.cardNumber),
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: 'Poppins',
                  color: Colors.white,
                  fontSize: 17.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          // Caption + Copy Card Button
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.caption,
                  style: TextStyle(
                    fontFamily: 'Shabnam',
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 10.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: _copyCard,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                    color: _copiedCard
                        ? const Color(0xFF10B981).withValues(alpha: 0.32)
                        : const Color(0xFF0EA5E9).withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: _copiedCard
                          ? const Color(0xFF34D399)
                          : const Color(0xFF38BDF8).withValues(alpha: 0.55),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _copiedCard ? Icons.check_rounded : Icons.copy_rounded,
                        color: Colors.white,
                        size: 13.5,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _copiedCard ? 'کپی شد ✓' : 'کپی شماره کارت',
                        style: const TextStyle(
                          fontFamily: 'Shabnam',
                          color: Colors.white,
                          fontSize: 10.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Optional Sheba (IBAN) Framed Section
          if (cleanSheba.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFF2DD4BF).withValues(alpha: 0.38)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: const Color(0xFF14B8A6).withValues(alpha: 0.24),
                          borderRadius: BorderRadius.circular(7),
                        ),
                        child: const Icon(Icons.account_balance_wallet_rounded, color: Color(0xFF5EEAD4), size: 13.5),
                      ),
                      const SizedBox(width: 7),
                      const Expanded(
                        child: Text(
                          'شماره شبا (IBAN)',
                          style: TextStyle(
                            fontFamily: 'Shabnam',
                            color: Color(0xFF99F6E4),
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => _copySheba(cleanSheba),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: _copiedSheba
                                ? const Color(0xFF10B981).withValues(alpha: 0.35)
                                : const Color(0xFF14B8A6).withValues(alpha: 0.28),
                            borderRadius: BorderRadius.circular(9),
                            border: Border.all(
                              color: _copiedSheba
                                  ? const Color(0xFF34D399)
                                  : const Color(0xFF2DD4BF).withValues(alpha: 0.6),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _copiedSheba ? Icons.check_rounded : Icons.copy_rounded,
                                color: Colors.white,
                                size: 12.5,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                _copiedSheba ? 'کپی شد' : 'کپی شبا',
                                style: const TextStyle(
                                  fontFamily: 'Shabnam',
                                  color: Colors.white,
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 7.5, horizontal: 9),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.28),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.09)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SelectableText(
                        _formatShebaDisplay(cleanSheba),
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontFamily: 'Poppins',
                          color: Color(0xFFE2E8F0),
                          fontSize: 12.8,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.9,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Optional Payable Amount Strip (for Wallet Top-Up)
          if (payable.isNotEmpty) ...[
            const SizedBox(height: 11),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: const Color(0xFF34D399).withValues(alpha: 0.35)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'مبلغ قابل واریز',
                    style: TextStyle(
                      fontFamily: 'Shabnam',
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    payable,
                    style: const TextStyle(
                      fontFamily: 'Shabnam',
                      color: Color(0xFF6EE7B7),
                      fontSize: 13.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
