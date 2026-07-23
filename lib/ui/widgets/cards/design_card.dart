import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:liquid_glass_widgets/liquid_glass_renderer.dart';

import '../../../core/constants/design_constants.dart';
import '../../../core/theme/theme.dart';
import '../../../data/models/design.dart';
import '../../../services/design_service.dart';

class DesignCard extends StatefulWidget {
  final Design design;
  final VoidCallback onTap;
  final ValueChanged<Offset>? onLongPressStartAt;

  const DesignCard({
    super.key,
    required this.design,
    required this.onTap,
    this.onLongPressStartAt,
  });

  @override
  State<DesignCard> createState() => _DesignCardState();
}

class _DesignCardState extends State<DesignCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _scaleController;
  late Animation<double> _scaleAnimation;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _scaleController = AnimationController(
      duration: const Duration(milliseconds: 150),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _scaleController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _scaleController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    setState(() => _isPressed = true);
    _scaleController.forward();
  }

  void _onTapUp(TapUpDetails _) {
    setState(() => _isPressed = false);
    _scaleController.reverse();
    widget.onTap();
  }

  void _onTapCancel() {
    setState(() => _isPressed = false);
    _scaleController.reverse();
  }

  void _onLongPressStart(LongPressStartDetails details) {
    setState(() => _isPressed = false);
    _scaleController.reverse();
    HapticFeedback.mediumImpact();
    widget.onLongPressStartAt?.call(details.globalPosition);
  }

  void _onLongPressEnd(LongPressEndDetails _) {
    if (_isPressed) setState(() => _isPressed = false);
    _scaleController.reverse();
  }

  void _openActionsFrom(BuildContext context) {
    final callback = widget.onLongPressStartAt;
    if (callback == null) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    HapticFeedback.selectionClick();
    setState(() => _isPressed = false);
    _scaleController.reverse();
    callback(box.localToGlobal(box.size.center(Offset.zero)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final customTitle = widget.design.customName?.trim() ?? '';
    final displayTitle = customTitle.isNotEmpty
        ? customTitle
        : '${widget.design.style} ${widget.design.roomType}';
    final room = _titleCase(widget.design.roomType);
    final style = _titleCase(widget.design.style);
    final furnitureCount = widget.design.furniture.length;
    final furnitureLabel = furnitureCount == 1
        ? '1 furniture pick'
        : '$furnitureCount furniture picks';
    final imageUrl = widget.design.thumbnailUrl;

    return GestureDetector(
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      onLongPressStart: _onLongPressStart,
      onLongPressEnd: _onLongPressEnd,
      behavior: HitTestBehavior.opaque,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final cardWidth = constraints.maxWidth;
            final cornerRadius = (cardWidth * 0.042)
                .clamp(14.0, 18.0)
                .toDouble();
            final contentPadding = (cardWidth * 0.045)
                .clamp(16.0, 20.0)
                .toDouble();
            final imageHeight = (cardWidth / 1.62).clamp(188.0, 270.0);
            final imageCacheWidth = (cardWidth * 2.0)
                .clamp(520.0, 920.0)
                .round();
            final placeholderIconSize = (cardWidth * 0.12)
                .clamp(26.0, 34.0)
                .toDouble();

            final glassFill = _isPressed
                ? theme.glassCardPressed
                : theme.glassCard;

            return Container(
              decoration: BoxDecoration(
                color: glassFill,
                borderRadius: BorderRadius.circular(cornerRadius),
                boxShadow: [
                  BoxShadow(
                    color: theme.shadow.withValues(
                      alpha: theme.isDark ? 0.26 : 0.08,
                    ),
                    blurRadius: _isPressed ? 10 : 16,
                    offset: Offset(0, _isPressed ? 4 : 7),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(cornerRadius),
                border: Border.all(color: theme.glassBorder, width: 0.9),
              ),
              // Flat translucent fill rather than a real-time backdrop-blur
              // glass layer: this card is rendered many-up in a scrolling
              // list (the designs gallery), where each on-screen card would
              // otherwise re-run its own GPU blur/refraction pass every
              // scroll frame — the dominant cause of scroll jank there.
              // Tradeoff: no true refraction here, but the translucent fill
              // still reads as glass at rest.
              child: ClipRRect(
                borderRadius: BorderRadius.circular(cornerRadius),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      image: true,
                      label: '$displayTitle room image',
                      child: SizedBox(
                        width: double.infinity,
                        height: imageHeight,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            ColoredBox(
                              color: theme.muted,
                              child: imageUrl != null && imageUrl.isNotEmpty
                                  ? Image(
                                      image:
                                          DesignService.getSizedImageProvider(
                                            imageUrl,
                                            cacheWidth: imageCacheWidth,
                                          ),
                                      fit: BoxFit.cover,
                                      filterQuality: FilterQuality.medium,
                                      gaplessPlayback: true,
                                      errorBuilder:
                                          (context, error, stackTrace) =>
                                              _buildPlaceholder(
                                                theme,
                                                placeholderIconSize,
                                              ),
                                    )
                                  : _buildPlaceholder(
                                      theme,
                                      placeholderIconSize,
                                    ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Semantics(
                                button: true,
                                label: 'More actions for $displayTitle',
                                child: _DesignCardMoreButton(
                                  onTap: () => _openActionsFrom(context),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        contentPadding,
                        16,
                        contentPadding,
                        16,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayTitle,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              height: 1.12,
                              fontWeight: FontWeight.w700,
                              color: theme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            [
                              if (room.isNotEmpty) room,
                              if (style.isNotEmpty) style,
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              color: theme.textSecondary,
                            ),
                          ),
                          if (furnitureCount > 0) ...[
                            const SizedBox(height: 6),
                            Text(
                              furnitureLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: theme.textMuted,
                              ),
                            ),
                          ],
                          const SizedBox(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  _budgetLabel(widget.design.budget),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                _relativeDate(widget.design.createdAt),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: theme.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPlaceholder(AppThemeData theme, double size) {
    return Center(
      child: HugeIcon(
        icon: HugeIcons.strokeRoundedImage01,
        size: size,
        color: theme.textMuted,
      ),
    );
  }

  String _titleCase(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '';
    return trimmed
        .split(RegExp(r'\s+'))
        .map((word) {
          if (word.isEmpty) return word;
          final lower = word.toLowerCase();
          return lower[0].toUpperCase() + lower.substring(1);
        })
        .join(' ');
  }

  String _budgetLabel(String budget) {
    final trimmed = budget.trim();
    if (trimmed.isEmpty || trimmed == r'$') return 'Budget pending';
    return '${BudgetUtils.displayLabel(trimmed)} estimated';
  }

  String _relativeDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final designDay = DateTime(date.year, date.month, date.day);
    final days = today.difference(designDay).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final label = '${months[date.month - 1]} ${date.day}';
    return date.year == now.year ? label : '$label, ${date.year}';
  }
}

class _DesignCardMoreButton extends StatefulWidget {
  final VoidCallback onTap;

  const _DesignCardMoreButton({required this.onTap});

  @override
  State<_DesignCardMoreButton> createState() => _DesignCardMoreButtonState();
}

class _DesignCardMoreButtonState extends State<_DesignCardMoreButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) => setState(() => _isPressed = false),
      onTapCancel: () => setState(() => _isPressed = false),
      onTap: widget.onTap,
      child: SizedBox(
        width: 44,
        height: 44,
        child: Center(
          child: AnimatedScale(
            scale: _isPressed ? 0.96 : 1,
            duration: AppMotion.tap,
            curve: AppMotion.emphasize,
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              foregroundDecoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppColors.white.withValues(alpha: 0.56),
                  width: 0.8,
                ),
              ),
              child: LiquidGlass.withOwnLayer(
                settings: LiquidGlassSettings(
                  thickness: 14,
                  blur: 14,
                  glassColor: AppColors.white.withValues(
                    alpha: theme.isDark ? 0.3 : 0.74,
                  ),
                  lightIntensity: theme.isDark ? 1.0 : 1.32,
                  ambientStrength: theme.isDark ? 0.46 : 0.32,
                  saturation: 1.1,
                ),
                shape: const LiquidOval(),
                clipBehavior: Clip.none,
                child: Center(
                  child: HugeIcon(
                    icon: HugeIcons.strokeRoundedMoreHorizontal,
                    size: 17,
                    color: theme.isDark ? AppColors.white : AppColors.black,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
