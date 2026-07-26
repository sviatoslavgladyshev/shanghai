import 'package:flutter/material.dart';

import '../../services/wallet_pass_service.dart';

/// Official-style “Add to Apple Wallet” control (iOS only).
///
/// Uses Apple’s required black badge treatment and wording. Replace the
/// rendered mark with Apple’s licensed artwork assets before App Store review
/// if marketing assets are available under Apple’s Wallet badge license.
class AddToAppleWalletButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool busy;

  const AddToAppleWalletButton({
    super.key,
    required this.onPressed,
    this.busy = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!WalletPassService.isAppleWalletPlatform) {
      return const SizedBox.shrink();
    }

    return Semantics(
      button: true,
      label: 'Add to Apple Wallet',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: busy ? null : onPressed,
          borderRadius: BorderRadius.circular(8),
          child: Opacity(
            opacity: busy || onPressed == null ? 0.55 : 1,
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF000000),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF3C3C3C)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const _AppleWalletMark(size: 28),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        'Add to',
                        style: TextStyle(
                          color: Color(0xFFFFFFFF),
                          fontSize: 11,
                          height: 1.1,
                          fontWeight: FontWeight.w500,
                          letterSpacing: 0.1,
                        ),
                      ),
                      Text(
                        'Apple Wallet',
                        style: TextStyle(
                          color: Color(0xFFFFFFFF),
                          fontSize: 16,
                          height: 1.1,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppleWalletMark extends StatelessWidget {
  final double size;
  const _AppleWalletMark({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _WalletMarkPainter()),
    );
  }
}

class _WalletMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.width * 0.22),
    );
    final fill = Paint()..color = const Color(0xFF1C1C1E);
    canvas.drawRRect(rect, fill);

    final card = Paint()..color = const Color(0xFFFFFFFF);
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(
        size.width * 0.18,
        size.height * 0.28,
        size.width * 0.64,
        size.height * 0.42,
      ),
      Radius.circular(size.width * 0.08),
    );
    canvas.drawRRect(cardRect, card);

    final stripe = Paint()..color = const Color(0xFF0A84FF);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          size.width * 0.18,
          size.height * 0.28,
          size.width * 0.64,
          size.height * 0.12,
        ),
        Radius.circular(size.width * 0.08),
      ),
      stripe,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
