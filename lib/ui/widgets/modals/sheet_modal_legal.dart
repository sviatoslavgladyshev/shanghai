import 'package:flutter/widgets.dart';
import '../../../core/theme/theme.dart';
import '../misc/header_app.dart';
import '../../../core/theme/colors.dart';

/// Pushes a bottom-sheet style modal with zero Material dependency.
///
/// Usage:
/// ```dart
/// Navigator.of(context).push(
///   LegalModalRoute(title: 'Privacy Policy', body: const SizedBox()),
/// );
/// ```
class LegalModalRoute extends PageRouteBuilder<void> {
  LegalModalRoute({required String title, required Widget body})
    : super(
        opaque: false,
        barrierColor: null, // scrim handled manually — no Localizations needed
        transitionDuration: const Duration(milliseconds: 380),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (context, animation, secondaryAnimation) =>
            _LegalSheetPage(title: title, body: body, animation: animation),
        transitionsBuilder: (context, animation, secondaryAnimation, child) =>
            child,
      );
}

class _LegalSheetPage extends StatelessWidget {
  final String title;
  final Widget body;
  final Animation<double> animation;

  const _LegalSheetPage({
    required this.title,
    required this.body,
    required this.animation,
  });

  @override
  Widget build(BuildContext context) {
    final slideAnim = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero)
        .animate(
          CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
            reverseCurve: Curves.easeInCubic,
          ),
        );

    final scrimAnim = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(
        parent: animation,
        curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
      ),
    );

    return Stack(
      children: [
        // Scrim — tap to dismiss
        FadeTransition(
          opacity: scrimAnim,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: const ColoredBox(
              color: Color(0x66000000),
              child: SizedBox.expand(),
            ),
          ),
        ),
        // Sheet
        Align(
          alignment: Alignment.bottomCenter,
          child: SlideTransition(
            position: slideAnim,
            child: _LegalSheetContent(title: title, body: body),
          ),
        ),
      ],
    );
  }
}

class _LegalSheetContent extends StatefulWidget {
  final String title;
  final Widget body;

  const _LegalSheetContent({required this.title, required this.body});

  @override
  State<_LegalSheetContent> createState() => _LegalSheetContentState();
}

class _LegalSheetContentState extends State<_LegalSheetContent> {
  double _dragOffset = 0;
  double? _dragStartY;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final screenHeight = MediaQuery.of(context).size.height;

    return GestureDetector(
      onVerticalDragStart: (details) {
        _dragStartY = details.globalPosition.dy;
      },
      onVerticalDragUpdate: (details) {
        if (_dragStartY != null) {
          final delta = details.globalPosition.dy - _dragStartY!;
          setState(() => _dragOffset = delta > 0 ? delta : 0);
        }
      },
      onVerticalDragEnd: (details) {
        // Close if dragged far enough (150 px) or fast enough (300 px/s down)
        if (_dragOffset > 150 || details.velocity.pixelsPerSecond.dy > 300) {
          Navigator.of(context).pop();
        } else {
          setState(() => _dragOffset = 0);
        }
        _dragStartY = null;
      },
      child: Transform.translate(
        offset: Offset(0, _dragOffset),
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            height: screenHeight * 0.88,
            color: AppColors.white,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── Drag handle ──────────────────────────────────────────
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    margin: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                // ── Header ───────────────────────────────────────────────
                AppHeader(
                  showBackButton: false,
                  title: widget.title,
                  showCloseButton: true,
                ),
                // Divider
                // Container(height: 1, color: AppColors.border),
                // ── Scrollable content ────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      24,
                      16,
                      24 + bottomPadding,
                    ),
                    child: widget.body,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
