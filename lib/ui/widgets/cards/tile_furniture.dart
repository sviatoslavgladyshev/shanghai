import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:hugeicons/hugeicons.dart';
import '../../../core/theme/theme.dart';
import '../../../core/utils/platform_flags.dart';
import '../../../data/models/furniture_item.dart';
import '../../../services/design_service.dart';

class FurnitureListTile extends StatelessWidget {
  final FurnitureItem item;
  final VoidCallback? onTap;

  const FurnitureListTile({super.key, required this.item, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    final width = MediaQuery.sizeOf(context).width;
    final thumbnailSize = (width * 0.13).clamp(48.0, 64.0).toDouble();
    final horizontalPadding = (width * 0.04).clamp(14.0, 20.0).toDouble();
    final verticalPadding = (width * 0.03).clamp(12.0, 16.0).toDouble();
    final titleSize = (width * 0.038).clamp(14.0, 16.0).toDouble();
    final secondarySize = (width * 0.03).clamp(11.0, 12.5).toDouble();
    final metaSize = (width * 0.032).clamp(12.0, 13.0).toDouble();
    final priceSize = (width * 0.038).clamp(14.0, 16.0).toDouble();
    final compact = width < 360;
    final detailsGap = compact ? 1.0 : 2.0;
    final dotSize = compact ? 3.0 : 4.0;
    final mediaSpacing = (width * 0.026).clamp(10.0, 14.0).toDouble();
    final fallbackIconSize = (thumbnailSize * 0.42)
        .clamp(20.0, 24.0)
        .toDouble();
    final sourceHost = _sourceHost(item.productUrl);
    final hasInstructions =
        item.instructions != null && item.instructions!.trim().isNotEmpty;
    final hideCommerceDetails = kReleaseMode && isReviewSensitiveIos;
    final metadataLine = sourceHost == null
        ? (hasInstructions ? item.instructions!.trim() : null)
        : (hideCommerceDetails ? 'Retailer: $sourceHost' : sourceHost);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: theme.border, width: 1)),
        ),
        child: Row(
          children: [
            Container(
              width: thumbnailSize,
              height: thumbnailSize,
              decoration: BoxDecoration(
                color: theme.muted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                  ? Image(
                      image: DesignService.getSizedImageProvider(
                        item.imageUrl!,
                        cacheWidth: (thumbnailSize * 2).round(),
                        cacheHeight: (thumbnailSize * 2).round(),
                      ),
                      fit: BoxFit.contain,
                      filterQuality: FilterQuality.medium,
                      errorBuilder: (context, error, stackTrace) =>
                          _buildFallbackIcon(theme, fallbackIconSize),
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return _buildFallbackIcon(theme, fallbackIconSize);
                      },
                    )
                  : _buildFallbackIcon(theme, fallbackIconSize),
            ),
            SizedBox(width: mediaSpacing),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.displayName,
                    style: TextStyle(
                      color: theme.textPrimary,
                      fontWeight: FontWeight.w500,
                      fontSize: titleSize,
                      letterSpacing: -0.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (item.shortName != null &&
                      item.shortName!.trim().isNotEmpty &&
                      item.shortName!.trim() != item.name.trim()) ...[
                    SizedBox(height: detailsGap),
                    Text(
                      item.name,
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: secondarySize,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  SizedBox(height: detailsGap),
                  if (item.brand.isNotEmpty ||
                      (item.category.isNotEmpty &&
                          item.category != 'Furniture'))
                    Wrap(
                      spacing: 6,
                      runSpacing: 2,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.brand.isNotEmpty)
                          Text(
                            item.brand,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: metaSize,
                            ),
                          ),
                        if (item.brand.isNotEmpty &&
                            item.category.isNotEmpty &&
                            item.category != 'Furniture')
                          Container(
                            width: dotSize,
                            height: dotSize,
                            decoration: BoxDecoration(
                              color: theme.border,
                              shape: BoxShape.circle,
                            ),
                          ),
                        if (item.category.isNotEmpty &&
                            item.category != 'Furniture')
                          Text(
                            item.category,
                            style: TextStyle(
                              color: theme.textSecondary,
                              fontSize: metaSize,
                            ),
                          ),
                      ],
                    ),
                  if (metadataLine != null && metadataLine.isNotEmpty) ...[
                    SizedBox(height: detailsGap),
                    Text(
                      metadataLine,
                      style: TextStyle(
                        color: theme.textSecondary,
                        fontSize: secondarySize,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
            if (!hideCommerceDetails) ...[
              SizedBox(width: compact ? 6 : 8),
              Text(
                item.price.isNotEmpty ? item.price : 'N/A',
                style: TextStyle(
                  color: theme.textPrimary,
                  fontSize: priceSize,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFallbackIcon(AppThemeData theme, double size) {
    return Center(
      child: HugeIcon(icon: item.icon, size: size, color: theme.textMuted),
    );
  }

  String? _sourceHost(String? url) {
    if (url == null || url.trim().isEmpty) return null;
    final uri = Uri.tryParse(url.trim());
    if (uri == null || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase();
    return host.startsWith('www.') ? host.substring(4) : host;
  }
}

class FurnitureListHeader extends StatelessWidget {
  final int count;
  final String totalEstimate;

  const FurnitureListHeader({
    super.key,
    required this.count,
    required this.totalEstimate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = context.appTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.card,
        border: Border(bottom: BorderSide(color: theme.border, width: 1)),
      ),
      child: Row(
        children: [
          Text(
            'Furniture ($count items)',
            style: TextStyle(
              color: theme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.2,
            ),
          ),
          const Spacer(),
          Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.card,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: theme.border, width: 1),
            ),
            child: Center(
              child: Text(
                kReleaseMode && isReviewSensitiveIos
                    ? 'Reference items'
                    : 'Est. $totalEstimate',
                style: TextStyle(
                  color: theme.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
