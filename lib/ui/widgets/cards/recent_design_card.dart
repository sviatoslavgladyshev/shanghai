import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/constants/design_constants.dart';
import '../../../core/theme/theme.dart';
import '../../../data/models/design.dart';
import '../../../services/design_service.dart';
import '../../../core/utils/storage_url_utils.dart';
import '../misc/design_reaction_count_row.dart';
import 'section_card.dart';

String _sentenceCase(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return trimmed;
  final lower = trimmed.toLowerCase();
  return lower[0].toUpperCase() + lower.substring(1);
}

class RecentDesignCard extends StatefulWidget {
  final String title;
  final String style;
  final String roomType;
  final String budget;
  final String date;
  final String? scaleOfChange;
  final Color accentColor;
  final VoidCallback? onTap;
  final ValueChanged<Offset>? onLongPressStartAt;
  final String? thumbnailUrl;
  final bool isWide;
  final DesignReactionCounts reactionCounts;

  const RecentDesignCard({
    super.key,
    required this.title,
    required this.style,
    required this.roomType,
    required this.budget,
    required this.date,
    this.scaleOfChange,
    this.accentColor = AppColors.primary,
    this.onTap,
    this.onLongPressStartAt,
    this.thumbnailUrl,
    this.isWide = false,
    this.reactionCounts = const DesignReactionCounts(),
  });

  @override
  State<RecentDesignCard> createState() => _RecentDesignCardState();

  // Shared with callers that precache this card's thumbnail ahead of time
  // (e.g. HomeScreen's background refresh) so the precache decodes the
  // image at the exact same resize key the card itself will request —
  // otherwise the two cacheWidths mismatch, the precache warms the wrong
  // cache entry, and the card decodes again from scratch when it renders.
  static int imageCacheWidthFor(BuildContext context, {bool isWide = false}) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final availableWideWidth = (screenWidth - 32).clamp(280.0, 520.0);
    final compactCardWidth = (screenWidth * 0.62)
        .clamp(220.0, 280.0)
        .toDouble();
    final imageWidth = isWide ? availableWideWidth : compactCardWidth;
    return (imageWidth * MediaQuery.devicePixelRatioOf(context)).round();
  }
}

class _RecentDesignCardState extends State<RecentDesignCard> {
  static const double _moreButtonTapSize = 40;
  static const double _moreButtonInset = 10;
  static const double _moreButtonHitSlop = 8;

  bool _isPressed = false;

  void _setPressed(bool value) {
    if (_isPressed == value) return;
    setState(() => _isPressed = value);
  }

  bool _isInMoreButtonHitRegion(Offset localPosition, double cardWidth) {
    if (!cardWidth.isFinite || cardWidth <= 0) return false;
    final left =
        cardWidth - _moreButtonInset - _moreButtonTapSize - _moreButtonHitSlop;
    final top = _moreButtonInset - _moreButtonHitSlop;
    final bottom = _moreButtonInset + _moreButtonTapSize + _moreButtonHitSlop;

    return localPosition.dx >= left &&
        localPosition.dx <= cardWidth &&
        localPosition.dy >= top &&
        localPosition.dy <= bottom;
  }

