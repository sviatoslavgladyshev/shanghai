import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../../../core/theme/theme.dart';

enum DesignContextAction {
  rename,
  redesign,
  share,
  delete,
  toggleFavorite,
  cancel,
}

/// Shows the design actions menu (favorite / rename / share / delete) using
/// the package's own [GlassMenu] widget, blooming from [anchor] — the
/// long-press or "more" button position — via [GlassMenu.morphFromZero].
Future<DesignContextAction?> showDesignContextMenu(
  BuildContext context, {
  required String title,
  required Offset anchor,
  bool isFavorite = false,
  bool showRedesign = false,
  bool showShare = true,
  bool showTitle = true,
}) {
  HapticFeedback.selectionClick();
  return showGeneralDialog<DesignContextAction>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Design actions',
    barrierColor: const Color(0x00000000),
    transitionDuration: Duration.zero,
    transitionBuilder: (context, animation, secondaryAnimation, child) => child,
    pageBuilder: (dialogContext, _, _) {
      return _DesignContextMenu(
        title: title,
        anchor: anchor,
        isFavorite: isFavorite,
        showRedesign: showRedesign,
        showShare: showShare,
        showTitle: showTitle,
      );
    },
  );
}

class _DesignContextMenu extends StatefulWidget {
  final String title;
  final Offset anchor;
  final bool isFavorite;
  final bool showRedesign;
  final bool showShare;
  final bool showTitle;

  const _DesignContextMenu({
    required this.title,
    required this.anchor,
    required this.isFavorite,
    required this.showRedesign,
    required this.showShare,
    required this.showTitle,
  });

  @override
  State<_DesignContextMenu> createState() => _DesignContextMenuState();
}

class _DesignContextMenuState extends State<_DesignContextMenu> {
  final GlassMenuController _controller = GlassMenuController();
  DesignContextAction? _result;
  bool _resolved = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.open();
    });
  }

  void _selectAction(DesignContextAction action) {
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
    final menuWidth = (viewportWidth - 24).clamp(208.0, 244.0).toDouble();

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
                if (widget.showTitle)
                  GlassMenuLabel(
                    title: widget.title,
                    style: TextStyle(
                      color: theme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.6,
                    ),
                  ),
                GlassMenuItem(
                  title: widget.isFavorite
                      ? 'Remove from Favorites'
                      : 'Add to Favorites',
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedFavourite),
                  iconColor: widget.isFavorite
                      ? theme.accent
                      : theme.textPrimary,
                  titleStyle: TextStyle(
                    color: widget.isFavorite ? theme.accent : theme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () =>
                      _selectAction(DesignContextAction.toggleFavorite),
                ),
                if (widget.showRedesign)
                  GlassMenuItem(
                    title: 'Redesign',
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedRefresh),
                    iconColor: theme.textPrimary,
                    titleStyle: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    onTap: () => _selectAction(DesignContextAction.redesign),
                  ),
                GlassMenuItem(
                  title: 'Rename',
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedEdit02),
                  iconColor: theme.textPrimary,
                  titleStyle: TextStyle(
                    color: theme.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () => _selectAction(DesignContextAction.rename),
                ),
                if (widget.showShare)
                  GlassMenuItem(
                    title: 'Share',
                    icon: const HugeIcon(icon: HugeIcons.strokeRoundedShare08),
                    iconColor: theme.textPrimary,
                    titleStyle: TextStyle(
                      color: theme.textPrimary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                    onTap: () => _selectAction(DesignContextAction.share),
                  ),
                GlassMenuItem(
                  title: 'Delete',
                  icon: const HugeIcon(icon: HugeIcons.strokeRoundedDelete02),
                  isDestructive: true,
                  iconColor: theme.destructive,
                  titleStyle: TextStyle(
                    color: theme.destructive,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onTap: () => _selectAction(DesignContextAction.delete),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
