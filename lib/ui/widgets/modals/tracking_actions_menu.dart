import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';

enum TrackingMenuAction { retry, cancel }

/// Shows the design-tracking header's overflow menu (currently just
/// generation actions) using the same [GlassMenu] pattern as
/// [showDesignContextMenu], blooming from [anchor] — the header's
/// three-dot button position.
Future<TrackingMenuAction?> showTrackingActionsMenu(
  BuildContext context, {
  required Offset anchor,
  bool showRetry = false,
  bool showCancel = true,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<TrackingMenuAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Generation actions',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    pageBuilder: (dialogContext, _, _) {
      return _TrackingActionsMenu(
        anchor: anchor,
        showRetry: showRetry,
        showCancel: showCancel,
      );
    },
  );
}

class _TrackingActionsMenu extends StatefulWidget {
  final Offset anchor;
  final bool showRetry;
  final bool showCancel;

  const _TrackingActionsMenu({
    required this.anchor,
    required this.showRetry,
    required this.showCancel,
  });

  @override
  State<_TrackingActionsMenu> createState() => _TrackingActionsMenuState();
}

class _TrackingActionsMenuState extends State<_TrackingActionsMenu> {
  final GlassMenuController _controller = GlassMenuController();
  TrackingMenuAction? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _selectAction(TrackingMenuAction action) {
    HapticFeedback.lightImpact();
    _result = action;
  }

  // GlassMenu closes itself (item tap or outside-tap) before this fires.
  // Give its close morph time to finish, then tear down the host route.
  void _handleClose() {
    if (_resolved) return;
    _resolved = true;
    Future.delayed(const Duration(milliseconds: 320), () {
      if (!mounted) return;
      Navigator.of(context).pop(_result);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final menuWidth = (viewportWidth - 24).clamp(200.0, 240.0).toDouble();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _controller.close();
      },
      child: Stack(
        children: [
          Positioned(
            left: widget.anchor.dx,
            top: widget.anchor.dy,
            child: GlassMenu(
              controller: _controller,
              morphFromZero: true,
              trigger: const SizedBox.shrink(),
              menuWidth: menuWidth,
              menuAlignment: GlassMenuAlignment.none,
              autoAdjustToScreen: true,
              menuPadding: const EdgeInsets.all(12),
              onClose: _handleClose,
              // GlassQuality.premium routes through LiquidGlassLayer's live
              // BackdropFilterLayer pipeline on Impeller — the same class of
              // bug that corrupted the design-result footer button into a
              // page-wide blur. standard uses the lightweight, snapshot-based
              // shader instead, which doesn't have that failure mode.
              quality: GlassQuality.standard,
              settings: LiquidGlassSettings(
                thickness: theme.isDark ? 26 : 20,
                blur: theme.isDark ? 22 : 20,
                // Noticeably more opaque than the standard glass tokens: a
                // menu has to keep its text readable over arbitrary content
                // behind it, not just look pretty over a flat background.
                glassColor: theme.isDark
                    ? const Color(0xE8161616)
                    : const Color(0xF0FFFFFF),
                lightIntensity: theme.glassLightIntensity,
                ambientStrength: theme.glassAmbientStrength,
                saturation: theme.isDark ? 1.1 : 1.18,
              ),
              items: [
                if (widget.showRetry)
                  GlassMenuItem(
                    title: 'Retry',
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh),
                    iconColor: theme.textPrimary,
                    titleStyle: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    onTap: () => _selectAction(TrackingMenuAction.retry),
                  ),
                if (widget.showCancel)
                  GlassMenuItem(
                    title: 'Cancel',
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedCancel01),
                    isDestructive: true,
                    iconColor: theme.destructive,
                    titleStyle: TextStyle(
                      color: theme.destructive,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    onTap: () => _selectAction(TrackingMenuAction.cancel),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