  void _openActionsAt(Offset position) {
    HapticFeedback.selectionClick();
    _setPressed(false);
    widget.onLongPressStartAt?.call(position);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final availableWideWidth = (screenWidth - 32).clamp(280.0, 520.0);
    final compactCardWidth = (screenWidth * 0.62)
        .clamp(220.0, 280.0)
        .toDouble();
    final cardWidth = widget.isWide ? double.infinity : compactCardWidth;
    final imageWidth = widget.isWide ? availableWideWidth : compactCardWidth;
    // ~1.45:1 (close to 4:3) so the photo reads as an anchor without
    // crowding out the title/metadata below it.
    final imageHeight = (imageWidth / 1.45).clamp(140.0, 200.0).toDouble();
    final leftPlaceholderWidth = (imageWidth * 0.27)
        .clamp(48.0, 64.0)
        .toDouble();
    final rightPlaceholderWidth = (imageWidth * 0.16)
        .clamp(30.0, 40.0)
        .toDouble();
    final contentPadding = widget.isWide ? 18.0 : 14.0;

    final displayRoomType = _sentenceCase(
      StorageUrlUtils.titleCaseWords(widget.roomType),
    );
    final displayStyle = _sentenceCase(
      StorageUrlUtils.titleCaseWords(widget.style),
    );
    final displayTitle = StorageUrlUtils.titleCaseWords(widget.title).isNotEmpty
        ? StorageUrlUtils.titleCaseWords(widget.title)
        : '$displayStyle $displayRoomType'.trim();
    final trimmedBudget = widget.budget.trim();
    final displayBudget =
        trimmedBudget.isNotEmpty && trimmedBudget != r'$'
        ? BudgetUtils.displayLabel(trimmedBudget)
        : 'N/A';
    final metadataParts = <String>[
      if (displayRoomType.isNotEmpty) displayRoomType,
      if (displayStyle.isNotEmpty) displayStyle,
      if (widget.scaleOfChange != null &&
          widget.scaleOfChange!.trim().isNotEmpty)
        _sentenceCase(StorageUrlUtils.titleCaseWords(widget.scaleOfChange!)),
    ];
    final metadataLine = metadataParts.join(' · ');

    return LayoutBuilder(
      builder: (context, constraints) {
        final hitTestWidth = widget.isWide && constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : imageWidth;

        return GestureDetector(
          onTapDown: (details) {
            if (_isInMoreButtonHitRegion(details.localPosition, hitTestWidth)) {
              _setPressed(false);
              return;
            }
            _setPressed(true);
          },
          onTapUp: (details) {
            final isMoreButtonTap = _isInMoreButtonHitRegion(
              details.localPosition,
              hitTestWidth,
            );
            _setPressed(false);
            if (!isMoreButtonTap) widget.onTap?.call();
          },
          onTapCancel: () => _setPressed(false),
          onLongPressStart: (details) {
            _setPressed(false);
            HapticFeedback.mediumImpact();
            widget.onLongPressStartAt?.call(details.globalPosition);
          },
          onLongPressEnd: (_) => _setPressed(false),
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            duration: AppMotion.instant,
            curve: AppMotion.emphasize,
            scale: _isPressed ? 0.985 : 1,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: widget.isWide ? 0 : 10),
              child: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: cardWidth,
                  child: SectionCard(
                    borderRadius: AppDimens.cardRadius,
                    padding: EdgeInsets.zero,
                    margin: widget.isWide
                        ? EdgeInsets.zero
                        : const EdgeInsets.only(right: 12),
                    // A stronger fill + border than the default glass token so
                    // the card reads clearly against busy or light backgrounds
                    // instead of blending in.
                    backgroundColor: _isPressed
                        ? (theme.isDark
                              ? const Color(0x4DFFFFFF)
                              : const Color(0x9AFFFFFF))
                        : (theme.isDark
                              ? const Color(0x3DFFFFFF)
                              : const Color(0x8AFFFFFF)),
                    borderColor: theme.isDark
                        ? const Color(0x59FFFFFF)
                        : const Color(0xD9FFFFFF),
                    boxShadow: [
                      ...AppShadows.card(theme, pressed: _isPressed),
                      BoxShadow(
                        color: theme.shadow.withValues(
                          alpha: theme.isDark ? 0.34 : 0.12,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          image: true,
                          label: '$displayTitle room photo',
                          child: Container(
                            height: imageHeight,
                            decoration: BoxDecoration(
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(AppDimens.cardRadius - 1),
                              ),
                              color: theme.muted,
                            ),
                            child: Stack(
                              children: [
                                if (widget.thumbnailUrl != null &&
                                    widget.thumbnailUrl!.isNotEmpty)
                                  Positioned.fill(
                                    child: ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(
                                          AppDimens.cardRadius - 1,
                                        ),
                                      ),
                                      child: Image(
                                        image: DesignService.getSizedImageProvider(
                                          widget.thumbnailUrl!,
                                          cacheWidth:
                                              RecentDesignCard.imageCacheWidthFor(
                                                context,
                                                isWide: widget.isWide,
                                              ),
                                        ),
                                        fit: BoxFit.cover,
                                        filterQuality: FilterQuality.medium,
                                        gaplessPlayback: true,
                                        errorBuilder:
                                            (context, error, stackTrace) =>
                                                Container(color: theme.muted),
                                      ),
                                    ),
                                  ),
                                if (widget.thumbnailUrl == null ||
                                    widget.thumbnailUrl!.isEmpty) ...[
                                  Positioned(
                                    bottom: 10,
                                    left: 20,
                                    child: Container(
                                      width: leftPlaceholderWidth,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: widget.accentColor.withValues(
                                          alpha: 0.18,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppDimens.radiusXS,
                                        ),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 10,
                                    right: 30,
                                    child: Container(
                                      width: rightPlaceholderWidth,
                                      height: 50,
                                      decoration: BoxDecoration(
                                        color: widget.accentColor.withValues(
                                          alpha: 0.12,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppDimens.radiusXS,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                Positioned(
                                  top: 10,
                                  right: 10,
                                  child: Semantics(
                                    button: true,
                                    label: 'More actions for $displayTitle',
                                    child: _RecentDesignMoreButton(
                                      onTapUp: (details) => _openActionsAt(
                                        details.globalPosition,
                                      ),
                                      onTapCancel: () => _setPressed(false),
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
                            widget.isWide ? 16 : 12,
                            contentPadding,
                            widget.isWide ? 16 : 12,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayTitle,
                                style: TextStyle(
                                  fontSize: widget.isWide ? 17.0 : 15.0,
                                  fontWeight: FontWeight.w700,
                                  height: 1.15,
                                  letterSpacing: -0.3,
                                  color: theme.textPrimary,
                                ),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (metadataLine.isNotEmpty) ...[
                                SizedBox(height: widget.isWide ? 6 : 4),
                                Text(
                                  metadataLine,
                                  style: TextStyle(
                                    fontSize: widget.isWide ? 13.5 : 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: theme.textSecondary,
                                    letterSpacing: -0.1,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                              SizedBox(height: widget.isWide ? 14 : 10),
                              Container(
                                height: 1,
                                color: theme.border.withValues(alpha: 0.6),
                              ),
                              SizedBox(height: widget.isWide ? 10 : 8),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Semantics(
                                    label: 'Estimated budget $displayBudget',
                                    child: Text(
                                      displayBudget,
                                      style: TextStyle(
                                        fontSize: widget.isWide ? 15.5 : 14.0,
                                        fontWeight: FontWeight.w600,
                                        color: theme.textPrimary,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                  ),
                                  if (widget.reactionCounts.hasReactions) ...[
                                    const SizedBox(width: 10),
                                    DesignReactionCountRow(
                                      counts: widget.reactionCounts,
                                      iconSize: 12,
                                    ),
                                  ],
                                  const Spacer(),
                                  Semantics(
                                    label: 'Created ${widget.date}',
                                    child: Text(
                                      widget.date,
                                      style: TextStyle(
                                        fontSize: 12.0,
                                        fontWeight: FontWeight.w500,
                                        color: theme.textMuted,
                                      ),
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
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _RecentDesignMoreButton extends StatelessWidget {
  final GestureTapUpCallback onTapUp;
  final VoidCallback onTapCancel;

  const _RecentDesignMoreButton({
    required this.onTapUp,
    required this.onTapCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: onTapUp,
      onTapCancel: onTapCancel,
      child: SizedBox(
        width: 40,
        height: 40,
        child: Center(
          child: Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: AppColors.black.withValues(alpha: 0.16),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            foregroundDecoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppColors.white.withValues(alpha: 0.5),
                width: 0.8,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.white.withValues(
                  alpha: theme.isDark ? 0.22 : 0.82,
                ),
              ),
              child: Center(
                child: HugeIcon(
                  icon: HugeIcons.strokeRoundedMoreHorizontal,
                  size: 16,
                  color: theme.isDark ? AppColors.white : AppColors.black,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
